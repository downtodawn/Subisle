import { common } from '@kit.AbilityKit';
import { fileIo as fs, picker } from '@kit.CoreFileKit';
import { DatabaseHelper } from './DatabaseHelper';
import { SubscriptionDao, SubscriptionItem } from './dao/SubscriptionDao';
import { LocalDateLite } from '../utils/LocalDateLite';
import { ALL_CATEGORIES } from './Categories';

export class BackupPayload {
  version: number = 1;
  createdAt: number = Date.now();
  subscriptions: SubscriptionItem[] = [];
}

/** 将订阅数据导出为 JSON 文件，并支持从备份覆盖订阅列表。 */
export class BackupManager {
  private static readonly VALID_CATEGORIES: string[] = ALL_CATEGORIES;
  private static readonly VALID_PAY_METHODS: string[] = ['微信', '支付宝', '银行卡', 'Google Play', '余额抵扣', 'BALANCE', '其他'];
  static async export(context: common.UIAbilityContext): Promise<string> {
    const payload = new BackupPayload();
    payload.subscriptions = await SubscriptionDao.getAll(context);
    // 关键：@ObservedV2 类序列化时字段名会被加上 __ob_ 前缀（如 __ob_name）
    // 用字符串替换去掉前缀，保证导出格式是标准的 name/amount/...（兼容自己导入和安卓原版）
    const body = JSON.stringify(payload).replace(/__ob_/g, '');
    const path = `${context.filesDir}/subnook-backup-${Date.now()}.json`;
    const file = fs.openSync(path, fs.OpenMode.CREATE | fs.OpenMode.WRITE_ONLY);
    try { fs.writeSync(file.fd, body); } finally { fs.closeSync(file); }
    console.info(`备份文件：${path}`);
    return path;
  }

  static async import(context: common.UIAbilityContext, path: string): Promise<void> {
    // 用 readTextSync 读取，自动按 UTF-8 解码（原来用 String.fromCharCode 会把中文变成乱码）
    const raw = fs.readTextSync(path);
    const payload = JSON.parse(raw) as BackupPayload;
    if (payload.version !== 1 || !Array.isArray(payload.subscriptions)) throw new Error('备份文件格式不受支持');

    // 第一步：先完整校验并规范化所有条目（此时不碰数据库，校验失败不会丢数据）
    const normalized: SubscriptionItem[] = [];
    for (const rawItem of payload.subscriptions) {
      if (rawItem === null || rawItem === undefined) continue;
      const item = rawItem as SubscriptionItem;
      item.id = 0;
      // 名称兜底
      item.name = (item.name === undefined || item.name === null) ? '' : `${item.name}`.trim();
      if (item.name.length === 0) item.name = '未命名订阅';
      // 金额与周期兜底（防止除零）
      item.amount = Math.max(0, Number(item.amount) || 0);
      item.cycleCount = Math.max(1, Math.floor(Number(item.cycleCount) || 1));
      const unit = `${item.cycleUnit}`;
      item.cycleUnit = (unit === 'DAY' || unit === 'WEEK' || unit === 'MONTH' || unit === 'YEAR') ? unit : 'MONTH';
      // 币种兜底
      item.currency = (typeof item.currency === 'string' && item.currency.length > 0) ? item.currency : 'CNY';
      // 日期兜底
      item.nextBillingDay = Number.isFinite(item.nextBillingDay) ? item.nextBillingDay : LocalDateLite.today().toEpochDay();
      item.anchorDay = (Number.isFinite(item.anchorDay) && item.anchorDay > 0 && item.anchorDay <= 31) ? item.anchorDay : 1;
      // 分类/付款方式兜底：旧数据里已删除的选项统一映射到「其他」
      if (!BackupManager.VALID_CATEGORIES.includes(item.category)) item.category = '其他';
      if (!BackupManager.VALID_PAY_METHODS.includes(item.payMethod)) item.payMethod = '其他';
      // 换设备后系统日历里没有对应事件，重置同步状态避免脏数据
      item.syncToCalendar = false;
      item.calendarEventId = '';
      normalized.push(item);
    }
    if (normalized.length === 0) throw new Error('备份文件中没有有效的订阅数据');

    // 第二步：在事务中替换数据，失败自动回滚，避免中途失败把原数据删掉
    const store = await DatabaseHelper.getStore(context);
    store.beginTransaction();
    try {
      await store.executeSql('DELETE FROM subscriptions;');
      // 账单/充值记录也跟着清空：导入后由 BillSyncService 按新订阅重新生成，避免挂在不存在的订阅上
      await store.executeSql('DELETE FROM payments;');
      await store.executeSql('DELETE FROM topups;');
      for (const item of normalized) {
        await SubscriptionDao.insert(context, item);
      }
      store.commit();
    } catch (error) {
      store.rollBack();
      throw new Error(`导入失败，已回滚原数据：${JSON.stringify(error)}`);
    }
  }

  /** P2-1：导出到用户自己选的位置（DocumentViewPicker），解决了「文件写进沙箱用户拿不到」 */
  static async exportPicked(context: common.UIAbilityContext): Promise<string> {
    const payload = new BackupPayload();
    payload.subscriptions = await SubscriptionDao.getAll(context);
    const body = JSON.stringify(payload).replace(/__ob_/g, '');
    const documentPicker = new picker.DocumentViewPicker(context);
    const uris = await documentPicker.save({ newFileNames: [`subnook-backup-${BackupManager.stamp()}.json`] });
    if (uris.length === 0) return '';
    const file: fs.File = await fs.open(uris[0], fs.OpenMode.CREATE | fs.OpenMode.WRITE_ONLY | fs.OpenMode.TRUNC);
    try {
      await fs.write(file.fd, body);
    } finally {
      await fs.close(file);
    }
    return uris[0];
  }

  /** P2-1：从用户选的文件导入（先拷进沙箱再用原有校验+事务导入逻辑） */
  static async importPicked(context: common.UIAbilityContext): Promise<boolean> {
    const documentPicker = new picker.DocumentViewPicker(context);
    const uris = await documentPicker.select({ maxSelectNumber: 1 });
    if (uris.length === 0) return false;
    const tmp = `${context.filesDir}/import-${Date.now()}.json`;
    const src = fs.openSync(uris[0], fs.OpenMode.READ_ONLY);
    const dst = fs.openSync(tmp, fs.OpenMode.CREATE | fs.OpenMode.WRITE_ONLY | fs.OpenMode.TRUNC);
    try { fs.copyFileSync(src.fd, dst.fd); } finally { fs.closeSync(src); fs.closeSync(dst); }
    await BackupManager.import(context, tmp);
    return true;
  }

  private static stamp(): string {
    const d = new Date();
    const pad = (n: number): string => `${n}`.padStart(2, '0');
    return `${d.getFullYear()}${pad(d.getMonth() + 1)}${pad(d.getDate())}-${pad(d.getHours())}${pad(d.getMinutes())}`;
  }
}
