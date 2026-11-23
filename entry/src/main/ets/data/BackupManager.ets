import { common } from '@kit.AbilityKit';
import fs from '@ohos.file.fs';
import { DatabaseHelper } from './DatabaseHelper';
import { SubscriptionDao, SubscriptionItem } from './dao/SubscriptionDao';

export class BackupPayload {
  version: number = 1;
  createdAt: number = Date.now();
  subscriptions: SubscriptionItem[] = [];
}

/** 将订阅数据导出为 JSON 文件，并支持从备份覆盖订阅列表。 */
export class BackupManager {
  private static readonly VALID_CATEGORIES: string[] = ['AI', '音乐', '影视', '云存储', '购物', '社交', '游戏', '学习', '旅游/出行', '梯子', '其他'];
  private static readonly VALID_PAY_METHODS: string[] = ['微信', '支付宝', '银行卡', 'Google Play', '其他'];
  static async export(context: common.UIAbilityContext): Promise<string> {
    const payload = new BackupPayload();
    payload.subscriptions = await SubscriptionDao.getAll(context);
    const path = `${context.filesDir}/subnook-backup-${Date.now()}.json`;
    const file = fs.openSync(path, fs.OpenMode.CREATE | fs.OpenMode.WRITE_ONLY);
    try { fs.writeSync(file.fd, JSON.stringify(payload)); } finally { fs.closeSync(file); }
    console.info(`备份文件：${path}`);
    return path;
  }

  static async import(context: common.UIAbilityContext, path: string): Promise<void> {
    const file = fs.openSync(path, fs.OpenMode.READ_ONLY);
    let raw = '';
    try {
      const stat = fs.statSync(path);
      const buffer = new ArrayBuffer(stat.size);
      fs.readSync(file.fd, buffer);
      raw = String.fromCharCode(...new Uint8Array(buffer));
    } finally { fs.closeSync(file); }
    const payload = JSON.parse(raw) as BackupPayload;
    if (payload.version !== 1 || !Array.isArray(payload.subscriptions)) throw new Error('备份文件格式不受支持');
    const store = await DatabaseHelper.getStore(context);
    await store.executeSql('DELETE FROM subscriptions;');
    for (const item of payload.subscriptions) {
      item.id = 0;
      if (!BackupManager.VALID_CATEGORIES.includes(item.category)) item.category = '其他';
      if (!BackupManager.VALID_PAY_METHODS.includes(item.payMethod)) item.payMethod = '其他';
      await SubscriptionDao.insert(context, item);
    }
  }
}
