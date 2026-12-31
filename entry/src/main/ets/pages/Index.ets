import router from '@ohos.router';
import { common } from '@kit.AbilityKit';
import { display, window } from '@kit.ArkUI';
import { CalendarSyncService } from '../service/CalendarSyncService';
import { Scheduler } from '../service/Scheduler';
import { AppStore } from '../state/AppStore';
import { RatesManager } from '../data/RatesManager';
import { Billing } from '../domain/Billing';
import { SubscriptionDao, SubscriptionItem } from '../data/dao/SubscriptionDao';
import { PaymentDao } from '../data/dao/PaymentDao';
import { PaymentItem } from '../data/models/PaymentItem';
import { LocalDateLite } from '../utils/LocalDateLite';
import { SummaryPeriod, SettingsManager, SortOrder } from '../data/SettingsManager';
import { SummaryHeader } from '../components/SummaryHeader';
import { SubscriptionCard } from '../components/SubscriptionCard';
import { GlassBackdrop } from '../components/GlassBackdrop';
import { RenewalProcessor } from '../domain/RenewalProcessor';
import { RenewalRuntime } from '../service/RenewalRuntime';
import { StatsPage } from './StatsPage';
import { SettingsPage } from './SettingsPage';

interface CategoryRouteParams {
  category?: string;
}

@Entry
@ComponentV2
struct Index {
  @Local store: AppStore = AppStore.getInstance();
  @Local period: SummaryPeriod = 'MONTH';
  @Local sortOrder: SortOrder = 'NEXT_DATE';
  @Local categoryFilter: string = '';
  @Local dayBillIds: number[] = [];
  @Local pendingDayIds: number[] = [];
  /** 底部导航滑块位置（vp）：拖动跟手、松手吸附 */
  @Local navIndicatorX: number = 0;
  @Local tabX: number = 0;
  @Local tabOpacity: number = 1;
  private tabGen: number = 0;
  private tabTimer: number = -1;
  @Local navDragging: boolean = false;
  /** 屏幕宽（vp）与胶囊宽度（固定 3 等分、水平居中） */
  @Local safeTop: number = 0;
  @Local screenW: number = 360;
  @Local capsuleW: number = 0;
  /** 跟手光晕：位置 x 与是否点亮 */
  @Local glowX: number = 0;
  @Local glowOn: boolean = false;
  /** 右上角「＋」按压态 */
  @Local plusPressed: boolean = false;
  private get tabW(): number { return this.capsuleW > 0 ? (this.capsuleW - 8) / 3 : 84; }
  private settings: SettingsManager | null = null;
  @Local currentTab: number = 0;
  private tabsController: TabsController = new TabsController();

  aboutToAppear(): void {
    try {
      window.getLastWindow(this.getUIContext().getHostContext() as common.Context).then((win: window.Window) => {
        const area = win.getWindowAvoidArea(window.AvoidAreaType.TYPE_SYSTEM);
        this.safeTop = px2vp(area.topRect.height);
      }).catch((error: Error) => { console.error('读取状态栏高度失败:', JSON.stringify(error)); });
    } catch (error) { /* 忽略 */ }
    try {
      const d = display.getDefaultDisplaySync();
      this.screenW = d.width / d.densityPixels;
    } catch (error) { this.screenW = 360; }
    this.capsuleW = this.calcCapsuleW();
    const params = router.getParams() as CategoryRouteParams | undefined;
    if (params !== undefined && params !== null && params.category !== undefined) this.categoryFilter = params.category;
    const context = this.getUIContext().getHostContext() as common.UIAbilityContext;
    this.store.init(context);
    this.loadSort();
  }
  @Monitor('store.pendingCategory')
  onPendingCategory(): void {
    if (this.store.pendingCategory !== '') {
      this.categoryFilter = this.store.pendingCategory;
      this.store.pendingCategory = '';
    }
  }
  @Monitor('store.filterDay')
  onFilterDay(): void {
    if (this.store.filterDay > 0) {
      this.store.navTab = 0;
      this.tabsController.changeIndex(0);
    }
    this.refreshDayBills();
  }
  onPageShow(): void {
    // 从编辑页/其他页面返回时，重新加载数据（修复新增订阅后首页指标仍为 0 的问题）
    this.store.reloadAll().then(() => this.refreshDayBills()).catch((error: BusinessError) => {
      console.error('reload failed:', JSON.stringify(error));
    });
  }
  private async refreshDayBills(): Promise<void> {
    const day = this.store.filterDay;
    if (day <= 0) { this.dayBillIds = []; this.pendingDayIds = []; return; }
    const rows: PaymentItem[] = await PaymentDao.getAll(this.context());
    const dayRows = rows.filter((p: PaymentItem) => p.billingDay === day && p.undo === null && !p.pending);
    const ids: number[] = dayRows.map((p: PaymentItem) => p.subscriptionId);
    const pending: number[] = [];
    // 未来日期：DB 里没有账单，按订阅周期推演，保证「统计格子有金额 → 首页能筛出对应订阅」
    const todayEpoch: number = LocalDateLite.today().toEpochDay();
    if (day > todayEpoch) {
      const target: LocalDateLite = LocalDateLite.fromEpochDay(day);
      for (const sub of this.store.activeSubs) {
        if (!sub.autoRenew) continue;
        if (Billing.occurrences(sub, target, target).length === 0) continue;
        ids.push(sub.id);
        pending.push(sub.id);
      }
    }
    this.dayBillIds = ids;
    this.pendingDayIds = pending;
  }
  private async loadSort(): Promise<void> {
    this.settings = await SettingsManager.create(this.context());
    const value = await this.settings.get();
    this.sortOrder = value.sort;
    // P0-5：启动时把持久化的显示币种同步到全局状态，否则重启后总览卡会退回 CNY
    this.store.displayCurrency = value.displayCurrency;
    this.store.simpleMode = false;   // 极简模式已移除
  }
  private async setSort(next: SortOrder): Promise<void> {
    this.sortOrder = next;
    if (this.settings !== null) await this.settings.setSort(next, next !== 'AMOUNT');
    // 第一次切到「自定义」：按当前显示顺序把 sortIndex 归一化成 0..n-1，
    // 否则所有订阅 sortIndex 都是 0，上移/下移交换后没有任何变化
    if (next === 'MANUAL') await this.normalizeSortIndex();
  }

  private async normalizeSortIndex(): Promise<void> {
    const list = this.visibleItems();
    list.sort((a: SubscriptionItem, b: SubscriptionItem) => a.sortIndex - b.sortIndex);
    let changed = false;
    for (let i = 0; i < list.length; i++) {
      if (list[i].sortIndex !== i) { list[i].sortIndex = i; changed = true; }
    }
    if (!changed) return;
    for (const item of list) await SubscriptionDao.update(this.context(), item);
    await this.store.reloadAll();
  }
  /** 排序名称（给按钮显示用，用户要看得出当前是什么排序） */
  private sortLabel(): string {
    if (this.sortOrder === 'MANUAL') return '自定义';
    if (this.sortOrder === 'AMOUNT') return '金额高→低';
    if (this.sortOrder === 'NAME') return '名称';
    return '扣款日最近';
  }
  private sortedItems(items: SubscriptionItem[]): SubscriptionItem[] {
    const result = [...items];
    result.sort((a: SubscriptionItem, b: SubscriptionItem) => {
      if (this.sortOrder === 'MANUAL') return a.sortIndex - b.sortIndex;
      if (this.sortOrder === 'AMOUNT') {
        const rates = RatesManager.getInstance().current;
        const av: number = rates.convert(a.amount, a.currency, 'CNY');
        const bv: number = rates.convert(b.amount, b.currency, 'CNY');
        return bv - av;
      }
      if (this.sortOrder === 'NAME') return a.name < b.name ? -1 : (a.name > b.name ? 1 : 0);
      return a.nextBillingDay - b.nextBillingDay;
    });
    return result;
  }
  private visibleItems(): SubscriptionItem[] {
    const all = [...this.store.activeSubs, ...this.store.activeInstallments];
    let visible = all;
    if (this.categoryFilter !== '') visible = visible.filter((item: SubscriptionItem) => item.category === this.categoryFilter);
    if (this.store.filterDay > 0) visible = visible.filter((item: SubscriptionItem) => this.dayBillIds.includes(item.id));
    return visible;
  }
  private context(): common.UIAbilityContext { return this.getUIContext().getHostContext() as common.UIAbilityContext; }
  private openEdit(id: number): void { router.pushUrl({ url: 'pages/EditPage', params: { id: id } }); }
  /** 新增订阅：先进「选服务」页（搜索 → 分类 → 自定义 → 再填信息） */
  /** 底部导航单个 Tab：系统 SymbolGlyph 图标（选中实心/未选中线框）+ 11fp 文字 */
  /** 排序菜单（自绘：实心背景，避免半透明菜单透出卡片文字） */
  @Builder
  sortMenu() {
    Column({ space: 2 }) {
      this.sortMenuItem('按扣款日最近', 'NEXT_DATE');
      this.sortMenuItem('按金额从高到低', 'AMOUNT');
      this.sortMenuItem('按名称', 'NAME');
      this.sortMenuItem('自定义顺序（可上下移动）', 'MANUAL');
    }
    .width(200).padding(6)
    .backgroundColor($r('app.color.card_solid'))
    .borderRadius(14)
    .border({ width: 0.8, color: $r('app.color.glass_stroke') })
    .shadow({ radius: 16, color: $r('app.color.glass_shadow'), offsetY: 6 })
  }

  @Builder
  sortMenuItem(label: string, value: SortOrder) {
    Text(label).fontSize(14)
      .fontColor(this.sortOrder === value ? $r('app.color.accent') : $r('app.color.text_primary'))
      .width('100%').padding({ left: 12, right: 12, top: 10, bottom: 10 })
      .backgroundColor(this.sortOrder === value ? $r('app.color.bg_page') : Color.Transparent)
      .borderRadius(8).maxLines(1)
      .onClick(() => { this.setSort(value); });
  }

  @Builder
  navItem(label: string, iconLine: Resource, iconFill: Resource, index: number) {
    Column({ space: 3 }) {
      SymbolGlyph(this.store.navTab === index ? iconFill : iconLine)
        .fontSize(23)
        .fontColor([this.store.navTab === index ? $r('app.color.tab_selected') : $r('app.color.tab_unselected')])
      Text(label).fontSize(11).maxLines(1)
        .fontColor(this.store.navTab === index ? $r('app.color.tab_selected') : $r('app.color.tab_unselected'))
    }
    .width(this.tabW).height(52).justifyContent(FlexAlign.Center)
    .onClick(() => this.applyTab(index));
  }

  /** 手指位置 → 滑块 x（让手指落在 Tab 中央，并限制在有效区间） */
  private moveIndicator(localX: number): void {
    const x: number = localX - this.tabW / 2;
    this.navIndicatorX = Math.max(0, Math.min(this.tabW * 2, x));
  }

  @Monitor('store.navTab')
  onNavTabChanged(): void {
    // 页面索引变了（点按 / 内容区左右滑动 / 其他页面调用）→ 底部导航与 Tabs 都跟上
    try {
      window.getLastWindow(this.getUIContext().getHostContext()).then((win: window.Window) => {
        win.setWindowSystemBarProperties({ statusBarColor: '#EBE1FA', statusBarContentColor: '#000000' });
      }).catch(() => {});
    } catch (error) { /* 忽略 */ }
    this.capsuleW = this.calcCapsuleW();
    this.navIndicatorX = this.store.navTab * this.tabW;
    try { this.tabsController.changeIndex(this.store.navTab); } catch (error) { /* 控制器未就绪时忽略 */ }
  }

  /** 胶囊宽度：屏宽约 66%，收在 240~256vp（精致悬浮岛比例），水平居中 */
  private calcCapsuleW(): number {
    return Math.max(240, Math.min(256, this.screenW * 0.66));
  }

  private applyTab(index: number): void {
    this.switchTabAnimated(index);
    this.store.navTab = index;
    try { this.tabsController.changeIndex(index); } catch (error) { /* 忽略 */ }
    animateTo({ duration: 220, curve: Curve.EaseOut }, () => {
      this.glowOn = false;
    });
  }


  /** 主 Tab 切换：克制微距平推 + 淡入淡出（固定底部导航） */
  private switchTabAnimated(index: number): void {
    if (index === this.store.navTab) return;
    this.tabGen++;
    if (this.tabTimer >= 0) { clearTimeout(this.tabTimer); this.tabTimer = -1; }
    const dir: number = index > this.store.navTab ? 1 : -1;
    // 立即切页，保证点击 100% 生效；再做一次克制滑入
    this.store.navTab = index;
    try { this.tabsController.changeIndex(index); } catch (error) { /* 忽略 */ }
    this.tabX = 18 * dir;
    this.tabOpacity = 0.35;
    this.getUIContext().animateTo({ duration: 220, curve: Curve.EaseOut }, () => {
      this.tabX = 0;
      this.tabOpacity = 1;
    });
    this.tabTimer = -1;
  }


  private openPicker(): void { router.pushUrl({ url: 'pages/PresetPickerPage' }); }
  private async deleteItem(id: number): Promise<void> {
    const item = await SubscriptionDao.get(this.context(), id);
    if (item !== null && item.calendarEventId.length > 0) {
      try { await CalendarSyncService.removeBillEvent(this.context(), item.calendarEventId); }
      catch (calendarError) { console.error('删除系统日历事件失败:', JSON.stringify(calendarError)); }
      // 事件已删掉，把 id 清空，这样从垃圾桶恢复时才会重新建事件
      item.calendarEventId = '';
      await SubscriptionDao.update(this.context(), item);
    }
    // P1-3：改成软删除 → 进「最近删除」，30 天内可恢复
    await SubscriptionDao.softDelete(this.context(), id);
    // 删掉的订阅不能再提醒，重排一次通知
    try { await Scheduler.schedule(this.context()); }
    catch (notifyError) { console.error('删除后重排提醒失败:', JSON.stringify(notifyError)); }
    await this.store.reloadAll();
  }
  private async confirmPaid(id: number): Promise<void> {
    await new RenewalProcessor(new RenewalRuntime(this.context()), new RenewalRuntime(this.context())).confirmPaid(id);
    // 付款后扣款日已往后推，提醒也要跟着重排
    try { await Scheduler.schedule(this.context()); }
    catch (notifyError) { console.error('付款后重排提醒失败:', JSON.stringify(notifyError)); }
    await this.store.reloadAll();
  }
  /** 自定义排序：与相邻项交换 sortIndex 并写库 */
  private async moveItem(id: number, delta: number): Promise<void> {
    const list = this.sortedItems(this.visibleItems());
    const index = list.findIndex((item: SubscriptionItem) => item.id === id);
    const target = index + delta;
    if (index < 0 || target < 0 || target >= list.length) return;
    const current = list[index]; const other = list[target];
    const tmp = current.sortIndex; current.sortIndex = other.sortIndex; other.sortIndex = tmp;
    await SubscriptionDao.update(this.context(), current);
    await SubscriptionDao.update(this.context(), other);
    await this.store.reloadAll();
  }

  private async persistCurrency(value: string): Promise<void> {
    this.store.displayCurrency = value;
    if (this.settings === null) this.settings = await SettingsManager.create(this.context());
    await this.settings.setCurrency(value);
  }
  private openTab(url: string): void { router.pushUrl({ url: url }); }
  /** 主内容区微距平推（底部导航独立，不参与动画） */


  private switchTab(index: number): void { this.store.navTab = index; try { this.tabsController.changeIndex(index); } catch (error) { /* 忽略 */ } }
  build() {
    Stack({ alignContent: Alignment.Bottom }) {
    GlassBackdrop({ simple: this.store.simpleMode, topInset: this.safeTop })
    // 状态栏实体遮罩（画与页面顶完全相同的底色+光晕，避免色差横线）
    Row()
    .width('100%').height(this.safeTop > 0 ? this.safeTop : 44)
    
    .backgroundColor(Color.Transparent)
    .position({ x: 0, y: 0 })
    .zIndex(30)
    .hitTestBehavior(HitTestMode.None)
    Stack() {
      if (this.store.navTab === 0) {
      Scroll() {
        Column({ space: 14 }) {
          Row({ space: 10 }) {
            Text('我的订阅').fontSize(24).fontWeight(FontWeight.Bold).fontColor($r('app.color.text_primary')).layoutWeight(1).maxLines(1);
            // 右上角「添加订阅」按钮：紫蓝渐变胶囊（不要加号、不要方角）
            Text('添加订阅').fontSize(13).fontWeight(FontWeight.Medium).fontColor('#FFFFFF')
              .textAlign(TextAlign.Center).maxLines(1)
              .height(34).padding({ left: 16, right: 16 }).borderRadius(17)
              .linearGradient({ angle: 120, colors: [['#6D5CE7', 0], ['#8B5CF6', 1]] })
              .shadow({ radius: 10, color: '#4D6D5CE7', offsetY: 4 })
              .scale({ x: this.plusPressed ? 0.92 : 1, y: this.plusPressed ? 0.92 : 1 })
              .animation({ duration: 140, curve: Curve.EaseOut })
              .onTouch((event: TouchEvent) => {
                if (event.type === TouchType.Down) { this.plusPressed = true; }
                else if (event.type === TouchType.Up || event.type === TouchType.Cancel) {
                  animateTo({ duration: 160, curve: Curve.EaseOut }, () => { this.plusPressed = false; });
                }
              })
              .onClick(() => this.openPicker())
          }.width('100%')
          SummaryHeader({ items: [...this.store.activeSubs, ...this.store.activeInstallments], period: this.period, currency: this.store.displayCurrency,
            onPeriodChange: (period: SummaryPeriod) => { this.period = period; },
            onCurrencyChange: (currency: string) => { this.persistCurrency(currency); },
            onStats: () => this.switchTab(1) })
          if (this.store.filterDay > 0) {
            Row({ space: 6 }) {
              Text(`正在查看 ${LocalDateLite.fromEpochDay(this.store.filterDay).month}月${LocalDateLite.fromEpochDay(this.store.filterDay).day}日 账单`)
                .fontSize(12).fontColor($r('app.color.text_primary')).layoutWeight(1).maxLines(1);
              Text('× 显示全部').fontSize(12).fontColor($r('app.color.accent')).maxLines(1)
                .onClick(() => { this.store.filterDay = 0; this.dayBillIds = []; this.pendingDayIds = []; });
            }.width('100%').padding(10).borderRadius(12).backgroundColor($r('app.color.bg_card'));
          }
          Row({ space: 8 }) {
            // P0-1：去掉「自动/手动」（用户看不懂区别），只留「全部」+「排序菜单」
            Text('全部').fontSize(13).fontColor($r('app.color.text_on_accent'))
              .backgroundColor($r('app.color.accent')).borderRadius(18)
              .padding({ left: 15, right: 15, top: 8, bottom: 8 });
            if (this.categoryFilter !== '') {
              Text() {
                SymbolSpan($r('sys.symbol.xmark')).fontSize(12).fontColor([$r('app.color.text_on_accent')])
                Span(` 分类:${this.categoryFilter}`)
              }.fontSize(12).fontColor($r('app.color.text_on_accent')).backgroundColor('#0F9D8A')
                .accessibilityText(`清除分类筛选，${this.categoryFilter}`)
                .borderRadius(18).padding({ left: 12, right: 12, top: 8, bottom: 8 })
                .onClick(() => { this.categoryFilter = ''; });
            }
            Text(`排序：${this.sortLabel()} ▾`).fontSize(12).fontColor($r('app.color.text_primary'))
              .backgroundColor($r('app.color.bg_card')).borderRadius(18)
              .border({ width: 1, color: $r('app.color.bg_chip') })
              .padding({ left: 12, right: 12, top: 8, bottom: 8 })
              .bindMenu(this.sortMenu());
          }.width('100%').justifyContent(FlexAlign.Start)
          if (!this.store.loaded) {
            Text('正在加载订阅…').fontColor('#6B7280').maxLines(1);
          } else if (this.visibleItems().length === 0) {
            Column({ space: 10 }) {
              Text(this.categoryFilter !== '' ? `没有${this.categoryFilter}分类的订阅` : '还没有订阅').fontSize(18).fontWeight(FontWeight.Medium).fontColor($r('app.color.text_primary')).maxLines(1);
              Text('添加订阅后，这里会显示扣款日期和周期支出。').fontSize(13).fontColor($r('app.color.text_secondary')).maxLines(2);
              Button('添加订阅').fontColor('#FFFFFF').backgroundColor('#4F46E5').onClick(() => this.openPicker());
            }.width('100%').padding(22).backgroundColor($r('app.color.bg_card')).borderRadius(18).alignItems(HorizontalAlign.Start);
          } else {
            ForEach(this.sortedItems(this.visibleItems()), (item: SubscriptionItem) => {
              SubscriptionCard({ item: item, displayCurrency: this.store.displayCurrency, pendingOnDay: this.pendingDayIds.includes(item.id),
                manualMode: this.sortOrder === 'MANUAL',
                onOpen: (id: number) => this.openEdit(id), onDelete: (id: number) => this.deleteItem(id),
                onConfirmPaid: (id: number) => { this.confirmPaid(id); },
                onMoveUp: (id: number) => { this.moveItem(id, -1); },
                onMoveDown: (id: number) => { this.moveItem(id, 1); } });
            }, (item: SubscriptionItem) => `${item.id}_${item.iconValue}_${this.store.filterDay}_${item.nextBillingDay}_${item.cycleCount}_${item.cycleUnit}_${item.amount}_${item.currency}_${this.pendingDayIds.includes(item.id)}`);
          }
        }.width('100%').constraintSize({ maxWidth: 1000 }).margin({ left: 'auto', right: 'auto' }).padding({ top: 50, left: 18, right: 18, bottom: 96 });
      }.width('100%').height('100%').scrollBar(BarState.Off).align(Alignment.TopStart)
        .scrollable(ScrollDirection.Vertical).edgeEffect(EdgeEffect.None).friction(0.6);
      } else if (this.store.navTab === 1) {
        StatsPage()
      } else {
        SettingsPage()
      }
    }.translate({ x: this.tabX }).opacity(this.tabOpacity).width('100%').height('100%')
      // 底部毛玻璃胶囊：收窄为「悬浮岛」（240~256vp），内部仅系统 SymbolGlyph 图标 + 文字 + 跟手光晕
      Stack({ alignContent: Alignment.Start }) {
        // 跟手光晕（羽化半径约 60vp，松手 220ms 熄灭）
        Row()
          .width(120).height(60).borderRadius(30)
          .radialGradient({ center: ['50%', '50%'], radius: 60,
            colors: [['#663B82F6', 0], ['#263B82F6', 0.55], ['#003B82F6', 1]] })
          .translate({ x: this.glowX - 60 })
          .opacity(this.glowOn ? 1 : 0)
          .animation({ duration: 220, curve: Curve.EaseOut })
          .hitTestBehavior(HitTestMode.None)

        Row() {
          this.navItem('首页', $r('sys.symbol.house'), $r('sys.symbol.house_fill'), 0)
          this.navItem('统计', $r('sys.symbol.ranking'), $r('sys.symbol.ranking_fill'), 1)
          this.navItem('设置', $r('sys.symbol.gearshape'), $r('sys.symbol.gearshape_fill'), 2)
        }
        .width(this.capsuleW - 24)
        .onTouch((event: TouchEvent) => {
          // 抬起时 touches 为空，必须回退 changedTouches，否则松手不切页
          const touch = event.touches.length > 0 ? event.touches[0] : event.changedTouches[0];
          if (touch === undefined) return;
          if (event.type === TouchType.Down || event.type === TouchType.Move) {
            this.glowX = touch.x + 12;
            this.glowOn = true;
          } else if (event.type === TouchType.Up || event.type === TouchType.Cancel) {
            const target: number = Math.max(0, Math.min(2, Math.round(touch.x / this.tabW)));
            this.applyTab(target);
          }
        })
      }
      .width(this.capsuleW).height(60).padding({ left: 12, right: 12, top: 4, bottom: 4 }).borderRadius(30)
      .backgroundColor(Color.Transparent)
      .backgroundEffect({ radius: 36, saturation: 1.5, brightness: 1.0, color: $r('app.color.nav_glass_fill') })
      .clip(true)
      .border({ width: 0.7, color: $r('app.color.nav_glass_stroke') })
      .shadow({ radius: 18, color: $r('app.color.nav_glass_shadow'), offsetY: 6 })
      .margin({ bottom: 18 }).alignSelf(ItemAlign.Center);
    }.width('100%').height('100%')
      .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM]);
  }

  @Builder private tabButton(title: string, selected: boolean, action: () => void) {
    Text(title).fontSize(13).fontColor(selected ? '#FFFFFF' : '#6B7280').textAlign(TextAlign.Center)
      .layoutWeight(1).height(42).borderRadius(22).backgroundColor(selected ? '#4F46E5' : '#00FFFFFF')
      .padding({ top: 12 }).onClick(action);
  }
}


