import router from '@ohos.router';
import { common } from '@kit.AbilityKit';
import { window } from '@kit.ArkUI';
import { SubscriptionDao, SubscriptionItem } from '../data/dao/SubscriptionDao';
import { CalendarSyncService } from '../service/CalendarSyncService';
import { Scheduler } from '../service/Scheduler';
import { AppStore } from '../state/AppStore';
import { SubIcon } from '../components/SubIcon';

@Entry
@ComponentV2
struct ReminderBatchPage {
  @Local safeTop: number = 0;
  @Local items: SubscriptionItem[] = [];
  @Local selectedIds: number[] = [];
  @Local panelOpen: boolean = false;
  @Local remindEnabled: boolean = true;
  @Local remindDaysText: string = '3';
  @Local syncToCalendar: boolean = false;
  @Local busy: boolean = false;

  aboutToAppear(): void {
    this.initSafeTop(); this.loadItems(); }
  /** 状态栏高度（vp）：整窗模式下手动补安全区，防止标题/返回键压到状态栏 */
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

  private context(): common.UIAbilityContext { return this.getUIContext().getHostContext() as common.UIAbilityContext; }
  private async loadItems(): Promise<void> {
    const all: SubscriptionItem[] = await SubscriptionDao.getAll(this.context());
    // P1-3：垃圾桶里的订单不参与批量提醒
    this.items = all.filter((item: SubscriptionItem) => item.deletedAt === 0);
  }
  private isSelected(id: number): boolean { return this.selectedIds.includes(id); }
  private toggleSelected(id: number): void {
    this.selectedIds = this.isSelected(id) ? this.selectedIds.filter((value: number) => value !== id) : [...this.selectedIds, id];
  }
  private selectAll(): void { this.selectedIds = this.items.map((item: SubscriptionItem) => item.id); }
  private selectNone(): void { this.selectedIds = []; }
  private openPanel(): void {
    if (this.selectedIds.length === 0) return;
    const first = this.items.find((item: SubscriptionItem) => item.id === this.selectedIds[0]);
    if (first !== undefined) {
      this.remindEnabled = first.remindEnabled;
      this.remindDaysText = `${first.remindDaysBefore}`;
      this.syncToCalendar = first.syncToCalendar;
    }
    this.panelOpen = true;
  }
  private async applyChanges(): Promise<void> {
    if (this.selectedIds.length === 0 || this.busy) return;
    this.busy = true;
    try {
      for (const id of this.selectedIds) {
        const found = await SubscriptionDao.get(this.context(), id);
        if (found === null) continue;
        const item = found.clone();
        item.remindEnabled = this.remindEnabled;
        item.remindDaysBefore = Math.min(30, Math.max(0, Number(this.remindDaysText) || 0));
        item.syncToCalendar = this.syncToCalendar;
        try {
          if (item.syncToCalendar) {
            if (item.calendarEventId.length === 0) item.calendarEventId = await CalendarSyncService.addBillEvent(this.context(), item);
            else item.calendarEventId = await CalendarSyncService.updateBillEvent(this.context(), item);
          } else if (item.calendarEventId.length > 0) {
            await CalendarSyncService.removeBillEvent(this.context(), item.calendarEventId);
            item.calendarEventId = '';
          }
        } catch (calendarError) {
          console.error('批量同步系统日历失败:', JSON.stringify(calendarError));
        }
        await SubscriptionDao.update(this.context(), item);
      }
      // 改完提醒设置必须重新排通知，否则要等下次启动 App 才生效
      try { await Scheduler.schedule(this.context()); }
      catch (notifyError) { console.error('重排提醒失败:', JSON.stringify(notifyError)); }
      await AppStore.getInstance().reloadAll();
      await this.loadItems();
      router.back();
    } finally { this.busy = false; }
  }

  build() {
    Column({ space: 12 }) {
      Row() {
        Text('取消').fontSize(15).fontColor($r('app.color.accent')).maxLines(1).onClick(() => router.back())
        Text('提醒批量管理').fontSize(18).fontWeight(FontWeight.Bold).fontColor($r('app.color.text_primary')).layoutWeight(1).textAlign(TextAlign.Center).maxLines(1)
        Text('下一步').fontSize(15).fontColor(this.selectedIds.length > 0 ? $r('app.color.accent') : $r('app.color.text_secondary'))
          .maxLines(1).onClick(() => this.openPanel())
      }.width('100%')
      Row({ space: 12 }) {
        Text('全选').fontColor($r('app.color.accent')).maxLines(1).onClick(() => this.selectAll())
        Text('全不选').fontColor($r('app.color.accent')).maxLines(1).onClick(() => this.selectNone())
        Text(`已选 ${this.selectedIds.length}`).fontColor($r('app.color.text_secondary')).layoutWeight(1).textAlign(TextAlign.End).maxLines(1)
      }.width('100%')
      Scroll() {
        Column({ space: 8 }) {
          ForEach(this.items, (item: SubscriptionItem) => {
            Row({ space: 10 }) {
              Text(this.isSelected(item.id) ? '☑' : '☐').fontSize(22).fontColor($r('app.color.accent')).width(28)
              // 复用首页同款图标解析（PRESET 用本地图片，TEXT 才画首字），避免把 icon key 直接当文字打印
              Stack() {
                SubIcon({ name: item.name, value: item.iconValue, iconType: item.iconType, color: `#${(item.color >>> 0).toString(16).slice(-6)}` })
              }.width(38).height(38).borderRadius(19).clip(true)
              Column({ space: 3 }) {
                Text(item.name).fontSize(15).fontColor($r('app.color.text_primary')).maxLines(1)
                Text(item.remindEnabled ? `提醒已开启 · 提前 ${item.remindDaysBefore} 天` : '提醒已关闭')
                  .fontSize(12).fontColor($r('app.color.text_secondary')).maxLines(1)
              }.layoutWeight(1).alignItems(HorizontalAlign.Start)
            }.width('100%').padding(10).borderRadius(12)
              .backgroundColor($r('app.color.card_solid'))
              .clip(true)
              .border({ width: 0.8, color: $r('app.color.glass_stroke') })
              .onClick(() => this.toggleSelected(item.id))
          }, (item: SubscriptionItem) => `${item.id}`)
        }.width('100%')
      }.layoutWeight(1).scrollBar(BarState.Off).align(Alignment.TopStart)
      if (this.panelOpen) {
        Column({ space: 12 }) {
          Text('批量提醒设置').fontSize(17).fontWeight(FontWeight.Bold).fontColor($r('app.color.text_primary')).width('100%').textAlign(TextAlign.Start).maxLines(1)
          Row() {
            Text('开启提醒').fontColor($r('app.color.text_primary')).layoutWeight(1).maxLines(1)
            Toggle({ type: ToggleType.Switch, isOn: this.remindEnabled }).onChange((value: boolean) => { this.remindEnabled = value; })
          }.width('100%')
          Row({ space: 8 }) {
            Text('提前提醒天数').fontColor($r('app.color.text_primary')).layoutWeight(1).maxLines(1)
            TextInput({ text: this.remindDaysText, placeholder: '3' }).type(InputType.Number).fontColor($r('app.color.text_primary'))
              .backgroundColor($r('app.color.bg_page')).width(90).onChange((value: string) => { this.remindDaysText = value; })
          }.width('100%')
          Row() {
            Text('同步账单到系统日历').fontColor($r('app.color.text_primary')).layoutWeight(1).maxLines(1)
            Toggle({ type: ToggleType.Switch, isOn: this.syncToCalendar }).onChange((value: boolean) => { this.syncToCalendar = value; })
          }.width('100%')
          Button(this.busy ? '正在应用…' : '应用').fontColor($r('app.color.text_on_accent')).backgroundColor($r('app.color.accent'))
            .width('100%').enabled(!this.busy).onClick(() => this.applyChanges())
        }.width('100%').padding(14).borderRadius(16)
          .backgroundColor($r('app.color.card_solid'))
          .clip(true)
          .border({ width: 0.8, color: $r('app.color.glass_stroke') })
          .shadow({ radius: 20, color: $r('app.color.glass_shadow'), offsetY: 6 })
      }
    }.width('100%').height('100%').padding({ top: this.safeTop + 8, bottom: 24, left: 18, right: 18 })
      .backgroundColor($r('app.color.bg_page'))
  }
}
