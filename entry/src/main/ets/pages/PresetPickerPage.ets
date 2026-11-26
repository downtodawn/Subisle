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
  private categories: string[] = ['影视', '音乐', 'AI', '云存储', '购物', '社交', '游戏', '学习', '出行'];
  private scroller: Scroller = new Scroller();
  private tabScroller: Scroller = new Scroller();
  /** 防止「点标签 → 滚动 → 又回写高亮」的抖动 */

  private tabs(): string[] {
    return ['全部'].concat(this.categories);
  }

  private countOf(category: string): number {
    if (category === '全部') return PRESET_APPS.length;
    return PRESET_APPS.filter((item: PresetApp) => item.category === category).length;
  }

  /** 分区：搜索 → 结果段；选中某分类 → 只看该类；「全部」→ 按分类分组完整展示 */
  private sections(): string[] {
    if (this.keyword.trim().length > 0) return ['搜索结果'];
    if (this.activeIndex > 0 && this.activeIndex <= this.categories.length) {
      return [this.categories[this.activeIndex - 1]];
    }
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

  /** 点分类标签 = 直接筛选（彻底避免锚点偏移）；并把标签栏当前项居中 */
  private jumpTo(index: number): void {
    this.activeIndex = index;
    this.keyword = '';
    // 内容长度变化后回顶：用 scrollEdge(Top)，比 scrollTo(0) 更能把偏移夹回合法范围
    try { this.scroller.scrollEdge(Edge.Top); }
    catch (error) { console.error('回到顶部失败:', JSON.stringify(error)); }
    setTimeout(() => {
      try { this.scroller.scrollEdge(Edge.Top); }
      catch (error) { /* 忽略 */ }
    }, 120);
    const chipPosition: number | undefined = this.chipX.get(index);
    if (chipPosition !== undefined) {
      try { this.tabScroller.scrollTo({ xOffset: Math.max(0, chipPosition - 120), yOffset: 0, animation: true }); }
      catch (error) { console.error('标签栏滑动失败:', JSON.stringify(error)); }
    }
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
        .fadingEdge(true, { fadingEdgeLength: LengthMetrics.vp(36) })
        .margin({ bottom: 10 })
      }

      // 内容：全部软件 + 各分类，连续往下翻
      Scroll(this.scroller) {
        Column() {
        // 「＋ 自定义订阅」独立置顶入口（不属于任何分类）
        if (this.keyword.trim().length === 0) {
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

        ForEach(this.sections(), (section: string, index: number) => {
          Column({ space: 8 }) {
              Row({ space: 8 }) {
                Text(this.sectionTitle(section)).fontSize(16).fontWeight(FontWeight.Medium)
                  .fontColor($r('app.color.text_primary')).maxLines(1)
                Text(`${this.listOf(section).length}`).fontSize(11)
                  .fontColor($r('app.color.text_secondary')).maxLines(1)
              }.width('100%').justifyContent(FlexAlign.Start)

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
        }, (section: string) => section)
        }.width('100%').padding({ bottom: 40 })
      }
      .width('100%')
      .layoutWeight(1)
      .scrollBar(BarState.Off)
      .align(Alignment.TopStart)   // 内容比视口矮时也顶部对齐，避免整屏空白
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
