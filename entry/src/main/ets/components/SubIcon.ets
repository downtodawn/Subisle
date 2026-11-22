@ComponentV2
export struct SubIcon {
  @Param name: string = '';
  @Param value: string = '';
  @Param color: string = '#0F766E';

  build() {
    Stack({ alignContent: Alignment.Center }) {
      Text(this.value.length > 0 ? this.value : this.name.substring(0, 1).toUpperCase())
        .fontSize(20).fontWeight(FontWeight.Bold).fontColor($r('app.color.text_on_accent')).maxLines(1)
    }
    .width(46).height(46).borderRadius(14).backgroundColor(this.color)
  }
}
