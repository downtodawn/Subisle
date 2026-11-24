import router from '@ohos.router';
import { AppStore } from '../state/AppStore';
import { SubscriptionItem } from '../data/dao/SubscriptionDao';
import { Billing } from '../domain/Billing';
import { LocalDateLite } from '../utils/LocalDateLite';
import { RateTable, RatesManager } from '../data/RatesManager';
import { PaymentDao } from '../data/dao/PaymentDao';
import { PaymentItem } from '../data/models/PaymentItem';
import { formatAmount } from '../data/Currencies';

function statsRates(): RateTable {
  return RatesManager.getInstance().current;
}

@ComponentV2
export struct StatsPage {
  @Local store: AppStore = AppStore.getInstance();
  @Local year: number = LocalDateLite.today().year;
  @Local month: number = LocalDateLite.today().month;
  @Local selectedDay: number = LocalDateLite.today().day;
  @Local payments: PaymentItem[] = [];
  @Local selectedBar: number = 0;
  @Local viewMode: string = '月';
  private categoryCanvas: CanvasRenderingContext2D = new CanvasRenderingContext2D(new RenderingContextSettings(true));
  @Local catCanvasWidth: number = 360;
  private trendCanvas: CanvasRenderingContext2D = new CanvasRenderingContext2D(new RenderingContextSettings(true));
  @Local canvasWidth: number = 360;
  private palette: string[] = ['#0F9D8A', '#F59E0B', '#6366F1', '#EC4899', '#14B8A6', '#8B5CF6', '#EF4444', '#64748B'];

  aboutToAppear(): void {
    this.selectDefaultDay();
    const context = this.store.getContext();
    if (context !== null) { PaymentDao.getAll(context).then((items: PaymentItem[]) => { this.payments = items; }).catch((error: BusinessError) => { console.error('load payments failed:', JSON.stringify(error)); this.payments = []; }); }
  }

  @Monitor('store.subs.length', 'payments.length')
  onDataChanged(): void {
    setTimeout(() => { this.drawCategory(); this.drawBars(); }, 60);
  }

  private activeSubs(): SubscriptionItem[] { return this.store.subs.filter((s: SubscriptionItem) => s.active && s.deletedAt === 0); }
  private monthStart(): LocalDateLite { return new LocalDateLite(this.year, this.month, 1); }
  private monthEnd(): LocalDateLite { return new LocalDateLite(this.year, this.month, LocalDateLite.daysInMonth(this.year, this.month)); }
  private monthTitle(): string { return this.viewMode === '年' ? `${this.year}年` : `${this.year}年${this.month}月`; }
  private shiftMonth(step: number): void {
    if (this.viewMode === '年') { this.year += step; return; }
    const next = this.monthStart().plusMonthsWithAnchor(step, 1);
    this.year = next.year; this.month = next.month; this.selectDefaultDay();
  }
  private changeViewMode(mode: string): void { this.viewMode = mode; }
  private yearStart(): LocalDateLite { return new LocalDateLite(this.year, 1, 1); }
  private yearEnd(): LocalDateLite { return new LocalDateLite(this.year, 12, 31); }
  private selectDefaultDay(): void {
    const today = LocalDateLite.today();
    this.selectedDay = today.year === this.year && today.month === this.month ? today.day : 1;
  }
  private monthCells(): number[] {
    const offset = ((this.monthStart().toEpochDay() + 3) % 7 + 7) % 7;
    const cells: number[] = [];
    for (let i = 0; i < offset; i++) cells.push(0);
    for (let day = 1; day <= LocalDateLite.daysInMonth(this.year, this.month); day++) cells.push(day);
    while (cells.length % 7 !== 0) cells.push(0);
    return cells;
  }
  private paidOn(date: LocalDateLite): PaymentItem[] {
    return this.payments.filter((p: PaymentItem) => p.undo === null && p.billingDay === date.toEpochDay());
  }
  private subForPayment(item: PaymentItem): SubscriptionItem | undefined {
    return this.store.subs.find((s: SubscriptionItem) => s.id === item.subscriptionId);
  }
  private predictedOn(date: LocalDateLite): SubscriptionItem[] {
    const epoch = date.toEpochDay();
    return this.activeSubs().filter((sub: SubscriptionItem) =>
      epoch >= sub.nextBillingDay && Billing.occurrences(sub, date, date).length > 0);
  }
  private dailyAmount(day: number): number {
    if (day <= 0) return 0;
    const date = new LocalDateLite(this.year, this.month, day);
    const rates = statsRates();
    if (date.toEpochDay() < LocalDateLite.today().toEpochDay()) {
      return this.paidOn(date).reduce((sum: number, p: PaymentItem) => sum + rates.convert(p.amount, p.currency, 'CNY'), 0);
    }
    return this.predictedOn(date).reduce((sum: number, sub: SubscriptionItem) =>
      sum + rates.convert(Billing.amountOn(sub, date), sub.currency, 'CNY'), 0);
  }
  private paidTotal(): number {
    const from = (this.viewMode === '年' ? this.yearStart() : this.monthStart()).toEpochDay();
    const to = (this.viewMode === '年' ? this.yearEnd() : this.monthEnd()).toEpochDay(); const rates = statsRates();
    return this.payments.filter((p: PaymentItem) => p.undo === null && p.billingDay >= from && p.billingDay <= to)
      .reduce((sum: number, p: PaymentItem) => sum + rates.convert(p.amount, p.currency, 'CNY'), 0);
  }
  private dueTotal(): number {
    const rates = statsRates();
    return this.activeSubs().reduce((sum: number, sub: SubscriptionItem) =>
      sum + rates.convert(Billing.upcomingCost(sub, this.viewMode === '年' ? this.yearStart() : this.monthStart(), this.viewMode === '年' ? this.yearEnd() : this.monthEnd()), sub.currency, 'CNY'), 0);
  }
  private monthTotal(): number { return this.paidTotal() + this.dueTotal(); }
  private monthlyAvg(): number {
    const rates = statsRates();
    return this.activeSubs().reduce((sum: number, sub: SubscriptionItem) =>
      sum + rates.convert(Billing.periodCost(sub, this.viewMode === '年' ? 'YEAR' : 'MONTH'), sub.currency, 'CNY'), 0);
  }
  private money(value: number): string { return formatAmount(value, 'CNY'); }
  private compact(value: number): string {
    if (value < 1000) return `${Math.round(value)}`;
    if (value < 10000) return `${(value / 1000).toFixed(1)}k`;
    return `${Math.round(value / 1000)}k`;
  }
  private dayBills(): string[] {
    const date = new LocalDateLite(this.year, this.month, this.selectedDay);
    const lines: string[] = [];
    if (date.toEpochDay() < LocalDateLite.today().toEpochDay()) {
      this.paidOn(date).forEach((payment: PaymentItem) => {
        const sub = this.subForPayment(payment);
        lines.push(`${sub === undefined ? '订阅' : sub.name}｜${payment.amount.toFixed(2)} ${payment.currency}（${this.money(statsRates().convert(payment.amount, payment.currency, 'CNY'))}）`);
      });
    } else {
      this.predictedOn(date).forEach((sub: SubscriptionItem) => {
        const amount = Billing.amountOn(sub, date);
        lines.push(`${sub.name}｜${amount.toFixed(2)} ${sub.currency}（${this.money(statsRates().convert(amount, sub.currency, 'CNY'))}）`);
      });
    }
    return lines;
  }
  private dayTotal(): number { return this.dailyAmount(this.selectedDay); }
  private categories(): string[] {
    const values: string[] = [];
    this.activeSubs().forEach((sub: SubscriptionItem) => { if (!values.includes(sub.category)) values.push(sub.category); });
    return values;
  }
  private categoryCost(category: string): number {
    const rates = statsRates();
    return this.activeSubs().filter((sub: SubscriptionItem) => sub.category === category)
      .reduce((sum: number, sub: SubscriptionItem) => sum + rates.convert(Billing.periodCost(sub, this.viewMode === '年' ? 'YEAR' : 'MONTH'), sub.currency, 'CNY'), 0);
  }
  private categoryTotal(): number { return this.monthlyAvg(); }
  private drawCategory(): void {
    const names = this.categories(); const total = this.categoryTotal();
    const w = this.catCanvasWidth > 60 ? this.catCanvasWidth : 360;
    const cx = w / 2; const cy = 85; const r = 56;
    this.categoryCanvas.clearRect(0, 0, w, 170);
    if (total <= 0) return;
    let angle = -Math.PI / 2;
    names.forEach((name: string, index: number) => {
      const value = this.categoryCost(name); if (value <= 0) return;
      const next = angle + value / total * Math.PI * 2;
      this.categoryCanvas.beginPath(); this.categoryCanvas.arc(cx, cy, r, angle, next);
      this.categoryCanvas.lineWidth = 22; this.categoryCanvas.strokeStyle = this.palette[index % this.palette.length];
      this.categoryCanvas.stroke(); angle = next;
    });
  }
  private futureMonths(): LocalDateLite[] {
    const today = LocalDateLite.today(); const first = new LocalDateLite(today.year, today.month, 1); const months: LocalDateLite[] = [];
    for (let i = 0; i < 12; i++) months.push(first.plusMonthsWithAnchor(i, 1));
    return months;
  }
  private barAmount(index: number): number {
    const month = this.futureMonths()[index]; if (month === undefined) return 0;
    const from = index === 0 && LocalDateLite.today().toEpochDay() > month.toEpochDay() ? LocalDateLite.today() : month;
    const to = new LocalDateLite(month.year, month.month, LocalDateLite.daysInMonth(month.year, month.month)); const rates = statsRates();
    return this.activeSubs().reduce((sum: number, sub: SubscriptionItem) =>
      sum + rates.convert(Billing.upcomingCost(sub, from, to), sub.currency, 'CNY'), 0);
  }
  private drawBars(): void {
    const months = this.futureMonths();
    const w = this.canvasWidth > 60 ? this.canvasWidth : 360;
    this.trendCanvas.clearRect(0, 0, w, 170);
    const step = (w - 16) / 12;
    const barW = Math.max(4, Math.min(24, step * 0.6));
    let max = 1; let highIndex = 0;
    months.forEach((_month: LocalDateLite, i: number) => { const value = this.barAmount(i); if (value > max) { max = value; highIndex = i; } });
    months.forEach((_month: LocalDateLite, i: number) => {
      const value = this.barAmount(i); if (value <= 0) return;
      const height = value / max * 105; const x = 8 + i * step + (step - barW) / 2;
      this.trendCanvas.fillStyle = this.palette[0]; this.trendCanvas.fillRect(x, 135 - height, barW, height);
      if (i === highIndex) {
        this.trendCanvas.fillStyle = '#9CA3AF'; this.trendCanvas.font = '10px sans-serif'; this.trendCanvas.textAlign = 'center';
        this.trendCanvas.fillText(this.compact(value), x + barW / 2, 128 - height);
      }
    });
  }
  private rankedSubs(): SubscriptionItem[] {
    const items = [...this.activeSubs()]; const rates = statsRates();
    const period = this.viewMode === '年' ? 'YEAR' : 'MONTH';
    items.sort((a: SubscriptionItem, b: SubscriptionItem) =>
      rates.convert(Billing.periodCost(b, period), b.currency, 'CNY') - rates.convert(Billing.periodCost(a, period), a.currency, 'CNY'));
    return items.slice(0, 10);
  }
  private rankCost(sub: SubscriptionItem): number { return statsRates().convert(Billing.periodCost(sub, this.viewMode === '年' ? 'YEAR' : 'MONTH'), sub.currency, 'CNY'); }
  private openEdit(id: number): void { router.pushUrl({ url: 'pages/EditPage', params: { id: id } }); }
  private selectedTitle(): string { return `${this.month}月${this.selectedDay}日 账单`; }

  build() {
    Scroll() {
      Column({ space: 12 }) {
        Row() {
          Text('‹').fontSize(26).fontColor($r('app.color.accent')).maxLines(1).onClick(() => this.shiftMonth(-1));
          Text(this.monthTitle()).fontSize(18).fontWeight(FontWeight.Bold).fontColor($r('app.color.text_primary')).layoutWeight(1).textAlign(TextAlign.Center).maxLines(1);
          Text('›').fontSize(26).fontColor($r('app.color.accent')).maxLines(1).onClick(() => this.shiftMonth(1));
          Row({ space: 4 }) {
            ForEach(['月', '年'], (mode: string) => {
              Text(mode).fontSize(12).fontColor(this.viewMode === mode ? '#FFFFFF' : $r('app.color.text_secondary'))
                .backgroundColor(this.viewMode === mode ? $r('app.color.accent') : $r('app.color.bg_card'))
                .padding({ left: 10, right: 10, top: 7, bottom: 7 }).borderRadius(15).onClick(() => this.changeViewMode(mode));
            }, (mode: string) => mode);
          }
        }.width('100%')
        Column({ space: 7 }) {
          Text(this.viewMode === '年' ? '本年账单' : '本月实际账单').fontSize(13).fontColor($r('app.color.text_secondary')).maxLines(1);
          Text(this.money(this.monthTotal())).fontSize(28).fontWeight(FontWeight.Bold).fontColor($r('app.color.text_primary')).maxLines(1);
          Text(`已付 ${this.money(this.paidTotal())} · 待付 ${this.money(this.dueTotal())} · ${this.viewMode === '年' ? '年均' : '月均'}摊薄 ${this.money(this.monthlyAvg())}`)
            .fontSize(11).fontColor($r('app.color.text_secondary')).maxLines(1);
        }.width('100%').padding(15).backgroundColor($r('app.color.bg_card')).borderRadius(16).alignItems(HorizontalAlign.Start)
        if (this.viewMode === '月') {
        Column({ space: 6 }) {
          Row() { ForEach(['一', '二', '三', '四', '五', '六', '日'], (name: string) => {
            Text(name).fontSize(11).fontColor($r('app.color.text_secondary')).layoutWeight(1).textAlign(TextAlign.Center).maxLines(1);
          }, (name: string) => name); }.width('100%')
          ForEach(this.monthCells().filter((_day: number, index: number) => index % 7 === 0), (unused: number, rowIndex: number) => {
            Row({ space: 3 }) {
              ForEach(this.monthCells().slice(rowIndex * 7, rowIndex * 7 + 7), (day: number, col: number) => {
                Column({ space: 2 }) {
                  Text(day > 0 ? `${day}` : '').fontSize(12).fontColor($r('app.color.text_primary')).maxLines(1);
                  Text(day > 0 && this.dailyAmount(day) > 0 ? this.compact(this.dailyAmount(day)) : '').fontSize(9)
                    .fontColor($r('app.color.accent')).maxLines(1);
                }.layoutWeight(1).height(43).justifyContent(FlexAlign.Center)
                  .backgroundColor(day > 0 && this.dailyAmount(day) > 0 ? $r('app.color.accent') : $r('app.color.bg_card')).border({ width: 0.5, color: '#33FFFFFF' })
                  .opacity(day > 0 && this.dailyAmount(day) > 0 ? 0.15 : 1)
                  .border({ width: day === this.selectedDay ? 1.5 : 0, color: $r('app.color.accent') }).borderRadius(7)
                  .onClick(() => { if (day > 0) this.selectedDay = day; });
              }, (day: number, col: number) => `${this.year}_${this.month}_${rowIndex}_${col}_${day}`);
            }.width('100%')
          }, (_day: number, row: number) => `week_${row}`)
        }.width('100%').padding(10).backgroundColor($r('app.color.bg_card')).borderRadius(16)
        Column({ space: 8 }) {
          Text(this.selectedTitle()).fontSize(15).fontWeight(FontWeight.Bold).fontColor($r('app.color.text_primary')).maxLines(1);
          if (this.dayBills().length === 0) {
            Text('这一天没有账单').fontSize(13).fontColor($r('app.color.text_secondary')).maxLines(1);
          } else {
            ForEach(this.dayBills(), (line: string, index: number) => {
              Text(line).fontSize(12).fontColor($r('app.color.text_primary')).maxLines(1);
            }, (line: string, index: number) => `${index}_${line}`);
          }
          Row() { Text('合计').fontColor($r('app.color.text_secondary')).layoutWeight(1).maxLines(1); Text(this.money(this.dayTotal())).fontWeight(FontWeight.Bold).fontColor($r('app.color.text_primary')).maxLines(1); }
        }.width('100%').padding(14).backgroundColor($r('app.color.bg_card')).borderRadius(16).alignItems(HorizontalAlign.Start)
        }
        Text(this.viewMode === '年' ? '分类占比（按活跃订阅年成本）' : '分类占比（按活跃订阅月均成本）').fontSize(15).fontWeight(FontWeight.Bold).fontColor($r('app.color.text_primary')).width('100%').textAlign(TextAlign.Start).maxLines(1)
        Stack({ alignContent: Alignment.Center }) {
          Canvas(this.categoryCanvas).width('100%').height(170).backgroundColor($r('app.color.bg_card')).borderRadius(16).onAreaChange((_o: Area, nw: Area) => { const w = Number(nw.width); if (w > 60 && Math.abs(w - this.catCanvasWidth) > 4) { this.catCanvasWidth = w; this.drawCategory(); } })
            .onReady(() => this.drawCategory());
          Text(this.money(this.categoryTotal())).fontSize(18).fontWeight(FontWeight.Bold).fontColor($r('app.color.text_primary')).maxLines(1);
        }.width('100%').height(170)
        ForEach(this.categories(), (name: string, index: number) => {
          Row({ space: 8 }) {
            Text('●').fontColor(this.palette[index % this.palette.length]).maxLines(1);
            Text(name).fontColor($r('app.color.text_primary')).layoutWeight(1).maxLines(1);
            Text(`${this.money(this.categoryCost(name))}  ${this.categoryTotal() > 0 ? (this.categoryCost(name) / this.categoryTotal() * 100).toFixed(1) : '0.0'}%`)
              .fontColor($r('app.color.text_secondary')).maxLines(1);
          }.onClick(() => { this.store.navTab = 0; this.store.pendingCategory = name; })
        }, (name: string) => name)
        Text('未来 12 个月待付').fontSize(15).fontWeight(FontWeight.Bold).fontColor($r('app.color.text_primary')).maxLines(1).width('100%').textAlign(TextAlign.Start)
        Canvas(this.trendCanvas).width('100%').height(170).backgroundColor($r('app.color.bg_card')).borderRadius(16).onAreaChange((_o: Area, nw: Area) => { const w = Number(nw.width); if (w > 60 && Math.abs(w - this.canvasWidth) > 4) { this.canvasWidth = w; this.drawBars(); } })
          .onReady(() => this.drawBars())
          .onClick((event: ClickEvent) => { const w = this.canvasWidth > 60 ? this.canvasWidth : 360; const step = (w - 16) / 12; const index = Math.max(0, Math.min(11, Math.floor((event.x - 8) / step))); this.selectedBar = index; })
        Row() { ForEach(this.futureMonths(), (date: LocalDateLite, index: number) => {
          Text(`${date.month}月`).fontSize(9).fontColor($r('app.color.text_secondary')).layoutWeight(1).textAlign(TextAlign.Center).maxLines(1);
        }, (date: LocalDateLite, index: number) => `${date.year}_${date.month}`); }.width('100%')
        Text(`${this.futureMonths()[this.selectedBar].month}月 待付 ${this.money(this.barAmount(this.selectedBar))}`)
          .fontSize(12).fontColor($r('app.color.text_primary')).maxLines(1)
        Text(this.viewMode === '年' ? '花费排行（每年）' : '花费排行（每月）').fontSize(15).fontWeight(FontWeight.Bold).fontColor($r('app.color.text_primary')).maxLines(1)
        ForEach(this.rankedSubs(), (sub: SubscriptionItem, index: number) => {
          Row({ space: 8 }) {
            Text(`${index + 1}.`).fontColor($r('app.color.text_secondary')).maxLines(1);
            Text(sub.name).fontColor($r('app.color.text_primary')).layoutWeight(1).maxLines(1);
            Text(`${this.money(this.rankCost(sub))}  ${this.monthlyAvg() > 0 ? (this.rankCost(sub) / this.monthlyAvg() * 100).toFixed(1) : '0.0'}%`)
              .fontColor($r('app.color.text_secondary')).maxLines(1);
          }.width('100%').padding(10).backgroundColor($r('app.color.bg_card')).borderRadius(10).onClick(() => this.openEdit(sub.id));
        }, (sub: SubscriptionItem) => `${sub.id}`)
      }.width('100%').constraintSize({ maxWidth: 1000 }).margin({ left: 'auto', right: 'auto' }).padding({ top: 40, bottom: 100, left: 18, right: 18 }).backgroundColor($r('app.color.bg_page'))
    }.width('100%').height('100%').expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM])
  }
}
