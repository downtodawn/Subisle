import { notificationManager } from '@kit.NotificationKit';
import { reminderAgentManager } from '@kit.BackgroundTasksKit';
import { common } from '@kit.AbilityKit';
import { SubscriptionItem } from '../data/dao/SubscriptionDao';
import { LocalDateLite } from '../utils/LocalDateLite';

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

  static async schedule(context: common.UIAbilityContext, sub: SubscriptionItem): Promise<void> {
    if (!sub.active || !sub.remindEnabled) {
      await NotificationService.cancel(sub.id);
      return;
    }
    const due: LocalDateLite = LocalDateLite.fromEpochDay(sub.nextBillingDay);
    const trigger: Date = new Date(due.year, due.month - 1, due.day, 9, 0, 0);
    if (trigger.getTime() <= Date.now()) return;
    try {
      await notificationManager.requestEnableNotification(context);
      const req: reminderAgentManager.ReminderRequestCalendar = {
        reminderType: reminderAgentManager.ReminderType.REMINDER_TYPE_CALENDAR,
        dateTime: { year: due.year, month: due.month, day: due.day, hour: 9, minute: 0 },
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
