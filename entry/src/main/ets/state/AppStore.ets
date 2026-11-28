import { AppStorageV2 } from '@kit.ArkUI';
import { common } from '@kit.AbilityKit';
import { DatabaseHelper, TableName } from '../data/DatabaseHelper';
import { SubscriptionDao, SubscriptionItem } from '../data/dao/SubscriptionDao';
import { BillSyncService } from '../service/BillSyncService';

/**
 * 全局单一状态树（状态管理 V2）
 * 原始数据用 @Trace 标记，派生数据用 get 计算属性
 */
@ObservedV2
export class AppStore {
  @Trace subs: SubscriptionItem[] = [];
  @Trace displayCurrency: string = 'CNY';
  @Trace loaded: boolean = false;
  /** 当前底部 tab：0=首页 1=统计 2=设置 */
  @Trace navTab: number = 0;
  /** 从统计页点分类图例时，暂存要筛选的分类（首页消费后清空） */
  @Trace pendingCategory: string = '';
  @Trace filterDay: number = 0;
  /** 极简模式（纯黑无光晕），用于滚动性能对照 */
  @Trace simpleMode: boolean = false;
  /** 每次数据重载自增，供页面 @Monitor 监听「数据变了」（数组替换但长度不变也能触发） */
  @Trace reloadTick: number = 0;

  private appContext: common.Context | null = null;
  private reloadTimer: number = -1;
  private isSubscribed: boolean = false;
  private syncing: boolean = false;

  static getInstance(): AppStore {
    const store = AppStorageV2.connect(AppStore, 'GlobalAppStore', () => new AppStore());
    return store!;
  }

  get activeSubs(): SubscriptionItem[] {
    return this.subs.filter((s: SubscriptionItem) => s.active && !s.isInstallment && s.deletedAt === 0);
  }

  get activeInstallments(): SubscriptionItem[] {
    return this.subs.filter((s: SubscriptionItem) => s.active && s.isInstallment && s.deletedAt === 0);
  }

  /** 简易月度估算（阶段 1 用，阶段 2 会换成 Billing.ets 的精确计算） */
  get simpleMonthlyEstimate(): number {
    let sum: number = 0;
    for (const s of this.activeSubs) {
      if (s.cycleCount <= 0) {
        continue;
      }
      if (s.cycleUnit === 'MONTH') {
        sum += s.amount / s.cycleCount;
      } else if (s.cycleUnit === 'YEAR') {
        sum += s.amount / (12 * s.cycleCount);
      } else if (s.cycleUnit === 'WEEK') {
        sum += (s.amount * 4.333) / s.cycleCount;
      } else if (s.cycleUnit === 'DAY') {
        sum += (s.amount * 30) / s.cycleCount;
      }
    }
    return sum;
  }

  async init(context: common.Context): Promise<void> {
    this.appContext = context.getApplicationContext();
    await DatabaseHelper.getStore(this.appContext);

    if (!this.isSubscribed) {
      DatabaseHelper.subscribe((_table: TableName) => {
        this.scheduleReload();
      });
      this.isSubscribed = true;
    }
    await this.reloadAll();
  }

  getContext(): common.Context | null {
    return this.appContext;
  }

  private scheduleReload(): void {
    if (this.reloadTimer !== -1) {
      clearTimeout(this.reloadTimer);
    }
    // 250ms 防抖，避免批量写入时重复查询
    this.reloadTimer = setTimeout(() => {
      this.reloadAll();
    }, 250);
  }

  async reloadAll(): Promise<void> {
    if (this.appContext === null) {
      return;
    }
    // 先补写「到期但还没入账」的实际账单，再读订阅（避免统计页日历没数据）
    if (!this.syncing) {
      this.syncing = true;
      try { await BillSyncService.syncAll(this.appContext); }
      catch (error) { console.error('账单同步失败:', JSON.stringify(error)); }
      finally { this.syncing = false; }
    }
    const latest = await SubscriptionDao.getAll(this.appContext);
    this.subs = latest;
    this.loaded = true;
    this.reloadTick = this.reloadTick + 1;
  }
}
