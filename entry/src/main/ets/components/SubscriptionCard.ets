import { SubscriptionItem } from '../data/dao/SubscriptionDao';
import { Billing } from '../domain/Billing';
import { LocalDateLite } from '../utils/LocalDateLite';
import { SubIcon } from './SubIcon';

@ComponentV2
export struct SubscriptionCard {
  @Param item: SubscriptionItem = new SubscriptionItem();
  @Param onOpen: (id: number) => void = (_id: number) => {};
  @Param onDelete: (id: number) => void = (_id: number) => {};
  @Param onConfirmPaid: (id: number) => void = (_id: number) => {};
  @Param onSkip: (id: number) => void = (_id: number) => {};
  @Param onUndo: (id: number) => void = (_id: number) => {};
  @Local showActions: boolean = false;

  build() {
    Column({ space: 8 }) {
    Row({ space: 12 }) {
      SubIcon({ name: this.item.name, value: this.item.iconValue, color: `#${(this.item.color >>> 0).toString(16).slice(-6)}` })
      Column({ space: 5 }) {
        Text(this.item.name).fontSize(16).fontWeight(FontWeight.Medium).fontColor($r('app.color.text_primary')).maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
        Row({ space: 4 }) {
          Text(`涓嬫鎵ｆ ${LocalDateLite.fromEpochDay(this.item.nextBillingDay).toIsoString()} ·`)
            .fontSize(12).fontColor($r('app.color.text_secondary')).maxLines(1)
          Text(Billing.dueText(Billing.daysUntil(this.item)))
            .fontSize(12).fontColor(this.remainingColor()).maxLines(1)
        }
      }
      .layoutWeight(1).alignItems(HorizontalAlign.Start)
      Column({ space: 6 }) {
        Text(`${this.item.currency} ${this.item.amount.toFixed(2)}`).fontSize(14).fontWeight(FontWeight.Bold).fontColor($r('app.color.text_primary')).maxLines(1)
        Button('⋯').height(28).fontSize(16).fontColor($r('app.color.text_primary')).backgroundColor($r('app.color.bg_page')).onClick(() => { this.showActions = !this.showActions; })
      }
      .alignItems(HorizontalAlign.End)
    }
    .width('100%').padding(14).backgroundColor($r('app.color.bg_card')).borderRadius(16)
    .onClick(() => this.onOpen(this.item.id))
    if (this.showActions) {
      Row({ space: 6 }) {
        if (!this.item.autoRenew) {
          Button('已付款').fontSize(11).fontColor($r('app.color.text_on_accent')).backgroundColor($r('app.color.accent'))
            .onClick(() => { this.showActions = false; this.onConfirmPaid(this.item.id); })
        }
        Button('跳过本期').fontSize(11).fontColor($r('app.color.text_primary')).backgroundColor($r('app.color.bg_page'))
          .onClick(() => { this.showActions = false; this.onSkip(this.item.id); })
        Button('撤销付款').fontSize(11).fontColor($r('app.color.text_primary')).backgroundColor($r('app.color.bg_page'))
          .onClick(() => { this.showActions = false; this.onUndo(this.item.id); })
        Button('删除').fontSize(11).fontColor($r('app.color.accent_danger')).backgroundColor($r('app.color.danger_bg'))
          .onClick(() => { this.showActions = false; this.onDelete(this.item.id); })
      }.width('100%')
    }
    }
  }

  private remainingColor(): string {
    const days = Billing.daysUntil(this.item);
    if (days > 7) return '#10B981';
    if (days >= 3) return '#F59E0B';
    return '#EF4444';
  }
}
