import { router, LengthMetrics } from '@kit.ArkUI';
import { common } from '@kit.AbilityKit';
import { window } from '@kit.ArkUI';
import { display } from '@kit.ArkUI';
import { PRESET_APPS, PresetApp, visiblePresets } from '../data/Presets';
import { hasPresetIcon, presetIcon } from '../data/PresetIcons';
import { GlassBackdrop } from '../components/GlassBackdrop';
import { AppStore } from '../state/AppStore';

/**
 * 添加订阅第一步：先选「订阅服务」。
 * 布局照安卓原版：
 *  - 顶部搜索框
 *  - 一排（单行、可横向滑动）分类标签，滚动内容时对应标签自动高亮
 *  - 「自定义订阅」入口
 *  - 内容为「全部软件 + 各分类」的连续分区，往下翻到哪一段，上面标签就亮哪个
 * 选中某个服务 → 带 presetKey 进表单页；选自定义 → 空白表单。
 */
@Entry
@ComponentV2
struct PresetPickerPage {
  @Local keyword: string = '';
  @Local safeTop: number = 0;
  @Local activeIndex: number = 0;
  @Local store: AppStore = AppStore.getInstance();
  /** 点击标签触发的代码滚动锁（350ms 内忽略 onScrollIndex） */
  private isManualClick: boolean = false;
  private categories: string[] = ['影视', '音乐', 'AI', '云存储', '购物', '社交', '游戏', '学习', '出行', '网络服务'];
  private scroller: Scroller = new Scroller();
  private tabScroller: Scroller = new Scroller();
  /** 防止「点标签 → 滚动 → 又回写高亮」的抖动 */

  private tabs(): string[] {
    return this.categories;
  }

  private countOf(category: string): number {
    if (category === '全部') return visiblePresets().length;
    return visiblePresets().filter((item: PresetApp) => item.category === category).length;
  }

  /** 分区：搜索 → 结果段；否则始终完整展示 9 个分类分组（与标签 1:1 对应） */
  private sections(): string[] {
    if (this.keyword.trim().length > 0) return ['搜索结果'];
    return this.categories;
  }

  private listOf(section: string): PresetApp[] {
    const word: string = this.keyword.trim().toLowerCase();
    if (word.length > 0) {
      return visiblePresets().filter((item: PresetApp) =>
        item.name.toLowerCase().includes(word) || item.category.toLowerCase().includes(word));
    }
    return visiblePresets().filter((item: PresetApp) => item.category === section);
  }

  private sectionTitle(section: string): string {
    if (section === '搜索结果') return `搜索结果 ${this.listOf(section).length}`;
    return section;
  }


  /** 每个分类胶囊的横向 x（用于让顶部标签栏自动滑动到当前分类） */
  private chipX: Map<number, number> = new Map<number, number>();
  private sectionY: Map<number, number> = new Map<number, number>();
  private contentH: number = 0;
  private viewportHeight: number = 0;
  /** 9 个分组的真实高度（vp），未测到前用 0 兜底 */
  private groupHeights: number[] = [0, 0, 0, 0, 0, 0, 0, 0, 0];
  private lastFirstIndex: number = 0;
  private viewportH: number = 0;
  /** 点击分类后的标题高亮（600ms） */
  @Local flashSection: string = '';

  /** 各分区在内容容器里的真实 y 坐标（onAreaChange 实测，用于精确跳转） */

  // 估算行高（vp）：器格 88 / 分区标题 26 / 分区间距 14 / 自定义 banner 78
  private readonly ROW_H: number = 104;
  private readonly TITLE_H: number = 34;
  private readonly SECTION_GAP: number = 14;
  private readonly BANNER_H: number = 96;

  private rowsOf(section: string): number {
    return Math.ceil(this.listOf(section).length / 4);
  }

  private heightOf(section: string, index: number): number {
    return this.TITLE_H + this.rowsOf(section) * this.ROW_H + (index === 0 ? this.BANNER_H : 0) + this.SECTION_GAP;
  }

  /** 点分类标签 = 精准跳到该分组标题顶部；锁定高亮直到用户再次手动触摸列表 */
  private jumpTo(index: number): void {
    this.activeIndex = index;
    this.keyword = '';
    this.isManualClick = true;
    let y: number = 0;
    for (let i = 0; i < index; i++) y += (this.groupHeights[i] > 0 ? this.groupHeights[i] : 240);
    if (index === this.categories.length - 1) y = 999999;   // 最后一个分类：直接触底，避免高度估算偏差
    try {
      this.scroller.scrollTo({ xOffset: 0, yOffset: y, animation: true });
    } catch (error) { console.error('跳转分组失败:', JSON.stringify(error)); }
    // 自动滚动期间锁 300ms，之后交还给滚动监听
    setTimeout(() => { this.isManualClick = false; }, 300);
    // 只有用户再次按下列表才解锁（见 Scroll.onTouch），点击后标签稳稳停住
    this.flashSection = this.categories[index] ?? '';
    setTimeout(() => { this.flashSection = ''; }, 600);
    this.centerChip(index);
  }

  /** 滚动跟随：把当前分组同步到标签并让标签栏居中 */
  /** 记录某分组高度 */
  private setGroupHeight(index: number, h: number): void {
    if (index < 0 || index >= this.groupHeights.length) return;
    this.groupHeights[index] = h;
  }

  /** 总内容高度（未测到的分组用已知值兜底） */
  private totalGroupHeight(): number {
    let sum: number = 0;
    let known: number = 0;
    let knownCount: number = 0;
    for (const h of this.groupHeights) {
      if (h > 0) { sum += h; known = h; knownCount++; }
    }
    const fallback: number = knownCount > 0 ? known : 240;
    return sum + fallback * (this.groupHeights.length - knownCount);
  }

  /** 全局扫描线：progress 越靠底越大，扫描点落在哪个分组就高亮哪个（无末段特判） */
  private applyScanLine(): void {
    const total: number = this.totalGroupHeight();
    const viewport: number = this.viewportHeight > 0 ? this.viewportHeight : 700;
    const maxScroll: number = Math.max(1, total - viewport);
    let offset: number = 0;
    try { offset = this.scroller.currentOffset().yOffset; } catch (error) { return; }
    const clamped: number = Math.max(0, Math.min(offset, maxScroll));
    // 触底判定：剩余可滚动距离 <= 16vp，强制高亮最后一个分类（网络服务）
    if (maxScroll - clamped <= 16) {
      this.syncActive(this.categories.length - 1);
      return;
    }
    const progress: number = clamped / maxScroll;
    const scanY: number = Math.min(total - 1, clamped + progress * viewport);
    let acc: number = 0;
    let target: number = 0;
    for (let i = 0; i < this.groupHeights.length; i++) {
      const h: number = this.groupHeights[i] > 0 ? this.groupHeights[i] : 240;
      target = i;
      if (scanY >= acc && scanY < acc + h) break;
      acc += h;
    }
    if (target !== this.activeIndex) this.syncActive(target);
  }

  private syncActive(index: number): void {
    const maxIndex: number = this.categories.length - 1;
    if (index < 0 || index > maxIndex) return;
    if (index === this.activeIndex) return;
    this.activeIndex = index;
    this.centerChip(index);
  }

  /** 让顶部分类栏把第 index 个标签滑到可见区域中间 */
  private centerChip(index: number): void {
    const position: number | undefined = this.chipX.get(index);
    if (position === undefined) return;
    try {
      this.tabScroller.scrollTo({ xOffset: Math.max(0, position - 120), yOffset: 0, animation: true });
    } catch (error) { console.error('标签栏滑动失败:', JSON.stringify(error)); }
  }

  private goCustom(): void {
    router.pushUrl({ url: 'pages/EditPage' });
  }

  private goPreset(preset: PresetApp): void {
    router.pushUrl({ url: 'pages/EditPage', params: { presetKey: preset.key } });
  }


  /** 分组标题（List 的 group header） */
  @Builder
  private groupHeader(section: string) {
    Row({ space: 8 }) {
      Text(section).fontSize(16).fontWeight(FontWeight.Medium)
        .fontColor(this.flashSection === section ? $r('app.color.accent') : $r('app.color.text_primary')).maxLines(1)
      Text(`${this.listOf(section).length}`).fontSize(11)
        .fontColor(this.flashSection === section ? $r('app.color.accent') : $r('app.color.text_secondary')).maxLines(1)
    }
    .width('100%').padding({ left: 18, right: 18, top: 14, bottom: 8 })
    .justifyContent(FlexAlign.Start)
    .borderRadius(10)
    .backgroundColor(this.flashSection === section ? '#223B82F6' : '#00000000')
    .animation({ duration: 200, curve: Curve.EaseOut })
  }

  /** 把一组图标按 4 个一行切成固定行（Row 定高，避免 Flex wrap 高度测量不准） */
  private groupRows(section: string): number[] {
    const count: number = this.listOf(section).length;
    const rows: number[] = [];
    for (let i = 0; i < Math.ceil(count / 4); i++) rows.push(i);
    return rows;
  }

  @Builder
  private groupGrid(section: string) {
    Column({ space: 2 }) {
      ForEach(this.groupRows(section), (row: number) => {
        Row() {
          ForEach(this.listOf(section).slice(row * 4, row * 4 + 4), (preset: PresetApp) => {
            this.presetTile(preset)
          }, (preset: PresetApp) => `${section}_${preset.key}`)
        }.width('100%').height(96).alignItems(VerticalAlign.Top)
      }, (row: number) => `${section}_row_${row}`)
    }
    .width('100%').padding({ left: 18, right: 18 })
  }

  /** 搜索结果网格 */
  @Builder
  private resultGrid(list: PresetApp[], section: string) {
    Column({ space: 8 }) {
      if (list.length === 0) {
        Text('没找到，试试右上角「＋ 自定义」').fontSize(12)
          .fontColor($r('app.color.text_secondary')).maxLines(1).width('100%')
      }
      Flex({ wrap: FlexWrap.Wrap, justifyContent: FlexAlign.Start }) {
        ForEach(list, (preset: PresetApp) => {
          this.presetTile(preset)
        }, (preset: PresetApp) => `${section}_${preset.key}`)
      }.width('100%')
    }
    .width('100%').padding({ left: 18, right: 18, top: 4, bottom: 20 }).alignItems(HorizontalAlign.Start)
  }

  @Builder
  private presetTile(preset: PresetApp) {
    Column({ space: 6 }) {
      if (hasPresetIcon(preset.key)) {
        Image(presetIcon(preset.key)).width(52).height(52).borderRadius(14).objectFit(ImageFit.Cover)
      } else {
        Text(preset.short).fontSize(20).fontWeight(FontWeight.Bold).fontColor('#FFFFFF')
          .width(52).height(52).textAlign(TextAlign.Center).borderRadius(14).backgroundColor(preset.color)
      }
      Text(preset.name).fontSize(11).fontColor($r('app.color.text_primary'))
        .maxLines(2).textOverflow({ overflow: TextOverflow.Ellipsis })
        .width('100%').textAlign(TextAlign.Center)
    }
    .width('25%').height(96).padding({ top: 8, bottom: 10 })
    .onClick(() => this.goPreset(preset));
  }

  /** 状态栏高度（vp）：整窗模式下手动补安全区 */
  private initSafeTop(): void {
    try {
      window.getLastWindow(this.getUIContext().getHostContext() as common.Context).then((win: window.Window) => {
        const area = win.getWindowAvoidArea(window.AvoidAreaType.TYPE_SYSTEM);
        this.safeTop = px2vp(area.topRect.height);
      }).catch((error: Error) => { console.error('读取状态栏高度失败:', JSON.stringify(error)); });
    } catch (error) {
      console.error('读取状态栏高度异常:', JSON.stringify(error));
    }
  }

  /**
   * 用 getItemRect 精确判定当前高亮：
   * 1) 「出行」底边贴着视口底（真触底）→ 高亮最后一项；
   * 2) 否则取「标题已经越过视口 30% 线」里最靠下的那一个分组（firstIndex 附近扫描，最多 3 次调用）。
   */

  /** Scroll 没有 onScrollIndex：200ms 轮询偏移量，算当前分组并让标签跟随 */
  private startPolling(): void {
    this.stopPolling();
    this.pollTimer = setInterval(() => {
      if (this.isManualClick) return;
      try {
        this.applyScanLine();
      } catch (error) { /* 滚动器未就绪 */ }
    }, 200);
  }

  private stopPolling(): void {
    if (this.pollTimer !== -1) { clearInterval(this.pollTimer); this.pollTimer = -1; }
  }

  aboutToAppear(): void {
    this.initSafeTop();
    this.startPolling();
  }

  private pollTimer: number = -1;

  build() {
    Stack({ alignContent: Alignment.TopStart }) {
      GlassBackdrop().expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM])
      Column() {
      // 顶部：返回 + 标题
      Row({ space: 10 }) {
        Text('‹').fontSize(28).fontColor($r('app.color.text_primary')).maxLines(1)
          .onClick(() => router.back())
        Text('添加订阅').fontSize(20).fontWeight(FontWeight.Bold).fontColor($r('app.color.text_primary'))
          .layoutWeight(1).maxLines(1)
        // 右上角：＋ 自定义（紫蓝渐变胶囊，缩小版）
        Row({ space: 3 }) {
          Text('＋').fontSize(14).fontWeight(FontWeight.Bold).fontColor('#FFFFFF').maxLines(1)
          Text('自定义').fontSize(13).fontWeight(FontWeight.Bold).fontColor('#FFFFFF').maxLines(1)
        }
        .height(32).padding({ left: 12, right: 13 }).borderRadius(16)
        .linearGradient({ angle: 90, colors: [['#6366F1', 0], ['#4F46E5', 1]] })
        .shadow({ radius: 8, color: '#334F46E5', offsetY: 3 })
        .onClick(() => this.goCustom())
      }.width('100%').padding({ top: this.safeTop + 8, bottom: 10, left: 18, right: 18 })

      // 搜索框
      Row({ space: 8 }) {
        SymbolGlyph($r('sys.symbol.magnifyingglass')).fontSize(14)
          .fontColor([$r('app.color.text_secondary')]).accessibilityLevel('no')
        TextInput({ text: this.keyword, placeholder: '搜索 Netflix、爱奇艺、夸克…' })
          .fontColor($r('app.color.text_primary'))
          .placeholderColor($r('app.color.text_secondary'))
          .backgroundColor(Color.Transparent)
          .layoutWeight(1)
          .onChange((value: string) => { this.keyword = value; this.activeIndex = 0; })
      }
      .width('100%').padding({ left: 12, right: 12 })
      .borderRadius(14).backgroundColor(Color.Transparent)
.backgroundEffect({ radius: 28, saturation: 1.5, brightness: 1.0, color: $r('app.color.glass_fill') })
.clip(true)
.border({ width: 0.8, color: $r('app.color.glass_stroke') })
.shadow({ radius: 24, color: $r('app.color.glass_shadow'), offsetY: 8 })
      .margin({ left: 18, right: 18, bottom: 10 })

      // 分类标签：单行横向滑动，滚动内容时自动高亮
      if (this.keyword.trim().length === 0) {
        // 分类标签：单行横滑 + 系统原生 fadingEdge 两端渐隐（自动适配深浅色、不挡点击）
        Scroll(this.tabScroller) {
          Row({ space: 8 }) {
            ForEach(this.tabs(), (title: string, index: number) => {
              Row() {
                Button(title).fontSize(13).fontWeight(FontWeight.Normal)
                  .fontColor(this.activeIndex === index ? '#FFFFFF' : $r('app.color.text_primary'))
                  .backgroundColor(this.activeIndex === index ? $r('app.color.accent') : $r('app.color.bg_chip'))
                  .borderRadius(18).height(38).padding({ left: 14, right: 14 })
                  .onClick(() => { this.jumpTo(index); })
              }.onAreaChange((oldArea: Area, newArea: Area) => {
                const x: number = Number(newArea.position.x);
                if (!Number.isNaN(x)) this.chipX.set(index, x);
              })
            }, (title: string) => title)
          }.padding({ left: 18, right: 18 })
        }
        .scrollable(ScrollDirection.Horizontal)
        .scrollBar(BarState.Off)
        .width('100%').height(46)
        .fadingEdge(true, { fadingEdgeLength: LengthMetrics.vp(44) })
        .margin({ bottom: 10 })
      }

      // 内容：Scroll + Column（不虚拟化，9 个分组高度全部可测；高亮用全局扫描线公式）
      Scroll(this.scroller) {
        Column() {
          if (this.keyword.trim().length > 0) {
            this.resultGrid(this.listOf('搜索结果'), '搜索结果')
          } else {
            ForEach(this.categories, (section: string, index: number) => {
              Column() {
                this.groupHeader(section)
                this.groupGrid(section)
              }
              .width('100%')
              .onAreaChange((_o: Area, na: Area) => {
                const h: number = Number(na.height);
                if (!Number.isNaN(h) && h > 0) this.setGroupHeight(index, h);
              })
            }, (section: string) => section)
          }
        }
        .width('100%').padding({ bottom: 120 })
      }
      .width('100%')
      .layoutWeight(1)
      .scrollBar(BarState.Off)
      .align(Alignment.TopStart)
      .edgeEffect(EdgeEffect.None)
      .scrollable(ScrollDirection.Vertical)
      .onAreaChange((_o: Area, na: Area) => {
        const h: number = Number(na.height);
        if (!Number.isNaN(h) && h > 0) this.viewportHeight = h;
      })
      .onTouch((event: TouchEvent) => {
        if (event.type === TouchType.Down) this.isManualClick = false;
      })
    }
    .width('100%').height('100%')
    }
    .width('100%').height('100%')
  }
}

/** 分类标签（独立组件：@Param 变化才会真的重渲染，@Builder 内联在本机不刷新高亮） */
@ComponentV2
struct CategoryChip {
  @Param title: string = '';
  @Param active: boolean = false;
  @Event onTap: () => void = () => {};

  build() {
    Row() {
      Text(this.title).fontSize(13).maxLines(1)
        .fontColor(this.active ? '#FFFFFF' : $r('app.color.text_primary'))
    }
    .padding({ left: 13, right: 13, top: 8, bottom: 8 })
    .backgroundColor(this.active ? $r('app.color.accent') : Color.Transparent)
    .backgroundEffect(this.active ? undefined : { radius: 24, saturation: 1.45, brightness: 1.0, color: $r('app.color.glass_fill') })
    .borderRadius(18)
    .clip(true)
    .border({ width: this.active ? 0 : 0.8, color: $r('app.color.glass_stroke') })
    .margin({ right: 8 })
    .onClick(() => this.onTap())
  }
}
