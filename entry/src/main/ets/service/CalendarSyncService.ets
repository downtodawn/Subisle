import { abilityAccessCtrl, common } from '@kit.AbilityKit';
import { calendarManager } from '@kit.CalendarKit';
import { BusinessError } from '@kit.BasicServicesKit';
import { SubscriptionDao, SubscriptionItem } from '../data/dao/SubscriptionDao';
import { LocalDateLite } from '../utils/LocalDateLite';

/** 管理订阅账单在系统默认日历中的事件。 */
export class CalendarSyncService {
  private static handle: calendarManager.Calendar | null = null;
  /** 本应用专属日历账户（与个人日程彻底隔离） */
  private static readonly ACCOUNT_NAME: string = 'SubIsleReminders';
  private static readonly DISPLAY_NAME: string = 'Subisle 订阅提醒';
  private static readonly CAL_COLOR: string = '#6D28D9';
  /** 写进日程 description 的归属标记，清理时据此只删自己的 */
  static readonly MARK: string = 'SubIsle:';
  /** 旧日历（显示名不对）被删除后，需要重建全部日程 */
  private static needRebuild: boolean = false;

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
  /** 列出本应用专属日历里的提醒（只读，用于设置页「查看」） */
  static async listMine(context: common.UIAbilityContext): Promise<string[]> {
    if (!await CalendarSyncService.ensureReady(context)) return [];
    const lines: string[] = [];
    try {
      const manager = calendarManager.getCalendarManager(context);
      const calendars: calendarManager.Calendar[] = await manager.getAllCalendars();
      const horizon: number = Date.now() + 400 * 24 * 60 * 60 * 1000;
      for (const cal of calendars) {
        const account = cal.getAccount();
        if (account === undefined || account.name !== CalendarSyncService.ACCOUNT_NAME) continue;
        const events: calendarManager.Event[] = await cal.getEvents(
          calendarManager.EventFilter.filterByTime(0, horizon),
          ['title', 'startTime', 'description'] as (keyof calendarManager.Event)[]);
        events.sort((a: calendarManager.Event, b: calendarManager.Event) => (a.startTime ?? 0) - (b.startTime ?? 0));
        for (const ev of events) {
          const start: number = ev.startTime ?? 0;
          if (start <= 0) continue;
          const d: Date = new Date(start);
          const date = `${d.getMonth() + 1}月${d.getDate()}日`;
          lines.push(`${date}  ${ev.title ?? ''}`);
        }
      }
    } catch (error) {
      console.error('读取专属日历提醒失败:', JSON.stringify(error));
    }
    return lines;
  }

  /** 旧版本写入的日程标题特征（用于一次性清理，避免误删个人日程） */
  private static isLegacyTitle(title: string): boolean {
    if (title.length === 0) return false;
    return title.includes('距扣款还有') || title.includes('最后一天·明天扣款') || title.endsWith('账单日');
  }

  /** 获取（不存在则创建）本应用的专属日历，避免写进用户个人日程 */
  private static async ownCalendar(context: common.UIAbilityContext,
    manager: calendarManager.CalendarManager): Promise<calendarManager.Calendar | null> {
    try {
      const all: calendarManager.Calendar[] = await manager.getAllCalendars();
      for (const cal of all) {
        const account = cal.getAccount();
        if (account === undefined || account.name !== CalendarSyncService.ACCOUNT_NAME) continue;
        const display: string = account.displayName ?? '';
        if (display === CalendarSyncService.DISPLAY_NAME) return cal;
        // 旧日历（显示名还是旧的）→ 删除后用新名字重建，日程稍后统一重建
        console.info(`[Subisle] 迁移日历：${display} → ${CalendarSyncService.DISPLAY_NAME}`);
        try {
          await manager.deleteCalendar(cal);
          CalendarSyncService.needRebuild = true;
        } catch (deleteError) {
          console.error('删除旧日历失败，先沿用:', JSON.stringify(deleteError));
          return cal;
        }
        break;
      }
      const created: calendarManager.Calendar = await manager.createCalendar({
        name: CalendarSyncService.ACCOUNT_NAME,
        type: calendarManager.CalendarType.LOCAL,
        displayName: CalendarSyncService.DISPLAY_NAME
      });
      try { await created.setConfig({ color: CalendarSyncService.CAL_COLOR, enableReminder: true }); }
      catch (configError) { console.error('设置日历颜色失败:', JSON.stringify(configError)); }
      return created;
    } catch (error) {
      console.error('创建专属日历失败，回退默认日历:', JSON.stringify(error));
      try { return await manager.getCalendar(); }
      catch (fallbackError) { return null; }
    }
  }

  /**
   * 清理本应用写入的过期 / 孤立日程（只删带 SubIsle 标记的，绝不碰个人日程）：
   * - 结束时间早于今天 00:00
   * - 或所属订阅已不存在（activeIds 里没有）
   */
  static async cleanupExpired(context: common.UIAbilityContext, activeNames: string[]): Promise<number> {
    if (!await CalendarSyncService.ensureReady(context)) return 0;
    let removed: number = 0;
    const now: Date = new Date();
    const todayStart: number = new Date(now.getFullYear(), now.getMonth(), now.getDate()).getTime();
    const horizon: number = Date.now() + 400 * 24 * 60 * 60 * 1000;
    try {
      const manager = calendarManager.getCalendarManager(context);
      const calendars: calendarManager.Calendar[] = await manager.getAllCalendars();
      for (const cal of calendars) {
        const account = cal.getAccount();
        if (account === undefined || account.name !== CalendarSyncService.ACCOUNT_NAME) continue;  // 只清自己的日历
        let events: calendarManager.Event[] = [];
        try {
          events = await cal.getEvents(calendarManager.EventFilter.filterByTime(0, horizon),
            ['id', 'endTime', 'title'] as (keyof calendarManager.Event)[]);
        } catch (readError) { continue; }
        const dead: number[] = [];
        for (const ev of events) {
          const eventId: number = ev.id ?? 0;
          if (eventId <= 0) continue;
          const endTime: number = ev.endTime ?? 0;
          const expired: boolean = endTime > 0 && endTime < todayStart;
          const title: string = ev.title ?? '';
          // 标题应以某个现存订阅名开头；对不上说明订阅已删（孤立残留）
          const known: boolean = activeNames.some((name: string) => title.startsWith(name));
          if (expired || !known) dead.push(eventId);
        }
        if (dead.length > 0) {
          try { await cal.deleteEvents(dead); removed += dead.length; }
          catch (delError) { console.error('批量删除日历事件失败:', JSON.stringify(delError)); }
        }
      }
    } catch (error) {
      console.error('清理过期日历提醒失败:', JSON.stringify(error));
    }
    return removed;
  }

  /** 日历重建后，把所有订阅的倒计时日程重新写一遍 */
  private static async rebuildAll(context: common.UIAbilityContext): Promise<void> {
    try {
      const subs: SubscriptionItem[] = await SubscriptionDao.getAll(context);
      let rebuilt: number = 0;
      for (const item of subs) {
        if (!item.syncToCalendar || item.active === false) continue;
        item.calendarEventId = '';
        try {
          item.calendarEventId = await CalendarSyncService.addBillEvent(context, item);
          await SubscriptionDao.update(context, item);
          rebuilt++;
        } catch (error) { console.error('重建日程失败:', item.name, JSON.stringify(error)); }
      }
      console.info(`[Subisle] 日历迁移完成，重建 ${rebuilt} 条订阅的日程`);
    } catch (error) { console.error('重建全部日程失败:', JSON.stringify(error)); }
  }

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
      CalendarSyncService.handle = await CalendarSyncService.ownCalendar(context, manager);
      if (CalendarSyncService.needRebuild && CalendarSyncService.handle !== null) {
        CalendarSyncService.needRebuild = false;
        await CalendarSyncService.rebuildAll(context);
      }
      return CalendarSyncService.handle !== null;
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
