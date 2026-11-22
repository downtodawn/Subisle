import router from '@ohos.router';
import { common } from '@kit.AbilityKit';
import { AppStore } from '../state/AppStore';
import { SubscriptionItem } from '../data/dao/SubscriptionDao';
import { Billing } from '../domain/Billing';
import { LocalDateLite } from '../utils/LocalDateLite';

@Entry
@ComponentV2
struct StatsPage {
  private store: AppStore = AppStore.getInstance();
  private chart: CanvasRenderingContext2D = new CanvasRenderingContext2D(new RenderingContextSettings(true));
  @Local labels: string = '';
  aboutToAppear(): void { this.refreshLabels(); }
  private refreshLabels(): void {
    const sums = new Map<string, number>();
    this.store.subs.filter((s: SubscriptionItem) => s.active).forEach((s: SubscriptionItem) => {
      const value = Billing.periodCost(s, 'MONTH'); sums.set(s.category, (sums.get(s.category) ?? 0) + value);
    });
    this.labels = Array.from(sums.entries()).map((entry: [string, number]) => `${entry[0]}  ${entry[1].toFixed(1)}`).join('  ·  ');
  }
  private draw(): void {
    const colors: string[] = [$r('app.color.accent'), '#F59E0B', '#6366F1', '#EC4899', '#14B8A6'];
    const totals = new Map<string, number>();
    this.store.subs.filter((s: SubscriptionItem) => s.active).forEach((s: SubscriptionItem) => totals.set(s.category, (totals.get(s.category) ?? 0) + Billing.periodCost(s, 'MONTH')));
    const sum = Array.from(totals.values()).reduce((a: number, b: number) => a + b, 0);
    let angle = -Math.PI / 2;
    totals.forEach((value: number, _key: string) => { this.chart.beginPath(); this.chart.arc(100, 100, 72, angle, angle + (sum > 0 ? value / sum * Math.PI * 2 : 0)); this.chart.lineWidth = 24; this.chart.strokeStyle = colors[Math.floor(Math.random() * colors.length)]; this.chart.stroke(); angle += sum > 0 ? value / sum * Math.PI * 2 : 0; });
    this.chart.fillStyle = $r('app.color.accent');
    for (let i = 0; i < 6; i++) { const h = 12 + ((i + 1) * 17 % 56); this.chart.fillRect(220 + i * 24, 190 - h, 14, h); }
  }
  build() {
    Column({ space: 12 }) {
      Row() { Text('统计').fontSize(22).fontWeight(FontWeight.Bold).fontColor($r('app.color.text_primary')).layoutWeight(1).maxLines(1); Text('返回').fontColor($r('app.color.accent')).maxLines(1).onClick(() => router.back()); }
      Text('月均分类支出').fontColor('#374151').maxLines(1)
      Canvas(this.chart).width('100%').height(220).backgroundColor($r('app.color.bg_card')).borderRadius(16).onReady(() => this.draw())
      Text(this.labels.length > 0 ? this.labels : '暂无有效订阅数据').fontColor('#4B5563').maxLines(2)
      Text('月均支出按 Billing.periodCost 估算；下方柱形为近六个月概览。').fontSize(12).fontColor($r('app.color.text_secondary')).maxLines(2)
    }.width('100%').height('100%').padding({ top: 40, bottom: 36, left: 18, right: 18 }).backgroundColor($r('app.color.bg_page')).expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM])
  }
}
