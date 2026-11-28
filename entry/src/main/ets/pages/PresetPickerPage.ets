import { router, LengthMetrics } from '@kit.ArkUI';
import { common } from '@kit.AbilityKit';
import { window } from '@kit.ArkUI';
import { display } from '@kit.ArkUI';
import { PRESET_APPS, PresetApp } from '../data/Presets';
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
  private categories: string[] = ['影视', '音乐', 'AI', '云存储', '购物', '社交', '游戏', '学习', '出行'];
  private scroller: Scroller = new Scroller();
  private tabScroller: Scroller = new Scroller();
  /** 防止「点标签 → 滚动 → 又回写高亮」的抖动 */

  private tabs(): string[] {
    return this.categories;
  }

  private countOf(category: string): number {
    if (category === '全部') return PRESET_APPS.length;
    return PRESET_APPS.filter((item: PresetApp) => item.category === category).length;
  }

  /** 分区：搜索 → 结果段；否则始终完整展示 9 个分类分组（与标签 1:1 对应） */
  private sections(): string[] {
    if (this.keyword.trim().length > 0) return ['搜索结果'];
    return this.categories;
  }

  private listOf(section: string): PresetApp[] {
    const word: string = this.keyword.trim().toLowerCase();
    if (word.length > 0) {
      return PRESET_APPS.filter((item: PresetApp) =>
        item.name.toLowerCase().includes(word) || item.category.toLowerCase().includes(word));
    }
    return PRESET_APPS.filter((item: PresetApp) => item.category === section);
  }

  private sectionTitle(section: string): string {
    if (section === '搜索结果') return `搜索结果 ${this.listOf(section).length}`;
    return section;
  }


  /** 每个分类胶囊的横向 x（用于让顶部标签栏自动滑动到当前分类） */
  private chipX: Map<number, number> = new Map<number, number>();
  private sectionY: Map<number, number> = new Map<number, number>();
  private contentH: number = 0;
  private listHeight: number = 0;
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
    try {
      this.scroller.scrollToIndex(index, true, ScrollAlign.START);
    } catch (error) { console.error('跳转分组失败:', JSON.stringify(error)); }
    // 只有用户再次按下列表才解锁（见 Scroll.onTouch），点击后标签稳稳停住
    this.flashSection = this.categories[index] ?? '';
    setTimeout(() => { this.flashSection = ''; }, 600);
    this.centerChip(index);
  }

  /** 滚动跟随：把当前分组同步到标签并让标签栏居中 */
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
  private applyBottomAwareIndex(firstIndex: number): void {
    const last: number = this.categories.length - 1;
    const line: number = this.listHeight * 0.30;
    let target: number = Math.max(0, Math.min(last, firstIndex));
    try {
      const items = this.categories.length;
      const travel = this.scroller.getItemRect(last);
      if (travel.height > 0 && travel.y + travel.height <= this.listHeight + 8) {
        target = last;
      } else {
        const from: number = Math.max(0, firstIndex - 1);
        const to: number = Math.min(items - 1, firstIndex + 1);
        for (let i = from; i <= to; i++) {
          const rect = this.scroller.getItemRect(i);
          if (rect.height > 0 && rect.y <= line) target = i;
        }
      }
    } catch (error) { /* 布局未就绪 */ }
    if (target !== this.activeIndex) this.syncActive(target);
  }

  /** Scroll 没有 onScrollIndex：200ms 轮询偏移量，算当前分组并让标签跟随 */
  private startPolling(): void {
    this.stopPolling();
    this.pollTimer = setInterval(() => {
      if (this.isManualClick) return;
      try {
        const offset: number = this.scroller.currentOffset().yOffset;
        const maxOffset: number = Math.max(0, this.contentH - this.viewportH);
        const remain: number = maxOffset - offset;
        let current: number = 0;
        this.categories.forEach((section: string, index: number) => {
          const y: number | undefined = this.sectionY.get(index);
          if (y !== undefined && offset + 90 >= y) current = index;
        });
        // 还没真正触底时，别把最后一项（出行）点亮：让它停在「学习」
        if (remain > 12 && current >= this.categories.length - 1) current = this.categories.length - 2;
        // 触底则点亮最后一项
        if (remain <= 12) current = this.categories.length - 1;
        this.syncActive(current);
      } catch (error) { /* 滚动器未就绪 */ }
    }, 200);
  }

  private stopPolling(): void {
    if (this.pollTimer !== -1) { clearInterval(this.pollTimer); this.pollTimer = -1; }
  }

  aboutToAppear(): void {
    this.initSafeTop();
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
        Text('🔍').fontSize(14).maxLines(1).opacity(0.6)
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

      // 内容：List（每组一个 ListItem），滚动高亮用 getItemRect 精确判定
      List({ scroller: this.scroller, space: 0 }) {
        if (this.keyword.trim().length > 0) {
          ListItem() {
            this.resultGrid(this.listOf('搜索结果'), '搜索结果')
          }
        } else {
          ForEach(this.categories, (section: string) => {
            ListItem() {
              Column() {
                this.groupHeader(section)
                this.groupGrid(section)
              }.width('100%')
            }
          }, (section: string) => section)
        }
      }
      .width('100%')
      .layoutWeight(1)
      .scrollBar(BarState.Off)
      .cachedCount(2)
      .edgeEffect(EdgeEffect.None)
      .onAreaChange((_o: Area, na: Area) => {
        const h: number = Number(na.height);
        if (!Number.isNaN(h)) this.listHeight = h;
      })
      .onScrollIndex((first: number) => {
        this.lastFirstIndex = first;
        if (this.isManualClick) return;      // 点击锁定期间不回写
        this.syncActive(first);              // 标题越过视口顶部的那个分组 = 当前高亮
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
