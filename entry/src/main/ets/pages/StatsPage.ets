import router from '@ohos.router';
import { window } from '@kit.ArkUI';
import { resourceManager } from '@kit.LocalizationKit';
import { AppStore } from '../state/AppStore';
import { SubscriptionItem } from '../data/dao/SubscriptionDao';
import { Billing } from '../domain/Billing';
import { LocalDateLite } from '../utils/LocalDateLite';
import { RateTable, RatesManager } from '../data/RatesManager';
import { PaymentDao } from '../data/dao/PaymentDao';
import { PaymentItem } from '../data/models/PaymentItem';
import { formatAmount } from '../data/Currencies';
import { GlassBackdrop } from '../components/GlassBackdrop';

/** 临时 A/B 开关：false = 不渲染圆环 Canvas，用于定位滚动卡顿 */
const RING_ENABLED: boolean = true;

function statsRates(): RateTable {
  return RatesManager.getInstance().current;
}

/** 分类占比的一段（颜色 + 名称 + 金额 + 占比 + 起止角） */
class Slice {
  name: string = '';
  value: number = 0;
  ratio: number = 0;
  color: string = '#0F9D8A';
  from: number = 0;
  to: number = 0;
}

@ComponentV2
export struct StatsPage {
  @Local store: AppStore = AppStore.getInstance();
  @Local year: number = LocalDateLite.today().year;
  @Local month: number = LocalDateLite.today().month;
  @Local selectedDay: number = LocalDateLite.today().day;
  @Local payments: PaymentItem[] = [];
  @Local viewMode: string = '月';
  /** 点击扇形后在圆心显示的分类（空串=显示总额） */
  @Local pickedCategory: string = '';
  private categoryCanvas: CanvasRenderingContext2D = new CanvasRenderingContext2D(new RenderingContextSettings(true));
  @Local catCanvasWidth: number = 360;
  private palette: string[] = ['#0F9D8A', '#F59E0B', '#6366F1', '#EC4899', '#14B8A6', '#8B5CF6', '#EF4444', '#64748B'];
  /** 环形图几何（vp） */
  private readonly ringOuter: number = 100;
  private readonly ringWidth: number = 48;
  private slices: Slice[] = [];
  /** 聚合缓存：避免日历 42 个格子 × 多次调用时反复全表扫描 payments */
  @Local aggDayMap: Map<number, number> = new Map<number, number>();
  @Local aggPaidMap: Map<number, number> = new Map<number, number>();
  @Local aggPendingMap: Map<number, number> = new Map<number, number>();
  @Local aggCatMap: Map<string, number> = new Map<string, number>();
  @Local aggTotal: number = 0;
  @Local aggPendingTotal: number = 0;
  @Local aggMonthlyAvg: number = 0;
  @Local aggRank: string[] = [];
  /** 顶部安全区高度（vp），避免内容滚进状态栏 */
  @Local safeTop: number = 0;
  /** 日历双击检测（ArkTS 的 ClickEvent 没有 clickCount） */
  private lastTapDay: number = 0;
  private lastTapTime: number = 0;

  aboutToAppear(): void {
    this.selectDefaultDay();
    this.loadPayments();
    this.updateSafeTop();
    setTimeout(() => { this.refreshAggregates(); this.drawCategory(); }, 300);
    setTimeout(() => { this.refreshAggregates(); this.drawCategory(); }, 1200);
  }

  private updateSafeTop(): void {
    try {
      const ctx = this.getUIContext().getHostContext();
      if (ctx === null || ctx === undefined) return;
      window.getLastWindow(ctx).then((w: window.Window) => {
        const area = w.getWindowAvoidArea(window.AvoidAreaType.TYPE_SYSTEM);
        this.safeTop = px2vp(area.topRect.height);
      }).catch(() => {});
    } catch (error) {
      console.error('读取安全区失败:', JSON.stringify(error));
    }
  }

  /** 当前是否深色模式（日历三色自适应用） */
  private isDark(): boolean {
    try {
      const ctx = this.getUIContext().getHostContext();
      if (ctx !== null && ctx !== undefined) {
        return ctx.resourceManager.getConfigurationSync().colorMode === resourceManager.ColorMode.DARK;
      }
    } catch (error) { /* 读不到按浅色处理 */ }
    return false;
  }
  private dayPaid(day: number): number {
    if (day <= 0) return 0;
    return this.aggPaidMap.get(day) ?? 0;
  }
  private dayPending(day: number): number {
    if (day <= 0) return 0;
    return this.aggPendingMap.get(day) ?? 0;
  }
  private cellFg(day: number): ResourceColor {
    const dark = this.isDark();
    if (this.dayPaid(day) > 0) return dark ? '#F87171' : '#DC2626';
    if (this.dayPending(day) > 0) return dark ? '#FBBF24' : '#D97706';
    return dark ? '#22C55E' : '#16A34A';
  }
  private cellBg(day: number): ResourceColor {
    const dark = this.isDark();
    if (this.dayPaid(day) > 0) return dark ? '#33DC2626' : '#14DC2626';
    if (this.dayPending(day) > 0) return dark ? '#2EEAB308' : '#18D97706';
    return $r('app.color.bg_card');
  }
  private cellBorder(day: number): ResourceColor {
    if (!this.isDark()) return '#00000000';
    if (this.dayPaid(day) > 0) return '#80DC2626';
    if (this.dayPending(day) > 0) return '#80FBBF24';
    return '#00000000';
  }
  private handleDayTap(day: number): void {
    if (day <= 0) return;
    this.selectedDay = day;
    const now = Date.now();
    const epoch = new LocalDateLite(this.year, this.month, day).toEpochDay();
    if (this.lastTapDay === epoch && now - this.lastTapTime < 350) {
      if (this.billsOn(new LocalDateLite(this.year, this.month, day)).length > 0) {
        this.store.filterDay = epoch;
        this.store.navTab = 0;
      }
      this.lastTapDay = 0;
      this.lastTapTime = 0;
      return;
    }
    this.lastTapDay = epoch;
    this.lastTapTime = now;
  }

  /** 数据重载（新增/编辑/删除订阅都会触发）→ 重新拉账单并重画圆环 */
  /** 订阅数据异步加载完成后再算一次聚合（首次进统计页时 subs 可能还没到） */
  @Monitor('store.loaded')
  onStoreLoaded(): void {
    this.refreshAggregates();
    setTimeout(() => { this.drawCategory(); }, 40);
  }

  @Monitor('store.reloadTick')
  onDataChanged(): void {
    this.loadPayments();
    setTimeout(() => { this.refreshAggregates(); this.drawCategory(); }, 60);
    setTimeout(() => { this.refreshAggregates(); this.drawCategory(); }, 400);
  }

  private loadPayments(): void {
    const context = this.store.getContext();
    if (context === null) return;
    PaymentDao.getAll(context).then((items: PaymentItem[]) => {
      this.payments = items;
      this.refreshAggregates();
      setTimeout(() => { this.drawCategory(); }, 30);
    }).catch((error: BusinessError) => {
      console.error('load payments failed:', JSON.stringify(error));
      this.payments = [];
    });
  }

  private activeSubs(): SubscriptionItem[] { return this.store.subs.filter((s: SubscriptionItem) => s.active && s.deletedAt === 0); }
  private monthStart(): LocalDateLite { return new LocalDateLite(this.year, this.month, 1); }
  private monthEnd(): LocalDateLite { return new LocalDateLite(this.year, this.month, LocalDateLite.daysInMonth(this.year, this.month)); }
  /** 当前查看的是否为未来月份（决定环形中心标题） */
  private isFutureMonth(): boolean {
    const today = LocalDateLite.today();
    if (this.year > today.year) return true;
    if (this.year < today.year) return false;
    return this.month > today.month;
  }

  private monthTitle(): string { return this.viewMode === '年' ? `${this.year}年` : `${this.year}年${this.month}月`; }
  private shiftMonth(step: number): void {
    if (this.viewMode === '年') { this.year += step; return; }
    const next = this.monthStart().plusMonthsWithAnchor(step, 1);
    this.year = next.year; this.month = next.month; this.selectDefaultDay();
    this.refreshAggregates();
  }
  private changeViewMode(mode: string): void {
    this.viewMode = mode;
    this.refreshAggregates();
    try { this.drawCategory(); }
    catch (error) { console.error('切换视图重绘失败:', JSON.stringify(error)); }
  }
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
  /** 只统计「未删除且有效」的订阅，垃圾桶里的订单一律不计（修统计串账） */
  private validSubIds(): Set<number> {
    const ids: Set<number> = new Set<number>();
    this.activeSubs().forEach((sub: SubscriptionItem) => { ids.add(sub.id); });
    return ids;
  }
  private billsOn(date: LocalDateLite): PaymentItem[] {
    const ids = this.validSubIds();
    return this.payments.filter((p: PaymentItem) => p.undo === null && p.billingDay === date.toEpochDay() && ids.has(p.subscriptionId));
  }
  private paidOn(date: LocalDateLite): PaymentItem[] {
    return this.billsOn(date).filter((p: PaymentItem) => !p.pending);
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
    const paid: number = this.aggDayMap.get(day) ?? 0;
    if (paid > 0) return paid;
    return this.aggPendingMap.get(day) ?? 0;   // 只有待扣款的日期也要显示金额
  }

  /** 一次性把「每日金额 / 分类金额 / 总额 / 排行」算好，供 UI 高频读取 */
  private refreshAggregates(): void {
    const rates = statsRates();
    const ids = this.validSubIds();
    const from: number = (this.viewMode === '年' ? this.yearStart() : this.monthStart()).toEpochDay();
    const to: number = (this.viewMode === '年' ? this.yearEnd() : this.monthEnd()).toEpochDay();
    const dayMap: Map<number, number> = new Map<number, number>();
    const catMap: Map<string, number> = new Map<string, number>();
    let total: number = 0;
    for (const payment of this.payments) {
      if (payment.undo !== null || payment.billingDay < from || payment.billingDay > to) continue;
      if (!ids.has(payment.subscriptionId)) continue;
      if (payment.pending) continue;   // 待扣款统一由订阅周期推演，避免 DB 只有下一条 pending 时未来月份为 0
      const value: number = rates.convert(payment.amount, payment.currency, 'CNY');
      total += value;
      const day: number = payment.billingDay;
      dayMap.set(day, (dayMap.get(day) ?? 0) + value);
      const sub = this.subForPayment(payment);
      if (sub !== undefined) catMap.set(sub.category, (catMap.get(sub.category) ?? 0) + value);
    }
    // 年视图时「每日」按天存；月视图只保留当月号数，供日历读取
    const byDayOfMonth: Map<number, number> = new Map<number, number>();
    const paidByDay: Map<number, number> = new Map<number, number>();
    const pendingByDay: Map<number, number> = new Map<number, number>();
    if (this.viewMode === '月') {
      for (const entry of dayMap.entries()) {
        const d: LocalDateLite = LocalDateLite.fromEpochDay(entry[0]);
        byDayOfMonth.set(d.day, (byDayOfMonth.get(d.day) ?? 0) + entry[1]);
      }
    }
    // 已扣：直接读 DB 的非 pending 账单
    if (this.viewMode === '月') {
      for (const payment of this.payments) {
        if (payment.undo !== null || payment.pending) continue;
        if (!ids.has(payment.subscriptionId)) continue;
        const date: LocalDateLite = LocalDateLite.fromEpochDay(payment.billingDay);
        if (date.year !== this.year || date.month !== this.month) continue;
        paidByDay.set(date.day, (paidByDay.get(date.day) ?? 0) + rates.convert(payment.amount, payment.currency, 'CNY'));
      }
    }
    // 待扣：按订阅周期向后推演（自动续费），保证未来 3 个月翻页都有琥珀黄
    const todayEpoch: number = LocalDateLite.today().toEpochDay();
    const pendingStart: number = Math.max(from, todayEpoch + 1);
    let pendingTotal: number = 0;
    if (pendingStart <= to) {
      for (const sub of this.activeSubs()) {
        if (!sub.autoRenew) continue;
        const occurrences: LocalDateLite[] = Billing.occurrences(sub, LocalDateLite.fromEpochDay(pendingStart), LocalDateLite.fromEpochDay(to));
        for (const day of occurrences) {
          if (day.toEpochDay() < (sub.nextBillingDay > 0 ? sub.nextBillingDay : 0)) continue;
          const value: number = rates.convert(Billing.amountOn(sub, day), sub.currency, 'CNY');
          if (value <= 0) continue;
          pendingTotal += value;
          catMap.set(sub.category, (catMap.get(sub.category) ?? 0) + value);   // 分类占比也要含待扣款
          if (this.viewMode === '月' && day.year === this.year && day.month === this.month) {
            pendingByDay.set(day.day, (pendingByDay.get(day.day) ?? 0) + value);
          }
        }
      }
    }
    this.aggPendingTotal = pendingTotal;
    total += pendingTotal;
    // 日历格子金额要把「待扣款」也算进去（否则琥珀格显示 ¥0）
    pendingByDay.forEach((value: number, day: number) => {
      byDayOfMonth.set(day, (byDayOfMonth.get(day) ?? 0) + value);
    });
    this.aggDayMap = byDayOfMonth;
    this.aggPaidMap = paidByDay;
    this.aggPendingMap = pendingByDay;
    this.aggCatMap = catMap;
    this.aggTotal = total;
    this.aggMonthlyAvg = this.activeSubs().reduce((sum: number, sub: SubscriptionItem) =>
      sum + rates.convert(Billing.periodCost(sub, this.viewMode === '年' ? 'YEAR' : 'MONTH'), sub.currency, 'CNY'), 0);
    const names: string[] = [];
    catMap.forEach((_v: number, key: string) => { if (!names.includes(key)) names.push(key); });
    names.sort((a: string, b: string) => (catMap.get(b) ?? 0) - (catMap.get(a) ?? 0));
    this.aggRank = names.filter((name: string) => (catMap.get(name) ?? 0) > 0);
  }
  private paidTotal(): number {
    const from = (this.viewMode === '年' ? this.yearStart() : this.monthStart()).toEpochDay();
    const to = (this.viewMode === '年' ? this.yearEnd() : this.monthEnd()).toEpochDay();
    const rates = statsRates(); const ids = this.validSubIds();
    return this.payments.filter((p: PaymentItem) => p.undo === null && !p.pending && p.billingDay >= from && p.billingDay <= to && ids.has(p.subscriptionId))
      .reduce((sum: number, p: PaymentItem) => sum + rates.convert(p.amount, p.currency, 'CNY'), 0);
  }
  private dueTotal(): number { return this.aggPendingTotal; }
  private monthTotal(): number { return this.aggTotal; }
  private monthlyAvg(): number { return this.aggMonthlyAvg; }
  private money(value: number): string { return formatAmount(value, 'CNY'); }
  /** 日历格子里用的紧凑金额：¥20、¥1.2k */
  private money0(value: number): string {
    if (value >= 10000) return `¥${(value / 1000).toFixed(1)}k`;
    if (value >= 1000) return `¥${(value / 1000).toFixed(2)}k`;
    return Number.isInteger(value) ? `¥${value}` : `¥${value.toFixed(0)}`;
  }

  private compact(value: number): string {
    if (value < 1000) return `${Math.round(value)}`;
    if (value < 10000) return `${(value / 1000).toFixed(1)}k`;
    return `${Math.round(value / 1000)}k`;
  }
  private dayBills(): string[] {
    const date = new LocalDateLite(this.year, this.month, this.selectedDay);
    const lines: string[] = [];
    const rates = statsRates();
    const todayEpoch: number = LocalDateLite.today().toEpochDay();
    // 未来日期：DB 里没有账单，按订阅周期推演出「待扣款」行（与日历格子同源）
    if (date.toEpochDay() > todayEpoch) {
      for (const sub of this.activeSubs()) {
        if (!sub.autoRenew) continue;
        const occurrences: LocalDateLite[] = Billing.occurrences(sub, date, date);
        if (occurrences.length === 0) continue;
        const amount: number = Billing.amountOn(sub, date);
        if (amount <= 0) continue;
        lines.push(`${sub.name}｜${formatAmount(amount, sub.currency)}｜待扣款`);
      }
      return lines;
    }
    this.billsOn(date).filter((p: PaymentItem) => !p.pending).forEach((payment: PaymentItem) => {
      const sub = this.subForPayment(payment);
      const name = sub === undefined ? '订阅' : sub.name;
      const status = payment.pending ? '待扣款' : '已扣款';
      const shown = formatAmount(payment.amount, payment.currency);
      const cny = rates.convert(payment.amount, payment.currency, 'CNY');
      const extra = payment.currency === 'CNY' ? '' : ` ≈ ¥${cny.toFixed(2)}`;
      lines.push(`${name}｜${shown}${extra}｜${status}`);
    });
    return lines;
  }
  private dayTotal(): number { return this.dailyAmount(this.selectedDay); }

  // ───────── 分类占比 ─────────
  private categoryCost(category: string): number {
    return this.aggCatMap.get(category) ?? 0;
  }
  private categoryTotal(): number { return this.aggTotal; }
  /** 有消费的分类，按金额从大到小 */
  private rankList(): string[] { return this.aggRank; }
  private colorOf(name: string): string {
    const index = this.rankList().indexOf(name);
    return this.palette[(index < 0 ? 0 : index) % this.palette.length];
  }
  /** 图例左列：按金额降序的偶数位（行优先，保证视觉上从左到右金额递减） */
  private legendLeft(): string[] {
    return this.rankList().filter((_name: string, index: number) => index % 2 === 0);
  }
  /** 图例右列：降序的奇数位 */
  private legendRight(): string[] {
    return this.rankList().filter((_name: string, index: number) => index % 2 === 1);
  }

  private drawCategory(): void {
    const list = this.rankList() ?? [];
    const total = this.categoryTotal();
    const w = this.catCanvasWidth > 60 ? this.catCanvasWidth : 360;
    const cy = this.ringOuter + 18;
    this.categoryCanvas.clearRect(0, 0, w, cy * 2);
    if (total <= 0 || list.length === 0) { this.slices = []; return; }
    const midR = this.ringOuter - this.ringWidth / 2;
    let angle = -Math.PI / 2;
    const built: Slice[] = [];
    list.forEach((name: string, index: number) => {
      const value = this.categoryCost(name);
      const ratio = value / total;
      const from = angle;
      const to = angle + ratio * Math.PI * 2;
      const s = new Slice();
      s.name = name; s.value = value; s.ratio = ratio; s.from = from; s.to = to;
      s.color = this.palette[index % this.palette.length];
      built.push(s);
      this.categoryCanvas.beginPath();
      this.categoryCanvas.arc(w / 2, cy, midR, from, to);
      this.categoryCanvas.lineWidth = this.ringWidth;
      this.categoryCanvas.strokeStyle = s.color;
      this.categoryCanvas.stroke();
      angle = to;
    });
    this.slices = built;
    this.drawCenter(w, cy);
  }


  /** 从资源取主题色（Canvas 的 fillStyle 只吃字符串，不能用 $r） */
  private themeColor(primary: boolean): string {
    try {
      const res = this.getUIContext().getHostContext()?.resourceManager;
      if (res !== undefined) {
        const id = primary ? $r('app.color.text_primary').id : $r('app.color.text_secondary').id;
        const value = res.getColorSync(id);
        return '#' + (value & 0xFFFFFF).toString(16).padStart(6, '0');
      }
    } catch (error) {
      console.error('读取主题色失败:', JSON.stringify(error));
    }
    return primary ? '#F5F5F7' : '#8E8E93';
  }

  private drawCenter(w: number, cy: number): void {
    const picked = this.pickedCategory;
    this.categoryCanvas.textAlign = 'center';
    this.categoryCanvas.textBaseline = 'middle';
    if (picked.length > 0) {
      const value = this.categoryCost(picked);
      this.categoryCanvas.fillStyle = this.themeColor(false);
      this.categoryCanvas.font = '33px sans-serif';
      this.categoryCanvas.fillText(picked, w / 2, cy - 22);
      this.categoryCanvas.fillStyle = this.themeColor(true);
      this.categoryCanvas.font = 'bold 69px sans-serif';
      this.categoryCanvas.fillText(this.money(value), w / 2, cy + 14);
      return;
    }
    this.categoryCanvas.fillStyle = this.themeColor(false);
    this.categoryCanvas.font = '33px sans-serif';
    const centerLabel: string = this.viewMode === '年' ? '本年支出' : (this.isFutureMonth() ? '预计支出' : '本月支出');
    this.categoryCanvas.fillText(centerLabel, w / 2, cy - 22);
    this.categoryCanvas.fillStyle = this.themeColor(true);
    this.categoryCanvas.font = 'bold 69px sans-serif';
    this.categoryCanvas.fillText(this.money(this.categoryTotal()), w / 2, cy + 14);
  }

  /** 点圆环：命中扇区则显示该分类，再点一次恢复总额 */
  private handleRingTap(x: number, y: number): void {
    if (!Number.isFinite(x) || !Number.isFinite(y)) return;
    if (this.slices.length === 0) return;
    const w = this.catCanvasWidth > 60 ? this.catCanvasWidth : 360;
    const cy = this.ringOuter + 18;
    const dx = x - w / 2; const dy = y - cy;
    const dist = Math.sqrt(dx * dx + dy * dy);
    if (dist < this.ringOuter - this.ringWidth || dist > this.ringOuter + 6) return;
    let angle = Math.atan2(dy, dx);
    while (angle < -Math.PI / 2) angle += Math.PI * 2;
    let hit = '';
    this.slices.forEach((s: Slice) => {
      if (angle >= s.from && angle < s.to) hit = s.name;
    });
    this.pickedCategory = hit === this.pickedCategory ? '' : hit;
    try { this.drawCategory(); }
    catch (error) { console.error('重绘分类圆环失败:', JSON.stringify(error)); }
  }

  private openEdit(id: number): void { router.pushUrl({ url: 'pages/EditPage', params: { id: id } }); }
  private selectedTitle(): string { return `${this.month}月${this.selectedDay}日 账单`; }

  @Builder
  private legendItem(name: string) {
    // 单行紧凑：● 分类名  ¥金额 (占比%)
    Row({ space: 4 }) {
      Text('●').fontSize(10).fontColor(this.colorOf(name)).maxLines(1);
      Text(name).fontSize(12).fontWeight(FontWeight.Medium).fontColor($r('app.color.text_primary'))
        .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis }).flexShrink(1);
      Text(`${this.money(this.categoryCost(name))} (${(this.categoryTotal() > 0 ? this.categoryCost(name) / this.categoryTotal() * 100 : 0).toFixed(1)}%)`)
        .fontSize(11).fontColor($r('app.color.text_secondary')).maxLines(1).flexShrink(1);
    }.width('100%').alignItems(VerticalAlign.Center)
      .onClick(() => { this.store.navTab = 0; this.store.pendingCategory = name; });
  }

  build() {
    Stack({ alignContent: Alignment.TopStart }) {
      GlassBackdrop({ simple: this.store.simpleMode, topInset: this.safeTop }).expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM])
      // 状态栏遮罩（同底色+光晕，无断层）
      Row()
    .width('100%').height(this.safeTop > 0 ? this.safeTop : 44)
    .backgroundBlurStyle(BlurStyle.COMPONENT_THIN, {
      colorMode: ThemeColorMode.SYSTEM,
      adaptiveColor: AdaptiveColor.DEFAULT,
      scale: 1.0
    })
    .backgroundColor($r('app.color.status_blur_tint'))
    .position({ x: 0, y: 0 })
    .zIndex(30)
    .hitTestBehavior(HitTestMode.None)
      Scroll() {
      Column({ space: 12 }) {
        // 顶部：月份切换（年视图已移除）
        Row() {
          Blank()
        }.width('100%')
        Row() {
          // 顶栏右侧操作按钮：36×36 圆形微透明玻璃按钮（与底部胶囊呼应）
          Stack() {
            Text('‹').fontSize(20).fontColor($r('app.color.tab_selected')).maxLines(1)
          }.width(36).height(36).borderRadius(18)
            .backgroundColor($r('app.color.top_btn_fill'))
            .border({ width: 0.8, color: $r('app.color.top_btn_stroke') })
            .onClick(() => this.shiftMonth(-1));
          Text(this.monthTitle()).fontSize(18).fontWeight(FontWeight.Bold).fontColor($r('app.color.text_primary')).layoutWeight(1).textAlign(TextAlign.Center).maxLines(1);
          Stack() {
            Text('›').fontSize(20).fontColor($r('app.color.tab_selected')).maxLines(1)
          }.width(36).height(36).borderRadius(18)
            .backgroundColor($r('app.color.top_btn_fill'))
            .border({ width: 0.8, color: $r('app.color.top_btn_stroke') })
            .onClick(() => this.shiftMonth(1));
        }.width('100%')
        Column({ space: 7 }) {
          Text(this.viewMode === '年' ? '本年账单' : '本月账单').fontSize(13).fontColor($r('app.color.text_secondary')).maxLines(1);
          Text(this.money(this.monthTotal())).fontSize(28).fontWeight(FontWeight.Bold).fontColor($r('app.color.text_primary')).maxLines(1);
          Text(`已扣款 ${this.money(this.paidTotal())} · 待扣款 ${this.money(this.dueTotal())} · ${this.viewMode === '年' ? '全年预计' : '月均摊薄'} ${this.money(this.monthlyAvg())}`)
            .fontSize(11).fontColor($r('app.color.text_secondary')).maxLines(1);
        }.width('100%').padding(15).borderRadius(16).backgroundColor($r('app.color.card_solid'))
.border({ width: 0.8, color: $r('app.color.glass_stroke') })
.shadow({ radius: 10, color: $r('app.color.glass_shadow'), offsetY: 3 })
.alignItems(HorizontalAlign.Start)
        if (this.viewMode === '月') {
          Column({ space: 6 }) {
            Row() { ForEach(['一', '二', '三', '四', '五', '六', '日'], (name: string) => {
              Text(name).fontSize(11).fontColor($r('app.color.text_secondary')).layoutWeight(1).textAlign(TextAlign.Center).maxLines(1);
            }, (name: string) => name); }.width('100%')
            ForEach(this.monthCells().filter((_day: number, index: number) => index % 7 === 0), (unused: number, rowIndex: number) => {
              Row({ space: 3 }) {
                ForEach(this.monthCells().slice(rowIndex * 7, rowIndex * 7 + 7), (day: number, col: number) => {
                  Column({ space: 2 }) {
                    // 三色：绿=无消费 / 红=已扣款 / 琥珀=待扣款（同日两者都有按红）
                    Text(day > 0 ? `${day}` : '').fontSize(12)
                      .fontColor(day > 0 ? this.cellFg(day) : $r('app.color.text_primary'))
                      .fontWeight(day > 0 && this.dailyAmount(day) > 0 ? FontWeight.Bold : FontWeight.Normal).maxLines(1);
                    if (day > 0) {
                      Text(this.dailyAmount(day) > 0 ? this.money0(this.dailyAmount(day)) : '¥0')
                        .fontSize(10).fontWeight(this.dailyAmount(day) > 0 ? FontWeight.Bold : FontWeight.Normal)
                        .fontColor(this.cellFg(day)).maxLines(1);
                    }
                  }.layoutWeight(1).height(46).justifyContent(FlexAlign.Center)
                    .backgroundColor(day > 0 ? this.cellBg(day) : $r('app.color.bg_card'))
                    .border({ width: 0.5, color: '#22000000' })
                    .border({ width: day > 0 ? 0.8 : 0, color: day > 0 ? this.cellBorder(day) : '#00000000' })
                    .border({ width: day === this.selectedDay ? 1.5 : 0, color: $r('app.color.accent') }).borderRadius(8)
                    .onClick(() => this.handleDayTap(day));
                }, (day: number, col: number) => `${this.year}_${this.month}_${rowIndex}_${col}_${day}_${this.dailyAmount(day)}_${this.cellFg(day)}`);
              }.width('100%')
            }, (_day: number, row: number) => `week_${row}`)
          }.width('100%').padding(10).borderRadius(16).backgroundColor($r('app.color.card_solid'))
.border({ width: 0.8, color: $r('app.color.glass_stroke') })
.shadow({ radius: 10, color: $r('app.color.glass_shadow'), offsetY: 3 })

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
          }.width('100%').padding(14).borderRadius(16).backgroundColor($r('app.color.card_solid'))
.border({ width: 0.8, color: $r('app.color.glass_stroke') })
.shadow({ radius: 10, color: $r('app.color.glass_shadow'), offsetY: 3 })
.alignItems(HorizontalAlign.Start)
        }

        // ───── 分类占比（厚圆环 + 圆心总额 + 双列图例）─────
        Column({ space: 10 }) {
          Column({ space: 3 }) {
            Text('分类占比').fontSize(15).fontWeight(FontWeight.Bold).fontColor($r('app.color.text_primary')).maxLines(1);
            Text(this.viewMode === '年' ? '★ 仅显示本年有消费的分类，无消费则不展示（按年成本）' : '★ 仅显示本月有消费的分类，无消费则不展示（按本月账单统计，含待扣款）')
              .fontSize(10).fontColor($r('app.color.text_secondary')).maxLines(2);
          }.width('100%').alignItems(HorizontalAlign.Start)
          // 临时 A/B：RING_ENABLED=false 时不渲染 Canvas，看滚动是否变顺
          if (RING_ENABLED) {
          Canvas(this.categoryCanvas)
            .width('100%').height((this.ringOuter + 18) * 2)
            .onAreaChange((_o: Area, nw: Area) => {
              const w = Number(nw.width);
              if (w > 60 && Math.abs(w - this.catCanvasWidth) > 4) { this.catCanvasWidth = w; this.drawCategory(); }
            })
            .onReady(() => this.drawCategory())
            .onClick((event: ClickEvent) => { this.handleRingTap(event.x, event.y); })
          }
          Row({ space: 12 }) {
            Column({ space: 10 }) {
              ForEach(this.legendLeft(), (name: string) => { this.legendItem(name); }, (name: string) => `l_${name}`)
            }.layoutWeight(1).alignItems(HorizontalAlign.Start)
            Column({ space: 10 }) {
              ForEach(this.legendRight(), (name: string) => { this.legendItem(name); }, (name: string) => `r_${name}`)
            }.layoutWeight(1).alignItems(HorizontalAlign.Start)
          }.width('100%').alignItems(VerticalAlign.Top)
          if (this.rankList().length === 0) {
            Text('还没有消费记录').fontSize(13).fontColor($r('app.color.text_secondary')).maxLines(1);
          }
        }.width('100%').padding(14).borderRadius(16).backgroundColor($r('app.color.card_solid'))
.border({ width: 0.8, color: $r('app.color.glass_stroke') })
.shadow({ radius: 10, color: $r('app.color.glass_shadow'), offsetY: 3 })
.alignItems(HorizontalAlign.Start)
      }.width('100%').constraintSize({ maxWidth: 1000 }).margin({ left: 'auto', right: 'auto' }).padding({ top: 12, bottom: 170, left: 18, right: 18 })
    }.width('100%').height('100%').scrollBar(BarState.Off).align(Alignment.TopStart).margin({ top: this.safeTop })
      .scrollable(ScrollDirection.Vertical).edgeEffect(EdgeEffect.None).friction(0.6)
    }
    .width('100%').height('100%')
    .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.BOTTOM])
  }
}
