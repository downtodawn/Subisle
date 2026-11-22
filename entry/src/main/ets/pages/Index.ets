import router from '@ohos.router';
import { common } from '@kit.AbilityKit';
import { AppStore } from '../state/AppStore';
import { SubscriptionDao, SubscriptionItem } from '../data/dao/SubscriptionDao';
import { SummaryPeriod } from '../data/SettingsManager';
import { SummaryHeader } from '../components/SummaryHeader';
import { SubscriptionCard } from '../components/SubscriptionCard';

@Entry
@ComponentV2
struct Index {
  private store: AppStore = AppStore.getInstance();
  @Local period: SummaryPeriod = 'MONTH';

  aboutToAppear(): void {
    const context = this.getUIContext().getHostContext() as common.UIAbilityContext;
    this.store.init(context);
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

  build() {
    Column({ space: 16 }) {
      Row() {
        Text('Subnook').fontSize(24).fontWeight(FontWeight.Bold).fontColor('#111827').maxLines(1).layoutWeight(1)
        Button('+ 添加').fontColor('#FFFFFF').backgroundColor('#0F766E').onClick(() => this.openEdit(0))
      }.width('100%')
      SummaryHeader({ items: [...this.store.activeSubs, ...this.store.activeInstallments], period: this.period,
        onPeriodChange: (period: SummaryPeriod) => { this.period = period; } })
      if (!this.store.loaded) {
        Text('正在加载订阅…').fontColor('#6B7280').maxLines(1)
      } else if (this.store.activeSubs.length === 0 && this.store.activeInstallments.length === 0) {
        Column({ space: 12 }) {
          Text('还没有订阅').fontSize(18).fontWeight(FontWeight.Medium).fontColor('#374151').maxLines(1)
          Text('添加订阅后，这里会显示扣款日期和周期支出。').fontSize(14).fontColor('#6B7280').maxLines(1)
          Button('添加订阅').fontColor('#FFFFFF').backgroundColor('#0F766E').onClick(() => this.openEdit(0))
        }.width('100%').padding(28).backgroundColor('#FFFFFF').borderRadius(18)
      } else {
        List({ space: 10 }) {
          if (this.store.activeSubs.length > 0) {
            ListItem() { Text(`订阅中 (${this.store.activeSubs.length})`).fontSize(16).fontWeight(FontWeight.Bold).fontColor('#111827').maxLines(1) }
            ForEach(this.store.activeSubs, (item: SubscriptionItem) => {
              ListItem() { SubscriptionCard({ item: item, onOpen: (id: number) => this.openEdit(id), onDelete: (id: number) => this.deleteItem(id) }) }
            }, (item: SubscriptionItem) => `${item.id}_${item.nextBillingDay}`)
          }
          if (this.store.activeInstallments.length > 0) {
            ListItem() { Text(`分期还款 (${this.store.activeInstallments.length})`).fontSize(16).fontWeight(FontWeight.Bold).fontColor('#111827').maxLines(1) }
            ForEach(this.store.activeInstallments, (item: SubscriptionItem) => {
              ListItem() { SubscriptionCard({ item: item, onOpen: (id: number) => this.openEdit(id), onDelete: (id: number) => this.deleteItem(id) }) }
            }, (item: SubscriptionItem) => `${item.id}_${item.nextBillingDay}`)
          }
        }.width('100%').layoutWeight(1)
      }
    }
    .width('100%').height('100%').padding(18).backgroundColor('#F3F4F6')
  }
}
