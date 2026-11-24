import { AppSettings } from '../data/SettingsManager';
import { PaymentItem } from '../data/models/PaymentItem';
import { TopUpItem } from '../data/models/TopUpItem';
import { SubscriptionItem } from '../data/dao/SubscriptionDao';
import { LocalDateLite } from '../utils/LocalDateLite';
import { Balance } from './Balance';
import { Billing } from './Billing';
import { Installments, PrepayMode, PrepayResult } from './Installments';

/** 续费逻辑所需的数据操作，由数据层实现，避免 domain 直接依赖 UI 和 SQL。 */
export interface RenewalRepository {
  getAll(): Promise<SubscriptionItem[]>;
  get(id: number): Promise<SubscriptionItem | null>;
  save(item: SubscriptionItem): Promise<void>;
  addPayment(item: PaymentItem): Promise<void>;
  getPayments(subscriptionId: number): Promise<PaymentItem[]>;
  deletePayment(id: number): Promise<void>;
  addTopUp(item: TopUpItem): Promise<void>;
}

/** 通知能力接口，由 HarmonyOS 通知层注入。 */
export interface RenewalNotifier {
  upcoming(sub: SubscriptionItem, today: LocalDateLite): Promise<void>;
  overdue(sub: SubscriptionItem, today: LocalDateLite): Promise<void>;
  cancel(subscriptionId: number): Promise<void>;
}

/** 每日续费、手动确认、余额及提前还款业务协调器。 */
export class RenewalProcessor {
  private running: boolean = false;
  private repository: RenewalRepository;
  private notifier: RenewalNotifier;
  constructor(repository: RenewalRepository, notifier: RenewalNotifier) {
    this.repository = repository;
    this.notifier = notifier;
  }

  async run(now: Date = new Date(), settings: AppSettings = new AppSettings()): Promise<void> {
    if (this.running) return;
    this.running = true;
    try {
      const today = new LocalDateLite(now.getFullYear(), now.getMonth() + 1, now.getDate());
      const timeReached = now.getHours() * 60 + now.getMinutes() >= settings.notifyHour * 60 + settings.notifyMinute;
      for (const original of await this.repository.getAll()) {
        // P1-3：垃圾桶里的订单不参与续费/提醒
        if (!original.active || original.deletedAt > 0) continue;
        const sub = Installments.normalize(await this.rollAutoRenew(original, today));
        let changed = sub !== original;
        if (sub.active) changed = await this.remind(sub, today, timeReached) || changed;
        if (changed) await this.repository.save(sub);
      }
    } finally { this.running = false; }
  }

  async confirmPaid(id: number): Promise<number> {
    const sub = await this.repository.get(id);
    if (sub === null || Installments.isFinished(sub)) return 0;
    const due = LocalDateLite.fromEpochDay(sub.nextBillingDay); const amount = Billing.amountOn(sub, due);
    const used = Balance.deduction(sub, amount);
    const payment = new PaymentItem(); payment.subscriptionId = sub.id; payment.billingDay = sub.nextBillingDay;
    payment.amount = amount; payment.currency = sub.currency; payment.auto = false;
    payment.term = sub.isInstallment ? Installments.displayTerm(sub, due) : null; payment.balanceUsed = used;
    await this.repository.addPayment(payment);
    sub.nextBillingDay = Billing.next(sub).toEpochDay(); sub.overdueNotifiedDay = null;
    sub.balance = RenewalProcessor.roundMoney(sub.balance - used);
    await this.repository.save(Installments.normalize(sub)); await this.notifier.cancel(sub.id);
    return Balance.usesBalance(sub) ? Math.round((amount - used) * 100) / 100 : 0;
  }

  async topUp(subscriptionId: number, amount: number, day: LocalDateLite = Billing.today()): Promise<void> {
    const sub = await this.repository.get(subscriptionId); if (sub === null) return;
    const topup = new TopUpItem(); topup.subscriptionId = sub.id; topup.day = day.toEpochDay();
    topup.amount = amount; topup.currency = sub.currency; await this.repository.addTopUp(topup);
    sub.balance = RenewalProcessor.roundMoney(sub.balance + amount); await this.repository.save(sub);
  }

  async skip(id: number): Promise<void> {
    const sub = await this.repository.get(id); if (sub === null || Installments.isFinished(sub)) return;
    sub.nextBillingDay = Billing.next(sub).toEpochDay(); sub.overdueNotifiedDay = null;
    await this.repository.save(Installments.normalize(sub)); await this.notifier.cancel(sub.id);
  }

  async undoLatestPayment(id: number): Promise<boolean> {
    const sub = await this.repository.get(id);
    if (sub === null) return false;
    const payments = await this.repository.getPayments(id);
    if (payments.length === 0) return false;
    let latest = payments[0];
    for (const payment of payments) if (payment.recordedAt > latest.recordedAt) latest = payment;
    await this.repository.deletePayment(latest.id);
    const prev = Billing.prev(sub, LocalDateLite.fromEpochDay(sub.nextBillingDay));
    sub.nextBillingDay = prev.toEpochDay();
    sub.overdueNotifiedDay = null;
    sub.balance = RenewalProcessor.roundMoney(sub.balance + latest.balanceUsed);
    await this.repository.save(Installments.normalize(sub));
    await this.notifier.cancel(sub.id);
    return true;
  }

  async prepay(id: number, amount: number, mode: PrepayMode, today: LocalDateLite = Billing.today()): Promise<PrepayResult | null> {
    const sub = await this.repository.get(id);
    if (sub === null || !sub.isInstallment || Installments.isFinished(sub)) return null;
    const result = Installments.prepay(sub, amount, mode, today);
    const payment = new PaymentItem(); payment.subscriptionId = sub.id; payment.billingDay = today.toEpochDay();
    payment.amount = amount; payment.currency = sub.currency; payment.auto = false; payment.prepay = true;
    payment.undo = JSON.stringify(sub); await this.repository.addPayment(payment);
    await this.repository.save(result.sub); await this.notifier.cancel(sub.id); return result;
  }

  static shouldRemind(sub: SubscriptionItem, today: LocalDateLite, timeReached: boolean): boolean {
    if (!sub.active || !sub.remindEnabled || !timeReached || sub.remindedForDay === today.toEpochDay()) return false;
    const dueDay = LocalDateLite.fromEpochDay(sub.nextBillingDay).toEpochDay();
    return today.toEpochDay() >= dueDay - sub.remindDaysBefore && today.toEpochDay() <= dueDay;
  }

  private async rollAutoRenew(source: SubscriptionItem, today: LocalDateLite): Promise<SubscriptionItem> {
    if (!source.autoRenew) return source;
    const sub = source.clone();  // ArkTS 禁用 Object.assign，改用 clone()
    let due = LocalDateLite.fromEpochDay(sub.nextBillingDay); let guard = 0;
    const last = sub.isInstallment ? Installments.endDate(sub).toEpochDay() : 9007199254740991;
    while (due.toEpochDay() < today.toEpochDay() && due.toEpochDay() <= last && guard++ < 1000) {
      const amount = Billing.amountOn(sub, due);
      if (Balance.usesBalance(sub) && !Balance.canPay(sub, amount)) break;
      const used = Balance.deduction(sub, amount);
      const payment = new PaymentItem(); payment.subscriptionId = sub.id; payment.billingDay = due.toEpochDay();
      payment.amount = amount; payment.currency = sub.currency; payment.auto = true;
      payment.term = sub.isInstallment ? Installments.displayTerm(sub, due) : null; payment.balanceUsed = used;
      await this.repository.addPayment(payment);
      sub.balance = RenewalProcessor.roundMoney(sub.balance - used); due = Billing.next(sub, due);
    }
    sub.nextBillingDay = due.toEpochDay(); return sub;
  }

  private async remind(sub: SubscriptionItem, today: LocalDateLite, timeReached: boolean): Promise<boolean> {
    let changed = false;
    if (RenewalProcessor.shouldRemind(sub, today, timeReached)) {
      await this.notifier.upcoming(sub, today); sub.remindedForDay = today.toEpochDay(); changed = true;
    }
    const due = LocalDateLite.fromEpochDay(sub.nextBillingDay).toEpochDay();
    const balanceStuck = sub.autoRenew && Balance.usesBalance(sub) && due < today.toEpochDay();
    if ((!sub.autoRenew || balanceStuck) && sub.remindEnabled && due < today.toEpochDay() && timeReached &&
      sub.overdueNotifiedDay !== today.toEpochDay()) {
      await this.notifier.overdue(sub, today); sub.overdueNotifiedDay = today.toEpochDay(); changed = true;
    }
    return changed;
  }

  private static roundMoney(value: number): number { return Math.round((value + 0.000000000001) * 100) / 100; }
}
