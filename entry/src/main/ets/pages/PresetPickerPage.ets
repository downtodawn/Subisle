import { router, promptAction } from '@kit.ArkUI';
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
  private categories: string[] = ['影视', '音乐', 'AI', '云存储', '购物', '社交', '游戏', '学习', '出行'];
  private scroller: Scroller = new Scroller();
  private tabScroller: Scroller = new Scroller();
  /** 防止「点标签 → 滚动 → 又回写高亮」的抖动 */
  private jumping: boolean = false;

  private tabs(): string[] {
    return this.categories;
  }

  private countOf(category: string): number {
    if (category === '全部') return PRESET_APPS.length;
    return PRESET_APPS.filter((item: PresetApp) => item.category === category).length;
  }

  /** 分区：搜索 → 结果段；否则按分类分组完整展示（标签只是锚点，不筛选） */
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

  /** 底部占位高度：留出大半屏，保证最后一个分区也能滚到顶部 */
  private viewportGuess(): number {
    try {
      const d = display.getDefaultDisplaySync();
      const screenVp: number = d.height / d.densityPixels;
      return Math.round(screenVp * 0.60);
    } catch (error) {
      return 560;
    }
  }

  /** 每个分类胶囊的横向 x（用于让顶部标签栏自动滑动到当前分类） */
  private chipX: Map<number, number> = new Map<number, number>();

  /** 各分区在内容容器里的真实 y 坐标（onAreaChange 实测，用于精确跳转） */
  private sectionY: Map<number, number> = new Map<number, number>();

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

  /** 按滚动偏移量 + 实测分区坐标算出当前分区 */
  private syncByOffset(offset: number): void {
    if (this.jumping) return;
    const list: string[] = this.sections();
    let index: number = 0;
    for (let i = 0; i < list.length; i++) {
      const y: number | undefined = this.sectionY.get(i);
      if (y === undefined) continue;
      // 分区顶部越过视口顶部往上一点点就算「当前分区」
      if (offset + 60 >= y) index = i;
    }
    this.syncActive(index);
  }

  /** 内容滚到第几段，就把上面第几个标签点亮并居中 */
  private syncActive(index: number): void {
    if (this.jumping) return;
    const maxIndex: number = this.sections().length - 1;
    if (index > maxIndex) index = maxIndex;
    if (index === this.activeIndex) return;
    this.activeIndex = index;
    // 让顶部标签栏自动滑到当前分类（Scroll 没有 scrollToIndex，用实测 x 做 scrollTo）
    const chipPosition: number | undefined = this.chipX.get(index);
    if (chipPosition !== undefined) {
      const target: number = Math.max(0, chipPosition - 120);
      try { this.tabScroller.scrollTo({ xOffset: target, yOffset: 0, animation: true }); }
      catch (error) { console.error('标签栏滑动失败:', JSON.stringify(error)); }
    }
  }

  /** 点分类标签 = 锚点跳转：滚到对应分区，并让标签栏把当前项居中 */
  private jumpTo(index: number): void {
    this.activeIndex = index;
    this.keyword = '';
    this.jumping = true;
    // 用累计高度算目标偏移（比实测坐标稳，实测在滚动态下会偏）
    let target: number = 0;
    const list: string[] = this.sections();
    for (let i = 0; i < index && i < list.length; i++) target += this.heightOf(list[i], i);
    try {
      this.scroller.scrollTo({ xOffset: 0, yOffset: Math.max(0, target), animation: true });
    } catch (error) { console.error('分区跳转失败:', JSON.stringify(error)); }
    const chipPosition: number | undefined = this.chipX.get(index);
    if (chipPosition !== undefined) {
      try { this.tabScroller.scrollTo({ xOffset: Math.max(0, chipPosition - 120), yOffset: 0, animation: true }); }
      catch (error) { console.error('标签栏滑动失败:', JSON.stringify(error)); }
    }
    // 400ms 内不按滚动位置回写，避免刚点亮的标签被弹回去
    setTimeout(() => { this.jumping = false; }, 400);
  }

  private goCustom(): void {
    router.pushUrl({ url: 'pages/EditPage' });
  }

  private goPreset(preset: PresetApp): void {
    router.pushUrl({ url: 'pages/EditPage', params: { presetKey: preset.key } });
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
    .width('25%').padding({ top: 8, bottom: 10 })
    .onClick(() => this.goPreset(preset));
  }

  /** 内容滚动时按偏移量更新标签（Scroll 的 onScroll 在本机不触发，用 200ms 轮询） */
  private startPolling(): void {
    this.stopPolling();
    this.pollTimer = setInterval(() => {
      try {
        const offset: number = this.scroller.currentOffset().yOffset;
        this.syncByOffset(offset);
      } catch (error) { /* 滚动器未就绪时忽略 */ }
    }, 200);
  }

  private stopPolling(): void {
    if (this.pollTimer !== -1) {
      clearInterval(this.pollTimer);
      this.pollTimer = -1;
    }
  }

  private pollTimer: number = -1;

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

  aboutToAppear(): void {
    this.initSafeTop();
    this.startPolling();
  }

  aboutToDisappear(): void {
    this.stopPolling();
  }

  build() {
    Stack({ alignContent: Alignment.TopStart }) {
      GlassBackdrop().expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM])
      Column() {
      // 顶部：返回 + 标题
      Row({ space: 12 }) {
        Text('‹').fontSize(28).fontColor($r('app.color.text_primary')).maxLines(1)
          .onClick(() => router.back())
        Text('添加订阅').fontSize(20).fontWeight(FontWeight.Bold).fontColor($r('app.color.text_primary')).maxLines(1)
      }.width('100%').padding({ top: this.safeTop + 8, bottom: 10, left: 18, right: 18 })

      // 搜索框
      Row({ space: 8 }) {
        Text('🔍').fontSize(14).maxLines(1).opacity(0.6)
        TextInput({ text: this.keyword, placeholder: '搜索 Netflix、爱奇艺、紫卡…' })
          .fontColor($r('app.color.text_primary'))
          .placeholderColor($r('app.color.text_secondary'))
          .backgroundColor(Color.Transparent)
          .layoutWeight(1)
          .onChange((value: string) => { this.keyword = value; this.activeIndex = 0; this.scroller.scrollToIndex(0); })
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
        // 分类标签：单行横滑；两端加渐隐遮罩（不挡触摸）
        Stack({ alignContent: Alignment.Start }) {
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

          // 左右边缘渐隐（HitTestMode.None：不拦截标签点击）
          Row().width(24).height(46)
            .linearGradient({ angle: 90, colors: [[$r('app.color.edge_fade'), 0], ['#00FFFFFF', 1]] })
            .enabled(false)
          Row() {
            Blank().layoutWeight(1)
            Row().width(24).height(46)
              .linearGradient({ angle: 90, colors: [['#00FFFFFF', 0], [$r('app.color.edge_fade'), 1]] })
          }
          .width('100%').height(46)
          .enabled(false)
        }
        .width('100%').height(46).margin({ bottom: 10 })
      }

      // 内容：全部软件 + 各分类，连续往下翻
      Scroll(this.scroller) {
        Column() {
        ForEach(this.sections(), (section: string, index: number) => {
          Column({ space: 8 }) {
              Row({ space: 8 }) {
                Text(this.sectionTitle(section)).fontSize(16).fontWeight(FontWeight.Medium)
                  .fontColor($r('app.color.text_primary')).maxLines(1)
                Text(`${this.listOf(section).length}`).fontSize(11)
                  .fontColor($r('app.color.text_secondary')).maxLines(1)
              }.width('100%').justifyContent(FlexAlign.Start)

              if (index === 0 && this.activeIndex === 0 && this.keyword.trim().length === 0) {
                // 自定义订阅入口（照安卓原版放在列表最上方）
                Row({ space: 12 }) {
                  Text('＋').fontSize(24).fontColor('#FFFFFF').width(44).height(44)
                    .textAlign(TextAlign.Center).borderRadius(12)
                    .backgroundColor('rgba(255,255,255,0.22)').maxLines(1)
                  Column({ space: 3 }) {
                    Text('自定义订阅').fontSize(16).fontWeight(FontWeight.Bold).fontColor('#FFFFFF').maxLines(1)
                    Text('不在列表里？手动填写名称、图标等信息').fontSize(11)
                      .fontColor('rgba(255,255,255,0.85)').maxLines(1)
                  }.layoutWeight(1).alignItems(HorizontalAlign.Start)
                }
                .width('100%').padding(14).borderRadius(16)
                .linearGradient({ angle: 120, colors: [['#6D5CE7', 0], ['#8B5CF6', 1]] })
                .onClick(() => this.goCustom())
              }

              Flex({ wrap: FlexWrap.Wrap, justifyContent: FlexAlign.Start }) {
                ForEach(this.listOf(section), (preset: PresetApp) => {
                  this.presetTile(preset)
                }, (preset: PresetApp) => `${section}_${preset.key}`)
              }.width('100%')

              if (this.listOf(section).length === 0) {
                Text('没找到，试试上面的「自定义订阅」').fontSize(12)
                  .fontColor($r('app.color.text_secondary')).maxLines(1).width('100%').padding({ top: 10, bottom: 10 })
              }
            }
            .width('100%').padding({ left: 18, right: 18 })
            .alignItems(HorizontalAlign.Start)
            .margin({ bottom: 14 })
            .onAreaChange((oldArea: Area, newArea: Area) => {
              // 记录布局坐标，供标签跳转精确定位
              const y: number = Number(newArea.position.y);
              if (!Number.isNaN(y)) this.sectionY.set(index, y);
            })
        }, (section: string) => section)
        // 底部撑高：保证最后一个分区也能滚到顶部，标签才会跟着亮
        Column().width('100%').height(this.viewportGuess())
        }.width('100%')
      }
      .width('100%')
      .layoutWeight(1)
      .scrollBar(BarState.Off)
      .edgeEffect(EdgeEffect.Spring)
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
