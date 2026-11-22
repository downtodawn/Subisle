import { SubscriptionItem } from '../data/dao/SubscriptionDao';
import { Billing } from '../domain/Billing';
import { LocalDateLite } from '../utils/LocalDateLite';
import { SubIcon } from './SubIcon';

@ComponentV2
export struct SubscriptionCard {
  @Param item: SubscriptionItem = new SubscriptionItem();
  @Param onOpen: (id: number) => void = (_id: number) => {};
  @Param onDelete: (id: number) => void = (_id: number) => {};

  build() {
    Row({ space: 12 }) {
      SubIcon({ name: this.item.name, value: this.item.iconValue, color: `#${(this.item.color >>> 0).toString(16).slice(-6)}` })
      Column({ space: 5 }) {
        Text(this.item.name).fontSize(16).fontWeight(FontWeight.Medium).fontColor($r('app.color.text_primary')).maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
        Row({ space: 4 }) {
          Text(`下次扣款 ${LocalDateLite.fromEpochDay(this.item.nextBillingDay).toIsoString()} ·`)
            .fontSize(12).fontColor($r('app.color.text_secondary')).maxLines(1)
          Text(Billing.dueText(Billing.daysUntil(this.item)))
            .fontSize(12).fontColor(this.remainingColor()).maxLines(1)
        }
      }
      .layoutWeight(1).alignItems(HorizontalAlign.Start)
      Column({ space: 6 }) {
        Text(`${this.item.currency} ${this.item.amount.toFixed(2)}`).fontSize(14).fontWeight(FontWeight.Bold).fontColor($r('app.color.text_primary')).maxLines(1)
        Button('删除').height(26).fontSize(11).fontColor('#DC2626').backgroundColor('#FEE2E2').onClick(() => this.onDelete(this.item.id))
      }
      .alignItems(HorizontalAlign.End)
    }
    .width('100%').padding(14).backgroundColor($r('app.color.bg_card')).borderRadius(16)
    .onClick(() => this.onOpen(this.item.id))
  }

  private remainingColor(): string {
    const days = Billing.daysUntil(this.item);
    if (days > 7) return '#10B981';
    if (days >= 3) return '#F59E0B';
    return '#EF4444';
  }
}
