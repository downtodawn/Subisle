import { hasPresetIcon, presetIcon } from '../data/PresetIcons';

@ComponentV2
export struct SubIcon {
  @Param name: string = '';
  @Param value: string = '';
  @Param color: string = '#0F766E';
  /** 'TEXT' = 首字/emoji；'IMAGE' = 相册选图；'PRESET' = 内置品牌图标（value = preset key） */
  @Param iconType: string = 'TEXT';

  @Builder
  private textIcon() {
    Text(this.value.length > 0 ? this.value : this.name.substring(0, 1).toUpperCase())
      .fontSize(20).fontWeight(FontWeight.Bold).fontColor($r('app.color.text_on_accent')).maxLines(1)
  }

  build() {
    Stack({ alignContent: Alignment.Center }) {
      if (this.iconType === 'PRESET' && hasPresetIcon(this.value)) {
        Image(presetIcon(this.value)).width('100%').height('100%').objectFit(ImageFit.Cover).borderRadius(14)
          .syncLoad(true)
      } else if (this.iconType === 'IMAGE' && this.value.length > 0) {
        Image(this.value).width('100%').height('100%').objectFit(ImageFit.Cover).borderRadius(14)
          .syncLoad(true)
      } else {
        this.textIcon()
      }
    }
    // 有真实图标时底色透明，避免图片解码前先露出纯色方块
    .width(46).height(46).borderRadius(14)
    .backgroundColor(this.iconType === 'PRESET' || this.iconType === 'IMAGE' ? '#00000000' : this.color)
  }
}
