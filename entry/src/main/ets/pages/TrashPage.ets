import router from '@ohos.router';
import { common } from '@kit.AbilityKit';
import { window } from '@kit.ArkUI';
import { SubscriptionDao, SubscriptionItem } from '../data/dao/SubscriptionDao';
import { CalendarSyncService } from '../service/CalendarSyncService';
import { Scheduler } from '../service/Scheduler';
import { NotificationService } from '../service/NotificationService';
import { AppStore } from '../state/AppStore';
import { CURRENCIES, CurrencyInfo, formatAmount } from '../data/Currencies';
import { LocalDateLite } from '../utils/LocalDateLite';

/** P1-3：最近删除（垃圾桶）。保留 30 天，可恢复、可手动清理。 */
@Entry
@ComponentV2
struct TrashPage {
  @Local safeTop: number = 0;
  @Local items: SubscriptionItem[] = [];
  @Local loading: boolean = true;
  @Local busy: boolean = false;
  private store: AppStore = AppStore.getInstance();
  private static readonly KEEP_DAYS: number = 30;

  aboutToAppear(): void {
    this.initSafeTop();
    this.load();
  }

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

  private async load(): Promise<void> {
    this.items = await SubscriptionDao.getDeleted(this.context());
    this.loading = false;
  }

  /** 还剩几天自动清除（不足 1 天显示 1 天） */
  private remainingDays(item: SubscriptionItem): number {
    const deadline = item.deletedAt + TrashPage.KEEP_DAYS * 24 * 60 * 60 * 1000;
    const days = Math.ceil((deadline - Date.now()) / (24 * 60 * 60 * 1000));
    return days > 0 ? days : 0;
  }

  private deletedText(item: SubscriptionItem): string {
    const d = new Date(item.deletedAt);
    return `${d.getMonth() + 1}月${d.getDate()}日删除 · 还剩 ${this.remainingDays(item)} 天`;
  }

  private async restore(item: SubscriptionItem): Promise<void> {
    if (this.busy) return;
    this.busy = true;
    try {
      await SubscriptionDao.restore(this.context(), item.id);
      // 恢复后若原本同步日历，重新建事件（软删除时已清除）
      if (item.syncToCalendar && item.calendarEventId.length === 0) {
        try {
          const restored = await SubscriptionDao.get(this.context(), item.id);
          if (restored !== null) {
            const eventId = await CalendarSyncService.addBillEvent(this.context(), restored);
            if (eventId.length > 0) { restored.calendarEventId = eventId; await SubscriptionDao.update(this.context(), restored); }
          }
        } catch (calendarError) {
          console.error('恢复后重建日历事件失败:', JSON.stringify(calendarError));
        }
      }
      // 恢复后要重新排提醒
      try { await Scheduler.schedule(this.context()); }
      catch (notifyError) { console.error('恢复后重排提醒失败:', JSON.stringify(notifyError)); }
      await this.store.reloadAll();
      await this.load();
      // 用户要求的这句提示：只在恢复成功时出现一次
      AlertDialog.show({
        title: '已恢复',
        message: '您的订单已恢复，记得及时检查并修改订单信息哦！',
        autoCancel: true,
        confirm: { value: '知道了', action: () => {} }
      });
    } finally { this.busy = false; }
  }

  private confirmPurge(item: SubscriptionItem): void {
    AlertDialog.show({
      title: '彻底删除',
      message: `确定永久删除「${item.name}」吗？此操作不可恢复。`,
      autoCancel: true,
      primaryButton: { value: '取消', action: () => {} },
      secondaryButton: { value: '永久删除', fontColor: '#DC2626', action: () => { this.purge(item.id); } }
    });
  }

  private async purge(id: number): Promise<void> {
    if (this.busy) return;
    this.busy = true;
    try {
      await NotificationService.cancel(id);
      await SubscriptionDao.purge(this.context(), id);
      await this.store.reloadAll(); await this.load();
    }
    finally { this.busy = false; }
  }

  private confirmPurgeAll(): void {
    AlertDialog.show({
      title: '清空最近删除',
      message: '将永久删除「最近删除」里的全部订单，此操作不可恢复。',
      autoCancel: true,
      primaryButton: { value: '取消', action: () => {} },
      secondaryButton: { value: '全部删除', fontColor: '#DC2626', action: () => { this.purgeAll(); } }
    });
  }

  private async purgeAll(): Promise<void> {
    if (this.busy) return;
    this.busy = true;
    try {
      await NotificationService.cancelAll(this.context());
      await SubscriptionDao.purgeAll(this.context());
      await this.store.reloadAll(); await this.load();
    }
    finally { this.busy = false; }
  }

  build() {
    Scroll() {
      Column({ space: 12 }) {
        Row() {
          Text('‹ 返回').fontSize(15).fontColor($r('app.color.accent')).maxLines(1).onClick(() => router.back())
          Text('最近删除').fontSize(18).fontWeight(FontWeight.Bold).fontColor($r('app.color.text_primary'))
            .layoutWeight(1).textAlign(TextAlign.Center).maxLines(1)
          Text('清空').fontSize(15).fontColor(this.items.length > 0 ? $r('app.color.accent_danger') : $r('app.color.text_secondary'))
            .maxLines(1).enabled(this.items.length > 0)
            .onClick(() => { if (this.items.length > 0) this.confirmPurgeAll(); })
        }.width('100%').padding({ top: 12, bottom: 6 })
        Text(`删除的订单会保留 ${TrashPage.KEEP_DAYS} 天，到期自动清除；期间可随时恢复。`)
          .fontSize(12).fontColor($r('app.color.text_secondary')).width('100%').maxLines(3).textAlign(TextAlign.Start)
        if (this.loading) {
          Text('正在读取…').fontColor($r('app.color.text_secondary')).maxLines(1)
        } else if (this.items.length === 0) {
          Column({ space: 8 }) {
            Text('最近删除是空的').fontSize(16).fontWeight(FontWeight.Medium).fontColor($r('app.color.text_primary')).maxLines(1);
            Text('你删除的订单会先放到这里，30 天内都能恢复。').fontSize(13).fontColor($r('app.color.text_secondary')).maxLines(2);
          }.width('100%').padding(20).alignItems(HorizontalAlign.Start).borderRadius(16)
              .backgroundColor($r('app.color.card_solid'))
              .clip(true)
              .border({ width: 0.8, color: $r('app.color.glass_stroke') })
              .shadow({ radius: 20, color: $r('app.color.glass_shadow'), offsetY: 6 });
        } else {
          ForEach(this.items, (item: SubscriptionItem) => {
            Column({ space: 8 }) {
              Row({ space: 10 }) {
                Column({ space: 4 }) {
                  Text(item.name).fontSize(16).fontWeight(FontWeight.Medium).fontColor($r('app.color.text_primary')).maxLines(1);
                  Text(this.deletedText(item)).fontSize(11).fontColor($r('app.color.text_secondary')).maxLines(1);
                }.layoutWeight(1).alignItems(HorizontalAlign.Start);
                Column({ space: 4 }) {
                  Text(formatAmount(item.amount, item.currency)).fontSize(14).fontWeight(FontWeight.Bold).fontColor($r('app.color.text_primary')).maxLines(1);
                  Text(item.category).fontSize(11).fontColor($r('app.color.text_secondary')).maxLines(1);
                }.alignItems(HorizontalAlign.End);
              }.width('100%');
              Row({ space: 8 }) {
                Button('恢复').fontSize(12).fontColor('#FFFFFF').backgroundColor('#4F46E5')
                  .enabled(!this.busy).onClick(() => { this.restore(item); });
                Button('永久删除').fontSize(12).fontColor($r('app.color.accent_danger')).backgroundColor($r('app.color.danger_bg'))
                  .enabled(!this.busy).onClick(() => { this.confirmPurge(item); });
              }.width('100%').justifyContent(FlexAlign.Start);
            }.width('100%').padding(14).alignItems(HorizontalAlign.Start).borderRadius(16)
              .backgroundColor($r('app.color.card_solid'))
              .clip(true)
              .border({ width: 0.8, color: $r('app.color.glass_stroke') })
              .shadow({ radius: 20, color: $r('app.color.glass_shadow'), offsetY: 6 });
          }, (item: SubscriptionItem) => `${item.id}_${item.deletedAt}`);
        }
        Blank().height(40);
      }.width('100%').constraintSize({ maxWidth: 1000 }).margin({ left: 'auto', right: 'auto' }).padding({ top: this.safeTop + 12, left: 18, right: 18, bottom: 40 })
    }
    .width('100%').height('100%')
    .scrollBar(BarState.Off).align(Alignment.TopStart)
  }
}
