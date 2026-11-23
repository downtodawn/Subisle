import { relationalStore } from '@kit.ArkData';
import { common } from '@kit.AbilityKit';

export type TableName = 'subscriptions' | 'payments' | 'topups';
export type TableChangeListener = (table: TableName) => void;
const DB_VERSION: number = 8;

/**
 * RDB 数据库单例：建表 + 外键 + WAL + 表变更事件派发
 */
export class DatabaseHelper {
  private static store: relationalStore.RdbStore | null = null;
  private static listeners: Set<TableChangeListener> = new Set();

  static async getStore(context: common.Context): Promise<relationalStore.RdbStore> {
    if (DatabaseHelper.store !== null) {
      return DatabaseHelper.store;
    }
    const config: relationalStore.StoreConfig = {
      name: 'subnook.db',
      securityLevel: relationalStore.SecurityLevel.S1
    };
    // getRdbStore 只有 2 参数（Promise）或 3 参数（第 3 个是 AsyncCallback）
    // 版本号不能当构造参数传，要拿到 store 后单独赋值
    const rdb = await relationalStore.getRdbStore(context, config);
    // 关键：鸿蒙 SQLite 默认关闭外键约束，必须显式开启
    await rdb.executeSql('PRAGMA foreign_keys = ON;');
    // 关键：主应用 + 卡片进程同时访问，必须 WAL 模式
    await rdb.executeSql('PRAGMA journal_mode = WAL;');
    // 只在数据库版本变化时重建表，避免每次启动都清空用户数据
    const currentVersion: number = rdb.version;
    if (currentVersion !== DB_VERSION) {
      await rdb.executeSql('DROP TABLE IF EXISTS topups;');
      await rdb.executeSql('DROP TABLE IF EXISTS payments;');
      await rdb.executeSql('DROP TABLE IF EXISTS subscriptions;');
      await DatabaseHelper.createTables(rdb);
      rdb.version = DB_VERSION;
    } else {
      await DatabaseHelper.createTables(rdb);
    }
    DatabaseHelper.store = rdb;
    return rdb;
  }

  private static async initTables(rdb: relationalStore.RdbStore): Promise<void> {
    await DatabaseHelper.createTables(rdb);
  }

  private static async createTables(rdb: relationalStore.RdbStore): Promise<void> {
    await rdb.executeSql(
      'CREATE TABLE IF NOT EXISTS subscriptions (' +
      'id INTEGER PRIMARY KEY AUTOINCREMENT, ' +
      'name TEXT NOT NULL, ' +
      "iconType TEXT NOT NULL DEFAULT 'TEXT', " +
      "iconValue TEXT NOT NULL DEFAULT '', " +
      'color INTEGER NOT NULL DEFAULT -1, ' +
      'amount REAL NOT NULL, ' +
      'currency TEXT NOT NULL, ' +
      'cycleCount INTEGER NOT NULL DEFAULT 1, ' +
      "cycleUnit TEXT NOT NULL DEFAULT 'MONTH', " +
      'nextBillingDay INTEGER NOT NULL, ' +
      'anchorDay INTEGER NOT NULL DEFAULT 1, ' +
      "payMethod TEXT NOT NULL DEFAULT '', " +
      "kind TEXT NOT NULL DEFAULT 'SUBSCRIPTION', " +
      'autoRenew INTEGER NOT NULL DEFAULT 1, ' +
      "category TEXT NOT NULL DEFAULT 'General', " +
      'remindEnabled INTEGER NOT NULL DEFAULT 1, ' +
      'remindDaysBefore INTEGER NOT NULL DEFAULT 3, ' +
      'active INTEGER NOT NULL DEFAULT 1, ' +
      "note TEXT NOT NULL DEFAULT '', " +
      'presetKey TEXT, ' +
      'remindedForDay INTEGER, ' +
      'overdueNotifiedDay INTEGER, ' +
      'sortIndex INTEGER NOT NULL DEFAULT 0, ' +
      'createdAt INTEGER NOT NULL DEFAULT 0, ' +
      'instPrincipal REAL NOT NULL DEFAULT 0, ' +
      'instTerms INTEGER NOT NULL DEFAULT 0, ' +
      'instRate REAL NOT NULL DEFAULT 0, ' +
      "instMethod TEXT NOT NULL DEFAULT 'FEE', " +
      'instFirstAmount REAL, ' +
      'instStartDay INTEGER NOT NULL DEFAULT 0, ' +
      'instTermOffset INTEGER NOT NULL DEFAULT 0, ' +
      'instPaidBefore REAL NOT NULL DEFAULT 0, ' +
      'instPrincipalBefore REAL NOT NULL DEFAULT 0, ' +
      'instPaidOffDay INTEGER, ' +
      'balance REAL NOT NULL DEFAULT 0, ' +
      "categoryNote TEXT NOT NULL DEFAULT '', " +
      "payMethodNote TEXT NOT NULL DEFAULT '', " +
      'syncToCalendar INTEGER NOT NULL DEFAULT 0, ' +
      "calendarEventId TEXT NOT NULL DEFAULT ''" +
      ');'
    );

    await rdb.executeSql(
      'CREATE TABLE IF NOT EXISTS payments (' +
      'id INTEGER PRIMARY KEY AUTOINCREMENT, ' +
      'subscriptionId INTEGER NOT NULL, ' +
      'billingDay INTEGER NOT NULL, ' +
      'amount REAL NOT NULL, ' +
      'currency TEXT NOT NULL, ' +
      'auto INTEGER NOT NULL DEFAULT 1, ' +
      'recordedAt INTEGER NOT NULL DEFAULT 0, ' +
      'term INTEGER, ' +
      'prepay INTEGER NOT NULL DEFAULT 0, ' +
      'balanceUsed REAL NOT NULL DEFAULT 0, ' +
      'undo TEXT, ' +
      'FOREIGN KEY (subscriptionId) REFERENCES subscriptions(id) ON DELETE CASCADE' +
      ');'
    );

    await rdb.executeSql(
      'CREATE TABLE IF NOT EXISTS topups (' +
      'id INTEGER PRIMARY KEY AUTOINCREMENT, ' +
      'subscriptionId INTEGER NOT NULL, ' +
      'day INTEGER NOT NULL, ' +
      'amount REAL NOT NULL, ' +
      'currency TEXT NOT NULL, ' +
      'recordedAt INTEGER NOT NULL DEFAULT 0, ' +
      'FOREIGN KEY (subscriptionId) REFERENCES subscriptions(id) ON DELETE CASCADE' +
      ');'
    );
  }

  static subscribe(listener: TableChangeListener): () => void {
    DatabaseHelper.listeners.add(listener);
    return () => {
      DatabaseHelper.listeners.delete(listener);
    };
  }

  static notifyTableChanged(table: TableName): void {
    DatabaseHelper.listeners.forEach((fn: TableChangeListener) => {
      fn(table);
    });
  }
}
