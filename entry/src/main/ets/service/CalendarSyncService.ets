import { abilityAccessCtrl, common } from '@kit.AbilityKit';
import { calendarManager } from '@kit.CalendarKit';
import { BusinessError } from '@kit.BasicServicesKit';
import { SubscriptionItem } from '../data/dao/SubscriptionDao';
import { LocalDateLite } from '../utils/LocalDateLite';

/** 管理订阅账单在系统默认日历中的事件。 */
export class CalendarSyncService {
  private static handle: calendarManager.Calendar | null = null;

  /** 诊断日历同步的每一步，返回详细日志。 */
  static async diagnose(context: common.UIAbilityContext): Promise<string[]> {
    const logs: string[] = [];
    try {
      const access = abilityAccessCtrl.createAtManager();
      const tokenId = context.applicationInfo.accessTokenId;
      const readStatus = await access.checkAccessToken(tokenId, 'ohos.permission.READ_CALENDAR');
      const writeStatus = await access.checkAccessToken(tokenId, 'ohos.permission.WRITE_CALENDAR');
      logs.push(`[1] 权限检查: READ=${readStatus === 0 ? '已授予' : '未授予'} WRITE=${writeStatus === 0 ? '已授予' : '未授予'}`);

      if (readStatus !== 0 || writeStatus !== 0) {
        const result = await access.requestPermissionsFromUser(context,
          ['ohos.permission.READ_CALENDAR', 'ohos.permission.WRITE_CALENDAR']);
        logs.push(`[2] 权限申请: authResults=${JSON.stringify(result.authResults)}`);
        if (result.authResults.length < 2 || result.authResults[0] !== 0 || result.authResults[1] !== 0) {
          logs.push('[2] ❌ 用户拒绝授权，终止');
          return logs;
        }
      } else {
        logs.push('[2] 权限已有，跳过申请');
      }

      const manager = calendarManager.getCalendarManager(context);
      logs.push('[3] ✅ 获取 CalendarManager 成功');
      const cal = await manager.getCalendar();
      logs.push(`[4] ✅ 获取默认日历成功（owner=${cal.getAccount()?.name ?? '未知'}）`);
      CalendarSyncService.handle = cal;

      const testStart = new Date().getTime() + 24 * 60 * 60 * 1000;
      const event: calendarManager.Event = {
        type: calendarManager.EventType.NORMAL,
        title: 'Subnook 测试事件（可删除）',
        startTime: testStart,
        endTime: testStart + 60 * 60 * 1000,
        description: '这是 Subnook 的日历同步测试，删除即可',
        reminderTime: [10]
      };
      const id = await cal.addEvent(event);
      logs.push(`[5] ✅ 写入测试事件成功，eventId=${id}`);
      await cal.deleteEvent(id);
      logs.push('[6] ✅ 删除测试事件成功（已清理）');
      logs.push('🎉 日历同步全链路测试通过！');
    } catch (error) {
      const err = error as BusinessError;
      logs.push(`❌ 失败: code=${err.code} message=${err.message}`);
      logs.push(`   堆栈: ${err.stack?.substring(0, 200) ?? '无'}`);
    }
    return logs;
  }

  /** 检查并申请日历权限，然后缓存默认日历。 */
  static async ensureReady(context: common.UIAbilityContext): Promise<boolean> {
    try {
      const access = abilityAccessCtrl.createAtManager();
      const tokenId = context.applicationInfo.accessTokenId;
      const readStatus = await access.checkAccessToken(tokenId, 'ohos.permission.READ_CALENDAR');
      const writeStatus = await access.checkAccessToken(tokenId, 'ohos.permission.WRITE_CALENDAR');
      if (readStatus !== abilityAccessCtrl.GrantStatus.PERMISSION_GRANTED ||
        writeStatus !== abilityAccessCtrl.GrantStatus.PERMISSION_GRANTED) {
        const result = await access.requestPermissionsFromUser(context,
          ['ohos.permission.READ_CALENDAR', 'ohos.permission.WRITE_CALENDAR']);
        if (result.authResults.length < 2 || result.authResults[0] !== 0 || result.authResults[1] !== 0) return false;
      }
      const manager = calendarManager.getCalendarManager(context);
      CalendarSyncService.handle = await manager.getCalendar();
      return true;
    } catch (error) {
      console.error('初始化系统日历失败:', JSON.stringify(error));
      return false;
    }
  }

  /** 新建账单事件并返回系统事件 ID。 */
  static async addBillEvent(context: common.UIAbilityContext, sub: SubscriptionItem): Promise<string> {
    if (!await CalendarSyncService.ensureReady(context) || CalendarSyncService.handle === null) return '';
    const ids: string[] = [];
    for (const event of CalendarSyncService.makeCountdownEvents(sub)) {
      try {
        const id = await CalendarSyncService.handle.addEvent(event);
        ids.push(`${id}`);
      } catch (error) { console.error('写入倒计时日程失败:', JSON.stringify(error)); }
    }
    return ids.join(',');
  }

  /** 更新已同步的账单事件。 */
  static async updateBillEvent(context: common.UIAbilityContext, sub: SubscriptionItem): Promise<string> {
    await CalendarSyncService.removeBillEvent(context, sub.calendarEventId);
    return await CalendarSyncService.addBillEvent(context, sub);
  }

  /** 删除已同步的账单事件。 */
  static async removeBillEvent(context: common.UIAbilityContext, eventId: string): Promise<void> {
    if (eventId.length === 0) return;
    if (!await CalendarSyncService.ensureReady(context) || CalendarSyncService.handle === null) return;
    // 多天倒计时日程会存成 "id1,id2,id3"，逐个删掉
    for (const part of eventId.split(',')) {
      const id = Number(part);
      if (!Number.isFinite(id) || id <= 0) continue;
      try { await CalendarSyncService.handle.deleteEvent(id); }
      catch (error) { console.error('删除日历日程失败:', JSON.stringify(error)); }
    }
  }

  /** 金额文案：按币种给符号，外币绝不硬拼 ¥ */
  private static moneyText(amount: number, currency: string): string {
    const symbols: Record<string, string> = { 'CNY': '¥', 'HKD': 'HK$', 'TWD': 'NT$', 'JPY': 'JP¥', 'USD': 'US$', 'SGD': 'S$' };
    const symbol: string = symbols[currency] ?? '';
    const fixed: string = amount % 1 === 0 ? `${amount.toFixed(0)}` : amount.toFixed(2);
    return symbol.length > 0 ? `${symbol}${fixed}` : `${fixed} ${currency}`;
  }

  /** 扣款前 min(N,5) 天 到 前 1 天，每天一条倒计时日程（不写扣款当天；早于今天的跳过） */
  private static makeCountdownEvents(sub: SubscriptionItem): calendarManager.Event[] {
    const ahead = Math.min(5, Math.max(0, sub.remindDaysBefore));
    if (ahead <= 0) return [];
    const due = LocalDateLite.fromEpochDay(sub.nextBillingDay);
    const todayEpoch = LocalDateLite.today().toEpochDay();
    const money = CalendarSyncService.moneyText(sub.amount, sub.currency);
    const out: calendarManager.Event[] = [];
    for (let offset = ahead; offset >= 1; offset--) {
      const day = due.plusDays(-offset);
      if (day.toEpochDay() < todayEpoch) continue;   // 已过去的日期不写
      const start = new Date(day.year, day.month - 1, day.day, 0, 0, 0, 0).getTime();
      const title = offset === 1
        ? `${sub.name} 最后一天·明天扣款 (${due.month}月${due.day}日 ${money})`
        : `${sub.name} 距扣款还有 ${offset} 天 (${due.month}月${due.day}日 ${money})`;
      const event: calendarManager.Event = {
        type: calendarManager.EventType.NORMAL,
        title: title,
        startTime: start,
        endTime: start + 24 * 60 * 60 * 1000 - 1000,
        isAllDay: true,
        description: (sub.note.length > 0 ? `${sub.note}\n` : '') + `金额：${sub.amount} ${sub.currency}`
      };
      out.push(event);
    }
    return out;
  }
}
