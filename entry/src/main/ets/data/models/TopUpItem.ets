/** 预付余额充值记录。 */
export class TopUpItem {
  id: number = 0;
  subscriptionId: number = 0;
  day: number = 0;
  amount: number = 0;
  currency: string = 'CNY';
  recordedAt: number = Date.now();
}
