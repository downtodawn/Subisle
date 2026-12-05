import { CycleUnit, SubscriptionItem } from '../data/dao/SubscriptionDao';
import { SummaryPeriod } from '../data/SettingsManager';
import { RateTable } from '../data/RatesManager';
import { LocalDateLite } from '../utils/LocalDateLite';
import { Installments } from './Installments';

/** 账期推算与账单汇总。日期内部统一使用 epochDay。 */
export class Billing {
  static readonly YEAR_DAYS: number = 365.2425;
  static readonly PAYABLE_DAYS: number = 3;

  static today(): LocalDateLite { return LocalDateLite.today(); }
  static shift(date: LocalDateLite, count: number, unit: CycleUnit, anchorDay: number, n: number = 1): LocalDateLite {
    const steps = count * n;
    if (unit === 'DAY') return date.plusDays(steps);
    if (unit === 'WEEK') return date.plusDays(steps * 7);
    if (unit === 'MONTH') return date.plusMonthsWithAnchor(steps, anchorDay);
    const target = new LocalDateLite(date.year + steps, date.month, 1);
    return new LocalDateLite(target.year, target.month, Math.min(anchorDay, LocalDateLite.daysInMonth(target.year, target.month)));
  }
  static next(sub: SubscriptionItem, from: LocalDateLite = LocalDateLite.fromEpochDay(sub.nextBillingDay)): LocalDateLite {
    return Billing.shift(from, sub.cycleCount, sub.cycleUnit, sub.anchorDay);
  }
  static prev(sub: SubscriptionItem, from: LocalDateLite): LocalDateLite {
    return Billing.shift(from, sub.cycleCount, sub.cycleUnit, sub.anchorDay, -1);
  }
  static occurrences(sub: SubscriptionItem, fromDate: LocalDateLite, toDate: LocalDateLite): LocalDateLite[] {
    if (fromDate.toEpochDay() > toDate.toEpochDay()) return [];
    const from = sub.isInstallment ? Math.max(fromDate.toEpochDay(), sub.instStartDay) : fromDate.toEpochDay();
    const end = sub.isInstallment ? Installments.endDate(sub).toEpochDay() : toDate.toEpochDay();
    if (sub.isInstallment && Installments.isPaidOff(sub)) return [];
    const to = Math.min(toDate.toEpochDay(), end);
    if (from > to) return [];
    const base = sub.nextBillingDay;
    const out: LocalDateLite[] = [];
    let day = base; let guard = 0;
    while (day >= from && guard++ < 5000) {
      if (day <= to) out.push(LocalDateLite.fromEpochDay(day));
      day = Billing.prev(sub, LocalDateLite.fromEpochDay(day)).toEpochDay();
    }
    day = Billing.next(sub).toEpochDay(); guard = 0;
    while (day <= to && guard++ < 5000) {
      if (day >= from) out.push(LocalDateLite.fromEpochDay(day));
      day = Billing.next(sub, LocalDateLite.fromEpochDay(day)).toEpochDay();
    }
    return out.sort((a: LocalDateLite, b: LocalDateLite) => a.toEpochDay() - b.toEpochDay());
  }
  static upcoming(sub: SubscriptionItem, from: LocalDateLite, to: LocalDateLite): LocalDateLite[] {
    return Billing.occurrences(sub, LocalDateLite.fromEpochDay(Math.max(from.toEpochDay(), sub.nextBillingDay)), to);
  }
  static amountOn(sub: SubscriptionItem, date: LocalDateLite): number {
    return sub.isInstallment ? Installments.amountOn(sub, date) : sub.amount;
  }
  static upcomingCost(sub: SubscriptionItem, from: LocalDateLite, to: LocalDateLite): number {
    return Billing.upcoming(sub, from, to).reduce((sum: number, date: LocalDateLite) => sum + Billing.amountOn(sub, date), 0);
  }
  static yearlyCost(sub: SubscriptionItem): number {
    const count = sub.cycleCount > 0 ? sub.cycleCount : 1;
    const days = Billing.approxDays(sub.cycleUnit);
    if (days <= 0) return 0;
    return sub.amount * Billing.YEAR_DAYS / (count * days);
  }
  static periodCost(sub: SubscriptionItem, period: SummaryPeriod): number {
    // 分期：已还清就是 0；没还清时「年成本」不能超过剩余应还金额（否则分期结束后还在算钱）
    if (sub.isInstallment) {
      if (Installments.isFinished(sub)) return 0;
      const remaining: number = Installments.summary(sub).remainingAmount;
      const base: number = sub.amount > 0 ? sub.amount : 0;
      if (period === 'MONTH') return Math.min(base, remaining);
      if (period === 'YEAR') return Math.min(base * 12, remaining);
      return Math.min(base * 7, remaining);
    }
    const count = sub.cycleCount > 0 ? sub.cycleCount : 1;
    const yearly = sub.cycleUnit === 'MONTH' ? sub.amount * 12 / count :
      (sub.cycleUnit === 'YEAR' ? sub.amount / count : Billing.yearlyCost(sub));
    if (period === 'YEAR') return yearly;
    return period === 'MONTH' ? yearly / 12 : yearly * 7 / Billing.YEAR_DAYS;
  }
  static total(subs: SubscriptionItem[], period: SummaryPeriod, rates: RateTable, currency: string): number {
    return subs.filter((sub: SubscriptionItem) => sub.active).reduce((sum: number, sub: SubscriptionItem) =>
      sum + rates.convert(Billing.periodCost(sub, period), sub.currency, currency), 0);
  }
  static daysUntil(sub: SubscriptionItem, today: LocalDateLite = Billing.today()): number {
    return LocalDateLite.fromEpochDay(sub.nextBillingDay).toEpochDay() - today.toEpochDay();
  }
  static isPayable(sub: SubscriptionItem, today: LocalDateLite = Billing.today()): boolean {
    return sub.active && Billing.daysUntil(sub, today) <= Billing.PAYABLE_DAYS;
  }
  static dueText(days: number): string {
    if (days < -1) return `已逾期 ${-days} 天`;
    if (days === -1) return '昨天到期';
    if (days === 0) return '今天';
    if (days === 1) return '明天';
    if (days === 2) return '后天';
    return `${days} 天后`;
  }
  static cycleText(sub: SubscriptionItem): string {
    // 季付 / 半年付：按 3、6 个月显示定制文案
    if (sub.cycleUnit === 'MONTH' && sub.cycleCount === 3) return '每季';
    if (sub.cycleUnit === 'MONTH' && sub.cycleCount === 6) return '每半年';
    const labels: Record<CycleUnit, string> = { 'DAY': '天', 'WEEK': '周', 'MONTH': '月', 'YEAR': '年' };
    return sub.cycleCount === 1 ? `每${labels[sub.cycleUnit]}` : `每${sub.cycleCount}${labels[sub.cycleUnit]}`;
  }
  private static approxDays(unit: CycleUnit): number {
    if (unit === 'DAY') return 1;
    if (unit === 'WEEK') return 7;
    if (unit === 'MONTH') return Billing.YEAR_DAYS / 12;
    return Billing.YEAR_DAYS;
  }
}
