/** 订阅付款记录。 */
export class PaymentItem {
  id: number = 0;
  subscriptionId: number = 0;
  billingDay: number = 0;
  amount: number = 0;
  currency: string = 'CNY';
  auto: boolean = true;
  pending: boolean = false;
  recordedAt: number = Date.now();
  term: number | null = null;
  prepay: boolean = false;
  balanceUsed: number = 0;
  undo: string | null = null;
}
