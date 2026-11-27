import { relationalStore } from '@kit.ArkData';
import { common } from '@kit.AbilityKit';
import { DatabaseHelper } from '../DatabaseHelper';
import { PaymentItem } from '../models/PaymentItem';

/** 付款记录读写，批量写入使用事务保证原子性。 */
export class PaymentDao {
  static async getAll(context: common.Context): Promise<PaymentItem[]> {
    const store = await DatabaseHelper.getStore(context);
    const predicates = new relationalStore.RdbPredicates('payments');
    predicates.orderByAsc('billingDay');
    const rs = await store.query(predicates);
    const items: PaymentItem[] = [];
    try { while (rs.goToNextRow()) items.push(PaymentDao.mapRow(rs)); }
    finally { rs.close(); }
    return items;
  }

  static async getForSubscription(context: common.Context, subscriptionId: number): Promise<PaymentItem[]> {
    const store = await DatabaseHelper.getStore(context);
    const predicates = new relationalStore.RdbPredicates('payments');
    predicates.equalTo('subscriptionId', subscriptionId);
    predicates.orderByDesc('recordedAt');
    const rs = await store.query(predicates);
    const items: PaymentItem[] = [];
    try { while (rs.goToNextRow()) items.push(PaymentDao.mapRow(rs)); }
    finally { rs.close(); }
    return items;
  }

  static async insert(context: common.Context, item: PaymentItem): Promise<number> {
    const store = await DatabaseHelper.getStore(context);
    const id = await store.insert('payments', PaymentDao.values(item, false));
    if (id > 0) { item.id = id; DatabaseHelper.notifyTableChanged('payments'); }
    return id;
  }

  static async insertMany(context: common.Context, items: PaymentItem[]): Promise<void> {
    const store = await DatabaseHelper.getStore(context);
    await store.beginTransaction();
    try {
      for (const item of items) await store.insert('payments', PaymentDao.values(item, false));
      await store.commit();
    } catch (error) {
      await store.rollBack();
      throw new Error('批量写入付款记录失败');
    }
    if (items.length > 0) DatabaseHelper.notifyTableChanged('payments');
  }

  /** 永久删除某订阅的全部账单（彻底删除订阅时用，避免孤儿数据） */
  static async deleteAllForSubscription(context: common.Context, subscriptionId: number): Promise<number> {
    const store = await DatabaseHelper.getStore(context);
    const predicates = new relationalStore.RdbPredicates('payments');
    predicates.equalTo('subscriptionId', subscriptionId);
    const rows = await store.delete(predicates);
    if (rows > 0) DatabaseHelper.notifyTableChanged('payments');
    return rows;
  }

  /** 删除某订阅「自动生成」的账单（auto=1），用于编辑后重算，手动账单保留 */
  static async deleteAutoForSubscription(context: common.Context, subscriptionId: number): Promise<number> {
    const store = await DatabaseHelper.getStore(context);
    const predicates = new relationalStore.RdbPredicates('payments');
    predicates.equalTo('subscriptionId', subscriptionId);
    predicates.and();
    predicates.equalTo('auto', 1);
    const rows = await store.delete(predicates);
    if (rows > 0) DatabaseHelper.notifyTableChanged('payments');
    return rows;
  }

  static async deleteById(context: common.Context, id: number): Promise<number> {
    const store = await DatabaseHelper.getStore(context);
    const predicates = new relationalStore.RdbPredicates('payments');
    predicates.equalTo('id', id);
    const rows = await store.delete(predicates);
    if (rows > 0) DatabaseHelper.notifyTableChanged('payments');
    return rows;
  }

  private static values(item: PaymentItem, withId: boolean): relationalStore.ValuesBucket {
    const values: relationalStore.ValuesBucket = {
      'subscriptionId': item.subscriptionId, 'billingDay': item.billingDay, 'amount': item.amount,
      'currency': item.currency, 'auto': item.auto ? 1 : 0, 'pending': item.pending ? 1 : 0, 'recordedAt': item.recordedAt,
      'term': item.term, 'prepay': item.prepay ? 1 : 0, 'balanceUsed': item.balanceUsed, 'undo': item.undo
    };
    if (withId) values['id'] = item.id;
    return values;
  }

  private static mapRow(rs: relationalStore.ResultSet): PaymentItem {
    const item = new PaymentItem();
    item.id = rs.getLong(rs.getColumnIndex('id'));
    item.subscriptionId = rs.getLong(rs.getColumnIndex('subscriptionId'));
    item.billingDay = rs.getLong(rs.getColumnIndex('billingDay'));
    item.amount = rs.getDouble(rs.getColumnIndex('amount'));
    item.currency = rs.getString(rs.getColumnIndex('currency'));
    item.auto = rs.getLong(rs.getColumnIndex('auto')) === 1;
    item.pending = rs.getLong(rs.getColumnIndex('pending')) === 1;
    item.recordedAt = rs.getLong(rs.getColumnIndex('recordedAt'));
    const termIndex = rs.getColumnIndex('term'); item.term = rs.isColumnNull(termIndex) ? null : rs.getLong(termIndex);
    item.prepay = rs.getLong(rs.getColumnIndex('prepay')) === 1;
    item.balanceUsed = rs.getDouble(rs.getColumnIndex('balanceUsed'));
    const undoIndex = rs.getColumnIndex('undo'); item.undo = rs.isColumnNull(undoIndex) ? null : rs.getString(undoIndex);
    return item;
  }
}
