import { SubscriptionItem } from '../data/dao/SubscriptionDao';
import { Billing } from '../domain/Billing';
import { LocalDateLite } from '../utils/LocalDateLite';
import { formatAmount } from '../data/Currencies';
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
        SubIcon({ name: this.item.name, value: this.item.iconValue, color: `#${(this.item.color >>> 0).toString(16).slice(-6)}` });
        Column({ space: 5 }) {
          Text(this.item.name).fontSize(16).fontWeight(FontWeight.Medium).fontColor($r('app.color.text_primary')).maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis });
          Row({ space: 4 }) {
            Text(`下次扣款 ${LocalDateLite.fromEpochDay(this.item.nextBillingDay).toIsoString()} ·`).fontSize(12).fontColor($r('app.color.text_secondary')).maxLines(1);
            Text(Billing.dueText(Billing.daysUntil(this.item))).fontSize(12).fontColor(this.remainingColor()).maxLines(1);
          }
        }.layoutWeight(1).alignItems(HorizontalAlign.Start);
        Column({ space: 4 }) {
          Text(formatAmount(this.item.amount, this.item.currency)).fontSize(14).fontWeight(FontWeight.Bold).fontColor($r('app.color.text_primary')).maxLines(1);
          Text(Billing.cycleText(this.item)).fontSize(11).fontColor($r('app.color.text_secondary')).maxLines(1);
          Button('⋯').height(27).fontSize(16).fontColor($r('app.color.text_primary')).backgroundColor($r('app.color.bg_page')).onClick(() => { this.showActions = !this.showActions; });
        }.alignItems(HorizontalAlign.End);
      }.width('100%').padding(14).backgroundColor($r('app.color.bg_card')).borderRadius(16).onClick(() => this.onOpen(this.item.id));
      if (this.showActions) {
        Row({ space: 6 }) {
          if (!this.item.autoRenew) Button('已付款').fontSize(11).fontColor('#FFFFFF').backgroundColor('#4F46E5').onClick(() => { this.showActions = false; this.onConfirmPaid(this.item.id); });
          Button('跳过本期').fontSize(11).fontColor($r('app.color.text_primary')).backgroundColor($r('app.color.bg_page')).onClick(() => { this.showActions = false; this.onSkip(this.item.id); });
          Button('撤销付款').fontSize(11).fontColor($r('app.color.text_primary')).backgroundColor($r('app.color.bg_page')).onClick(() => { this.showActions = false; this.onUndo(this.item.id); });
          Button('删除').fontSize(11).fontColor($r('app.color.accent_danger')).backgroundColor($r('app.color.danger_bg')).onClick(() => {
            AlertDialog.show({
              title: '删除订阅',
              message: '确定删除「' + this.item.name + '」吗？此操作不可恢复。',
              autoCancel: true,
              primaryButton: { value: '取消', action: () => {} },
              secondaryButton: { value: '删除', fontColor: '#DC2626', action: () => { this.showActions = false; this.onDelete(this.item.id); } }
            });
          })
        }.width('100%');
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
