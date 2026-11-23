import router from '@ohos.router';
import { common } from '@kit.AbilityKit';
import { AppStore } from '../state/AppStore';
import { SubscriptionItem } from '../data/dao/SubscriptionDao';
import { Billing } from '../domain/Billing';
import { SummaryPeriod } from '../data/SettingsManager';
import { LocalDateLite } from '../utils/LocalDateLite';
import { RateTable } from '../data/RatesManager';
import { PaymentDao } from '../data/dao/PaymentDao';
import { PaymentItem } from '../data/models/PaymentItem';

function statsRates(): RateTable {
  const rates = new RateTable();
  rates.rates.set('USD', 1); rates.rates.set('CNY', 7.2); rates.rates.set('HKD', 7.8);
  rates.rates.set('EUR', 0.92); rates.rates.set('JPY', 150);
  return rates;
}

@Entry
@ComponentV2
struct StatsPage {
  @Local store: AppStore = AppStore.getInstance();
  private categoryCanvas: CanvasRenderingContext2D = new CanvasRenderingContext2D(new RenderingContextSettings(true));
  private trendCanvas: CanvasRenderingContext2D = new CanvasRenderingContext2D(new RenderingContextSettings(true));
  @Local period: SummaryPeriod = 'MONTH';
  @Local payments: PaymentItem[] = [];

  aboutToAppear(): void {
    const context = this.store.getContext();
    if (context !== null) {
      PaymentDao.getAll(context).then((items: PaymentItem[]) => { this.payments = items; this.drawTrend(); });
    }
  }

  /** period 变化时重绘两个图表（Canvas 的 onReady 只在首次渲染触发） */
  @Monitor('period', 'store.subs.length')
  onDataChanged(): void {
    setTimeout(() => {
      this.drawCategory();
      this.drawTrend();
    }, 60);
  }
  private palette: string[] = ['#0F9D8A', '#F59E0B', '#6366F1', '#EC4899', '#14B8A6', '#8B5CF6', '#EF4444', '#64748B'];
  private activeSubs(): SubscriptionItem[] { return this.store.subs.filter((s: SubscriptionItem) => s.active); }
  private categories(): string[] {
    const names: string[] = [];
    this.activeSubs().forEach((s: SubscriptionItem) => { if (!names.includes(s.category)) names.push(s.category); });
    return names;
  }
  private categoryCost(name: string): number {
    const rates = statsRates();
    return this.activeSubs().filter((s: SubscriptionItem) => s.category === name)
      .reduce((sum: number, s: SubscriptionItem) => sum + rates.convert(Billing.periodCost(s, this.period), s.currency, 'CNY'), 0);
  }
  private totalCost(): number { return Billing.total(this.store.subs, this.period, statsRates(), 'CNY'); }
  private trendValues(): number[] {
    const today = LocalDateLite.today();
    const start = new LocalDateLite(today.year, today.month, 1).plusMonthsWithAnchor(-5, 1);
    const values: number[] = [0, 0, 0, 0, 0, 0];
    const rates = statsRates();
    this.payments.forEach((payment: PaymentItem) => {
      if (payment.undo !== null) return;
      const sub = this.store.subs.find((item: SubscriptionItem) => item.id === payment.subscriptionId);
      if (sub === undefined) return;
      const date = LocalDateLite.fromEpochDay(payment.billingDay);
      const offset = (date.year - start.year) * 12 + date.month - start.month;
      if (offset >= 0 && offset < 6) values[offset] += rates.convert(payment.amount, sub.currency, 'CNY');
    });
    return values;
  }
  private drawCategory(): void {
    const names = this.categories();
    const sum = this.totalCost();
    this.categoryCanvas.clearRect(0, 0, 360, 190);
    if (sum <= 0) return;
    let angle = -Math.PI / 2;
    names.forEach((name: string, index: number) => {
      const value = this.categoryCost(name);
      if (value <= 0) return;
      const next = angle + value / sum * Math.PI * 2;
      this.categoryCanvas.beginPath();
      this.categoryCanvas.arc(90, 95, 62, angle, next);
      this.categoryCanvas.lineWidth = 22;
      this.categoryCanvas.strokeStyle = this.palette[index % this.palette.length];
      this.categoryCanvas.stroke();
      angle = next;
    });
  }
  private monthLabel(offset: number): string {
    const today = LocalDateLite.today();
    const d = new LocalDateLite(today.year, today.month, 1).plusMonthsWithAnchor(offset - 5, 1);
    return `${d.month}月`;
  }
  private drawTrend(): void {
    const values = this.trendValues();
    this.trendCanvas.clearRect(0, 0, 360, 170);
    const max = Math.max(...values, 1);
    values.forEach((value: number, i: number) => {
      if (value <= 0) return;
      const h = value / max * 105;
      this.trendCanvas.fillStyle = this.palette[0];
      this.trendCanvas.fillRect(22 + i * 55, 125 - h, 30, h);
      this.trendCanvas.fillStyle = '#111827';
      this.trendCanvas.font = '11px sans-serif';
      this.trendCanvas.textAlign = 'center';
      this.trendCanvas.fillText(value.toFixed(0), 37 + i * 55, 118 - h);
    });
  }
  build() {
    Column({ space: 10 }) {
      Row() { Text('统计').fontSize(22).fontWeight(FontWeight.Bold).fontColor($r('app.color.text_primary')).layoutWeight(1).maxLines(1); Text('返回').fontColor($r('app.color.accent')).maxLines(1).onClick(() => router.back()); }
      Row({ space: 12 }) {
        Text(this.period === 'MONTH' ? '月' : '年').fontColor($r('app.color.accent')).onClick(() => { this.period = this.period === 'MONTH' ? 'YEAR' : 'MONTH'; }).maxLines(1)
        Text(`${this.period === 'MONTH' ? '本月' : '本年'}支出  ¥${this.totalCost().toFixed(2)}`).fontColor($r('app.color.text_primary')).layoutWeight(1).maxLines(1)
        Text(`${this.activeSubs().length} 个订阅`).fontColor($r('app.color.text_secondary')).maxLines(1)
      }
      if (this.activeSubs().length === 0) {
        Text('还没有订阅，添加后可以看统计').fontColor($r('app.color.text_secondary')).maxLines(2).padding(20)
      } else {
        Text(`${this.period === 'MONTH' ? '本月' : '本年'}分类占比`).fontColor($r('app.color.text_primary')).maxLines(1)
        Stack({ alignContent: Alignment.Center }) {
          Canvas(this.categoryCanvas).width('100%').height(190).backgroundColor($r('app.color.bg_card')).borderRadius(16).onReady(() => this.drawCategory())
          Text(`¥${this.totalCost().toFixed(0)}`).fontSize(20).fontWeight(FontWeight.Bold).fontColor($r('app.color.text_primary')).maxLines(1)
        }.width('100%').height(190)
        ForEach(this.categories(), (name: string, index: number) => {
          Row({ space: 8 }) {
            Text('*').fontColor(this.palette[index % this.palette.length]).maxLines(1)
            Text(name).fontColor($r('app.color.text_primary')).layoutWeight(1).maxLines(1)
            Text(this.categoryCost(name).toFixed(2)).fontColor($r('app.color.text_secondary')).maxLines(1)
          }
        }, (name: string) => name)
        Text('近六个月实际扣款').fontColor($r('app.color.text_primary')).maxLines(1)
        Canvas(this.trendCanvas).width('100%').height(150).backgroundColor($r('app.color.bg_card')).borderRadius(16).onReady(() => this.drawTrend())
        Row() { ForEach([0, 1, 2, 3, 4, 5], (i: number) => { Text(this.monthLabel(i)).fontSize(11).fontColor($r('app.color.text_secondary')).layoutWeight(1).textAlign(TextAlign.Center).maxLines(1); }, (i: number) => `${i}`) }
      }
    }.width('100%').height('100%').padding({ top: 40, bottom: 36, left: 18, right: 18 }).backgroundColor($r('app.color.bg_page')).expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM])
  }
}
