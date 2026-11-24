import { relationalStore } from '@kit.ArkData';
import { common } from '@kit.AbilityKit';
import { DatabaseHelper } from '../DatabaseHelper';
import { TopUpItem } from '../models/TopUpItem';

/** 余额充值记录读写。 */
export class TopUpDao {
  static async getForSubscription(context: common.Context, subscriptionId: number): Promise<TopUpItem[]> {
    const store = await DatabaseHelper.getStore(context);
    const predicates = new relationalStore.RdbPredicates('topups');
    predicates.equalTo('subscriptionId', subscriptionId);
    predicates.orderByDesc('day');
    const rs = await store.query(predicates);
    const items: TopUpItem[] = [];
    try { while (rs.goToNextRow()) items.push(TopUpDao.mapRow(rs)); }
    finally { rs.close(); }
    return items;
  }

  static async insert(context: common.Context, item: TopUpItem): Promise<number> {
    const store = await DatabaseHelper.getStore(context);
    const values: relationalStore.ValuesBucket = {
      'subscriptionId': item.subscriptionId, 'day': item.day, 'amount': item.amount,
      'currency': item.currency, 'recordedAt': item.recordedAt
    };
    const id = await store.insert('topups', values);
    if (id > 0) { item.id = id; DatabaseHelper.notifyTableChanged('topups'); }
    return id;
  }

  static async deleteById(context: common.Context, id: number): Promise<number> {
    const store = await DatabaseHelper.getStore(context);
    const predicates = new relationalStore.RdbPredicates('topups');
    predicates.equalTo('id', id);
    const rows = await store.delete(predicates);
    if (rows > 0) DatabaseHelper.notifyTableChanged('topups');
    return rows;
  }

  /** 永久删除某订阅的充值记录 */
  static async deleteAllForSubscription(context: common.Context, subscriptionId: number): Promise<number> {
    const store = await DatabaseHelper.getStore(context);
    const predicates = new relationalStore.RdbPredicates('topups');
    predicates.equalTo('subscriptionId', subscriptionId);
    const rows = await store.delete(predicates);
    if (rows > 0) DatabaseHelper.notifyTableChanged('topups');
    return rows;
  }

  private static mapRow(rs: relationalStore.ResultSet): TopUpItem {
    const item = new TopUpItem();
    item.id = rs.getLong(rs.getColumnIndex('id'));
    item.subscriptionId = rs.getLong(rs.getColumnIndex('subscriptionId'));
    item.day = rs.getLong(rs.getColumnIndex('day'));
    item.amount = rs.getDouble(rs.getColumnIndex('amount'));
    item.currency = rs.getString(rs.getColumnIndex('currency'));
    item.recordedAt = rs.getLong(rs.getColumnIndex('recordedAt'));
    return item;
  }
}
