import { common } from '@kit.AbilityKit';
import { SubscriptionDao, SubscriptionItem } from '../data/dao/SubscriptionDao';
import { PaymentDao } from '../data/dao/PaymentDao';
import { PaymentItem } from '../data/models/PaymentItem';
import { Billing } from '../domain/Billing';
import { LocalDateLite } from '../utils/LocalDateLite';

/**
 * 实际账单（payments）同步：
 *  - 订阅从「添加/生效日期」当天起算，每到一个周期日在 payments 里生成一条实际账单；
 *  - 只写到「今天」为止，未来的周期不算已付；
 *  - 幂等：同一订阅同一天只会有一条记录，重复调用不会重复入账。
 */
export class BillSyncService {
  /** 并发锁：reloadAll 与「编辑后重算」可能同时触发，避免两边都判定「不存在」而重复入账 */
  private static inFlight: Promise<number> | null = null;

  static async syncAll(context: common.Context): Promise<number> {
    if (BillSyncService.inFlight !== null) return BillSyncService.inFlight;
    BillSyncService.inFlight = BillSyncService.doSync(context);
    try {
      return await BillSyncService.inFlight;
    } finally {
      BillSyncService.inFlight = null;
    }
  }

  private static async doSync(context: common.Context): Promise<number> {
    const subs: SubscriptionItem[] = await SubscriptionDao.getAll(context);
    const payments: PaymentItem[] = await PaymentDao.getAll(context);
    const today: LocalDateLite = LocalDateLite.today();
    const existing: Set<string> = new Set<string>();
    payments.forEach((p: PaymentItem) => { existing.add(`${p.subscriptionId}_${p.billingDay}`); });

    const pending: PaymentItem[] = [];
    for (const sub of subs) {
      if (!sub.active || sub.deletedAt > 0) continue;
      const start: LocalDateLite = BillSyncService.startDateOf(sub);
      if (start.toEpochDay() > today.toEpochDay()) continue;
      const days: LocalDateLite[] = BillSyncService.dueDays(sub, start, today);
      for (const day of days) {
        const key: string = `${sub.id}_${day.toEpochDay()}`;
        if (existing.has(key)) continue;
        const item = new PaymentItem();
        item.subscriptionId = sub.id;
        item.billingDay = day.toEpochDay();
        item.amount = Billing.amountOn(sub, day);
        item.currency = sub.currency;
        item.auto = sub.autoRenew;
        item.recordedAt = Date.now();
        pending.push(item);
        existing.add(key);
      }
    }
    if (pending.length > 0) await PaymentDao.insertMany(context, pending);
    return pending.length;
  }

  /** 编辑某条订阅后重算它的实际账单：先删自动账单，再整体补跑（手动账单保留） */
  static async resyncSubscription(context: common.Context, subscriptionId: number): Promise<void> {
    // 等正在跑的同步结束，避免它把刚删掉的账单又写回来
    if (BillSyncService.inFlight !== null) {
      try { await BillSyncService.inFlight; } catch (error) { /* 忽略上一次同步的错误 */ }
    }
    await PaymentDao.deleteAutoForSubscription(context, subscriptionId);
    BillSyncService.inFlight = null;
    await BillSyncService.syncAll(context);
  }

  /** 生效日：优先用创建时间（添加订阅那天），老数据没有 createdAt 就退回下次扣款日 */
  private static startDateOf(sub: SubscriptionItem): LocalDateLite {
    if (sub.createdAt > 0) {
      const d = new Date(sub.createdAt);
      return new LocalDateLite(d.getFullYear(), d.getMonth() + 1, d.getDate());
    }
    return LocalDateLite.fromEpochDay(sub.nextBillingDay);
  }

  /** 从生效日按周期逐期推进，直到今天（含），最多 2000 期防死循环 */
  private static dueDays(sub: SubscriptionItem, start: LocalDateLite, today: LocalDateLite): LocalDateLite[] {
    const out: LocalDateLite[] = [];
    if (sub.isInstallment) {
      // 分期有自己的起止规则，沿用 Billing.occurrences
      return Billing.occurrences(sub, start, today);
    }
    const count: number = sub.cycleCount > 0 ? sub.cycleCount : 1;
    let day: LocalDateLite = start;
    let guard: number = 0;
    while (day.toEpochDay() <= today.toEpochDay() && guard++ < 2000) {
      out.push(day);
      day = Billing.shift(day, count, sub.cycleUnit, sub.anchorDay);
    }
    return out;
  }
}
