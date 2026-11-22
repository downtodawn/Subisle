import { common } from '@kit.AbilityKit';
import { AppStore } from '../state/AppStore';
import { SubscriptionDao, SubscriptionItem } from '../data/dao/SubscriptionDao';
import { LocalDateLite } from '../utils/LocalDateLite';

@Entry
@ComponentV2
struct Index {
  private store: AppStore = AppStore.getInstance();

  aboutToAppear(): void {
    const context = this.getUIContext().getHostContext() as common.UIAbilityContext;
    this.store.init(context);
  }

  private async addMockSubscription(): Promise<void> {
    const context = this.getUIContext().getHostContext() as common.UIAbilityContext;
    const today = LocalDateLite.today();
    const nextBilling = today.plusMonthsWithAnchor(1, today.day);

    const item = new SubscriptionItem();
    item.name = `iCloud+ 200GB #${this.store.subs.length + 1}`;
    item.amount = 21.0;
    item.currency = 'CNY';
    item.cycleCount = 1;
    item.cycleUnit = 'MONTH';
    item.anchorDay = today.day;
    item.nextBillingDay = nextBilling.toEpochDay();
    item.createdAt = Date.now();
    item.active = true;
    item.kind = 'SUBSCRIPTION';

    await SubscriptionDao.insert(context, item);
  }

  private async deleteSubscription(id: number): Promise<void> {
    const context = this.getUIContext().getHostContext() as common.UIAbilityContext;
    await SubscriptionDao.deleteById(context, id);
  }

  build() {
    Column({ space: 12 }) {
      Row() {
        Column({ space: 4 }) {
          Text('Subnook 架构验证版')
            .fontSize(20)
            .fontWeight(FontWeight.Bold)
            .fontColor('#111827')
          Text(`预估月支出：¥${this.store.simpleMonthlyEstimate.toFixed(2)}（活跃 ${this.store.activeSubs.length} 项）`)
            .fontSize(14)
            .fontColor('#666666')
        }
        .alignItems(HorizontalAlign.Start)

        Blank()

        Button('+ 测试订阅')
          .height(36)
          .onClick(() => {
            this.addMockSubscription();
          })
      }
      .width('100%')
      .padding({ left: 16, right: 16, top: 16 })

      if (!this.store.loaded) {
        Text('加载数据库中...')
          .margin({ top: 40 })
          .fontColor('#999999')
      } else if (this.store.activeSubs.length === 0) {
        Text('暂无订阅，点击右上角添加测试数据')
          .margin({ top: 40 })
          .fontColor('#999999')
      } else {
        List({ space: 10 }) {
          ForEach(
            this.store.activeSubs,
            (item: SubscriptionItem) => {
              ListItem() {
                Row() {
                  Column({ space: 4 }) {
                    Text(item.name)
                      .fontSize(16)
                      .fontWeight(FontWeight.Medium)
                      .fontColor('#111827')
                      .maxLines(1)
                      .textOverflow({ overflow: TextOverflow.Ellipsis })
                    Text(`下次扣款：${LocalDateLite.fromEpochDay(item.nextBillingDay).toIsoString()}`)
                      .fontSize(12)
                      .fontColor('#888888')
                      .maxLines(1)
                  }
                  .layoutWeight(1)
                  .alignItems(HorizontalAlign.Start)

                  Text(`¥${item.amount.toFixed(2)}`)
                    .fontSize(16)
                    .fontWeight(FontWeight.Bold)
                    .fontColor('#111827')
                    .margin({ left: 8, right: 8 })

                  Button('删除')
                    .type(ButtonType.Normal)
                    .backgroundColor('#FEE2E2')
                    .fontColor('#DC2626')
                    .borderRadius(6)
                    .height(28)
                    .fontSize(12)
                    .onClick(() => {
                      this.deleteSubscription(item.id);
                    })
                }
                .width('100%')
                .padding(14)
                .backgroundColor('#FFFFFF')
                .borderRadius(12)
              }
            },
            (item: SubscriptionItem) => `${item.id}_${item.nextBillingDay}_${item.amount}`
          )
        }
        .width('100%')
        .layoutWeight(1)
        .padding({ left: 16, right: 16, bottom: 16 })
      }
    }
    .width('100%')
    .height('100%')
    .backgroundColor('#F3F4F6')
  }
}
