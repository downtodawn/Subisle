import { relationalStore } from '@kit.ArkData';
import { common } from '@kit.AbilityKit';
import { DatabaseHelper } from '../DatabaseHelper';
import { PaymentDao } from './PaymentDao';
import { TopUpDao } from './TopUpDao';

export type CycleUnit = 'DAY' | 'WEEK' | 'MONTH' | 'YEAR';
export type SubKind = 'SUBSCRIPTION' | 'INSTALLMENT';
export type InstallmentMethod = 'INTEREST_FREE' | 'FEE' | 'FEE_UPFRONT' | 'EQUAL_PAYMENT' | 'EQUAL_PRINCIPAL';

/** 与原项目保持一致的订阅与分期数据模型。 */
@ObservedV2
export class SubscriptionItem {
  @Trace id: number = 0;
  @Trace name: string = '';
  @Trace iconType: string = 'TEXT';
  @Trace iconValue: string = '';
  @Trace color: number = 0xFF00897B;
  @Trace amount: number = 0;
  @Trace currency: string = 'CNY';
  @Trace cycleCount: number = 1;
  @Trace cycleUnit: CycleUnit = 'MONTH';
  @Trace nextBillingDay: number = 0;
  @Trace chargeStartDay: number = 0;
  @Trace anchorDay: number = 1;
  @Trace payMethod: string = 'OTHER';
  @Trace kind: SubKind = 'SUBSCRIPTION';
  @Trace autoRenew: boolean = true;
  @Trace category: string = 'OTHER';
  @Trace remindEnabled: boolean = true;
  @Trace remindDaysBefore: number = 3;
  @Trace active: boolean = true;
  @Trace note: string = '';
  @Trace presetKey: string | null = null;
  @Trace remindedForDay: number | null = null;
  @Trace overdueNotifiedDay: number | null = null;
  @Trace createdAt: number = Date.now();
  @Trace sortIndex: number = 0;
  @Trace instPrincipal: number = 0;
  @Trace instTerms: number = 0;
  @Trace instRate: number = 0;
  @Trace instMethod: InstallmentMethod = 'FEE';
  @Trace instFirstAmount: number | null = null;
  @Trace instStartDay: number = 0;
  @Trace instTermOffset: number = 0;
  @Trace instPaidBefore: number = 0;
  @Trace instPrincipalBefore: number = 0;
  @Trace instPaidOffDay: number | null = null;
  @Trace balance: number = 0;
  @Trace payMethodNote: string = '';
  @Trace syncToCalendar: boolean = false;
  @Trace calendarEventId: string = '';
  /** P1-3：软删除时间戳（毫秒），0 = 未删除；>0 表示在「最近删除」里 */
  @Trace deletedAt: number = 0;

  /** 深拷贝（ArkTS 禁用 Object.assign，用显式字段复制） */
  clone(): SubscriptionItem {
    const d = new SubscriptionItem();
    d.id = this.id;
    d.name = this.name;
    d.iconType = this.iconType;
    d.iconValue = this.iconValue;
    d.color = this.color;
    d.amount = this.amount;
    d.currency = this.currency;
    d.cycleCount = this.cycleCount;
    d.cycleUnit = this.cycleUnit;
    d.nextBillingDay = this.nextBillingDay;
    d.chargeStartDay = this.chargeStartDay;
    d.anchorDay = this.anchorDay;
    d.payMethod = this.payMethod;
    d.kind = this.kind;
    d.autoRenew = this.autoRenew;
    d.category = this.category;
    d.remindEnabled = this.remindEnabled;
    d.remindDaysBefore = this.remindDaysBefore;
    d.active = this.active;
    d.note = this.note;
    d.presetKey = this.presetKey;
    d.remindedForDay = this.remindedForDay;
    d.overdueNotifiedDay = this.overdueNotifiedDay;
    d.createdAt = this.createdAt;
    d.sortIndex = this.sortIndex;
    d.instPrincipal = this.instPrincipal;
    d.instTerms = this.instTerms;
    d.instRate = this.instRate;
    d.instMethod = this.instMethod;
    d.instFirstAmount = this.instFirstAmount;
    d.instStartDay = this.instStartDay;
    d.instTermOffset = this.instTermOffset;
    d.instPaidBefore = this.instPaidBefore;
    d.instPrincipalBefore = this.instPrincipalBefore;
    d.instPaidOffDay = this.instPaidOffDay;
    d.balance = this.balance;
    d.payMethodNote = this.payMethodNote;
    d.syncToCalendar = this.syncToCalendar;
    d.calendarEventId = this.calendarEventId;
    d.deletedAt = this.deletedAt;
    d.categoryNote = this.categoryNote;
    return d;
  }
  @Trace categoryNote: string = '';

  get isInstallment(): boolean { return this.kind === 'INSTALLMENT'; }
}

export class SubscriptionDao {
  static async getAll(context: common.Context): Promise<SubscriptionItem[]> {
    const store = await DatabaseHelper.getStore(context);
    const predicates = new relationalStore.RdbPredicates('subscriptions');
    predicates.orderByDesc('active');
    predicates.orderByAsc('nextBillingDay');
    const resultSet = await store.query(predicates);
    const list: SubscriptionItem[] = [];
    try {
      while (resultSet.goToNextRow()) list.push(SubscriptionDao.mapRow(resultSet));
    } finally { resultSet.close(); }
    return list;
  }

  static async get(context: common.Context, id: number): Promise<SubscriptionItem | null> {
    const store = await DatabaseHelper.getStore(context);
    const predicates = new relationalStore.RdbPredicates('subscriptions');
    predicates.equalTo('id', id);
    const resultSet = await store.query(predicates);
    try { return resultSet.goToNextRow() ? SubscriptionDao.mapRow(resultSet) : null; }
    finally { resultSet.close(); }
  }

  static async insert(context: common.Context, item: SubscriptionItem): Promise<number> {
    const store = await DatabaseHelper.getStore(context);
    const rowId = await store.insert('subscriptions', SubscriptionDao.toValuesBucket(item, false));
    if (rowId > 0) { item.id = rowId; DatabaseHelper.notifyTableChanged('subscriptions'); }
    return rowId;
  }

  static async update(context: common.Context, item: SubscriptionItem): Promise<number> {
    const store = await DatabaseHelper.getStore(context);
    const predicates = new relationalStore.RdbPredicates('subscriptions');
    predicates.equalTo('id', item.id);
    // 注意：update 的 ValuesBucket 不能带主键 id（部分设备上会静默更新 0 行）
    const rows = await store.update(SubscriptionDao.toValuesBucket(item, false), predicates);
    if (rows > 0) DatabaseHelper.notifyTableChanged('subscriptions');
    return rows;
  }

  static async deleteById(context: common.Context, id: number): Promise<number> {
    const store = await DatabaseHelper.getStore(context);
    const predicates = new relationalStore.RdbPredicates('subscriptions');
    predicates.equalTo('id', id);
    const rows = await store.delete(predicates);
    if (rows > 0) DatabaseHelper.notifyTableChanged('subscriptions');
    return rows;
  }

  /** P1-3：软删除 → 进「最近删除」，30 天后由 purgeExpired 自动清除 */
  static async softDelete(context: common.Context, id: number): Promise<number> {
    const store = await DatabaseHelper.getStore(context);
    const predicates = new relationalStore.RdbPredicates('subscriptions');
    predicates.equalTo('id', id);
    const bucket: relationalStore.ValuesBucket = { 'deletedAt': Date.now() };
    const rows = await store.update(bucket, predicates);
    if (rows > 0) DatabaseHelper.notifyTableChanged('subscriptions');
    return rows;
  }

  /** P1-3：从「最近删除」恢复到列表 */
  static async restore(context: common.Context, id: number): Promise<number> {
    const store = await DatabaseHelper.getStore(context);
    const predicates = new relationalStore.RdbPredicates('subscriptions');
    predicates.equalTo('id', id);
    const bucket: relationalStore.ValuesBucket = { 'deletedAt': 0, 'active': 1 };
    const rows = await store.update(bucket, predicates);
    if (rows > 0) DatabaseHelper.notifyTableChanged('subscriptions');
    return rows;
  }

  /** P1-3：列出「最近删除」里的订阅（按删除时间倒序） */
  static async getDeleted(context: common.Context): Promise<SubscriptionItem[]> {
    const store = await DatabaseHelper.getStore(context);
    const predicates = new relationalStore.RdbPredicates('subscriptions');
    predicates.greaterThan('deletedAt', 0);
    predicates.orderByDesc('deletedAt');
    const resultSet = await store.query(predicates);
    const list: SubscriptionItem[] = [];
    try {
      while (resultSet.goToNextRow()) list.push(SubscriptionDao.mapRow(resultSet));
    } finally { resultSet.close(); }
    return list;
  }

  /** P1-3：永久删除单条（连带清掉它的账单和充值记录，避免孤儿数据） */
  static async purge(context: common.Context, id: number): Promise<number> {
    await PaymentDao.deleteAllForSubscription(context, id);
    await TopUpDao.deleteAllForSubscription(context, id);
    return SubscriptionDao.deleteById(context, id);
  }

  /** P1-3：清空最近删除 */
  static async purgeAll(context: common.Context): Promise<number> {
    // 先清掉回收站里这些订阅的账单/充值记录
    const trashed: SubscriptionItem[] = await SubscriptionDao.getDeleted(context);
    for (const sub of trashed) {
      await PaymentDao.deleteAllForSubscription(context, sub.id);
      await TopUpDao.deleteAllForSubscription(context, sub.id);
    }
    const store = await DatabaseHelper.getStore(context);
    const predicates = new relationalStore.RdbPredicates('subscriptions');
    predicates.greaterThan('deletedAt', 0);
    const rows = await store.delete(predicates);
    if (rows > 0) DatabaseHelper.notifyTableChanged('subscriptions');
    return rows;
  }

  /** P1-3：清掉超过 30 天的最近删除（App 启动时调用） */
  static async purgeExpired(context: common.Context, keepDays: number = 30): Promise<number> {
    // 到期自动清理时同样带走账单/充值记录
    try {
      const trashed: SubscriptionItem[] = await SubscriptionDao.getDeleted(context);
      const deadline: number = Date.now() - keepDays * 24 * 60 * 60 * 1000;
      for (const sub of trashed) {
        if (sub.deletedAt > 0 && sub.deletedAt < deadline) {
          await PaymentDao.deleteAllForSubscription(context, sub.id);
          await TopUpDao.deleteAllForSubscription(context, sub.id);
        }
      }
    } catch (cleanupError) {
      console.error('清理关联账单失败:', JSON.stringify(cleanupError));
    }
    const store = await DatabaseHelper.getStore(context);
    const deadline = Date.now() - keepDays * 24 * 60 * 60 * 1000;
    const predicates = new relationalStore.RdbPredicates('subscriptions');
    predicates.greaterThan('deletedAt', 0);
    predicates.and();
    predicates.lessThan('deletedAt', deadline);
    const rows = await store.delete(predicates);
    if (rows > 0) DatabaseHelper.notifyTableChanged('subscriptions');
    return rows;
  }

  private static toValuesBucket(item: SubscriptionItem, includeId: boolean): relationalStore.ValuesBucket {
    const bucket: relationalStore.ValuesBucket = {
      'name': item.name, 'iconType': item.iconType, 'iconValue': item.iconValue, 'color': item.color,
      'amount': item.amount, 'currency': item.currency, 'cycleCount': item.cycleCount, 'cycleUnit': item.cycleUnit,
      'nextBillingDay': item.nextBillingDay, 'chargeStartDay': item.chargeStartDay, 'anchorDay': item.anchorDay, 'payMethod': item.payMethod,
      'kind': item.kind, 'autoRenew': item.autoRenew ? 1 : 0, 'category': item.category,
      'remindEnabled': item.remindEnabled ? 1 : 0, 'remindDaysBefore': item.remindDaysBefore,
      'active': item.active ? 1 : 0, 'note': item.note, 'presetKey': item.presetKey,
      'remindedForDay': item.remindedForDay, 'overdueNotifiedDay': item.overdueNotifiedDay,
      'createdAt': item.createdAt, 'sortIndex': item.sortIndex,
      'instPrincipal': item.instPrincipal, 'instTerms': item.instTerms, 'instRate': item.instRate,
      'instMethod': item.instMethod, 'instFirstAmount': item.instFirstAmount, 'instStartDay': item.instStartDay,
      'instTermOffset': item.instTermOffset, 'instPaidBefore': item.instPaidBefore,
      'instPrincipalBefore': item.instPrincipalBefore, 'instPaidOffDay': item.instPaidOffDay,
      'balance': item.balance, 'payMethodNote': item.payMethodNote, 'categoryNote': item.categoryNote,
      'syncToCalendar': item.syncToCalendar ? 1 : 0, 'calendarEventId': item.calendarEventId,
      'deletedAt': item.deletedAt
    };
    if (includeId) bucket['id'] = item.id;
    return bucket;
  }

  private static mapRow(rs: relationalStore.ResultSet): SubscriptionItem {
    const item = new SubscriptionItem();
    item.id = rs.getLong(rs.getColumnIndex('id')); item.name = rs.getString(rs.getColumnIndex('name'));
    item.iconType = rs.getString(rs.getColumnIndex('iconType')); item.iconValue = rs.getString(rs.getColumnIndex('iconValue'));
    item.color = rs.getLong(rs.getColumnIndex('color')); item.amount = rs.getDouble(rs.getColumnIndex('amount'));
    item.currency = rs.getString(rs.getColumnIndex('currency')); item.cycleCount = rs.getLong(rs.getColumnIndex('cycleCount'));
    item.cycleUnit = rs.getString(rs.getColumnIndex('cycleUnit')) as CycleUnit;
    item.nextBillingDay = rs.getLong(rs.getColumnIndex('nextBillingDay')); item.chargeStartDay = rs.getLong(rs.getColumnIndex('chargeStartDay')); item.anchorDay = rs.getLong(rs.getColumnIndex('anchorDay'));
    item.payMethod = rs.getString(rs.getColumnIndex('payMethod')); item.kind = rs.getString(rs.getColumnIndex('kind')) as SubKind;
    item.autoRenew = rs.getLong(rs.getColumnIndex('autoRenew')) === 1; item.category = rs.getString(rs.getColumnIndex('category'));
    item.remindEnabled = rs.getLong(rs.getColumnIndex('remindEnabled')) === 1;
    item.remindDaysBefore = rs.getLong(rs.getColumnIndex('remindDaysBefore')); item.active = rs.getLong(rs.getColumnIndex('active')) === 1;
    item.note = rs.getString(rs.getColumnIndex('note'));
    const presetIndex = rs.getColumnIndex('presetKey'); item.presetKey = rs.isColumnNull(presetIndex) ? null : rs.getString(presetIndex);
    const remindedIndex = rs.getColumnIndex('remindedForDay'); item.remindedForDay = rs.isColumnNull(remindedIndex) ? null : rs.getLong(remindedIndex);
    const overdueIndex = rs.getColumnIndex('overdueNotifiedDay'); item.overdueNotifiedDay = rs.isColumnNull(overdueIndex) ? null : rs.getLong(overdueIndex);
    item.createdAt = rs.getLong(rs.getColumnIndex('createdAt')); item.sortIndex = rs.getLong(rs.getColumnIndex('sortIndex'));
    item.instPrincipal = rs.getDouble(rs.getColumnIndex('instPrincipal')); item.instTerms = rs.getLong(rs.getColumnIndex('instTerms'));
    item.instRate = rs.getDouble(rs.getColumnIndex('instRate')); item.instMethod = rs.getString(rs.getColumnIndex('instMethod')) as InstallmentMethod;
    const firstIndex = rs.getColumnIndex('instFirstAmount'); item.instFirstAmount = rs.isColumnNull(firstIndex) ? null : rs.getDouble(firstIndex);
    item.instStartDay = rs.getLong(rs.getColumnIndex('instStartDay')); item.instTermOffset = rs.getLong(rs.getColumnIndex('instTermOffset'));
    item.instPaidBefore = rs.getDouble(rs.getColumnIndex('instPaidBefore')); item.instPrincipalBefore = rs.getDouble(rs.getColumnIndex('instPrincipalBefore'));
    const paidOffIndex = rs.getColumnIndex('instPaidOffDay'); item.instPaidOffDay = rs.isColumnNull(paidOffIndex) ? null : rs.getLong(paidOffIndex);
    item.balance = rs.getDouble(rs.getColumnIndex('balance')); item.payMethodNote = rs.getString(rs.getColumnIndex('payMethodNote'));
    item.categoryNote = rs.getString(rs.getColumnIndex('categoryNote'));
    item.syncToCalendar = rs.getLong(rs.getColumnIndex('syncToCalendar')) === 1;
    item.calendarEventId = rs.getString(rs.getColumnIndex('calendarEventId'));
    const deletedIndex = rs.getColumnIndex('deletedAt');
    item.deletedAt = rs.isColumnNull(deletedIndex) ? 0 : rs.getLong(deletedIndex);
    return item;
  }
}
