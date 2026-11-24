import { common } from '@kit.AbilityKit';
import { workScheduler } from '@kit.BackgroundTasksKit';
import { SubscriptionDao } from '../data/dao/SubscriptionDao';
import { NotificationService } from './NotificationService';

/** 登记每日续费检查，并同步订阅到期提醒。 */
export class Scheduler {
  private static readonly WORK_ID: number = 501;

  static async schedule(context: common.UIAbilityContext): Promise<void> {
    const work: workScheduler.WorkInfo = {
      workId: Scheduler.WORK_ID,
      bundleName: 'com.subnook.harmony',
      abilityName: 'RenewalWorkAbility',
      isPersisted: true,
      isRepeat: true,
      repeatCycleTime: 24 * 60 * 60 * 1000
    };
    try { workScheduler.startWork(work); } catch (_error) { /* 前台补偿仍会执行 */ }

    const subscriptions = await SubscriptionDao.getAll(context);
    // P1-3：已删除（垃圾桶）的订单不再排提醒
    for (const sub of subscriptions) { if (sub.deletedAt === 0) await NotificationService.schedule(context, sub); }
  }
}
