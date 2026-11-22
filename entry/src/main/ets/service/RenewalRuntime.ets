import { common } from '@kit.AbilityKit';
import { SubscriptionDao, SubscriptionItem } from '../data/dao/SubscriptionDao';
import { PaymentDao } from '../data/dao/PaymentDao';
import { TopUpDao } from '../data/dao/TopUpDao';
import { PaymentItem } from '../data/models/PaymentItem';
import { TopUpItem } from '../data/models/TopUpItem';
import { LocalDateLite } from '../utils/LocalDateLite';
import { RenewalNotifier, RenewalRepository } from '../domain/RenewalProcessor';
import { NotificationService } from './NotificationService';

/** 将续费处理器连接到本地数据库和系统通知。 */
export class RenewalRuntime implements RenewalRepository, RenewalNotifier {
  private context: common.Context;

  constructor(context: common.Context) { this.context = context; }

  async getAll(): Promise<SubscriptionItem[]> { return SubscriptionDao.getAll(this.context); }
  async get(id: number): Promise<SubscriptionItem | null> { return SubscriptionDao.get(this.context, id); }
  async save(item: SubscriptionItem): Promise<void> { await SubscriptionDao.update(this.context, item); }
  async addPayment(item: PaymentItem): Promise<void> { await PaymentDao.insert(this.context, item); }
  async getPayments(subscriptionId: number): Promise<PaymentItem[]> { return PaymentDao.getForSubscription(this.context, subscriptionId); }
  async deletePayment(id: number): Promise<void> { await PaymentDao.deleteById(this.context, id); }
  async addTopUp(item: TopUpItem): Promise<void> { await TopUpDao.insert(this.context, item); }
  async upcoming(sub: SubscriptionItem, today: LocalDateLite): Promise<void> { await NotificationService.upcoming(sub, today); }
  async overdue(sub: SubscriptionItem, today: LocalDateLite): Promise<void> { await NotificationService.overdue(sub, today); }
  async cancel(subscriptionId: number): Promise<void> { await NotificationService.cancel(subscriptionId); }
}
