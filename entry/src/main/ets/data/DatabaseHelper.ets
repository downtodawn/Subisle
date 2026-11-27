import { relationalStore } from '@kit.ArkData';
import { common } from '@kit.AbilityKit';

export type TableName = 'subscriptions' | 'payments' | 'topups';
export type TableChangeListener = (table: TableName) => void;
const DB_VERSION: number = 10;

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
    // 🔴 关键（2026-11-24 真机发现）：传 UIAbilityContext 时 RDB 会落到「模块级」目录
    // (`.../com.subnook.harmony/entry/rdb/subnook.db`)，传 ApplicationContext 才落到应用级
    // (`.../com.subnook.harmony/rdb/subnook.db`)。之前不同入口传的 context 不一样，
    // 导致同一个 App 出现两个数据库、数据分裂（首页/小组件看到的订阅不一样，还容易"丢数据"）。
    // 现在统一用 ApplicationContext，保证全 App 只有一个库。
    const appContext: common.Context = context.getApplicationContext();
    const rdb = await relationalStore.getRdbStore(appContext, config);
    // 关键：鸿蒙 SQLite 默认关闭外键约束，必须显式开启
    await rdb.executeSql('PRAGMA foreign_keys = ON;');
    // 关键：主应用 + 卡片进程同时访问，必须 WAL 模式
    await rdb.executeSql('PRAGMA journal_mode = WAL;');
    // 先建表：IF NOT EXISTS，首次安装会创建，已有库不受影响
    await DatabaseHelper.createTables(rdb);
    // 渐进式迁移：只加列，绝不删表，保证用户数据不丢
    const currentVersion: number = rdb.version;
    if (currentVersion === 0) {
      // 全新数据库
      rdb.version = DB_VERSION;
    } else if (currentVersion < DB_VERSION) {
      // 逐版本补列，保留已有数据
      if (currentVersion < 8) {
        await DatabaseHelper.addColumnIfMissing(rdb, 'subscriptions', 'syncToCalendar', 'INTEGER NOT NULL DEFAULT 0');
        await DatabaseHelper.addColumnIfMissing(rdb, 'subscriptions', 'calendarEventId', "TEXT NOT NULL DEFAULT ''");
      }
      if (currentVersion < 9) {
        // P1-3：最近删除（软删除）字段，老数据默认 0 = 未删除，不影响任何现有订阅
        await DatabaseHelper.addColumnIfMissing(rdb, 'subscriptions', 'deletedAt', 'INTEGER NOT NULL DEFAULT 0');
      }
      if (currentVersion < 10) {
        await DatabaseHelper.addColumnIfMissing(rdb, 'payments', 'pending', 'INTEGER NOT NULL DEFAULT 0');
        await DatabaseHelper.addColumnIfMissing(rdb, 'subscriptions', 'chargeStartDay', 'INTEGER NOT NULL DEFAULT 0');
      }
      rdb.version = DB_VERSION;
    }
    // currentVersion > DB_VERSION（用户装了旧版本）：不处理，保持数据可读
    DatabaseHelper.store = rdb;
    return rdb;
  }

  /** 检查列是否存在，不存在就 ALTER TABLE 加列（迁移专用，不删数据） */
  private static async addColumnIfMissing(rdb: relationalStore.RdbStore, table: string, column: string,
    ddl: string): Promise<void> {
    let exists = false;
    try {
      const rs = await rdb.querySql(`PRAGMA table_info(${table});`);
      while (rs.goToNextRow()) {
        if (rs.getString(rs.getColumnIndex('name')) === column) {
          exists = true;
          break;
        }
      }
      rs.close();
    } catch (error) {
      console.error('查询表结构失败:', JSON.stringify(error));
    }
    if (!exists) {
      try {
        await rdb.executeSql(`ALTER TABLE ${table} ADD COLUMN ${column} ${ddl};`);
      } catch (error) {
        console.error('加列失败:', JSON.stringify(error));
      }
    }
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
      'chargeStartDay INTEGER NOT NULL DEFAULT 0, ' +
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
      "calendarEventId TEXT NOT NULL DEFAULT '', " +
      // P1-3 最近删除：软删除时间戳（毫秒），0 = 未删除。30 天后自动清理由 App 启动时执行
      'deletedAt INTEGER NOT NULL DEFAULT 0' +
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
      'pending INTEGER NOT NULL DEFAULT 0, ' +
      'FOREIGN KEY (subscriptionId) REFERENCES subscriptions(id) ON DELETE CASCADE' +
      ');'
    );

    // 幂等兜底：同一订阅同一天只允许一条账单（并发写入时由数据库拦掉）
    // 老库里可能已有重复数据，先清重复再建索引，任何一步失败都不影响启动
    try {
      await rdb.executeSql('CREATE UNIQUE INDEX IF NOT EXISTS idx_payments_sub_day ON payments(subscriptionId, billingDay);');
    } catch (indexError) {
      console.error('账单唯一索引建失败，先清重复数据:', JSON.stringify(indexError));
      try {
        await rdb.executeSql('DELETE FROM payments WHERE id NOT IN (SELECT MIN(id) FROM payments GROUP BY subscriptionId, billingDay);');
        await rdb.executeSql('CREATE UNIQUE INDEX IF NOT EXISTS idx_payments_sub_day ON payments(subscriptionId, billingDay);');
      } catch (retryError) {
        console.error('清重复后仍未建成唯一索引（忽略，不影响使用）:', JSON.stringify(retryError));
      }
    }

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

  /**
   * 强制把 WAL 里的内容合并回主库文件（checkpoint）。
   *
   * 为什么必须有：华为 RDB 处于 WAL 模式时，新增/修改的数据先写在 subnook.db-wal，
   * 只有 checkpoint 之后才落到 subnook.db。进程被强杀（force-stop / 覆盖安装 / 系统回收）
   * 时 WAL 里的内容会被丢弃，表现为"用户刚录的数据不见了、回退到旧数据"。
   * 2026-11-24 08:28 就发生过一次：用户录入的 dsh ¥300 + 流云音乐 US$40 全丢。
   *
   * 调用时机：App 退到后台（onBackground）/ 销毁（onDestroy）。
   */
  static async checkpoint(context: common.Context): Promise<void> {
    try {
      const rdb = await DatabaseHelper.getStore(context);
      try {
        const rs = await rdb.querySql('PRAGMA wal_checkpoint(TRUNCATE);');
        rs.close();
      } catch (e) {
        // 部分版本 querySql 不接受 PRAGMA，退化用 executeSql
        await rdb.executeSql('PRAGMA wal_checkpoint(TRUNCATE);');
      }
    } catch (e) {
      // 落盘失败不影响功能，下次退到后台再试
    }
  }
}
