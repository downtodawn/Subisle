import { router } from '@kit.ArkUI';
import { PRESET_APPS, PresetApp } from '../data/Presets';
import { hasPresetIcon, presetIcon } from '../data/PresetIcons';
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
  @Local activeIndex: number = 0;
  @Local store: AppStore = AppStore.getInstance();
  private categories: string[] = ['影视', '音乐', 'AI', '云存储', '购物', '社交', '游戏', '学习', '出行'];
  private scroller: Scroller = new Scroller();
  private tabScroller: Scroller = new Scroller();
  /** 防止「点标签 → 滚动 → 又回写高亮」的抖动 */
  private jumping: boolean = false;

  private tabs(): string[] {
    return ['全部'].concat(this.categories);
  }

  private countOf(category: string): number {
    if (category === '全部') return PRESET_APPS.length;
    return PRESET_APPS.filter((item: PresetApp) => item.category === category).length;
  }

  /** 分区：搜索时只显示一个「搜索结果」段；否则「全部软件」+ 各分类 */
  private sections(): string[] {
    if (this.keyword.trim().length > 0) return ['搜索结果'];
    return ['全部'].concat(this.categories);
  }

  private listOf(section: string): PresetApp[] {
    const word: string = this.keyword.trim().toLowerCase();
    if (word.length > 0) {
      return PRESET_APPS.filter((item: PresetApp) =>
        item.name.toLowerCase().includes(word) || item.category.toLowerCase().includes(word));
    }
    if (section === '全部') return PRESET_APPS;
    return PRESET_APPS.filter((item: PresetApp) => item.category === section);
  }

  private sectionTitle(section: string): string {
    if (section === '搜索结果') return `搜索结果 ${this.listOf(section).length}`;
    if (section === '全部') return '全部软件';
    return section;
  }

  /** 内容滚到第几段，就把上面第几个标签点亮并居中 */
  private syncActive(index: number): void {
    if (this.jumping) return;
    if (index === this.activeIndex) return;
    this.activeIndex = index;
    try { this.tabScroller.scrollToIndex(index, true, ScrollAlign.CENTER); } catch (error) { }
  }

  private jumpTo(index: number): void {
    this.activeIndex = index;
    this.jumping = true;
    this.scroller.scrollToIndex(index, true, ScrollAlign.START);
    setTimeout(() => { this.jumping = false; }, 500);
  }

  private goCustom(): void {
    router.pushUrl({ url: 'pages/EditPage' });
  }

  private goPreset(preset: PresetApp): void {
    router.pushUrl({ url: 'pages/EditPage', params: { presetKey: preset.key } });
  }

  @Builder
  private tabChip(title: string, index: number) {
    Row({ space: 4 }) {
      Text(title).fontSize(13).maxLines(1)
        .fontColor(this.activeIndex === index ? '#FFFFFF' : $r('app.color.text_primary'))
      Text(`${this.countOf(title)}`).fontSize(11).maxLines(1)
        .fontColor(this.activeIndex === index ? '#E5E7FF' : $r('app.color.text_secondary'))
    }
    .padding({ left: 13, right: 13, top: 8, bottom: 8 })
    .backgroundColor(this.activeIndex === index ? $r('app.color.accent') : $r('app.color.bg_card_glass'))
    .backgroundBlurStyle(BlurStyle.Thin)
    .borderRadius(18)
    .margin({ right: 8 })
    .onClick(() => { this.keyword = ''; this.jumpTo(index); })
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

  build() {
    Column() {
      // 顶部：返回 + 标题
      Row({ space: 12 }) {
        Text('‹').fontSize(28).fontColor($r('app.color.text_primary')).maxLines(1)
          .onClick(() => router.back())
        Text('添加订阅').fontSize(20).fontWeight(FontWeight.Bold).fontColor($r('app.color.text_primary')).maxLines(1)
      }.width('100%').padding({ top: 44, bottom: 10, left: 18, right: 18 })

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
      .backgroundColor($r('app.color.bg_card_glass')).backgroundBlurStyle(BlurStyle.Thin)
      .borderRadius(14)
      .margin({ left: 18, right: 18, bottom: 10 })

      // 分类标签：单行横向滑动，滚动内容时自动高亮
      if (this.keyword.trim().length === 0) {
        Scroll(this.tabScroller) {
          Row() {
            ForEach(this.tabs(), (title: string, index: number) => {
              this.tabChip(title, index)
            }, (title: string) => `${title}_${this.activeIndex}`)
          }.padding({ left: 18, right: 18 })
        }
        .scrollable(ScrollDirection.Horizontal)
        .scrollBar(BarState.Off)
        .width('100%').margin({ bottom: 10 })
      }

      // 内容：全部软件 + 各分类，连续往下翻
      List({ scroller: this.scroller, space: 14 }) {
        ForEach(this.sections(), (section: string, index: number) => {
          ListItem() {
            Column({ space: 8 }) {
              Row({ space: 8 }) {
                Text(this.sectionTitle(section)).fontSize(15).fontWeight(FontWeight.Medium)
                  .fontColor($r('app.color.text_primary')).maxLines(1)
                Text(`${this.listOf(section).length}`).fontSize(11)
                  .fontColor($r('app.color.text_secondary')).maxLines(1)
              }.width('100%').justifyContent(FlexAlign.Start)

              if (index === 0) {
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
          }
        }, (section: string) => section)
      }
      .layoutWeight(1)
      .scrollBar(BarState.Off)
      .edgeEffect(EdgeEffect.Spring)
      .onScrollIndex((start: number, end: number, center: number) => {
        this.syncActive(start);
      })

    }
    .width('100%').height('100%')
    .linearGradient({ angle: 155, colors: [[$r('app.color.bg_grad_top'), 0], [$r('app.color.bg_grad_bottom'), 1]] })
    .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM])
  }
}
