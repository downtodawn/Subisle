@ComponentV2
export struct SubIcon {
  @Param name: string = '';
  @Param value: string = '';
  @Param color: string = '#0F766E';
  /** P1-2：'TEXT' = 首字/emoji 文字图标；'IMAGE' = 从相册选的自定义图片 */
  @Param iconType: string = 'TEXT';

  build() {
    Stack({ alignContent: Alignment.Center }) {
      if (this.iconType === 'IMAGE' && this.value.length > 0) {
        Image(this.value).width('100%').height('100%').objectFit(ImageFit.Cover).borderRadius(14)
      } else {
        Text(this.value.length > 0 ? this.value : this.name.substring(0, 1).toUpperCase())
          .fontSize(20).fontWeight(FontWeight.Bold).fontColor($r('app.color.text_on_accent')).maxLines(1)
      }
    }
    .width(46).height(46).borderRadius(14).backgroundColor(this.color)
  }
}
