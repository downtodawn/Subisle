import router from '@ohos.router';
import { window } from '@kit.ArkUI';
import { resourceManager } from '@kit.LocalizationKit';
import { AppStore } from '../state/AppStore';
import { SubscriptionItem } from '../data/dao/SubscriptionDao';
import { ALL_CATEGORIES, categoryColor, categoryEndColor as catEndColor } from '../data/Categories';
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


/** 当日账单行（带订阅 id，供点击跳转） */
class DayBillRow {
  name: string = '';
  detail: string = '';
  subscriptionId: number = 0;
  constructor(name: string, detail: string, subscriptionId: number) {
    this.name = name; this.detail = detail; this.subscriptionId = subscriptionId;
  }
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
  @Local selectedCategory: string | null = null;
  @Local tideProgress: number = 1;
  @Local tideX: number = 0;
  @Local tideOpacity: number = 0;
  @Local tideColorA: string = '#3B2F6B';
  @Local tideColorB: string = '#1E2A4A';
  @Local ringScale: number = 1;
  @Local ringOpacity: number = 1;
  @Local shownAmount: number = 0;
  @Local pageX: number = 0;
  /** 横向滑动手势进行中：屏蔽日历日期点击，避免误触 */
  @Local isSwipingMonth: boolean = false;
  @Local pageOpacity: number = 1;
  @Local waveX: number = 0;
  @Local waveOpacity: number = 0;
  @Local ringProgress: number = 1;
  private pageGeneration: number = 0;
  private pageSwapTimer: number = -1;
  private pageExitTimer: number = -1;
  private ringTimer: number = -1;
  private waveTimer: number = -1;
  private waveEndTimer: number = -1;
  private tideTimer: number = -1;
  private tideGeneration: number = 0;
  private tideSwapTimer: number = -1;
  private tideEndTimer: number = -1;
  private amountTimer: number = -1;
  private amountFrom: number = 0;
  private amountTo: number = 0;
  private amountStartAt: number = 0;
  private categoryCanvas: CanvasRenderingContext2D = new CanvasRenderingContext2D(new RenderingContextSettings(true));
  @Local catCanvasWidth: number = 360;
  private palette: string[] = ['#6366F1', '#0EA5E9', '#EC4899', '#14B8A6', '#3B82F6', '#8B5CF6', '#F97316', '#10B981', '#64748B', '#A855F7', '#14B8A6', '#94A3B8'];
  /** 环形图几何（vp） */
  private readonly ringOuter: number = 84;
  private readonly ringWidth: number = 13;
  /** 画布边长：需容纳最外圈（外环半径 + 线宽 + 安全边距），否则顶部会被裁切 */
  private ringBox(): number {
    return (this.ringOuter + this.ringWidth / 2 + 7.5 + 3.25 + 6) * 2;
  }
  private ringCenterY(): number { return this.ringBox() / 2; }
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
    setTimeout(() => { this.playRingEnter(); }, 60);
  }

  aboutToDisappear(): void {
    if (this.amountTimer >= 0) { clearInterval(this.amountTimer); this.amountTimer = -1; }
    if (this.tideTimer >= 0) { clearInterval(this.tideTimer); this.tideTimer = -1; }
    if (this.tideSwapTimer >= 0) { clearTimeout(this.tideSwapTimer); this.tideSwapTimer = -1; }
    if (this.tideEndTimer >= 0) { clearTimeout(this.tideEndTimer); this.tideEndTimer = -1; }
    if (this.pageSwapTimer >= 0) { clearTimeout(this.pageSwapTimer); this.pageSwapTimer = -1; }
    if (this.pageExitTimer >= 0) { clearTimeout(this.pageExitTimer); this.pageExitTimer = -1; }
    if (this.ringTimer >= 0) { clearInterval(this.ringTimer); this.ringTimer = -1; }
    if (this.waveTimer >= 0) { clearInterval(this.waveTimer); this.waveTimer = -1; }
    if (this.waveEndTimer >= 0) { clearTimeout(this.waveEndTimer); this.waveEndTimer = -1; }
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
  /** 账单行点击：复用首页订阅卡片的同一跳转（全量列表按 id 查找，含兜底匹配） */
  private openBill(row: DayBillRow): void {
    const all: SubscriptionItem[] = [...this.store.activeSubs, ...this.store.activeInstallments];
    let target: SubscriptionItem | undefined = all.find((sub: SubscriptionItem) => sub.id === row.subscriptionId);
    if (target === undefined) {
      target = all.find((sub: SubscriptionItem) => String(sub.id) === String(row.subscriptionId));
    }
    if (target === undefined) {
      target = all.find((sub: SubscriptionItem) => sub.name === row.name);
    }
    const id: number = target !== undefined ? target.id : row.subscriptionId;
    if (id > 0) {
      router.pushUrl({ url: 'pages/EditPage', params: { id: id } });
    }
  }

  /** 双击有账单的日期：跳回首页并按该日筛选 */
  private jumpToHomeForDay(day: number): void {
    if (day <= 0) return;
    const date = new LocalDateLite(this.year, this.month, day);
    if (this.billsOn(date).length === 0 && this.dailyAmount(day) <= 0) return;
    this.selectedDay = day;
    this.store.filterDay = date.toEpochDay();
    this.store.navTab = 0;
    try { this.tabsControllerChangeHome(); } catch (error) { /* 忽略 */ }
  }

  private tabsControllerChangeHome(): void { /* 占位：由 Index 的 navTab 监听切页 */ }

  private handleDayTap(day: number): void {
    if (day <= 0) return;
    this.selectedDay = day;
    // 该日有账单：单击直接跳回首页并按此日筛选（用户预期）
    const date = new LocalDateLite(this.year, this.month, day);
    if (this.dailyAmount(day) > 0 || this.billsOn(date).length > 0) {
      this.jumpToHomeForDay(day);
    }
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
    const gen = ++this.pageGeneration;
    if (this.pageSwapTimer >= 0) { clearTimeout(this.pageSwapTimer); this.pageSwapTimer = -1; }
    if (this.pageExitTimer >= 0) { clearTimeout(this.pageExitTimer); this.pageExitTimer = -1; }
    if (this.ringTimer >= 0) { clearInterval(this.ringTimer); this.ringTimer = -1; }
    if (this.waveTimer >= 0) { clearInterval(this.waveTimer); this.waveTimer = -1; }
    if (this.waveEndTimer >= 0) { clearTimeout(this.waveEndTimer); this.waveEndTimer = -1; }
    this.selectedCategory = null; this.pickedCategory = '';
    this.waveOpacity = 0;
    const dir: number = step > 0 ? 1 : -1;
    const shift: number = 30;
    // 第一阶段：旧内容同侧轻滑淡出（130ms）
    this.getUIContext().animateTo({ duration: 130, curve: Curve.EaseIn }, () => {
      this.pageX = -shift * dir;
      this.pageOpacity = 0;
    });
    this.pageSwapTimer = setTimeout(() => {
      if (gen !== this.pageGeneration) return;
      if (this.viewMode === '年') { this.year += step; }
      else {
        const next = this.monthStart().plusMonthsWithAnchor(step, 1);
        this.year = next.year; this.month = next.month; this.selectDefaultDay();
      }
      this.loadPayments(); this.refreshAggregates(); this.drawCategory();
      this.ringProgress = 0;
      let elapsed = 0;
      this.ringTimer = setInterval(() => {
        if (gen !== this.pageGeneration) return;
        elapsed += 16;
        this.ringProgress = Math.min(1, elapsed / 650);
        this.drawCategory();
        if (elapsed >= 650) { clearInterval(this.ringTimer); this.ringTimer = -1; }
      }, 16) as number;
      // 第二阶段：新内容从反侧滑入（160ms）
      this.pageX = shift * dir; this.pageOpacity = 0;
      this.getUIContext().animateTo({ duration: 160, curve: Curve.EaseOut }, () => {
        this.pageX = 0; this.pageOpacity = 1;
      });
    }, 130) as number;
    this.pageExitTimer = setTimeout(() => { if (gen === this.pageGeneration) { this.pageX = 0; this.pageOpacity = 1; } }, 380) as number;
  }


  private startTide(): void {
    this.tideGeneration++;
    const generation = this.tideGeneration;
    if (this.tideTimer >= 0) clearInterval(this.tideTimer);
    this.selectedCategory = null;
    this.pickedCategory = '';
    this.tideProgress = 0;
    let elapsed = 0;
    this.tideTimer = setInterval(() => {
      if (generation !== this.tideGeneration) return;
      elapsed += 32;
      this.tideProgress = Math.min(1, elapsed / 700);
      if (elapsed >= 320) this.tideProgress = 0.55;
      if (elapsed >= 700) {
        clearInterval(this.tideTimer);
        this.tideTimer = -1;
        this.tideProgress = 1;
      }
    }, 32);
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
        // 未来推演最多只看 3 个周期（从该订阅下一次扣款日起算，避免远期月份被无限铺满）
        const MAX_PREDICT_CYCLES = 3;
        let cursor: LocalDateLite = LocalDateLite.fromEpochDay(sub.nextBillingDay > 0 ? sub.nextBillingDay : sub.chargeStartDay);
        let stepGuard = 0;
        for (let k = 0; k < MAX_PREDICT_CYCLES && stepGuard < 10; k++) {
          const dayEpoch: number = cursor.toEpochDay();
          if (dayEpoch > to) break;
          if (dayEpoch >= pendingStart) {
            const value: number = rates.convert(Billing.amountOn(sub, cursor), sub.currency, 'CNY');
            if (value > 0) {
              pendingTotal += value;
              catMap.set(sub.category, (catMap.get(sub.category) ?? 0) + value);   // 分类占比也要含待扣款
              if (this.viewMode === '月' && cursor.year === this.year && cursor.month === this.month) {
                pendingByDay.set(cursor.day, (pendingByDay.get(cursor.day) ?? 0) + value);
              }
            }
          }
          const nextCursor: LocalDateLite = Billing.next(sub, cursor);
          if (nextCursor.toEpochDay() <= dayEpoch) { stepGuard = 10; break; }
          cursor = nextCursor;
          stepGuard++;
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
    this.startAmountCount(total);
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
  private dayBills(): DayBillRow[] {
    const date = new LocalDateLite(this.year, this.month, this.selectedDay);
    const rows: DayBillRow[] = [];
    const rates = statsRates();
    const todayEpoch: number = LocalDateLite.today().toEpochDay();
    if (date.toEpochDay() > todayEpoch) {
      for (const sub of this.activeSubs()) {
        if (!sub.autoRenew) continue;
        if (sub.nextBillingDay <= 0) continue;
        let cursor: LocalDateLite = LocalDateLite.fromEpochDay(sub.nextBillingDay);
        let matches = false;
        for (let cycle = 0; cycle < 3; cycle++) {
          const cursorEpoch = cursor.toEpochDay();
          if (cursorEpoch === date.toEpochDay()) { matches = true; break; }
          if (cursorEpoch > date.toEpochDay()) break;
          const next = Billing.next(sub, cursor);
          if (next.toEpochDay() <= cursorEpoch) break;
          cursor = next;
        }
        if (!matches) continue;
        const amount: number = Billing.amountOn(sub, date);
        rows.push(new DayBillRow(sub.name, `${formatAmount(amount, sub.currency)}｜待扣款`, sub.id));
      }
      return rows;
    }
    this.billsOn(date).forEach((payment: PaymentItem) => {
      const sub = this.subForPayment(payment);
      const name = sub === undefined ? '订阅' : sub.name;
      const status = payment.pending ? '待扣款' : '已扣款';
      const shown = formatAmount(payment.amount, payment.currency);
      const cny = rates.convert(payment.amount, payment.currency, 'CNY');
      const extra = payment.currency === 'CNY' ? '' : ` ≈ ¥${cny.toFixed(2)}`;
      rows.push(new DayBillRow(name, `${shown}${extra}｜${status}`, payment.subscriptionId));
    });
    return rows;
  }

  private dayTotal(): number { return this.dailyAmount(this.selectedDay); }

  // ───────── 分类占比 ─────────
  private categoryCost(category: string): number {
    return this.aggCatMap.get(category) ?? 0;
  }
  /** 圆环入场：外环合拢/内环浮现的容器缩放+透明度动画 */
  private playRingEnter(): void {
    this.ringScale = 0.94;
    this.ringOpacity = 0.25;
    this.getUIContext().animateTo({ duration: 850, curve: Curve.EaseOut }, () => {
      this.ringScale = 1;
      this.ringOpacity = 1;
    });
  }

  /** 中心金额递增滚动 */
  private startAmountCount(target: number): void {
    // 金额直接到位，保证首帧正确
    this.shownAmount = target;
  }


  private categoryTotal(): number { return this.aggTotal; }

  private centerValue(): number {
    if (this.monthTotal() <= 0) return 0;
    if (this.pickedCategory.length > 0) return this.categoryCost(this.pickedCategory);
    return this.categoryTotal();
  }

  /** 金额拆分：整数部分 / 小数部分（用于 ¥ 与小数的缩小排版） */
  private amountMain(v: number): string {
    const t: string = this.money(v).replace('¥', '');
    const i: number = t.indexOf('.');
    return i < 0 ? t : t.substring(0, i);
  }
  private amountDec(v: number): string {
    const t: string = this.money(v);
    const i: number = t.indexOf('.');
    return i < 0 ? '.00' : t.substring(i);
  }


  /** 有消费的分类，按金额从大到小 */
  private rankList(): string[] { return this.aggRank; }
  private colorOf(name: string): string {
    return categoryColor(name);
  }

  private categoryEndColor(name: string): string {
    return catEndColor(name);
  }

  private paidRingColor(): string { return this.isDark() ? '#FB7185' : '#FF6B81'; }
  private dueRingColor(): string { return this.isDark() ? '#FDBA74' : '#FFB347'; }

  /** 图例左列：按金额降序的偶数位（行优先，保证视觉上从左到右金额递减） */
  private legendLeft(): string[] {
    return this.rankList().filter((_name: string, index: number) => index % 2 === 0);
  }
  /** 图例右列：降序的奇数位 */
  private legendRight(): string[] {
    return this.rankList().filter((_name: string, index: number) => index % 2 === 1);
  }

  private ratioText(value: number): string {
    return `${(this.monthTotal() > 0 ? value / this.monthTotal() * 100 : 0).toFixed(1)}%`;
  }

  @Builder
  private statusLegend() {
    Row({ space: 18 }) {
      if (this.paidTotal() > 0) {
        Row({ space: 5 }) {
          Circle().width(7).height(7).fill(this.paidRingColor());
          Text(`已扣款 ${this.ratioText(this.paidTotal())}`).fontSize(11).fontColor($r('app.color.text_secondary')).maxLines(1);
        }
      }
      if (this.dueTotal() > 0) {
        Row({ space: 5 }) {
          Circle().width(7).height(7).fill(this.dueRingColor());
          Text(`待扣款 ${this.ratioText(this.dueTotal())}`).fontSize(11).fontColor($r('app.color.text_secondary')).maxLines(1);
        }
      }
    }.width('100%').height(20).justifyContent(FlexAlign.Center)
  }

  @Builder
  private categoryPill(name: string) {
    Column({ space: 3 }) {
      Row({ space: 4 }) {
        Circle().width(7).height(7).fill(this.colorOf(name));
        Text(name).fontSize(11).fontColor($r('app.color.text_primary')).maxLines(1);
      }.justifyContent(FlexAlign.Center)
      Text(`${this.money(this.categoryCost(name))} (${this.ratioText(this.categoryCost(name))})`)
        .fontSize(9).fontColor($r('app.color.text_secondary')).maxLines(1);
    }.padding({ left: 10, right: 10, top: 7, bottom: 7 }).borderRadius(13)
      .backgroundColor(this.isDark() ? '#1CFFFFFF' : '#12FFFFFF')
      .border({ width: this.selectedCategory === name ? 1.2 : 0.5, color: this.selectedCategory === name ? this.colorOf(name) : (this.isDark() ? '#24FFFFFF' : '#18000000') })
      .opacity(this.selectedCategory === null || this.selectedCategory === name ? 1 : 0.25)
      .onClick(() => {
        this.selectedCategory = this.selectedCategory === name ? null : name;
        this.pickedCategory = this.selectedCategory ?? '';
        this.drawCategory();
      })
  }

  private drawCategory(): void {
    const list = this.rankList() ?? [];
    const total = this.categoryTotal();
    const w = this.catCanvasWidth > 60 ? this.catCanvasWidth : 360;
    const cy = this.ringCenterY();
    this.categoryCanvas.clearRect(0, 0, w, this.ringBox());
    const paid = this.paidTotal();
    const due = this.dueTotal();
    const empty = this.monthTotal() <= 0;
    const dark = this.isDark();
    const outerWidth = 3.25;
    const ringGap = 5.5;
    const outerR = this.ringOuter + this.ringWidth / 2 + ringGap + outerWidth / 2;
    if (!empty && this.monthTotal() > 0) {
      let statusAngle = -Math.PI / 2;
      const statusParts: number[] = [paid, due];
      statusParts.forEach((value: number, index: number) => {
        if (value <= 0) return;
        const rawEnd = statusAngle + value / this.monthTotal() * Math.PI * 2;
        const end = statusAngle + (rawEnd - statusAngle) * this.ringProgress - 0.025;
        const color = index === 0 ? this.paidRingColor() : this.dueRingColor();
        this.categoryCanvas.beginPath();
        this.categoryCanvas.arc(w / 2, cy, outerR, statusAngle, end);
        this.categoryCanvas.lineWidth = outerWidth;
        this.categoryCanvas.lineCap = 'round';
        this.categoryCanvas.shadowBlur = 5;
        this.categoryCanvas.shadowColor = color;
        const gradient = this.categoryCanvas.createLinearGradient(w / 2 - outerR, cy - outerR, w / 2 + outerR, cy + outerR);
        gradient.addColorStop(0, color);
        gradient.addColorStop(1, index === 0 ? (dark ? '#FDA4AF' : '#FF4757') : (dark ? '#FED7AA' : '#FF8C42'));
        this.categoryCanvas.strokeStyle = gradient;
        this.categoryCanvas.stroke();
        this.categoryCanvas.shadowBlur = 0;
        statusAngle = rawEnd + 0.025;
      });
    }
    if (empty) {
      this.categoryCanvas.beginPath();
      this.categoryCanvas.arc(w / 2, cy, this.ringOuter - this.ringWidth / 2, -Math.PI / 2, -Math.PI / 2 + Math.PI * 2 * this.ringProgress);
      this.categoryCanvas.lineWidth = this.ringWidth;
      const zeroGradient = this.categoryCanvas.createLinearGradient(w / 2 - this.ringOuter, cy - this.ringOuter, w / 2 + this.ringOuter, cy + this.ringOuter);
      zeroGradient.addColorStop(0, dark ? '#6EE7B7' : '#34D399');
      zeroGradient.addColorStop(1, dark ? '#34D399' : '#10B981');
      this.categoryCanvas.strokeStyle = zeroGradient;
      this.categoryCanvas.shadowBlur = 3;
      this.categoryCanvas.shadowColor = dark ? '#34D399' : '#10B981';
      this.categoryCanvas.stroke();
      this.categoryCanvas.shadowBlur = 0;
      this.slices = [];

      return;
    }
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
      s.color = this.colorOf(name);
      built.push(s);
      const gapAngle = list.length >= 2 ? 2.75 * Math.PI / 180 : 0;
      const arcFrom = from + gapAngle / 2;
      const arcTo = Math.min(to - gapAngle / 2, from + (to - from) * this.ringProgress);
      if (arcTo > arcFrom) {
        this.categoryCanvas.beginPath();
        this.categoryCanvas.arc(w / 2, cy, midR, arcFrom, arcTo);
        const selected = this.selectedCategory === null || this.selectedCategory === name;
        this.categoryCanvas.globalAlpha = selected ? 1 : 0.25;
        this.categoryCanvas.lineWidth = this.ringWidth + (this.selectedCategory === name ? 1.5 : 0);
        this.categoryCanvas.lineCap = 'round';
        const gradient = this.categoryCanvas.createLinearGradient(w / 2 - midR, cy - midR, w / 2 + midR, cy + midR);
        gradient.addColorStop(0, s.color);
        gradient.addColorStop(1, this.categoryEndColor(name));
        this.categoryCanvas.strokeStyle = gradient;
        this.categoryCanvas.shadowBlur = dark ? 5 : 2;
        this.categoryCanvas.shadowColor = s.color;
        this.categoryCanvas.stroke();
        this.categoryCanvas.shadowBlur = 0;
        this.categoryCanvas.globalAlpha = 1;
      }
      this.categoryCanvas.shadowBlur = 0;
      angle = to;
    });
    this.slices = built;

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

  /** 点圆环：命中扇区则显示该分类，再点一次恢复总额 */
  private handleRingTap(x: number, y: number): void {
    if (!Number.isFinite(x) || !Number.isFinite(y)) return;
    if (this.slices.length === 0) return;
    const w = this.catCanvasWidth > 60 ? this.catCanvasWidth : 360;
    const cy = this.ringCenterY();
    const dx = x - w / 2; const dy = y - cy;
    const dist = Math.sqrt(dx * dx + dy * dy);
    if (dist < this.ringOuter - this.ringWidth || dist > this.ringOuter + 6) {
      if (dist < this.ringOuter - this.ringWidth) { this.selectedCategory = null; this.pickedCategory = ''; this.drawCategory(); }
      return;
    }
    let angle = Math.atan2(dy, dx);
    while (angle < -Math.PI / 2) angle += Math.PI * 2;
    let hit = '';
    this.slices.forEach((s: Slice) => {
      if (angle >= s.from && angle < s.to) hit = s.name;
    });
    this.selectedCategory = hit === this.selectedCategory ? null : hit;
    this.pickedCategory = this.selectedCategory ?? '';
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
    
    .backgroundColor(Color.Transparent)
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
        Column({ space: 12 }) {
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
                                        .onClick(() => this.handleDayTap(day))
                    .gesture(TapGesture({ count: 2 }).onAction(() => this.jumpToHomeForDay(day)));
                }, (day: number, col: number) => `${this.year}_${this.month}_${rowIndex}_${col}_${day}_${this.dailyAmount(day)}_${this.cellFg(day)}`);
              }.width('100%')
            }, (_day: number, row: number) => `week_${row}`)
          }.width('100%').padding(10).borderRadius(16).backgroundColor($r('app.color.card_solid'))
.border({ width: 0.8, color: $r('app.color.glass_stroke') })
.shadow({ radius: 10, color: $r('app.color.glass_shadow'), offsetY: 3 })

        }

        // ───── 分类占比（厚圆环 + 圆心总额 + 双列图例）─────
        Column({ space: 10 }) {
          // 海岸线顶部微光（1vp）
          Row().width('100%').height(1).borderRadius(1)
            .linearGradient({ angle: 90, colors: [[this.isDark() ? '#5B4B9A' : '#D9E4F2', 0], [this.isDark() ? '#2A4A6B' : '#EAF1FA', 0.5], [this.isDark() ? '#5B4B9A' : '#D9E4F2', 1]] })
          Column({ space: 3 }) {
            Text('分类占比').fontSize(15).fontWeight(FontWeight.Bold).fontColor($r('app.color.text_primary')).maxLines(1);
            Text('按本月账单统计（含待扣款）')
              .fontSize(10).fontColor($r('app.color.text_secondary')).maxLines(1);
          }.width('100%').alignItems(HorizontalAlign.Start)
          // 临时 A/B：RING_ENABLED=false 时不渲染 Canvas，看滚动是否变顺
          if (RING_ENABLED) {
          Stack({ alignContent: Alignment.Center }) {
            // 潮汐波浪层（切月时扫过）
            Canvas(this.categoryCanvas)
              .width('100%').height(this.ringBox())
              .onAreaChange((_o: Area, nw: Area) => {
                const w = Number(nw.width);
                if (w > 60 && Math.abs(w - this.catCanvasWidth) > 4) { this.catCanvasWidth = w; this.drawCategory(); }
              })
              .onReady(() => this.drawCategory())
              .onClick((event: ClickEvent) => { this.handleRingTap(event.x, event.y); })
            Column({ space: 2 }) {
              Text(this.monthTotal() <= 0 ? '本月是座静谧之屿' : (this.pickedCategory.length > 0 ? this.pickedCategory : '本月账单'))
                .fontSize(12).fontColor(this.isDark() ? '#B9B9C4' : '#6B7280').maxLines(1)
              Row({ space: 1 }) {
                Text('¥').fontSize(17).fontWeight(FontWeight.Medium).fontColor(this.isDark() ? '#E6E6F0' : '#3A3A44');
                Text(this.amountMain(this.pickedCategory.length > 0 ? this.centerValue() : this.shownAmount)).fontSize(31).fontWeight(FontWeight.Bold).fontColor(this.isDark() ? '#FFFFFF' : '#1B1B1F');
                Text(this.amountDec(this.pickedCategory.length > 0 ? this.centerValue() : this.shownAmount)).fontSize(17).fontWeight(FontWeight.Medium).fontColor(this.isDark() ? '#C9C9D6' : '#6B7280');
              }.alignItems(VerticalAlign.Bottom)
              if (this.pickedCategory.length > 0) {
                Text(`占本月 ${this.ratioText(this.categoryCost(this.pickedCategory))}`).fontSize(10).fontColor($r('app.color.text_secondary')).maxLines(1);
              }
            }.alignItems(HorizontalAlign.Center)
              .onClick(() => { this.selectedCategory = null; this.pickedCategory = ''; this.drawCategory(); })
          }.width('100%').height(this.ringBox()).align(Alignment.Center).scale({ x: this.ringScale, y: this.ringScale }).opacity(this.ringOpacity)
          }
          if (this.monthTotal() <= 0) {
            Blank().height(70)
          } else {
            this.statusLegend();
            Flex({ wrap: FlexWrap.Wrap, justifyContent: FlexAlign.Center, alignItems: ItemAlign.Center }) {
              ForEach(this.rankList(), (name: string) => { this.categoryPill(name); }, (name: string) => `pill_${name}`)
            }.width('100%').height(70)
          }
        }.width('100%').padding(14).borderRadius(16).backgroundColor($r('app.color.card_solid'))
.border({ width: 0.8, color: $r('app.color.glass_stroke') })
.shadow({ radius: 10, color: $r('app.color.glass_shadow'), offsetY: 3 })
.alignItems(HorizontalAlign.Start)
        }.width('100%').translate({ x: this.pageX }).opacity(this.pageOpacity)
      }.width('100%').constraintSize({ maxWidth: 1000 }).margin({ left: 'auto', right: 'auto' }).padding({ top: 12, bottom: 170, left: 18, right: 18 })
    }.width('100%').height('100%').scrollBar(BarState.Off).align(Alignment.TopStart).margin({ top: this.safeTop })
      .scrollable(ScrollDirection.Vertical).edgeEffect(EdgeEffect.None).friction(0.6)
      .parallelGesture(PanGesture({ direction: PanDirection.Horizontal, distance: 35 })
        .onActionEnd((event: GestureEvent) => {
          // 只有真正拖拽（位移足够）才切月；轻点不进入这里，也就不会影响点击
          if (event.offsetX <= -35) this.shiftMonth(1);
          else if (event.offsetX >= 35) this.shiftMonth(-1);
        }))
  }
  }
}
