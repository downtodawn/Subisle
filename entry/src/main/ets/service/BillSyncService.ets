import { common } from '@kit.AbilityKit';
import { SubscriptionDao, SubscriptionItem } from '../data/dao/SubscriptionDao';
import { PaymentDao } from '../data/dao/PaymentDao';
import { PaymentItem } from '../data/models/PaymentItem';
import { Billing } from '../domain/Billing';
import { LocalDateLite } from '../utils/LocalDateLite';
import { Installments } from '../domain/Installments';

/** Rebuilds generated bills from the subscription charge date. Manual bills are preserved. */
export class BillSyncService {
  private static inFlight: Promise<number> | null = null;

  static async syncAll(context: common.Context): Promise<number> {
    if (BillSyncService.inFlight !== null) return BillSyncService.inFlight;
    BillSyncService.inFlight = BillSyncService.doSync(context);
    try { return await BillSyncService.inFlight; }
    finally { BillSyncService.inFlight = null; }
  }

  private static async doSync(context: common.Context): Promise<number> {
    const subs: SubscriptionItem[] = await SubscriptionDao.getAll(context);
    const all: PaymentItem[] = await PaymentDao.getAll(context);
    const today = LocalDateLite.today(); const todayEpoch = today.toEpochDay(); let created = 0;
    for (const sub of subs) {
      if (!sub.active || sub.deletedAt !== 0) continue;
      const related = all.filter((p: PaymentItem) => p.subscriptionId === sub.id);
      const manualDays = new Set<number>(); let earliestAuto = 0;
      for (const payment of related) {
        if (!payment.auto) manualDays.add(payment.billingDay);
        else if (earliestAuto === 0 || payment.billingDay < earliestAuto) earliestAuto = payment.billingDay;
      }
      const startEpoch = sub.chargeStartDay > 0 ? sub.chargeStartDay : (earliestAuto > 0 ? earliestAuto : (sub.nextBillingDay > 0 ? sub.nextBillingDay : todayEpoch));
      await PaymentDao.deleteAutoForSubscription(context, sub.id);
      const rows: PaymentItem[] = [];
      const append = (day: LocalDateLite, pending: boolean): void => {
        const epoch = day.toEpochDay(); if (manualDays.has(epoch)) return;
        const item = new PaymentItem(); item.subscriptionId = sub.id; item.billingDay = epoch;
        item.amount = Billing.amountOn(sub, day); item.currency = sub.currency; item.auto = true; item.pending = pending; rows.push(item);
      };
      let nextFuture = 0;
      if (sub.isInstallment) {
        if (!Installments.isPaidOff(sub)) {
          const end = Installments.endDate(sub).toEpochDay();
          const occurrences = Billing.occurrences(sub, LocalDateLite.fromEpochDay(startEpoch), Installments.endDate(sub));
          for (const day of occurrences) {
            if (day.toEpochDay() <= todayEpoch) append(day, false);
            else if (nextFuture === 0 && day.toEpochDay() <= end) nextFuture = day.toEpochDay();
          }
        }
      } else {
        // 关键：周期锚点必须取「扣款日」的日号，而不是历史遗留的 anchorDay（老数据全是 27，会把 29 号算到 27 号）
        const anchorDate = LocalDateLite.fromEpochDay(sub.chargeStartDay > 0 ? sub.chargeStartDay : sub.nextBillingDay);
        const anchorDay = anchorDate.day;
        let day = startEpoch; let guard = 0;
        while (day <= todayEpoch && guard++ < 3000) {
          append(LocalDateLite.fromEpochDay(day), false);
          day = Billing.shift(LocalDateLite.fromEpochDay(day), sub.cycleCount, sub.cycleUnit, anchorDay).toEpochDay();
        }
        if (day > todayEpoch) nextFuture = day;
      }
      if (nextFuture > todayEpoch && !manualDays.has(nextFuture)) append(LocalDateLite.fromEpochDay(nextFuture), true);
      if (rows.length > 0) { await PaymentDao.insertMany(context, rows); created += rows.length; }
      // 自动续费且扣款日已过 → 把下次扣款顺延到下一个未来周期（补记过去日期的场景）
      if (sub.autoRenew && nextFuture > todayEpoch && (sub.nextBillingDay <= todayEpoch || sub.nextBillingDay < nextFuture)) {
        sub.nextBillingDay = nextFuture; sub.overdueNotifiedDay = null;
        await SubscriptionDao.update(context, sub); created += 0;
      }
    }
    return created;
  }

  static async resyncSubscription(context: common.Context, subscriptionId: number): Promise<void> {
    if (BillSyncService.inFlight !== null) {
      try { await BillSyncService.inFlight; } catch (error) { /* retry below */ }
    }
    // syncAll performs the same idempotent full rebuild for all active subscriptions.
    await BillSyncService.syncAll(context);
  }

}
