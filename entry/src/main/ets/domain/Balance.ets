import { SubscriptionItem } from '../data/dao/SubscriptionDao';
import { LocalDateLite } from '../utils/LocalDateLite';
import { Billing } from './Billing';
import { Installments } from './Installments';

export interface BalanceForecast {
  periods: number; rechargeOn: LocalDateLite | null; shortfall: number; rechargeAmount: number; capped: boolean;
  coversAll: boolean;
}

/** 预付余额覆盖期数与扣款计算。 */
export class Balance {
  static readonly MAX_PERIODS: number = 1200;
  private static readonly EPSILON: number = 0.000001;

  static usesBalance(sub: SubscriptionItem): boolean { return sub.payMethod === 'BALANCE'; }
  static forecast(sub: SubscriptionItem): BalanceForecast | null {
    if (sub.isInstallment && Installments.isFinished(sub)) return { periods: 0, rechargeOn: null, shortfall: 0, rechargeAmount: 0, capped: false, coversAll: true };
    if ((!sub.isInstallment && sub.amount <= 0) || sub.cycleCount <= 0) return null;
    const endDay = sub.isInstallment ? Installments.endDate(sub).toEpochDay() : null;
    let left = Math.max(0, sub.balance); let day = LocalDateLite.fromEpochDay(sub.nextBillingDay); let periods = 0;
    while (periods < Balance.MAX_PERIODS) {
      if (endDay !== null && day.toEpochDay() > endDay) return { periods, rechargeOn: null, shortfall: 0, rechargeAmount: 0, capped: false, coversAll: true };
      const amount = Billing.amountOn(sub, day);
      if (amount <= 0) return null;
      if (left + Balance.EPSILON < amount) {
        const shortfall = periods === 0 ? amount - left : 0;
        return { periods, rechargeOn: day, shortfall: Balance.roundMoney(shortfall),
          rechargeAmount: Balance.roundMoney(amount - left), capped: false, coversAll: false };
      }
      left -= amount; periods++; day = Billing.next(sub, day);
    }
    return { periods, rechargeOn: day, shortfall: 0, rechargeAmount: 0, capped: true, coversAll: false };
  }
  static deduction(sub: SubscriptionItem, amount: number, balance: number = sub.balance): number {
    return Balance.usesBalance(sub) ? Balance.roundMoney(Math.min(Math.max(0, balance), amount)) : 0;
  }
  static canPay(sub: SubscriptionItem, amount: number, balance: number = sub.balance): boolean {
    return balance + Balance.EPSILON >= amount;
  }
  static periodsText(forecast: BalanceForecast): string {
    if (forecast.capped) return `${Balance.MAX_PERIODS}+ 期`;
    if (forecast.coversAll) return `剩下 ${forecast.periods} 期全部`;
    return `${forecast.periods} 期`;
  }
  static dateText(date: LocalDateLite, today: LocalDateLite = Billing.today()): string {
    return date.year === today.year ? `${date.month}月${date.day}日` : `${date.year}年${date.month}月${date.day}日`;
  }
  private static roundMoney(value: number): number { return Math.round((value + Number.EPSILON) * 100) / 100; }
}
