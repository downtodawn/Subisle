import router from '@ohos.router';
import { AppStore } from '../state/AppStore';
import { SubscriptionItem } from '../data/dao/SubscriptionDao';
import { LocalDateLite } from '../utils/LocalDateLite';
import { Billing } from '../domain/Billing';
import { RateTable } from '../data/RatesManager';

function calendarRates(): RateTable {
  const rates = new RateTable();
  rates.rates.set('USD', 1); rates.rates.set('CNY', 7.2); rates.rates.set('HKD', 7.8);
  rates.rates.set('EUR', 0.92); rates.rates.set('JPY', 150);
  return rates;
}

@Entry
@ComponentV2
struct CalendarPage {
  private store: AppStore = AppStore.getInstance();
  @Local year: number = LocalDateLite.today().year;
  @Local month: number = LocalDateLite.today().month;
  private monthTitle(): string { return `${this.year}年${this.month}月`; }
  private shiftMonth(step: number): void {
    const date = new LocalDateLite(this.year, this.month, 1).plusMonthsWithAnchor(step, 1);
    this.year = date.year; this.month = date.month;
  }
  private amountFor(day: number): number {
    const date = new LocalDateLite(this.year, this.month, day);
    const rates = calendarRates();
    let sum = 0;
    this.store.subs.filter((s: SubscriptionItem) => s.active).forEach((sub: SubscriptionItem) => {
      if (Billing.occurrences(sub, date, date).length > 0) {
        sum += rates.convert(Billing.amountOn(sub, date), sub.currency, 'CNY');
      }
    });
    return sum;
  }
  build() {
    Column({ space: 12 }) {
      Row() { Text('日历').fontSize(22).fontWeight(FontWeight.Bold).fontColor($r('app.color.text_primary')).layoutWeight(1).maxLines(1); Text('返回').fontColor($r('app.color.accent')).maxLines(1).onClick(() => router.back()); }
      Row() { Text('‹').fontSize(24).fontColor($r('app.color.accent')).onClick(() => this.shiftMonth(-1)); Text(this.monthTitle()).fontColor($r('app.color.text_primary')).layoutWeight(1).textAlign(TextAlign.Center).maxLines(1); Text('›').fontSize(24).fontColor($r('app.color.accent')).onClick(() => this.shiftMonth(1)); }
      GridRow({ columns: 7, gutter: 3 }) {
        ForEach(['一', '二', '三', '四', '五', '六', '日'], (name: string) => { GridCol() { Text(name).fontColor($r('app.color.text_secondary')).width('100%').textAlign(TextAlign.Center).maxLines(1); } }, (name: string) => name)
        ForEach(this.calendarCells(), (day: number, index: number) => {
          GridCol() { Column({ space: 3 }) { Text(day > 0 ? `${day}` : '').fontColor($r('app.color.text_primary')).maxLines(1); Text(day > 0 && this.amountFor(day) > 0 ? this.amountFor(day).toFixed(0) : '').fontSize(9).fontColor($r('app.color.accent')).maxLines(1); }.width('100%').height(48).justifyContent(FlexAlign.Center).backgroundColor(day > 0 && this.amountFor(day) > 0 ? $r('app.color.accent') : $r('app.color.bg_card')).opacity(day > 0 && this.amountFor(day) > 0 ? 0.18 : 1).borderRadius(8); }
        }, (_day: number, index: number) => `${this.year}_${this.month}_${index}`)
      }
      Text('日期下方显示当日应付估算。').fontSize(12).fontColor($r('app.color.text_secondary')).maxLines(1)
    }.width('100%').height('100%').padding({ top: 40, bottom: 36, left: 18, right: 18 }).backgroundColor($r('app.color.bg_page')).expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM])
  }
  private calendarCells(): number[] {
    const first = new LocalDateLite(this.year, this.month, 1).toEpochDay();
    const mondayOffset = ((first + 3) % 7 + 7) % 7;
    const count = LocalDateLite.daysInMonth(this.year, this.month);
    const cells: number[] = [];
    for (let i = 0; i < mondayOffset; i++) cells.push(0);
    for (let day = 1; day <= count; day++) cells.push(day);
    while (cells.length % 7 !== 0) cells.push(0);
    return cells;
  }
}
