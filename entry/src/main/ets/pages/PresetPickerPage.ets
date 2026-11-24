import { router } from '@kit.ArkUI';
import { PRESET_APPS, PresetApp } from '../data/Presets';
import { hasPresetIcon, presetIcon } from '../data/PresetIcons';
import { AppStore } from '../state/AppStore';

/**
 * 添加订阅第一步：先选「订阅服务」。
 * 顺序照安卓原版：搜索框 → 分类 tab（带数量）→ 自定义订阅入口 → 该分类的 4 列网格。
 * 选中某个服务后带着 presetKey 进编辑页填信息；选「自定义」则进空白编辑页。
 */
@Entry
@ComponentV2
struct PresetPickerPage {
  @Local keyword: string = '';
  @Local category: string = '影视';
  @Local store: AppStore = AppStore.getInstance();

  /** 分类顺序（与预设库一致），数量实时统计 */
  private categories: string[] = ['影视', '音乐', 'AI', '云存储', '购物', '社交', '游戏', '学习', '出行'];

  private countOf(category: string): number {
    return PRESET_APPS.filter((item: PresetApp) => item.category === category).length;
  }

  private listOf(): PresetApp[] {
    const word: string = this.keyword.trim().toLowerCase();
    if (word.length > 0) {
      return PRESET_APPS.filter((item: PresetApp) =>
        item.name.toLowerCase().includes(word) || item.category.toLowerCase().includes(word));
    }
    return PRESET_APPS.filter((item: PresetApp) => item.category === this.category);
  }

  private goCustom(): void {
    router.pushUrl({ url: 'pages/EditPage' });
  }

  private goPreset(preset: PresetApp): void {
    router.pushUrl({ url: 'pages/EditPage', params: { presetKey: preset.key } });
  }

  @Builder
  private categoryChip(category: string) {
    Row({ space: 4 }) {
      Text(category).fontSize(13).maxLines(1)
        .fontColor(this.category === category ? '#FFFFFF' : $r('app.color.text_primary'))
      Text(`${this.countOf(category)}`).fontSize(11).maxLines(1)
        .fontColor(this.category === category ? '#E5E7FF' : $r('app.color.text_secondary'))
    }
    .padding({ left: 14, right: 14, top: 9, bottom: 9 })
    .backgroundColor(this.category === category ? $r('app.color.accent') : $r('app.color.bg_card_glass'))
    .backgroundBlurStyle(BlurStyle.Thin)
    .borderRadius(20)
    .margin({ right: 8, bottom: 8 })
    .onClick(() => { this.keyword = ''; this.category = category; });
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
    Stack({ alignContent: Alignment.TopStart }) {
      Column() {
        // 顶部：返回 + 标题
        Row({ space: 12 }) {
          Text('‹').fontSize(28).fontColor($r('app.color.text_primary')).maxLines(1)
            .onClick(() => router.back())
          Text('添加订阅').fontSize(20).fontWeight(FontWeight.Bold).fontColor($r('app.color.text_primary')).maxLines(1)
        }.width('100%').padding({ top: 44, bottom: 12, left: 18, right: 18 })

        Scroll() {
          Column({ space: 10 }) {
            // 搜索框
            Row({ space: 8 }) {
              Text('🔍').fontSize(14).maxLines(1).opacity(0.6)
              TextInput({ text: this.keyword, placeholder: '搜索 Netflix、爱奇艺、紫卡…' })
                .fontColor($r('app.color.text_primary'))
                .placeholderColor($r('app.color.text_secondary'))
                .backgroundColor(Color.Transparent)
                .layoutWeight(1)
                .onChange((value: string) => { this.keyword = value; })
            }
            .width('100%').padding({ left: 12, right: 12 })
            .backgroundColor($r('app.color.bg_card_glass')).backgroundBlurStyle(BlurStyle.Thin)
            .borderRadius(14)

            // 分类 tab：带数量
            Flex({ wrap: FlexWrap.Wrap, justifyContent: FlexAlign.Start }) {
              ForEach(this.categories, (category: string) => {
                this.categoryChip(category)
              }, (category: string) => category)
            }.width('100%')

            // 自定义订阅入口（照安卓原版放在列表上方）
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

            // 当前分类标题
            Text(this.keyword.trim().length > 0 ? `搜索结果 ${this.listOf().length}` : this.category)
              .fontSize(15).fontWeight(FontWeight.Medium).fontColor($r('app.color.text_primary'))
              .width('100%').textAlign(TextAlign.Start).maxLines(1)

            // 4 列网格
            Flex({ wrap: FlexWrap.Wrap, justifyContent: FlexAlign.Start }) {
              ForEach(this.listOf(), (preset: PresetApp) => {
                this.presetTile(preset)
              }, (preset: PresetApp) => preset.key)
            }.width('100%')

            if (this.listOf().length === 0) {
              Column({ space: 8 }) {
                Text('没找到这个服务').fontSize(14).fontColor($r('app.color.text_secondary')).maxLines(1)
                Text('可以直接用上面的「自定义订阅」自己填').fontSize(12)
                  .fontColor($r('app.color.text_secondary')).maxLines(1)
              }.width('100%').padding({ top: 30, bottom: 30 })
            }
          }
          .width('100%').padding({ left: 18, right: 18, bottom: 40 })
        }
        .layoutWeight(1)
        .scrollBar(BarState.Off)
        .align(Alignment.TopStart)
      }
      .width('100%').height('100%')
    }
    .width('100%').height('100%')
    .linearGradient({ angle: 155, colors: [[$r('app.color.bg_grad_top'), 0], [$r('app.color.bg_grad_bottom'), 1]] })
    .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM])
  }
}
