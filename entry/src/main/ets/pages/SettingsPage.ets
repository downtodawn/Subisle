import router from '@ohos.router';
import { window, promptAction } from '@kit.ArkUI';
import { common, ConfigurationConstant } from '@kit.AbilityKit';
import { AppSettings, SettingsManager, ThemeMode } from '../data/SettingsManager';
import { BackupManager } from '../data/BackupManager';
import { DatabaseHelper } from '../data/DatabaseHelper';
import { CURRENCIES, CurrencyInfo } from '../data/Currencies';
import { RatesManager } from '../data/RatesManager';
import { AppStore } from '../state/AppStore';
import { notificationManager } from '@kit.NotificationKit';
import { CalendarSyncService } from '../service/CalendarSyncService';
import { NotificationService } from '../service/NotificationService';
import { SubscriptionDao, SubscriptionItem } from '../data/dao/SubscriptionDao';
import { GlassBackdrop } from '../components/GlassBackdrop';

@ComponentV2
export struct SettingsPage {
  @Local currency: string = 'CNY';
  @Local hourText: string = '9';
  @Local minuteText: string = '0';
  @Local theme: ThemeMode = 'SYSTEM';
  @Local status: string = '';
  /** 顶部安全区高度（vp） */
  @Local safeTop: number = 0;
  /** 上次清理日历的结果，直接显示在入口下方（Toast 太快容易看不到） */
  @Local calendarCleanupStatus: string = '';
  private statusTimer: number = -1;
  @Local rateUpdatedAt: number = 0;
  @Local rateLoading: boolean = false;
  @Local notificationEnabled: boolean = false;
  @Local calendarTestLoading: boolean = false;
  @Local showCalendarDiagnosis: boolean = false;
  @Local calendarDiagnosisLogs: string[] = [];
  /** 最近删除里的订单数量（做角标用） */
  @Local trashCount: number = 0;
  private manager: SettingsManager | null = null;
  /** P0-5：设置页与首页共用同一个币种状态（AppStore.displayCurrency 是 @Trace） */
  private store: AppStore = AppStore.getInstance();

  aboutToAppear(): void {
    this.load(); this.loadNotificationState(); this.loadTrashCount();
    this.updateSafeTop();
  }
  aboutToDisappear(): void {
    if (this.statusTimer !== -1) { clearTimeout(this.statusTimer); this.statusTimer = -1; }
    this.status = '';
  }
  private updateSafeTop(): void {
    try {
      const ctx = this.getUIContext().getHostContext();
      if (ctx === null || ctx === undefined) return;
      window.getLastWindow(ctx).then((w: window.Window) => {
        this.safeTop = px2vp(w.getWindowAvoidArea(window.AvoidAreaType.TYPE_SYSTEM).topRect.height);
      }).catch(() => {});
    } catch (error) { /* 忽略 */ }
  }
  /** 临时提示：3 秒后自动消失（避免「订阅数据已清空」长期残留） */
  private setTransientStatus(text: string): void {
    this.status = text;
    if (this.statusTimer !== -1) clearTimeout(this.statusTimer);
    this.statusTimer = setTimeout(() => { this.status = ''; this.statusTimer = -1; }, 3000);
  }

  /** 数据变化时刷新回收站角标 */
  @Monitor('store.reloadTick')
  onStoreReload(): void { this.loadTrashCount(); }

  private async loadTrashCount(): Promise<void> {
    try {
      const list: SubscriptionItem[] = await SubscriptionDao.getDeleted(this.context());
      this.trashCount = list.length;
    } catch (error) {
      this.trashCount = 0;
    }
  }

  /** P0-5：首页切换币种后，设置页的选中态要跟着变（两个页面共用同一个状态） */
  @Monitor('store.displayCurrency')
  onDisplayCurrencyChanged(): void {
    this.currency = this.store.displayCurrency;
  }
  private context(): common.UIAbilityContext { return this.getUIContext().getHostContext() as common.UIAbilityContext; }
  private async load(): Promise<void> {
    this.manager = await SettingsManager.create(this.context());
    const value: AppSettings = await this.manager.get();
    this.currency = value.displayCurrency; this.hourText = `${value.notifyHour}`;
    this.minuteText = `${value.notifyMinute}`; this.theme = value.theme;
    this.store.displayCurrency = value.displayCurrency;
    this.rateUpdatedAt = RatesManager.getInstance().updatedAt;
  }
  private async loadNotificationState(): Promise<void> {
    try { this.notificationEnabled = await notificationManager.isNotificationEnabled(); }
    catch (_error) { this.notificationEnabled = false; }
  }
  /** P0-6：请求通知权限；若被永久拒绝则直接跳系统通知设置页，确保「点了有反应」 */
  private async enableNotifications(): Promise<void> {
    try {
      await notificationManager.requestEnableNotification(this.context());
    } catch (_error) {
      // 用户曾拒绝过时 request 会抛错，下面统一去系统设置页
    }
    await this.loadNotificationState();
    if (!this.notificationEnabled) {
      try {
        await notificationManager.openNotificationSettingsWithResult(this.context());
      } catch (_error) {
        // 兜底：下面给文字指引
      }
      await this.loadNotificationState();
    }
    this.status = this.notificationEnabled ? '通知权限已开启' : '请在 设置 → 通知和状态栏 → Subnook 里手动允许通知';
  }
  private async refreshRates(): Promise<void> {
    if (this.rateLoading) return;
    this.rateLoading = true;
    this.status = '';
    try {
      const table = await RatesManager.getInstance().refresh();
      this.rateUpdatedAt = table.updatedAt;
      this.status = '汇率已更新';
      promptAction.showToast({ message: '汇率已更新' });
    } catch (e) {
      // P0-4：原来失败时没有任何可见反馈（用户以为按钮没反应），这里给出明确原因
      this.rateUpdatedAt = RatesManager.getInstance().updatedAt;
      const reason: string = (e as Error).message ?? '网络不可用';
      this.status = `汇率更新失败：${reason}（当前显示内置参考汇率，不影响记账）`;
      promptAction.showToast({ message: reason.includes('超时') ? '汇率更新超时，请检查网络' : `汇率更新失败：${reason}` });
    } finally { this.rateLoading = false; }
  }
  /** P0-4：其余 5 种币种对人民币的参考汇率（1 外币 = X CNY，2 位小数） */
  private rateRows(): string[] {
    const rows: string[] = [];
    const rates = RatesManager.getInstance().current;
    for (const info of CURRENCIES) {
      if (info.code === 'CNY') continue;
      const value = rates.convert(1, info.code, 'CNY');
      if (!Number.isFinite(value) || value <= 0) continue;
      rows.push(`1 ${info.name} (${info.code}) = ${value.toFixed(2)} CNY`);
    }
    return rows;
  }
  private async testCalendarSync(): Promise<void> {
    if (this.calendarTestLoading) return;
    this.calendarTestLoading = true;
    this.showCalendarDiagnosis = false;
    try {
      this.calendarDiagnosisLogs = await CalendarSyncService.diagnose(this.context());
    } catch (error) {
      this.calendarDiagnosisLogs = [`❌ 诊断失败: ${JSON.stringify(error)}`];
    } finally {
      this.calendarTestLoading = false;
      this.showCalendarDiagnosis = true;
    }
  }
  private rateTimeText(): string {
    if (this.rateUpdatedAt <= 0) return '内置参考汇率';
    const date = new Date(this.rateUpdatedAt);
    return `更新于 ${date.getMonth() + 1}月${date.getDate()}日 ${`${date.getHours()}`.padStart(2, '0')}:${`${date.getMinutes()}`.padStart(2, '0')}`;
  }
  private async saveCurrency(value: string): Promise<void> {
    this.currency = value;
    this.store.displayCurrency = value;
    if (this.manager !== null) { await this.manager.setCurrency(value); }
  }
  /** 保存主题并立即应用（必须调 setColorMode 才会真的切深浅色） */
  private async saveTheme(value: string): Promise<void> {
    this.theme = value as ThemeMode;
    if (this.manager !== null) {
      await this.manager.setTheme(value as ThemeMode);
    }
    // 同步状态栏配色
    const darkNow: boolean = value === 'DARK';
    try {
      const win = await window.getLastWindow(this.context());
      await win.setWindowSystemBarProperties({
        statusBarColor: '#00000000',
        statusBarContentColor: darkNow ? '#FFFFFF' : '#000000',
        navigationBarColor: '#00000000',
        navigationBarContentColor: darkNow ? '#FFFFFF' : '#000000'
      });
    } catch (error) { /* 忽略 */ }
    const appCtx = this.context().getApplicationContext();
    if (value === 'LIGHT') {
      appCtx.setColorMode(ConfigurationConstant.ColorMode.COLOR_MODE_LIGHT);
    } else if (value === 'DARK') {
      appCtx.setColorMode(ConfigurationConstant.ColorMode.COLOR_MODE_DARK);
    } else {
      appCtx.setColorMode(ConfigurationConstant.ColorMode.COLOR_MODE_NOT_SET);
    }
  }

  @Builder private groupTitle(title: string) {
    Text(title).fontSize(13).fontWeight(FontWeight.Medium).fontColor($r('app.color.text_secondary'))
      .width('100%').textAlign(TextAlign.Start).padding({ left: 4, top: 4 }).maxLines(1)
  }

  private async saveTime(): Promise<void> {
    if (this.manager !== null) await this.manager.setNotifyTime(Number(this.hourText) || 0, Number(this.minuteText) || 0);
  }
  private async backup(): Promise<void> {
    try {
      const uri = await BackupManager.exportPicked(this.context());
      this.status = uri.length > 0 ? '备份已导出到你选择的位置' : '已取消导出';
    } catch (_e) { this.status = '导出失败'; }
  }
  private async importPicked(): Promise<void> {
    try {
      const ok = await BackupManager.importPicked(this.context());
      this.status = ok ? '备份已导入（已覆盖现有订阅）' : '已取消导入';
      if (ok) {
        // 导入后必须重载 store：否则首页/统计还是旧数据
        await this.store.reloadAll();
        await this.load();
        await this.loadTrashCount();
      }
    } catch (_e) { this.status = '导入失败：文件格式不受支持或已损坏'; }
  }
  /** 先列出专属日历里的提醒，再给「清理过期」入口 */
  private async showCalendarReminders(): Promise<void> {
    const lines: string[] = await CalendarSyncService.listMine(this.context());
    let message: string = '暂无本应用写入的日历提醒';
    if (lines.length > 0) {
      const head: string[] = lines.slice(0, 8);
      message = `共 ${lines.length} 条：\n` + head.join('\n') + (lines.length > 8 ? `\n…另外 ${lines.length - 8} 条` : '');
    }
    AlertDialog.show({
      title: 'Subisle 日历提醒',
      message: message,
      primaryButton: { value: '关闭', action: () => {} },
      secondaryButton: { value: '清理过期', fontColor: '#DC2626', action: () => { this.cleanupCalendar(); } }
    });
  }

  /** 清理本应用专属日历中过期的倒计时日程 */
  private async cleanupCalendar(): Promise<void> {
    try {
      const subs: SubscriptionItem[] = await SubscriptionDao.getAll(this.context());
      const names: string[] = subs.map((item: SubscriptionItem) => item.name);
      this.calendarCleanupStatus = '正在清理…';
      const removed: number = await CalendarSyncService.cleanupExpired(this.context(), names);
      console.info(`[SubIsle] 清理日历完成，删除 ${removed} 条`);
      this.calendarCleanupStatus = removed > 0 ? `已清理 ${removed} 条过期日历提醒` : '暂无过期提醒';
      promptAction.showToast({ message: this.calendarCleanupStatus });
    } catch (error) {
      console.error('清理日历提醒失败:', JSON.stringify(error));
      promptAction.showToast({ message: '清理失败，请稍后再试' });
    }
  }

  private async clearData(): Promise<void> {
    try {
      // 先撤掉所有提醒，避免删了订阅还在弹通知
      await NotificationService.cancelAll(this.context());
      // 同步清掉系统日历里的旧日程（否则日历会残留已删订阅的倒计时）
      try {
        const subs = await SubscriptionDao.getAll(this.context());
        for (const sub of subs) {
          if (sub.calendarEventId.length > 0) {
            await CalendarSyncService.removeBillEvent(this.context(), sub.calendarEventId);
          }
        }
      } catch (calendarError) { console.error('清空日历日程失败:', JSON.stringify(calendarError)); }
      const db = await DatabaseHelper.getStore(this.context());
      // 订阅、账单、充值一起清，否则统计会继续显示旧账单
      await db.executeSql('DELETE FROM subscriptions;');
      await db.executeSql('DELETE FROM payments;');
      await db.executeSql('DELETE FROM topups;');
      this.setTransientStatus('订阅数据已清空');
      await this.store.reloadAll();
      await this.loadTrashCount();
    } catch (e) {
      console.error('清空数据失败:', JSON.stringify(e));
      this.status = '清空失败';
    }
  }
  build() {
    Stack({ alignContent: Alignment.TopStart }) {
      GlassBackdrop({ simple: this.store.simpleMode, topInset: this.safeTop }).expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM])
      // 状态栏遮罩（同底色+光晕，无断层）
      Row()
    .width('100%').height(this.safeTop > 0 ? this.safeTop : 44)
    
    .backgroundColor(Color.Transparent)
    .position({ x: 0, y: 0 })
    .zIndex(30)
    .hitTestBehavior(HitTestMode.None)
      Scroll() {
    Column({ space: 12 }) {
      Row() { Text('设置').fontSize(22).fontWeight(FontWeight.Bold).fontColor($r('app.color.text_primary')).layoutWeight(1).maxLines(1); }

      // ───── 分组一：币种与汇率（P1-4 设置页分组重排）─────
      this.groupTitle('币种与汇率')
      Column({ space: 10 }) {
        Text('显示币种（与首页共用）').fontSize(12).fontColor($r('app.color.text_secondary')).maxLines(1).width('100%').textAlign(TextAlign.Start)
        Flex({ wrap: FlexWrap.Wrap }) { ForEach(CURRENCIES, (currencyInfo: CurrencyInfo) => { Text(`${currencyInfo.name} (${currencyInfo.code})`).fontSize(13).fontColor(this.currency === currencyInfo.code ? $r('app.color.text_on_accent') : $r('app.color.text_primary')).backgroundColor(this.currency === currencyInfo.code ? $r('app.color.accent') : $r('app.color.bg_page')).padding({ left: 12, right: 12, top: 9, bottom: 9 }).borderRadius(18).margin({ right: 6, top: 4, bottom: 4 }).maxLines(1).onClick(() => { this.saveCurrency(currencyInfo.code); }); }, (currencyInfo: CurrencyInfo) => currencyInfo.code) }.width('100%')
        Divider().color($r('app.color.bg_page'))
        Row() {
          Column({ space: 3 }) {
            Text('汇率').fontSize(14).fontColor($r('app.color.text_primary')).maxLines(1)
            Text(this.rateTimeText()).fontSize(11).fontColor($r('app.color.text_secondary')).maxLines(1)
          }.layoutWeight(1).alignItems(HorizontalAlign.Start)
          Button(this.rateLoading ? '更新中…' : '立即更新').fontSize(13).fontColor($r('app.color.text_on_accent')).backgroundColor($r('app.color.accent')).enabled(!this.rateLoading).onClick(() => this.refreshRates())
        }.width('100%')
        Column({ space: 5 }) {
          Text('当前参考汇率（对人民币）').fontSize(11).fontColor($r('app.color.text_secondary')).width('100%').textAlign(TextAlign.Start).maxLines(1)
          ForEach(this.rateRows(), (line: string) => {
            Text(line).fontSize(12).fontColor($r('app.color.text_primary')).width('100%').textAlign(TextAlign.Start).maxLines(1)
          }, (line: string) => line)
        }.width('100%').alignItems(HorizontalAlign.Start)
      }.width('100%').padding(14).borderRadius(16).backgroundColor($r('app.color.card_solid'))
.border({ width: 0.8, color: $r('app.color.glass_stroke') })
.shadow({ radius: 10, color: $r('app.color.glass_shadow'), offsetY: 3 })
.alignItems(HorizontalAlign.Start)

      // ───── 分组二：提醒与日历 ─────
      this.groupTitle('提醒与日历')
      Column({ space: 10 }) {
        Row({ space: 8 }) {
          Text('提醒时间').fontSize(14).fontColor($r('app.color.text_primary')).layoutWeight(1).maxLines(1)
          TextInput({ text: this.hourText, placeholder: '时' }).type(InputType.Number).fontSize(14).fontColor($r('app.color.text_primary')).backgroundColor($r('app.color.bg_page')).width(64).onChange((v: string) => { this.hourText = v; this.saveTime(); })
          Text(':').fontColor($r('app.color.text_primary')).maxLines(1)
          TextInput({ text: this.minuteText, placeholder: '分' }).type(InputType.Number).fontSize(14).fontColor($r('app.color.text_primary')).backgroundColor($r('app.color.bg_page')).width(64).onChange((v: string) => { this.minuteText = v; this.saveTime(); })
        }.width('100%')
        Divider().color($r('app.color.bg_page'))
        Row() {
          Column({ space: 3 }) {
            Text('提醒批量管理').fontSize(14).fontColor($r('app.color.text_primary')).maxLines(1)
            Text('一次性修改多个订阅的提醒设置').fontSize(11).fontColor($r('app.color.text_secondary')).maxLines(1)
          }.layoutWeight(1).alignItems(HorizontalAlign.Start)
          Text('›').fontSize(16).fontColor($r('app.color.text_secondary')).maxLines(1)
        }.width('100%').onClick(() => router.pushUrl({ url: 'pages/ReminderBatchPage' }))
        Divider().color($r('app.color.bg_page'))
        // 查看已同步的日历日程（只读）
        Row({ space: 10 }) {
          Column({ space: 3 }) {
            Text('查看已同步日历日程').fontSize(14).fontColor($r('app.color.text_primary')).maxLines(1)
            Text('列出 Subisle 专属日历里写入的倒计时提醒').fontSize(11).fontColor($r('app.color.text_secondary')).maxLines(1)
          }.layoutWeight(1).alignItems(HorizontalAlign.Start)
          Text('›').fontSize(16).fontColor($r('app.color.text_secondary')).maxLines(1)
        }.width('100%').onClick(() => { this.showCalendarReminders(); })
        Divider().color($r('app.color.bg_page'))
        // 清理过期：点击直接后台清理，完成后 Toast
        Row({ space: 10 }) {
          Column({ space: 3 }) {
            Text('清理过期日历提醒').fontSize(14).fontColor($r('app.color.text_primary')).maxLines(1)
            Text(this.calendarCleanupStatus.length > 0 ? this.calendarCleanupStatus : '静默删除过期的本应用提醒，不动个人日程')
              .fontSize(11).fontColor(this.calendarCleanupStatus.length > 0 ? $r('app.color.accent') : $r('app.color.text_secondary')).maxLines(1)
          }.layoutWeight(1).alignItems(HorizontalAlign.Start)
          Text('›').fontSize(16).fontColor($r('app.color.text_secondary')).maxLines(1)
        }.width('100%').onClick(() => { this.cleanupCalendar(); })
        Divider().color($r('app.color.bg_page'))
        Row({ space: 8 }) {
          Column({ space: 3 }) {
            Text('系统通知权限').fontSize(14).fontColor($r('app.color.text_primary')).maxLines(1)
            Text(this.notificationEnabled ? '已开启，提醒可以正常弹出' : '未开启，到点不会提醒').fontSize(11).fontColor($r('app.color.text_secondary')).maxLines(1)
          }.layoutWeight(1).alignItems(HorizontalAlign.Start)
          Text(this.notificationEnabled ? '已开启' : '去开启').fontSize(13).fontColor(this.notificationEnabled ? '#16A34A' : $r('app.color.text_on_accent'))
            .backgroundColor(this.notificationEnabled ? $r('app.color.bg_page') : $r('app.color.accent'))
            .padding({ left: 12, right: 12, top: 7, bottom: 7 }).borderRadius(14).maxLines(1)
            .onClick(() => this.enableNotifications())
        }.width('100%')
      }.width('100%').padding(14).borderRadius(16).backgroundColor($r('app.color.card_solid'))
.border({ width: 0.8, color: $r('app.color.glass_stroke') })
.shadow({ radius: 10, color: $r('app.color.glass_shadow'), offsetY: 3 })
.alignItems(HorizontalAlign.Start)

      // ───── 分组三：外观与数据 ─────
      this.groupTitle('外观与数据')
      Column({ space: 10 }) {
        Divider().color($r('app.color.bg_page'))
        // 最近删除（垃圾桶）
        Row({ space: 10 }) {
          SymbolGlyph($r('sys.symbol.trash')).fontSize(18)
            .fontColor([$r('app.color.text_primary')]).accessibilityLevel('no')
          Column({ space: 2 }) {
            Text('最近删除').fontSize(14).fontWeight(FontWeight.Medium).fontColor($r('app.color.text_primary')).maxLines(1)
            Text(this.trashCount > 0 ? `回收站里有 ${this.trashCount} 个订单，30 天后自动清除` : '回收站为空')
              .fontSize(11).fontColor($r('app.color.text_secondary')).maxLines(1)
          }.layoutWeight(1).alignItems(HorizontalAlign.Start)
          if (this.trashCount > 0) {
            Text(`${this.trashCount}`).fontSize(12).fontWeight(FontWeight.Bold).fontColor('#FFFFFF')
              .backgroundColor('#DC2626').borderRadius(10).padding({ left: 7, right: 7, top: 2, bottom: 2 }).maxLines(1)
          }
          Text('›').fontSize(16).fontColor($r('app.color.text_secondary')).maxLines(1)
        }.width('100%').padding({ top: 4, bottom: 4 })
          .onClick(() => router.pushUrl({ url: 'pages/TrashPage' }))
        Divider().color($r('app.color.bg_page'))
        Text('主题').fontSize(14).fontColor($r('app.color.text_primary')).width('100%').textAlign(TextAlign.Start).maxLines(1)
        Flex({ wrap: FlexWrap.Wrap }) { ForEach([{v:'SYSTEM',l:'跟随系统'},{v:'LIGHT',l:'浅色'},{v:'DARK',l:'深色'}], (opt: Record<string, string>) => { Text(opt.l).fontSize(13).fontColor(this.theme === opt.v ? $r('app.color.text_on_accent') : $r('app.color.text_primary')).backgroundColor(this.theme === opt.v ? $r('app.color.accent') : $r('app.color.bg_page')).padding({ left: 12, right: 12, top: 9, bottom: 9 }).borderRadius(18).margin({ right: 6, top: 4, bottom: 4 }).maxLines(1).onClick(() => { this.saveTheme(opt.v); }); }, (opt: Record<string, string>) => opt.v) }.width('100%')

        Divider().color($r('app.color.bg_page'))
        Button('导出备份文件').fontSize(14).fontColor($r('app.color.text_on_accent')).backgroundColor($r('app.color.accent')).width('100%').onClick(() => this.backup())
        Button('从文件导入备份').fontSize(14).fontColor($r('app.color.text_on_accent')).backgroundColor($r('app.color.accent_info')).width('100%').onClick(() => this.importPicked())
        Button('清空订阅数据').fontSize(14).fontColor($r('app.color.text_on_accent')).backgroundColor($r('app.color.accent_danger')).width('100%').onClick(() => {
          AlertDialog.show({
            title: '清空所有订阅数据',
            message: '此操作会删除全部订阅，且不可恢复。建议先导出 JSON 备份。',
            autoCancel: true,
            primaryButton: { value: '取消', fontColor: $r('app.color.text_secondary'), action: () => {} },
            secondaryButton: { value: '确认清空', fontColor: '#DC2626', action: () => { this.clearData(); } }
          });
        })
      }.width('100%').padding(14).borderRadius(16).backgroundColor($r('app.color.card_solid'))
.border({ width: 0.8, color: $r('app.color.glass_stroke') })
.shadow({ radius: 10, color: $r('app.color.glass_shadow'), offsetY: 3 })
.alignItems(HorizontalAlign.Start)

      Text(this.status).fontSize(12).fontColor($r('app.color.text_secondary')).maxLines(2).width('100%')
    }.width('100%').constraintSize({ maxWidth: 1000 }).margin({ left: 'auto', right: 'auto' }).padding({ top: 12, bottom: 130, left: 20, right: 20 })
    }
    .width('100%').height('100%')
    .scrollBar(BarState.Off).align(Alignment.TopStart)
    .margin({ top: this.safeTop })
    .scrollable(ScrollDirection.Vertical).edgeEffect(EdgeEffect.None).friction(0.6)
    }
    .width('100%').height('100%')
    .bindContentCover(this.showCalendarDiagnosis, this.diagnosisOverlay(), {
      modalTransition: ModalTransition.DEFAULT,
      onDisappear: () => { this.showCalendarDiagnosis = false; }
    })
  }

  @Builder
  private diagnosisOverlay() {
    Column() {
      Column({ space: 12 }) {
        Text('日历同步诊断结果').fontSize(17).fontWeight(FontWeight.Bold).fontColor($r('app.color.text_primary')).width('100%').textAlign(TextAlign.Start).maxLines(1)
        Scroll() {
          Column({ space: 8 }) {
            ForEach(this.calendarDiagnosisLogs, (line: string) => {
              Text(line).fontSize(12)
                .fontColor(line.includes('❌') ? '#F87171' : (line.includes('✅') || line.includes('🎉') ? '#34D399' : $r('app.color.text_primary')))
                .width('100%').textAlign(TextAlign.Start)
            }, (line: string, index: number) => `${index}-${line}`)
          }.width('100%').alignItems(HorizontalAlign.Start)
        }.layoutWeight(1).width('100%').scrollBar(BarState.Off)
        Button('关闭').fontSize(14).fontColor($r('app.color.text_on_accent')).backgroundColor($r('app.color.accent'))
          .width('100%').onClick(() => { this.showCalendarDiagnosis = false; })
      }
      .width('88%').constraintSize({ maxWidth: 620 }).height('60%')
      .padding(18).backgroundColor($r('app.color.bg_card')).borderRadius(18)
    }
    .width('100%').height('100%').justifyContent(FlexAlign.Center).backgroundColor('#99000000')
  }
  @Builder private currencyChoice(value: string) { Text(value).fontColor(this.currency === value ? $r('app.color.bg_card') : '#374151').backgroundColor(this.currency === value ? $r('app.color.accent') : $r('app.color.bg_card')).padding(10).borderRadius(8).maxLines(1).onClick(() => this.saveCurrency(value)); }
  @Builder private themeChoice(value: ThemeMode, label: string) { Text(label).fontColor(this.theme === value ? $r('app.color.bg_card') : '#374151').backgroundColor(this.theme === value ? $r('app.color.accent') : $r('app.color.bg_card')).padding(9).borderRadius(8).maxLines(1).onClick(async () => { this.theme = value; if (this.manager !== null) await this.manager.setTheme(value); }); }
}
