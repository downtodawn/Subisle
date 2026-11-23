import router from '@ohos.router';
import { common } from '@kit.AbilityKit';
import { CalendarSyncService } from '../service/CalendarSyncService';
import { AppStore } from '../state/AppStore';
import { SubscriptionDao, SubscriptionItem } from '../data/dao/SubscriptionDao';
import { SummaryPeriod, SettingsManager, SortOrder } from '../data/SettingsManager';
import { SummaryHeader } from '../components/SummaryHeader';
import { SubscriptionCard } from '../components/SubscriptionCard';
import { RenewalProcessor } from '../domain/RenewalProcessor';
import { RenewalRuntime } from '../service/RenewalRuntime';
import { StatsPage } from './StatsPage';
import { SettingsPage } from './SettingsPage';

interface CategoryRouteParams {
  category?: string;
}

@Entry
@ComponentV2
struct Index {
  private store: AppStore = AppStore.getInstance();
  @Local period: SummaryPeriod = 'MONTH';
  @Local sortOrder: SortOrder = 'NEXT_DATE';
  @Local filter: string = '全部';
  @Local categoryFilter: string = '';
  private settings: SettingsManager | null = null;
  @Local currentTab: number = 0;
  private tabsController: TabsController = new TabsController();

  aboutToAppear(): void {
    const params = router.getParams() as CategoryRouteParams;
    if (params !== undefined && params.category !== undefined) this.categoryFilter = params.category;
    const context = this.getUIContext().getHostContext() as common.UIAbilityContext;
    this.store.init(context);
    this.loadSort();
  }
  @Monitor('store.pendingCategory')
  onPendingCategory(): void {
    if (this.store.pendingCategory !== '') {
      this.categoryFilter = this.store.pendingCategory;
      this.store.pendingCategory = '';
    }
  }
  onPageShow(): void {
    // 从编辑页/其他页面返回时，重新加载数据（修复新增订阅后首页指标仍为 0 的问题）
    this.store.reloadAll().catch((error: BusinessError) => {
      console.error('reload failed:', JSON.stringify(error));
    });
  }
  private async loadSort(): Promise<void> {
    this.settings = await SettingsManager.create(this.context());
    this.sortOrder = (await this.settings.get()).sort;
  }
  private async cycleSort(): Promise<void> {
    const next: SortOrder = this.sortOrder === 'NEXT_DATE' ? 'AMOUNT' : (this.sortOrder === 'AMOUNT' ? 'NAME' : 'NEXT_DATE');
    this.sortOrder = next;
    if (this.settings !== null) await this.settings.setSort(next, next !== 'AMOUNT');
  }
  private sortedItems(items: SubscriptionItem[]): SubscriptionItem[] {
    const result = [...items];
    result.sort((a: SubscriptionItem, b: SubscriptionItem) => {
      if (this.sortOrder === 'AMOUNT') return b.amount - a.amount;
      if (this.sortOrder === 'NAME') return a.name < b.name ? -1 : (a.name > b.name ? 1 : 0);
      return a.nextBillingDay - b.nextBillingDay;
    });
    return result;
  }
  private visibleItems(): SubscriptionItem[] {
    const all = [...this.store.activeSubs, ...this.store.activeInstallments];
    if (this.categoryFilter !== '') return all.filter((item: SubscriptionItem) => item.category === this.categoryFilter);
    if (this.filter === '自动') return all.filter((item: SubscriptionItem) => item.autoRenew);
    if (this.filter === '手动') return all.filter((item: SubscriptionItem) => !item.autoRenew);
    return all;
  }
  private context(): common.UIAbilityContext { return this.getUIContext().getHostContext() as common.UIAbilityContext; }
  private openEdit(id: number): void { router.pushUrl({ url: 'pages/EditPage', params: { id: id } }); }
  private async deleteItem(id: number): Promise<void> {
    const item = await SubscriptionDao.get(this.context(), id);
    if (item !== null && item.calendarEventId.length > 0) {
      try { await CalendarSyncService.removeBillEvent(this.context(), item.calendarEventId); }
      catch (calendarError) { console.error('删除系统日历事件失败:', JSON.stringify(calendarError)); }
    }
    await SubscriptionDao.deleteById(this.context(), id);
  }
  private async confirmPaid(id: number): Promise<void> {
    await new RenewalProcessor(new RenewalRuntime(this.context()), new RenewalRuntime(this.context())).confirmPaid(id); await this.store.reloadAll();
  }
  private async skipCurrent(id: number): Promise<void> {
    await new RenewalProcessor(new RenewalRuntime(this.context()), new RenewalRuntime(this.context())).skip(id); await this.store.reloadAll();
  }
  private async undoLatest(id: number): Promise<void> {
    const changed = await new RenewalProcessor(new RenewalRuntime(this.context()), new RenewalRuntime(this.context())).undoLatestPayment(id);
    if (changed) await this.store.reloadAll();
  }
  private openTab(url: string): void { router.pushUrl({ url: url }); }
  private switchTab(index: number): void { this.store.navTab = index; this.tabsController.changeIndex(index); }
  build() {
    Stack({ alignContent: Alignment.Bottom }) {
    Tabs({ index: this.store.navTab, controller: this.tabsController }) {
      TabContent() {
      Scroll() {
        Column({ space: 14 }) {
          Row() {
            Text('我的订阅').fontSize(24).fontWeight(FontWeight.Bold).fontColor($r('app.color.text_primary')).layoutWeight(1).maxLines(1);
            Button('+').width(42).height(42).fontSize(25).fontColor('#FFFFFF').backgroundColor('#4F46E5').borderRadius(21)
              .shadow({ radius: 10, color: '#4F46E5', offsetY: 4 }).onClick(() => this.openEdit(0));
          }.width('100%')
          SummaryHeader({ items: [...this.store.activeSubs, ...this.store.activeInstallments], period: this.period, currency: this.store.displayCurrency,
            onPeriodChange: (period: SummaryPeriod) => { this.period = period; },
            onCurrencyChange: (currency: string) => { this.store.displayCurrency = currency; },
            onStats: () => this.switchTab(1) })
          Row({ space: 8 }) {
            ForEach(['全部', '自动', '手动'], (name: string) => {
              Text(name).fontSize(13).fontColor(this.filter === name ? $r('app.color.text_on_accent') : $r('app.color.text_secondary'))
                .backgroundColor(this.filter === name ? $r('app.color.accent') : $r('app.color.bg_card')).borderRadius(18)
                .padding({ left: 15, right: 15, top: 8, bottom: 8 }).onClick(() => { this.filter = name; });
            }, (name: string) => name);
            if (this.categoryFilter !== '') {
              Text(`✕ 分类:${this.categoryFilter}`).fontSize(12).fontColor('#FFFFFF').backgroundColor('#0F9D8A')
                .borderRadius(18).padding({ left: 12, right: 12, top: 8, bottom: 8 })
                .onClick(() => { this.categoryFilter = ''; });
            }
            Text('排序').fontSize(12).fontColor($r('app.color.text_secondary')).layoutWeight(1).textAlign(TextAlign.End).onClick(() => this.cycleSort());
          }.width('100%')
          if (!this.store.loaded) {
            Text('正在加载订阅…').fontColor('#6B7280').maxLines(1);
          } else if (this.visibleItems().length === 0) {
            Column({ space: 10 }) {
              Text(this.categoryFilter !== '' ? `没有${this.categoryFilter}分类的订阅` : (this.filter === '全部' ? '还没有订阅' : `没有${this.filter}订阅`)).fontSize(18).fontWeight(FontWeight.Medium).fontColor($r('app.color.text_primary')).maxLines(1);
              Text('添加订阅后，这里会显示扣款日期和周期支出。').fontSize(13).fontColor($r('app.color.text_secondary')).maxLines(2);
              Button('添加订阅').fontColor('#FFFFFF').backgroundColor('#4F46E5').onClick(() => this.openEdit(0));
            }.width('100%').padding(22).backgroundColor($r('app.color.bg_card')).borderRadius(18).alignItems(HorizontalAlign.Start);
          } else {
            ForEach(this.sortedItems(this.visibleItems()), (item: SubscriptionItem) => {
              SubscriptionCard({ item: item, onOpen: (id: number) => this.openEdit(id), onDelete: (id: number) => this.deleteItem(id),
                onConfirmPaid: (id: number) => { this.confirmPaid(id); }, onSkip: (id: number) => { this.skipCurrent(id); }, onUndo: (id: number) => { this.undoLatest(id); } });
            }, (item: SubscriptionItem) => `${item.id}_${item.nextBillingDay}`);
          }
          Blank().height(74);
        }.width('100%').constraintSize({ maxWidth: 1000 }).margin({ left: 'auto', right: 'auto' }).padding({ top: 40, left: 18, right: 18, bottom: 100 }).backgroundColor($r('app.color.bg_page'));
      }.width('100%').height('100%').expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM]);
      }
      TabContent() {
        StatsPage()
      }
      TabContent() {
        SettingsPage()
      }
    }.barHeight(0).width('100%').height('100%').onChange((index: number) => { this.store.navTab = index; })
      Row({ space: 6 }) {
        ForEach(['首页', '统计', '设置'], (name: string, index: number) => {
          Text(name).fontSize(13).fontColor(this.store.navTab === index ? '#FFFFFF' : '#6B7280').textAlign(TextAlign.Center)
            .layoutWeight(1).height(42).borderRadius(22).backgroundColor(this.store.navTab === index ? '#4F46E5' : '#00FFFFFF')
            .padding({ top: 12 }).onClick(() => this.switchTab(index));
        }, (name: string) => name);
      }.width(240).height(56).padding(5).backgroundColor('#D9FFFFFF').backgroundBlurStyle(BlurStyle.Thick).borderRadius(28)
        .shadow({ radius: 16, color: '#1F2937', offsetY: 5 }).margin({ bottom: 16 }).alignSelf(ItemAlign.Center);
    }.width('100%').height('100%').backgroundColor($r('app.color.bg_page')).expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM]);
  }

  @Builder private tabButton(title: string, selected: boolean, action: () => void) {
    Text(title).fontSize(13).fontColor(selected ? '#FFFFFF' : '#6B7280').textAlign(TextAlign.Center)
      .layoutWeight(1).height(42).borderRadius(22).backgroundColor(selected ? '#4F46E5' : '#00FFFFFF')
      .padding({ top: 12 }).onClick(action);
  }
}


