import { notificationManager } from '@kit.NotificationKit';
import { reminderAgentManager } from '@kit.BackgroundTasksKit';
import { common } from '@kit.AbilityKit';
import { SubscriptionDao, SubscriptionItem } from '../data/dao/SubscriptionDao';
import { LocalDateLite } from '../utils/LocalDateLite';
import { SettingsManager } from '../data/SettingsManager';

/** 提供续费通知与系统托管的到期提醒。 */
export class NotificationService {
  private static readonly REMINDER_PREFIX: number = 510000;

  static async upcoming(sub: SubscriptionItem, today: LocalDateLite): Promise<void> {
    await NotificationService.publish(sub.id, '订阅即将续费', `${sub.name} 将于 ${LocalDateLite.fromEpochDay(sub.nextBillingDay).toString()} 扣款`);
  }

  static async overdue(sub: SubscriptionItem, today: LocalDateLite): Promise<void> {
    await NotificationService.publish(sub.id + 100000, '订阅已逾期', `${sub.name} 的续费日期已过`);
  }

  static async cancel(subscriptionId: number): Promise<void> {
    try { await reminderAgentManager.cancelReminder(NotificationService.REMINDER_PREFIX + subscriptionId); }
    catch (_error) { /* 提醒可能尚未登记 */ }
  }

  /** 取消所有由本 App 登记的提醒（清空数据 / 批量删除时用，否则删了订阅还会弹提醒） */
  static async cancelAll(context: common.Context): Promise<void> {
    try {
      const subs: SubscriptionItem[] = await SubscriptionDao.getAll(context);
      for (const sub of subs) {
        try { await reminderAgentManager.cancelReminder(NotificationService.REMINDER_PREFIX + sub.id); }
        catch (error) { /* 该订阅可能本来就没登记 */ }
      }
    } catch (error) {
      console.error('批量取消提醒失败:', JSON.stringify(error));
    }
  }

  static async schedule(context: common.UIAbilityContext, sub: SubscriptionItem): Promise<void> {
    if (!sub.active || !sub.remindEnabled) {
      await NotificationService.cancel(sub.id);
      return;
    }
    // 提前 N 天 + 用户设置的时间（原来写死 9:00 且忽略提前天数）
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
    const due: LocalDateLite = LocalDateLite.fromEpochDay(sub.nextBillingDay).plusDays(-ahead);
    const trigger: Date = new Date(due.year, due.month - 1, due.day, hour, minute, 0);
    if (trigger.getTime() <= Date.now()) return;
    try {
      await notificationManager.requestEnableNotification(context);
      const req: reminderAgentManager.ReminderRequestCalendar = {
        reminderType: reminderAgentManager.ReminderType.REMINDER_TYPE_CALENDAR,
        dateTime: { year: due.year, month: due.month, day: due.day, hour: hour, minute: minute },
        title: '订阅即将续费',
        content: `${sub.name} 即将扣款`
      };
      const oldId: number = NotificationService.REMINDER_PREFIX + sub.id;
      try { await reminderAgentManager.cancelReminder(oldId); } catch (_error) { /* 首次登记时没有旧提醒 */ }
      await reminderAgentManager.publishReminder(req);
    } catch (_error) {
      // 通知权限或系统提醒不可用时，由到期补偿与 workScheduler 继续兜底。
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
