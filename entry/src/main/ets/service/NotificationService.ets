import { notificationManager } from '@kit.NotificationKit';
import { reminderAgentManager } from '@kit.BackgroundTasksKit';
import { common } from '@kit.AbilityKit';
import { SubscriptionDao, SubscriptionItem } from '../data/dao/SubscriptionDao';
import { LocalDateLite } from '../utils/LocalDateLite';
import { SettingsManager } from '../data/SettingsManager';

/** 提供续费通知与系统托管的到期提醒。 */
export class NotificationService {
  private static readonly AHEAD_BASE: number = 610000;
  /** 最后一天兜底提醒的 id 段 */
  private static readonly LAST_BASE: number = 710000;

  static async upcoming(sub: SubscriptionItem, today: LocalDateLite): Promise<void> {
    await NotificationService.publish(sub.id, '订阅即将续费', `${sub.name} 将于 ${LocalDateLite.fromEpochDay(sub.nextBillingDay).toString()} 扣款`);
  }

  static async overdue(sub: SubscriptionItem, today: LocalDateLite): Promise<void> {
    await NotificationService.publish(sub.id + 100000, '订阅已逾期', `${sub.name} 的续费日期已过`);
  }

  static async cancel(subscriptionId: number): Promise<void> {
    for (const base of [NotificationService.AHEAD_BASE, NotificationService.LAST_BASE]) {
      try { await reminderAgentManager.cancelReminder(base + subscriptionId); }
      catch (_error) { /* 提醒可能尚未登记 */ }
    }
  }

  /** 取消所有由本 App 登记的提醒（清空数据 / 批量删除时用，否则删了订阅还会弹提醒） */
  static async cancelAll(context: common.Context): Promise<void> {
    try {
      const subs: SubscriptionItem[] = await SubscriptionDao.getAll(context);
      for (const sub of subs) {
        try { await NotificationService.cancel(sub.id); }
        catch (error) { /* 该订阅可能本来就没登记 */ }
      }
    } catch (error) {
      console.error('批量取消提醒失败:', JSON.stringify(error));
    }
  }

  /** 两个后台代理提醒：提前 N 天 + 最后 1 天（N=1 时只登记一次） */
  static async schedule(context: common.UIAbilityContext, sub: SubscriptionItem): Promise<void> {
    const ids: number[] = [NotificationService.AHEAD_BASE + sub.id, NotificationService.LAST_BASE + sub.id];
    for (const id of ids) {
      try { await reminderAgentManager.cancelReminder(id); } catch (_error) { /* 没登记过忽略 */ }
    }
    if (!sub.active || !sub.remindEnabled) return;
    let hour: number = 9;
    let minute: number = 0;
    try {
      const manager = await SettingsManager.create(context);
      const settings = await manager.get();
      hour = Math.min(23, Math.max(0, settings.notifyHour));
      minute = Math.min(59, Math.max(0, settings.notifyMinute));
    } catch (settingsError) {
      console.error('读取提醒时间失败:', JSON.stringify(settingsError));
    }
    const ahead: number = Math.min(30, Math.max(0, sub.remindDaysBefore));
    if (ahead <= 0) return;
    try { await notificationManager.requestEnableNotification(context); } catch (_error) { /* 无权限时跳过 */ }
    const dueEpoch: number = sub.nextBillingDay;
    const slots: Array<[number, number, string, string]> = [];
    // [提醒 id, 距扣款天数, 标题, 内容]
    if (ahead > 1) {
      slots.push([NotificationService.AHEAD_BASE + sub.id, ahead, '订阅即将扣款', `${sub.name} 还有 ${ahead} 天扣款`]);
    }
    slots.push([NotificationService.LAST_BASE + sub.id, 1, '最后一天·明天扣款', `${sub.name} 明天扣款，记得留好余额`]);
    for (const slot of slots) {
      const day = LocalDateLite.fromEpochDay(dueEpoch).plusDays(-slot[1]);
      const trigger = new Date(day.year, day.month - 1, day.day, hour, minute, 0);
      if (trigger.getTime() <= Date.now()) continue;   // 过期日期自动跳过
      try {
        const req: reminderAgentManager.ReminderRequestCalendar = {
          reminderType: reminderAgentManager.ReminderType.REMINDER_TYPE_CALENDAR,
          dateTime: { year: day.year, month: day.month, day: day.day, hour: hour, minute: minute },
          title: slot[2],
          content: slot[3]
        };
        await reminderAgentManager.publishReminder(req);
      } catch (error) {
        console.error('登记后台提醒失败:', JSON.stringify(error));
      }
    }
  }

  private static async publish(id: number, title: string, text: string): Promise<void> {
    try {
      const request: notificationManager.NotificationRequest = {
        id: id,
        content: {
          notificationContentType: notificationManager.ContentType.NOTIFICATION_CONTENT_BASIC_TEXT,
          normal: { title: title, text: text }
        }
      };
      await notificationManager.publish(request);
    } catch (_error) {
      // 用户未授权时不阻断续费处理。
    }
  }
}
