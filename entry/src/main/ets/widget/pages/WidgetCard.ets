/** 桌面卡片界面，数据由 FormExtensionAbility 绑定。 */
@Entry
@Component
struct WidgetCard {
  @LocalStorageProp('total') total: string = '¥0.00';
  @LocalStorageProp('item1') item1: string = '';
  @LocalStorageProp('date1') date1: string = '';
  @LocalStorageProp('item2') item2: string = '';
  @LocalStorageProp('date2') date2: string = '';
  @LocalStorageProp('item3') item3: string = '';
  @LocalStorageProp('date3') date3: string = '';

  @Builder
  dueRow(name: string, date: string) {
    Row() {
      Text(name).fontSize(14).fontColor('#252525').layoutWeight(1).maxLines(1);
      Text(date).fontSize(13).fontColor('#777777');
    }
    .width('100%')
    .justifyContent(FlexAlign.SpaceBetween)
  }

  build() {
    Column() {
      Text('本月待付').fontSize(14).fontColor('#666666').width('100%');
      Text(this.total).fontSize(26).fontWeight(FontWeight.Bold).fontColor('#202020').width('100%');
      Blank().height(8);
      if (this.item1.length > 0) { this.dueRow(this.item1, this.date1); }
      if (this.item2.length > 0) { this.dueRow(this.item2, this.date2); }
      if (this.item3.length > 0) { this.dueRow(this.item3, this.date3); }
      if (this.item1.length === 0) { Text('暂无即将到期的订阅').fontSize(13).fontColor('#888888').width('100%'); }
    }
    .width('100%')
    .height('100%')
    .padding(16)
    .backgroundColor('#FFFFFF')
    .borderRadius(18)
    .justifyContent(FlexAlign.Center)
  }
}
