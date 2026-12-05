import { SummaryPeriod } from '../data/SettingsManager';
import { SubscriptionItem } from '../data/dao/SubscriptionDao';
import { Billing } from '../domain/Billing';
import { RateTable, RatesManager } from '../data/RatesManager';
import { LocalDateLite } from '../utils/LocalDateLite';
import { CURRENCIES, CurrencyInfo, currencyName, formatAmount } from '../data/Currencies';

@ComponentV2
export struct SummaryHeader {
  @Param items: SubscriptionItem[] = [];
  @Param period: SummaryPeriod = 'MONTH';
  @Param currency: string = 'CNY';
  @Param onPeriodChange: (period: SummaryPeriod) => void = (_period: SummaryPeriod) => {};
  @Param onCurrencyChange: (currency: string) => void = (_currency: string) => {};
  @Param onStats: () => void = () => {};
  @Local currencyOpen: boolean = false;
  /** 币种按钮按压态：按下时按钮周围有一圈微弱蓝光（pointLight 不被本机 SDK 支持，用径向渐变模拟） */
  @Local currencyPressed: boolean = false;

  private rates(): RateTable {
    return RatesManager.getInstance().current;
  }
  private total(): number {
    const rates = this.rates();
    return this.items.reduce((sum: number, item: SubscriptionItem) => sum + this.convertToBase(Billing.periodCost(item, this.period), item.currency), 0);
  }
  /** 统一折算到当前主币种（设置页汇率） */
  private convertToBase(amount: number, currency: string): number {
    return this.rates().convert(amount, currency, this.currency);
  }
  private monthly(item: SubscriptionItem): number {
    return this.convertToBase(Billing.periodCost(item, 'MONTH'), item.currency);
  }
  private ranked(): SubscriptionItem[] {
    const rows = [...this.items]; rows.sort((a: SubscriptionItem, b: SubscriptionItem) => this.monthly(b) - this.monthly(a)); return rows.slice(0, 3);
  }
  private roundedPercents(): number[] {
    const ranked = this.ranked();
    const total = this.items.reduce((sum: number, row: SubscriptionItem) => sum + this.monthly(row), 0);
    const raw: number[] = ranked.map((item: SubscriptionItem) => total <= 0 ? 0 : this.monthly(item) / total * 100);
    const vals: number[] = raw.map((value: number) => Math.floor(value));
    let left = Math.max(0, 100 - vals.reduce((sum: number, value: number) => sum + value, 0));
    const order: number[] = raw.map((_value: number, index: number) => index);
    order.sort((a: number, b: number) => (raw[b] - vals[b]) - (raw[a] - vals[a]));
    for (let i = 0; i < left && order.length > 0; i++) vals[order[i % order.length]]++;
    return vals;
  }
  private share(item: SubscriptionItem): number {
    const total = this.items.reduce((sum: number, row: SubscriptionItem) => sum + this.monthly(row), 0);
    return total <= 0 ? 0 : this.monthly(item) / total * 100;
  }
  /** 前 3 名以外的合计占比（避免百分比加起来不到 100% 让人困惑） */
  private othersShare(): number {
    const top = this.ranked();
    const total = this.items.reduce((sum: number, row: SubscriptionItem) => sum + this.monthly(row), 0);
    if (total <= 0) return 0;
    const topSum = top.reduce((sum: number, row: SubscriptionItem) => sum + this.monthly(row), 0);
    return Math.max(0, (total - topSum) / total * 100);
  }

  private color(item: SubscriptionItem): string { return `#${(item.color >>> 0).toString(16).slice(-6)}`; }

  /** 紫底专属高对比色板（按占比从高到低依次分配） */
  private static readonly BAR_PALETTE: string[] = ['#FFFFFF', '#34D399', '#FBBF24', '#F472B6'];

  /** 全量订阅按折算后月均金额降序（进度条与图例共用同一数组） */
  private rankedAll(): SubscriptionItem[] {
    const rows = [...this.items];
    rows.sort((a: SubscriptionItem, b: SubscriptionItem) => this.monthly(b) - this.monthly(a));
    return rows;
  }

  /** 最多展示前 3 项，其余合并为「其他」 */
  private validItems(): SubscriptionItem[] { return this.rankedAll().filter((item: SubscriptionItem) => this.monthly(item) > 0); }
  private topItems(): SubscriptionItem[] { return this.validItems().slice(0, 3); }
  private hasOthers(): boolean { return this.validItems().length > 3 && this.othersPercent() > 0; }
  private topPercent(index: number): number { return this.roundedPercents()[index]; }
  private othersPercent(): number {
    return Math.max(0, 100 - this.topItems().reduce((sum: number, _i: SubscriptionItem, index: number) => sum + this.topPercent(index), 0));
  }
  private barColor(index: number): string { return SummaryHeader.BAR_PALETTE[index % 4]; }
  private future30(): number {
    // 左开右闭 (今天, 今天+30]：只算明天起的待扣款，避免把今天已扣的月付再算一遍
    const today = LocalDateLite.today(); const from = today.plusDays(1); const end = today.plusDays(30); const rates = this.rates();
    return this.items.reduce((sum: number, item: SubscriptionItem) => sum + rates.convert(Billing.upcomingCost(item, from, end), item.currency, this.currency), 0);
  }
  private yearly(): number {
    const today = LocalDateLite.today(); const end = today.plusDays(364); const rates = this.rates();
    return this.items.reduce((sum: number, item: SubscriptionItem) => {
      const cost = item.isInstallment ? Billing.upcomingCost(item, today, end) : Billing.periodCost(item, 'YEAR');
      return sum + rates.convert(cost, item.currency, this.currency);
    }, 0);
  }
  private installmentCount(): number { return this.items.filter((item: SubscriptionItem) => item.isInstallment).length; }
  private subscriptionsCount(): number { return this.items.filter((item: SubscriptionItem) => !item.isInstallment).length; }

  build() {
    Column({ space: 8 }) {
      Row() {
        Column({ space: 3 }) {
          Text('周期支出').fontSize(13).fontColor('#FFFFFF').opacity(0.8).maxLines(1);
          Text(formatAmount(this.total(), this.currency)).fontSize(30).fontWeight(FontWeight.Bold).fontColor('#FFFFFF').maxLines(1);
        }.alignItems(HorizontalAlign.Start).layoutWeight(1)
        // 固定尺寸胶囊：不要 100% 子组件 / onTouch，否则按下会被撑满整张卡且吞掉点击
        Text(`${currencyName(this.currency)} (${this.currency}) ▾`).fontSize(11).fontColor('#FFFFFF')
          .height(30).padding({ left: 14, right: 14 }).textAlign(TextAlign.Center)
          .borderRadius(15).backgroundColor('#33FFFFFF')
          .onClick(() => { this.currencyOpen = true; });
      }.width('100%').alignItems(VerticalAlign.Top)
      Row({ space: 5 }) {
        ForEach(['WEEK', 'MONTH', 'YEAR'], (key: string) => {
          Text(key === 'WEEK' ? '按周' : (key === 'MONTH' ? '按月' : '按年'))
            .fontSize(12).fontColor(this.period === key ? '#3730A3' : '#FFFFFF').opacity(this.period === key ? 1 : 0.85)
            .textAlign(TextAlign.Center).layoutWeight(1).padding({ top: 7, bottom: 7 }).borderRadius(16)
            .backgroundColor(this.period === key ? '#FFFFFF' : '#00000000')
            .onClick(() => this.onPeriodChange(key as SummaryPeriod));
        }, (key: string) => key);
      }.width('100%').padding(3).backgroundColor('#2B164A').opacity(0.7).borderRadius(20)
      Row({ space: 2 }) {
        ForEach(this.topItems(), (item: SubscriptionItem, index: number) => {
          Column().layoutWeight(this.topPercent(index)).height(6)
            .backgroundColor(this.barColor(index)).borderRadius(3);
        }, (item: SubscriptionItem, index: number) => `bar_${index}_${item.id}`);
        if (this.hasOthers()) {
          Column().layoutWeight(this.othersPercent()).height(6)
            .backgroundColor('#F472B6').borderRadius(3);
        }
      }.width('100%').height(6).padding({ left: 0, right: 0 })
        .backgroundColor('#29FFFFFF').borderRadius(3)
      Flex({ wrap: FlexWrap.Wrap, justifyContent: FlexAlign.Start, alignItems: ItemAlign.Center }) {
        ForEach(this.topItems(), (item: SubscriptionItem, index: number) => {
          Row({ space: 4 }) {
            Circle().width(6).height(6).fill(this.barColor(index));
            Text(item.name).fontSize(10).fontColor('#FFFFFF').opacity(0.85).maxLines(1)
              .textOverflow({ overflow: TextOverflow.Ellipsis }).constraintSize({ maxWidth: 96 });
            Text(`${this.topPercent(index)}%`).fontSize(10).fontColor('#FFFFFF').opacity(0.85).maxLines(1);
          }.margin({ right: 12, top: 1, bottom: 1 });
        }, (item: SubscriptionItem, index: number) => `lg_${index}_${item.id}`);
        if (this.hasOthers()) {
          Row({ space: 4 }) {
            Circle().width(6).height(6).fill('#F472B6');
            Text('其他').fontSize(10).fontColor('#FFFFFF').opacity(0.85).maxLines(1);
            Text(`${this.othersPercent()}%`).fontSize(10).fontColor('#FFFFFF').opacity(0.85).maxLines(1);
          }.margin({ right: 12, top: 1, bottom: 1 });
        }
      }.width('100%')
      Row({ space: 5 }) {
        Column({ space: 3 }) {
          Text('未来30天').fontSize(10).fontColor('#FFFFFF').opacity(0.6).maxLines(1);
          Text(formatAmount(this.future30(), this.currency)).fontSize(13).fontWeight(FontWeight.Bold).fontColor('#FFFFFF').maxLines(1);
        }.layoutWeight(1).alignItems(HorizontalAlign.Start);
        Column({ space: 3 }) {
          Text('全年预计').fontSize(10).fontColor('#FFFFFF').opacity(0.6).maxLines(1);
          Text(formatAmount(this.yearly(), this.currency)).fontSize(13).fontWeight(FontWeight.Bold).fontColor('#FFFFFF').maxLines(1);
        }.layoutWeight(1).alignItems(HorizontalAlign.Start);
        Column({ space: 3 }) {
          Text('订阅数').fontSize(10).fontColor('#FFFFFF').opacity(0.6).maxLines(1);
          Text(this.installmentCount() > 0 ? `${this.subscriptionsCount()}+${this.installmentCount()}` : `${this.subscriptionsCount()}`)
            .fontSize(13).fontWeight(FontWeight.Bold).fontColor('#FFFFFF').maxLines(1);
        }.layoutWeight(1).alignItems(HorizontalAlign.Start);
      }.width('100%')
      Row() {
        Text('内置参考汇率').fontSize(9).fontColor('#FFFFFF').opacity(0.55).layoutWeight(1).maxLines(1);
        Text('详细统计 ›').fontSize(11).fontColor('#FFFFFF').opacity(0.85).maxLines(1).onClick(this.onStats);
      }.width('100%')
    }
    .width('100%').height(240).alignItems(HorizontalAlign.Start).justifyContent(FlexAlign.SpaceBetween).padding(16)
    .linearGradient({ angle: 135, colors: [[$r('app.color.summary_from'), 0], [$r('app.color.summary_to'), 1]] })
    .borderRadius(24).shadow({ radius: 20, color: '#4F46E5', offsetY: 8 })
    .bindContentCover(this.currencyOpen, this.currencyPicker(), {
      modalTransition: ModalTransition.DEFAULT,
      onDisappear: () => { this.currencyOpen = false; }
    });
  }

  @Builder
  private currencyPicker() {
    Column() {
      Column({ space: 8 }) {
        Text('选择币种').fontSize(17).fontWeight(FontWeight.Bold).fontColor($r('app.color.text_primary')).maxLines(1);
        ForEach(CURRENCIES, (item: CurrencyInfo) => {
          Row() {
            Text(`${item.name} (${item.code})`).fontSize(15).fontColor($r('app.color.text_primary')).layoutWeight(1).maxLines(1);
            Text(item.code === this.currency ? '✓' : '').fontSize(15).fontColor($r('app.color.accent')).maxLines(1);
          }.width('100%').padding(10).onClick(() => { this.onCurrencyChange(item.code); this.currencyOpen = false; });
        }, (item: CurrencyInfo) => item.code);
        Text('取消').fontSize(14).fontColor($r('app.color.accent')).textAlign(TextAlign.End).width('100%').padding(8)
          .onClick(() => { this.currencyOpen = false; });
      }.width('88%').constraintSize({ maxWidth: 600 }).padding(18).backgroundColor($r('app.color.bg_card')).borderRadius(18);
    }
    .width('100%').height('100%')
    .justifyContent(FlexAlign.Center)
    .backgroundColor('#99000000')
    .onClick(() => { this.currencyOpen = false; });
  }

  @Builder private metric(label: string, value: string) {
    Column({ space: 3 }) {
      Text(label).fontSize(10).fontColor('#FFFFFF').opacity(0.6).maxLines(1);
      Text(value).fontSize(13).fontWeight(FontWeight.Bold).fontColor('#FFFFFF').maxLines(1);
    }.layoutWeight(1).alignItems(HorizontalAlign.Start);
  }
}


