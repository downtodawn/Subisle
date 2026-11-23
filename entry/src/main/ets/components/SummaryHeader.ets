import { SummaryPeriod } from '../data/SettingsManager';
import { SubscriptionItem } from '../data/dao/SubscriptionDao';
import { Billing } from '../domain/Billing';
import { RateTable } from '../data/RatesManager';

@ComponentV2
export struct SummaryHeader {
  @Param items: SubscriptionItem[] = [];
  @Param period: SummaryPeriod = 'MONTH';
  @Param onPeriodChange: (period: SummaryPeriod) => void = (_period: SummaryPeriod) => {};

  private amount(): number {
    const rates = new RateTable();
    rates.rates.set('USD', 1); rates.rates.set('CNY', 7.2); rates.rates.set('HKD', 7.8);
    rates.rates.set('EUR', 0.92); rates.rates.set('JPY', 150);
    return Billing.total(this.items, this.period, rates, 'CNY');
  }

  build() {
    Column({ space: 16 }) {
      Text('订阅支出').fontSize(14).fontColor($r('app.color.text_secondary')).maxLines(1)
      Text(`¥${this.amount().toFixed(2)}`).fontSize(32).fontWeight(FontWeight.Bold).fontColor($r('app.color.text_primary')).maxLines(1)
      Row({ space: 8 }) {
        Button('周').fontColor(this.period === 'WEEK' ? '#FFFFFF' : '#374151').backgroundColor(this.period === 'WEEK' ? '#0F766E' : '#F3F4F6').onClick(() => this.onPeriodChange('WEEK'))
        Button('月').fontColor(this.period === 'MONTH' ? '#FFFFFF' : '#374151').backgroundColor(this.period === 'MONTH' ? '#0F766E' : '#F3F4F6').onClick(() => this.onPeriodChange('MONTH'))
        Button('年').fontColor(this.period === 'YEAR' ? '#FFFFFF' : '#374151').backgroundColor(this.period === 'YEAR' ? '#0F766E' : '#F3F4F6').onClick(() => this.onPeriodChange('YEAR'))
      }
    }
    .width('100%').alignItems(HorizontalAlign.Start).padding(20).backgroundColor($r('app.color.bg_card')).borderRadius(20)
  }
}
