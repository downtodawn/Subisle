import router from '@ohos.router';
import { common } from '@kit.AbilityKit';
import { AppStore } from '../state/AppStore';
import { SubscriptionDao, SubscriptionItem } from '../data/dao/SubscriptionDao';
import { SummaryPeriod, SettingsManager, SortOrder } from '../data/SettingsManager';
import { SummaryHeader } from '../components/SummaryHeader';
import { SubscriptionCard } from '../components/SubscriptionCard';
import { RenewalProcessor } from '../domain/RenewalProcessor';
import { RenewalRuntime } from '../service/RenewalRuntime';

@Entry
@ComponentV2
struct Index {
  private store: AppStore = AppStore.getInstance();
  @Local period: SummaryPeriod = 'MONTH';
  @Local sortOrder: SortOrder = 'NEXT_DATE';
  private settings: SettingsManager | null = null;

  aboutToAppear(): void {
    const context = this.getUIContext().getHostContext() as common.UIAbilityContext;
    this.store.init(context);
    this.loadSort();
  }


  private async loadSort(): Promise<void> {
    this.settings = await SettingsManager.create(this.context());
    this.sortOrder = (await this.settings.get()).sort;
  }

  private sortTitle(): string {
    if (this.sortOrder === 'AMOUNT') return 'Amount';
    if (this.sortOrder === 'NAME') return 'Name';
    return 'Next due';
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

  private context(): common.UIAbilityContext {
    return this.getUIContext().getHostContext() as common.UIAbilityContext;
  }

  private openEdit(id: number): void {
    router.pushUrl({ url: 'pages/EditPage', params: { id: id } });
  }

  private async deleteItem(id: number): Promise<void> {
    await SubscriptionDao.deleteById(this.context(), id);
  }

  private async confirmPaid(id: number): Promise<void> {
    await new RenewalProcessor(new RenewalRuntime(this.context()), new RenewalRuntime(this.context())).confirmPaid(id);
    await this.store.reloadAll();
  }

  private async skipCurrent(id: number): Promise<void> {
    await new RenewalProcessor(new RenewalRuntime(this.context()), new RenewalRuntime(this.context())).skip(id);
    await this.store.reloadAll();
  }

  private async undoLatest(id: number): Promise<void> {
    const changed = await new RenewalProcessor(new RenewalRuntime(this.context()), new RenewalRuntime(this.context())).undoLatestPayment(id);
    if (!changed) return;
    await this.store.reloadAll();
  }

  private openTab(url: string): void {
    router.pushUrl({ url: url });
  }

  build() {
    Column({ space: 16 }) {
      Row() {
        Text('Subnook').fontSize(24).fontWeight(FontWeight.Bold).fontColor($r('app.color.text_primary')).maxLines(1).layoutWeight(1)
        Button('+ 添加').fontColor($r('app.color.text_on_accent')).backgroundColor($r('app.color.accent')).onClick(() => this.openEdit(0))
      }.width('100%')
      Row() { Text(`Sort: ${this.sortTitle()}  next`).fontColor($r('app.color.accent')).maxLines(1).onClick(() => this.cycleSort()); }.width('100%')
      SummaryHeader({ items: [...this.store.activeSubs, ...this.store.activeInstallments], period: this.period,
        onPeriodChange: (period: SummaryPeriod) => { this.period = period; } })
      if (!this.store.loaded) {
        Text('正在加载订阅…').fontColor($r('app.color.text_secondary')).maxLines(1)
      } else if (this.store.activeSubs.length === 0 && this.store.activeInstallments.length === 0) {
        Column({ space: 12 }) {
          Text('还没有订阅').fontSize(18).fontWeight(FontWeight.Medium).fontColor($r('app.color.text_primary')).maxLines(1)
          Text('添加订阅后，这里会显示扣款日期和周期支出。').fontSize(14).fontColor($r('app.color.text_secondary')).maxLines(1)
          Button('添加订阅').fontColor($r('app.color.text_on_accent')).backgroundColor($r('app.color.accent')).onClick(() => this.openEdit(0))
        }.width('100%').padding(28).backgroundColor($r('app.color.bg_card')).borderRadius(18)
      } else {
        List({ space: 10 }) {
          if (this.store.activeSubs.length > 0) {
            ListItem() { Text(`订阅中 (${this.store.activeSubs.length})`).fontSize(16).fontWeight(FontWeight.Bold).fontColor($r('app.color.text_primary')).maxLines(1) }
            ForEach(this.sortedItems(this.store.activeSubs), (item: SubscriptionItem) => {
              ListItem() { SubscriptionCard({ item: item, onOpen: (id: number) => this.openEdit(id), onDelete: (id: number) => this.deleteItem(id),
                onConfirmPaid: (id: number) => { this.confirmPaid(id); }, onSkip: (id: number) => { this.skipCurrent(id); }, onUndo: (id: number) => { this.undoLatest(id); } }) }
            }, (item: SubscriptionItem) => `${item.id}_${item.nextBillingDay}`)
          }
          if (this.store.activeInstallments.length > 0) {
            ListItem() { Text(`分期还款 (${this.store.activeInstallments.length})`).fontSize(16).fontWeight(FontWeight.Bold).fontColor($r('app.color.text_primary')).maxLines(1) }
            ForEach(this.sortedItems(this.store.activeInstallments), (item: SubscriptionItem) => {
              ListItem() { SubscriptionCard({ item: item, onOpen: (id: number) => this.openEdit(id), onDelete: (id: number) => this.deleteItem(id),
                onConfirmPaid: (id: number) => { this.confirmPaid(id); }, onSkip: (id: number) => { this.skipCurrent(id); }, onUndo: (id: number) => { this.undoLatest(id); } }) }
            }, (item: SubscriptionItem) => `${item.id}_${item.nextBillingDay}`)
          }
        }.width('100%').layoutWeight(1)
      }
      Row({ space: 4 }) {
        this.tabButton('首页', true, () => {});
        this.tabButton('统计', false, () => this.openTab('pages/StatsPage'));
        this.tabButton('日历', false, () => this.openTab('pages/CalendarPage'));
        this.tabButton('设置', false, () => this.openTab('pages/SettingsPage'));
      }.width('100%').padding({ top: 8, bottom: 4 }).backgroundColor($r('app.color.bg_card')).borderRadius(14)
    }
    .width('100%').height('100%').padding({ top: 40, bottom: 36, left: 18, right: 18 }).backgroundColor($r('app.color.bg_page')).expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM])
  }

  @Builder private tabButton(title: string, selected: boolean, action: () => void) {
    Text(title).fontColor(selected ? $r('app.color.accent') : $r('app.color.text_secondary')).fontSize(13).maxLines(1)
      .textAlign(TextAlign.Center).layoutWeight(1).padding(9).onClick(action);
  }
}
