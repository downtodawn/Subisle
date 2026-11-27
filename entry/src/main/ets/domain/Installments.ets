import { CycleUnit, InstallmentMethod, SubscriptionItem } from '../data/dao/SubscriptionDao';
import { LocalDateLite } from '../utils/LocalDateLite';
import { Billing } from './Billing';

export interface InstallmentPart { payment: number; principal: number; interest: number }
export interface InstallmentTerm extends InstallmentPart { index: number; date: LocalDateLite }
export interface InstallmentSummary {
  current: number; total: number; currentAmount: number; totalPayment: number; totalInterest: number;
  remainingTerms: number; remainingAmount: number; endDate: LocalDateLite; finished: boolean;
}
export type PrepayMode = 'PAY_OFF' | 'LOWER_PAYMENT' | 'FEWER_TERMS';
export interface PrepayResult {
  sub: SubscriptionItem; paidOff: boolean; saved: number; newPayment: number; newTerms: number; newEnd: LocalDateLite | null;
}

/** 分期还款计划、汇总和提前还款计算。金额按最小币种单位取整。 */
export class Installments {
  static periodRate(annualPercent: number, count: number, unit: CycleUnit): number {
    let years = count / 365;
    if (unit === 'MONTH') years = count / 12;
    else if (unit === 'YEAR') years = count;
    else if (unit === 'WEEK') years = count * 7 / 365;
    return Math.max(0, annualPercent) / 100 * years;
  }
  static parts(principal: number, terms: number, ratePercent: number, method: InstallmentMethod,
    cycleCount: number = 1, cycleUnit: CycleUnit = 'MONTH', decimals: number = 2, firstOverride: number | null = null): InstallmentPart[] {
    if (terms <= 0 || principal <= 0) return [];
    const scale = Math.pow(10, decimals); const p = Math.round(principal * scale);
    const base = Math.floor(p / terms); const remainder = p - base * terms;
    const principalOf = (index: number): number => base + (index === 0 ? remainder : 0);
    const rate = Math.max(0, ratePercent) / 100;
    const pairs: number[][] = [];
    if (method === 'INTEREST_FREE') {
      for (let i = 0; i < terms; i++) pairs.push([principalOf(i), 0]);
    } else if (method === 'FEE' || method === 'FEE_UPFRONT') {
      const fee = method === 'FEE' ? Math.round(p * rate) : Math.round(p * terms * rate);
      for (let i = 0; i < terms; i++) pairs.push([principalOf(i), method === 'FEE' || i === 0 ? fee : 0]);
    } else {
      const r = Installments.periodRate(ratePercent, cycleCount, cycleUnit);
      let balance = p;
      const payment = r <= 0 ? 0 : Installments.roundHalfUp(p * r * Math.pow(1 + r, terms) / (Math.pow(1 + r, terms) - 1));
      for (let i = 0; i < terms; i++) {
        const interest = r <= 0 ? 0 : Installments.roundHalfUp(balance * r);
        const pr = method === 'EQUAL_PAYMENT' ? (i === terms - 1 ? balance : Math.max(0, Math.min(balance, payment - interest))) : principalOf(i);
        pairs.push([pr, interest]); balance -= pr;
      }
    }
    return pairs.map((pair: number[], index: number) => {
      const pr = pair[0]; const interest = pair[1];
      if (index === 0 && firstOverride !== null) {
        const pay = Math.round(firstOverride * scale);
        const overridden: InstallmentPart = { payment: pay / scale, principal: pr / scale, interest: (pay - pr) / scale };
        return overridden;
      }
      const part: InstallmentPart = { payment: (pr + interest) / scale, principal: pr / scale, interest: interest / scale };
      return part;
    });
  }
  static partsFor(sub: SubscriptionItem): InstallmentPart[] {
    return Installments.parts(sub.instPrincipal, sub.instTerms, sub.instRate, sub.instMethod,
      sub.cycleCount, sub.cycleUnit, Installments.decimals(sub.currency), sub.instFirstAmount);
  }
  static startDate(sub: SubscriptionItem): LocalDateLite { return LocalDateLite.fromEpochDay(sub.instStartDay); }
  static termDate(sub: SubscriptionItem, index: number): LocalDateLite {
    return Billing.shift(Installments.startDate(sub), sub.cycleCount, sub.cycleUnit, sub.anchorDay, index - 1);
  }
  static endDate(sub: SubscriptionItem): LocalDateLite { return Installments.termDate(sub, Math.max(1, sub.instTerms)); }
  static termIndex(sub: SubscriptionItem, date: LocalDateLite): number {
    for (let i = 1; i <= sub.instTerms; i++) if (Installments.termDate(sub, i).toEpochDay() >= date.toEpochDay()) return i;
    return sub.instTerms + 1;
  }
  static currentTerm(sub: SubscriptionItem): number { return Installments.termIndex(sub, LocalDateLite.fromEpochDay(sub.nextBillingDay)); }
  static amountOn(sub: SubscriptionItem, date: LocalDateLite): number {
    const parts = Installments.partsFor(sub); if (parts.length === 0) return sub.amount;
    return parts[Math.max(0, Math.min(parts.length - 1, Installments.termIndex(sub, date) - 1))].payment;
  }
  static schedule(sub: SubscriptionItem): InstallmentTerm[] {
    return Installments.partsFor(sub).map((part: InstallmentPart, index: number) => {
      const term: InstallmentTerm = { index: index + 1, date: Installments.termDate(sub, index + 1), payment: part.payment,
        principal: part.principal, interest: part.interest };
      return term;
    });
  }
  static isPaidOff(sub: SubscriptionItem): boolean { return sub.isInstallment && sub.instPaidOffDay !== null; }
  static isFinished(sub: SubscriptionItem): boolean { return sub.isInstallment && (Installments.isPaidOff(sub) || Installments.currentTerm(sub) > sub.instTerms); }
  static summary(sub: SubscriptionItem): InstallmentSummary {
    const total = sub.instTermOffset + sub.instTerms;
    if (Installments.isPaidOff(sub)) {
      const amount = Installments.roundMoney(sub.instPaidBefore, sub.currency);
      return { current: total + 1, total, currentAmount: 0, totalPayment: amount,
        totalInterest: Installments.roundMoney(sub.instPaidBefore - sub.instPrincipalBefore, sub.currency),
        remainingTerms: 0, remainingAmount: 0, endDate: LocalDateLite.fromEpochDay(sub.instPaidOffDay as number), finished: true };
    }
    const parts = Installments.partsFor(sub); const cur = Installments.currentTerm(sub);
    const remaining = parts.slice(Math.max(0, cur - 1));
    const totalPayment = sub.instPaidBefore + parts.reduce((sum: number, part: InstallmentPart) => sum + part.payment, 0);
    return { current: sub.instTermOffset + cur, total, currentAmount: parts[cur - 1]?.payment ?? 0,
      totalPayment: Installments.roundMoney(totalPayment, sub.currency),
      totalInterest: Installments.roundMoney(totalPayment - sub.instPrincipalBefore - sub.instPrincipal, sub.currency),
      remainingTerms: remaining.length,
      remainingAmount: Installments.roundMoney(remaining.reduce((sum: number, part: InstallmentPart) => sum + part.payment, 0), sub.currency),
      endDate: Installments.endDate(sub), finished: cur > sub.instTerms };
  }
  static displayTerm(sub: SubscriptionItem, date: LocalDateLite): number { return sub.instTermOffset + Installments.termIndex(sub, date); }
  static canPartialPrepay(method: InstallmentMethod): boolean {
    return method === 'INTEREST_FREE' || method === 'EQUAL_PAYMENT' || method === 'EQUAL_PRINCIPAL';
  }
  static remainingPrincipal(sub: SubscriptionItem): number {
    if (Installments.isPaidOff(sub)) return 0;
    return Installments.roundMoney(Installments.partsFor(sub).slice(Installments.currentTerm(sub) - 1)
      .reduce((sum: number, part: InstallmentPart) => sum + part.principal, 0), sub.currency);
  }
  static prepay(sub: SubscriptionItem, amount: number, mode: PrepayMode, today: LocalDateLite): PrepayResult {
    if (!sub.isInstallment || Installments.isFinished(sub)) throw new Error('这笔分期已经还清了');
    if (amount <= 0) throw new Error('请填写还款金额');
    const parts = Installments.partsFor(sub); const current = Installments.currentTerm(sub);
    const paid = parts.slice(0, current - 1); const left = parts.slice(current - 1);
    const principal = Installments.remainingPrincipal(sub);
    const leftTotal = left.reduce((sum: number, part: InstallmentPart) => sum + part.payment, 0);
    const next = new SubscriptionItem();
    next.id = sub.id; next.name = sub.name; next.iconType = sub.iconType; next.iconValue = sub.iconValue; next.color = sub.color;
    next.amount = sub.amount; next.currency = sub.currency; next.cycleCount = sub.cycleCount; next.cycleUnit = sub.cycleUnit;
    next.nextBillingDay = sub.nextBillingDay; next.chargeStartDay = sub.chargeStartDay; next.anchorDay = sub.anchorDay; next.payMethod = sub.payMethod; next.kind = sub.kind;
    next.autoRenew = sub.autoRenew; next.category = sub.category; next.remindEnabled = sub.remindEnabled; next.remindDaysBefore = sub.remindDaysBefore;
    next.active = sub.active; next.note = sub.note; next.presetKey = sub.presetKey; next.remindedForDay = sub.remindedForDay;
    next.overdueNotifiedDay = sub.overdueNotifiedDay; next.createdAt = sub.createdAt; next.sortIndex = sub.sortIndex;
    next.instPrincipal = sub.instPrincipal; next.instTerms = sub.instTerms; next.instRate = sub.instRate; next.instMethod = sub.instMethod;
    next.instFirstAmount = sub.instFirstAmount; next.instStartDay = sub.instStartDay; next.instTermOffset = sub.instTermOffset;
    next.instPaidBefore = sub.instPaidBefore; next.instPrincipalBefore = sub.instPrincipalBefore; next.instPaidOffDay = sub.instPaidOffDay;
    next.balance = sub.balance; next.payMethodNote = sub.payMethodNote; next.categoryNote = sub.categoryNote;
    next.instPaidBefore = Installments.roundMoney(sub.instPaidBefore + paid.reduce((sum: number, part: InstallmentPart) => sum + part.payment, 0) + amount, sub.currency);
    next.remindedForDay = null; next.overdueNotifiedDay = null;
    if (mode === 'PAY_OFF' || amount >= principal - 0.005) {
      next.instPrincipalBefore = Installments.roundMoney(sub.instPrincipalBefore + paid.reduce((sum: number, part: InstallmentPart) => sum + part.principal, 0) + principal, sub.currency);
      next.instPaidOffDay = today.toEpochDay(); next.active = false;
      return { sub: next, paidOff: true, saved: Installments.roundMoney(leftTotal - amount, sub.currency), newPayment: 0, newTerms: 0, newEnd: null };
    }
    if (!Installments.canPartialPrepay(sub.instMethod)) throw new Error('这种分期只能一次还清');
    const newPrincipal = Installments.roundMoney(principal - amount, sub.currency); const remainTerms = left.length;
    const calc = (terms: number): InstallmentPart[] => Installments.parts(newPrincipal, terms, sub.instRate, sub.instMethod, sub.cycleCount, sub.cycleUnit, Installments.decimals(sub.currency));
    let terms = remainTerms;
    if (mode === 'FEWER_TERMS') {
      const oldPayment = parts[Math.max(0, current - 1)]?.payment ?? 0;
      for (let count = 1; count <= remainTerms; count++) {
        let maxPayment = 0;
        for (const part of calc(count)) if (part.payment > maxPayment) maxPayment = part.payment;
        if (maxPayment <= oldPayment + 0.005) { terms = count; break; }
      }
    }
    const start = Installments.termDate(sub, current); next.instTermOffset = sub.instTermOffset + current - 1;
    next.instPrincipalBefore = Installments.roundMoney(sub.instPrincipalBefore + paid.reduce((sum: number, part: InstallmentPart) => sum + part.principal, 0) + amount, sub.currency);
    next.instPrincipal = newPrincipal; next.instTerms = terms; next.instFirstAmount = null;
    next.instStartDay = start.toEpochDay(); next.nextBillingDay = start.toEpochDay();
    const computed = calc(terms); next.amount = computed[0]?.payment ?? 0;
    return { sub: next, paidOff: false,
      saved: Installments.roundMoney(leftTotal - amount - computed.reduce((sum: number, part: InstallmentPart) => sum + part.payment, 0), sub.currency),
      newPayment: computed[0]?.payment ?? 0, newTerms: terms, newEnd: Installments.endDate(next) };
  }
  static normalize(sub: SubscriptionItem): SubscriptionItem {
    if (Installments.isPaidOff(sub)) { sub.active = false; return sub; }
    if (!sub.isInstallment || sub.instTerms <= 0) return sub;
    const parts = Installments.partsFor(sub); if (parts.length === 0) return sub;
    const current = Installments.currentTerm(sub); sub.amount = parts[Math.min(parts.length - 1, current - 1)].payment;
    if (current > sub.instTerms) sub.active = false;
    return sub;
  }
  static progressText(sub: SubscriptionItem): string {
    const summary = Installments.summary(sub);
    if (Installments.isPaidOff(sub)) return `已提前还清 · 共 ${summary.total} 期`;
    if (summary.finished) return `已还清 · 共 ${summary.total} 期`;
    return `第 ${summary.current}/${summary.total} 期`;
  }
  private static decimals(currency: string): number { return ['JPY', 'KRW', 'VND', 'CLP', 'ISK'].includes(currency) ? 0 : 2; }
  private static roundMoney(value: number, currency: string): number {
    const scale = Math.pow(10, Installments.decimals(currency)); return Math.sign(value) * Math.floor(Math.abs(value) * scale + 0.5) / scale;
  }
  private static roundHalfUp(value: number): number { return Math.sign(value) * Math.floor(Math.abs(value) + 0.5); }
}
