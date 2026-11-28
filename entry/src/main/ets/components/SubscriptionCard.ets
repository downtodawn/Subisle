import { SubscriptionItem } from '../data/dao/SubscriptionDao';
import { Billing } from '../domain/Billing';
import { Installments } from '../domain/Installments';
import { LocalDateLite } from '../utils/LocalDateLite';
import { formatAmount } from '../data/Currencies';
import { promptAction } from '@kit.ArkUI';
import { resourceManager } from '@kit.LocalizationKit';
import { RatesManager } from '../data/RatesManager';
import { SubIcon } from './SubIcon';

@ComponentV2
export struct SubscriptionCard {
  @Param item: SubscriptionItem = new SubscriptionItem();
  /** 全局显示币种（P0-4/P0-8：外币订单要在金额下方标出折算后的大致金额） */
  @Param displayCurrency: string = 'CNY';
  @Param pendingToday: boolean = false;
  @Param pendingOnDay: boolean = false;
  @Param onOpen: (id: number) => void = (_id: number) => {};
  @Param onDelete: (id: number) => void = (_id: number) => {};
  @Param onConfirmPaid: (id: number) => void = (_id: number) => {};
  /** 自定义排序模式：操作行里显示 上移 / 下移 */
  @Param manualMode: boolean = false;
  @Param onMoveUp: (id: number) => void = (_id: number) => {};
  @Param onMoveDown: (id: number) => void = (_id: number) => {};
  @Local showActions: boolean = false;

  /** 是否深色模式（「待扣款」胶囊配色自适应） */
  private isDark(): boolean {
    try {
      const ctx = this.getUIContext().getHostContext();
      if (ctx !== null && ctx !== undefined) {
        return ctx.resourceManager.getConfigurationSync().colorMode === resourceManager.ColorMode.DARK;
      }
    } catch (error) { /* 读不到按浅色处理 */ }
    return false;
  }

  /** 外币且与显示币种不同时，折算成显示币种的大致金额文本；同币种返回空串 */
  private convertedText(): string {
    if (this.item.currency === this.displayCurrency) return '';
    const value = RatesManager.getInstance().current.convert(this.item.amount, this.item.currency, this.displayCurrency);
    if (!Number.isFinite(value) || value <= 0) return '';
    return `≈ ${formatAmount(value, this.displayCurrency)}`;
  }

  /** 分期卡片的进度行：分期 1/12 · 剩余 ¥1,100 */
  private installmentText(): string {
    if (!this.item.isInstallment) return '';
    const summary = Installments.summary(this.item);
    if (summary === null) return '';
    if (summary.finished) return `已还清（共 ${summary.total} 期）`;
    return `分期 ${summary.current}/${summary.total} 期 · 剩余 ${formatAmount(summary.remainingAmount, this.item.currency)}`;
  }

  build() {
    Column({ space: 8 }) {
      Row({ space: 12 }) {
        SubIcon({ name: this.item.name, value: this.item.iconValue, iconType: this.item.iconType, color: `#${(this.item.color >>> 0).toString(16).slice(-6)}` });
        Column({ space: 5 }) {
          Row({ space: 5 }) {
            Text(this.item.name).fontSize(16).fontWeight(FontWeight.Medium).fontColor($r('app.color.text_primary')).maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis }).layoutWeight(1);
            if (this.pendingToday || this.pendingOnDay) {
              Text('待扣款').fontSize(10)
                .fontColor(this.isDark() ? '#FBBF24' : '#D97706')
                .padding({ left: 6, right: 6, top: 3, bottom: 3 })
                .backgroundColor(this.isDark() ? '#2EEAB308' : '#18D97706')
                .border({ width: this.isDark() ? 0.5 : 0, color: this.isDark() ? '#80FBBF24' : '#00000000' })
                .borderRadius(8).maxLines(1);
            }
          }.width('100%');
          Row({ space: 4 }) {
            Text(`下次扣款 ${LocalDateLite.fromEpochDay(this.item.nextBillingDay).toIsoString()} ·`).fontSize(12).fontColor($r('app.color.text_secondary')).maxLines(1);
            Text(this.dueLabel()).fontSize(12).fontWeight(this.isLastDay() ? FontWeight.Medium : FontWeight.Normal)
              .fontColor(this.remainingColor()).maxLines(1);
          }
          if (this.installmentText().length > 0) {
            Text(this.installmentText()).fontSize(11).fontColor($r('app.color.accent')).maxLines(1)
              .textOverflow({ overflow: TextOverflow.Ellipsis });
          }
        }.layoutWeight(1).alignItems(HorizontalAlign.Start);
        Column({ space: 4 }) {
          Text(formatAmount(this.item.amount, this.item.currency)).fontSize(14).fontWeight(FontWeight.Bold).fontColor($r('app.color.text_primary')).maxLines(1);
          Text(Billing.cycleText(this.item)).fontSize(11).fontColor($r('app.color.text_secondary')).maxLines(1);
          Button('⋯').height(27).fontSize(16).fontColor($r('app.color.text_primary')).backgroundColor($r('app.color.bg_page')).onClick(() => { this.showActions = !this.showActions; });
        }.alignItems(HorizontalAlign.End);
      }.width('100%').padding(14).borderRadius(16).backgroundColor($r('app.color.card_solid'))
.clip(true)
.border({ width: 0.8, color: $r('app.color.glass_stroke') })
.shadow({ radius: 24, color: $r('app.color.glass_shadow'), offsetY: 8 }).onClick(() => this.onOpen(this.item.id));
      if (this.showActions) {
        Row({ space: 6 }) {
          // P0-3：删掉「跳过本期」「撤销付款」（用户看不懂且点了没反应），只保留 已付款 / 编辑 / 删除
          if (this.manualMode) {
            Button('↑ 上移').fontSize(11).fontColor($r('app.color.text_primary')).backgroundColor($r('app.color.bg_chip'))
              .onClick(() => { this.onMoveUp(this.item.id); });
            Button('↓ 下移').fontSize(11).fontColor($r('app.color.text_primary')).backgroundColor($r('app.color.bg_chip'))
              .onClick(() => { this.onMoveDown(this.item.id); });
          }
          if (!this.item.autoRenew) Button('已付款').fontSize(11).fontColor('#FFFFFF').backgroundColor('#4F46E5').onClick(() => { this.showActions = false; this.onConfirmPaid(this.item.id); });
          Button('编辑').fontSize(11).fontColor($r('app.color.text_primary')).backgroundColor($r('app.color.bg_chip')).onClick(() => { this.showActions = false; this.onOpen(this.item.id); });
          Button('删除').fontSize(11).fontColor($r('app.color.accent_danger')).backgroundColor($r('app.color.danger_bg')).onClick(() => {
            // P1-3：删除文案彩蛋（取消 / 确认各一句），确认后进「最近删除」
            AlertDialog.show({
              title: '删除订阅',
              message: '确定删除「' + this.item.name + '」吗？删除后会放到「最近删除」，30 天内可以恢复。',
              autoCancel: true,
              primaryButton: {
                value: '取消',
                action: () => { promptAction.showToast({ message: '就知道你是不小心点错的' }); }
              },
              secondaryButton: {
                value: '删除',
                fontColor: '#DC2626',
                action: () => {
                  this.showActions = false;
                  promptAction.showToast({ message: '虽然你删除了这份订单，但我会记在心里的' });
                  this.onDelete(this.item.id);
                }
              }
            });
          })
        }.width('100%');
      }
    }
  }
  /** 最后 1 天强提醒：文案改成「明天扣款 · 最后 1 天」 */
  private isLastDay(): boolean {
    return Billing.daysUntil(this.item) === 1;
  }
  private dueLabel(): string {
    const days = Billing.daysUntil(this.item);
    return days === 1 ? '明天扣款 · 最后 1 天' : Billing.dueText(days);
  }
  private remainingColor(): string {
    const days = Billing.daysUntil(this.item);
    if (days === 1) return this.isDark() ? '#F87171' : '#DC2626';
    if (days > 7) return '#10B981';
    if (days >= 3) return '#F59E0B';
    return '#EF4444';
  }
}
