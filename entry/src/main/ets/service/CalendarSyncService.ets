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
    const event = CalendarSyncService.makeEvent(sub);
    const id = await CalendarSyncService.handle.addEvent(event);
    return `${id}`;
  }

  /** 更新已同步的账单事件。 */
  static async updateBillEvent(context: common.UIAbilityContext, sub: SubscriptionItem): Promise<void> {
    if (sub.calendarEventId.length === 0) return;
    if (!await CalendarSyncService.ensureReady(context) || CalendarSyncService.handle === null) return;
    const event = CalendarSyncService.makeEvent(sub);
    event.id = Number(sub.calendarEventId);
    await CalendarSyncService.handle.updateEvent(event);
  }

  /** 删除已同步的账单事件。 */
  static async removeBillEvent(context: common.UIAbilityContext, eventId: string): Promise<void> {
    if (eventId.length === 0) return;
    if (!await CalendarSyncService.ensureReady(context) || CalendarSyncService.handle === null) return;
    await CalendarSyncService.handle.deleteEvent(Number(eventId));
  }

  private static makeEvent(sub: SubscriptionItem): calendarManager.Event {
    const due = LocalDateLite.fromEpochDay(sub.nextBillingDay);
    // 全天日程：从扣款日 00:00 到当天 23:59:59，系统日历里显示为「全天」
    const start = new Date(due.year, due.month - 1, due.day, 0, 0, 0, 0).getTime();
    const event: calendarManager.Event = {
      type: calendarManager.EventType.NORMAL,
      title: `${sub.name} 账单日`,
      startTime: start,
      endTime: start + 24 * 60 * 60 * 1000 - 1000,
      isAllDay: true,
      // P0-7：用户填的「备注」要同步进日历日程的描述，点开事件就能看到
      description: (sub.note.length > 0 ? `${sub.note}\n` : '') + `金额：${sub.amount} ${sub.currency}`
    };
    if (sub.remindEnabled) event.reminderTime = [Math.max(0, sub.remindDaysBefore) * 24 * 60];
    return event;
  }
}
