import router from '@ohos.router';
import { common, ConfigurationConstant } from '@kit.AbilityKit';
import { AppSettings, SettingsManager, ThemeMode } from '../data/SettingsManager';
import { BackupManager } from '../data/BackupManager';
import { DatabaseHelper } from '../data/DatabaseHelper';
import { CURRENCIES, CurrencyInfo } from '../data/Currencies';
import { RatesManager } from '../data/RatesManager';
import { notificationManager } from '@kit.NotificationKit';
import { CalendarSyncService } from '../service/CalendarSyncService';

@ComponentV2
export struct SettingsPage {
  @Local currency: string = 'CNY';
  @Local hourText: string = '9';
  @Local minuteText: string = '0';
  @Local theme: ThemeMode = 'SYSTEM';
  @Local status: string = '';
  @Local importPath: string = '';
  @Local rateUpdatedAt: number = 0;
  @Local rateLoading: boolean = false;
  @Local notificationEnabled: boolean = false;
  @Local calendarTestLoading: boolean = false;
  @Local showCalendarDiagnosis: boolean = false;
  @Local calendarDiagnosisLogs: string[] = [];
  private manager: SettingsManager | null = null;

  aboutToAppear(): void { this.load(); this.loadNotificationState(); }
  private context(): common.UIAbilityContext { return this.getUIContext().getHostContext() as common.UIAbilityContext; }
  private async load(): Promise<void> {
    this.manager = await SettingsManager.create(this.context());
    const value: AppSettings = await this.manager.get();
    this.currency = value.displayCurrency; this.hourText = `${value.notifyHour}`;
    this.minuteText = `${value.notifyMinute}`; this.theme = value.theme;
    this.rateUpdatedAt = RatesManager.getInstance().updatedAt;
  }
  private async loadNotificationState(): Promise<void> {
    try { this.notificationEnabled = await notificationManager.isNotificationEnabled(); }
    catch (_error) { this.notificationEnabled = false; }
  }
  private async enableNotifications(): Promise<void> {
    try {
      await notificationManager.requestEnableNotification(this.context());
      await this.loadNotificationState();
    } catch (_error) { this.notificationEnabled = false; }
  }
  private async refreshRates(): Promise<void> {
    if (this.rateLoading) return;
    this.rateLoading = true;
    try { const table = await RatesManager.getInstance().refresh(); this.rateUpdatedAt = table.updatedAt; }
    catch (_error) { this.status = '汇率更新失败，请检查网络'; }
    finally { this.rateLoading = false; }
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
    if (this.manager !== null) { await this.manager.setCurrency(value); this.currency = value; }
  }
  /** 保存主题并立即应用（必须调 setColorMode 才会真的切深浅色） */
  private async saveTheme(value: string): Promise<void> {
    this.theme = value as ThemeMode;
    if (this.manager !== null) {
      await this.manager.setTheme(value as ThemeMode);
    }
    const appCtx = this.context().getApplicationContext();
    if (value === 'LIGHT') {
      appCtx.setColorMode(ConfigurationConstant.ColorMode.COLOR_MODE_LIGHT);
    } else if (value === 'DARK') {
      appCtx.setColorMode(ConfigurationConstant.ColorMode.COLOR_MODE_DARK);
    } else {
      appCtx.setColorMode(ConfigurationConstant.ColorMode.COLOR_MODE_NOT_SET);
    }
  }

  private async saveTime(): Promise<void> {
    if (this.manager !== null) await this.manager.setNotifyTime(Number(this.hourText) || 0, Number(this.minuteText) || 0);
  }
  private async backup(): Promise<void> { try { this.status = `已导出：${await BackupManager.export(this.context())}`; } catch (_e) { this.status = '导出失败'; } }
  private async importBackup(): Promise<void> {
    try { await BackupManager.import(this.context(), this.importPath.trim()); this.status = '备份已导入'; }
    catch (_e) { this.status = '导入失败，请检查文件路径和 JSON 格式'; }
  }
  private async clearData(): Promise<void> {
    try {
    const store = await DatabaseHelper.getStore(this.context());
    await store.executeSql('DELETE FROM subscriptions;'); this.status = '订阅数据已清空';
    } catch (e) {
      console.error('清空数据失败:', JSON.stringify(e));
    }
  }
  build() {
    Scroll() {
    Column({ space: 14 }) {
      Row() { Text('设置').fontSize(22).fontWeight(FontWeight.Bold).fontColor($r('app.color.text_primary')).layoutWeight(1).maxLines(1); }
      Text('显示币种').fontColor($r('app.color.text_primary')).maxLines(1).width('100%').textAlign(TextAlign.Start)
      Flex({ wrap: FlexWrap.Wrap }) { ForEach(CURRENCIES, (currencyInfo: CurrencyInfo) => { Text(`${currencyInfo.code} ${currencyInfo.symbol}`).fontSize(13).fontColor(this.currency === currencyInfo.code ? $r('app.color.text_on_accent') : $r('app.color.text_primary')).backgroundColor(this.currency === currencyInfo.code ? $r('app.color.accent') : $r('app.color.bg_card')).padding({ left: 12, right: 12, top: 9, bottom: 9 }).borderRadius(18).margin({ right: 6, top: 4, bottom: 4 }).maxLines(1).onClick(() => { this.saveCurrency(currencyInfo.code); }); }, (currencyInfo: CurrencyInfo) => currencyInfo.code) }.width('100%')
      Text('提醒时间（24 小时制）').fontColor($r('app.color.text_primary')).maxLines(1).width('100%').textAlign(TextAlign.Start)
      Column({ space: 4 }) {
        Text('提醒批量管理').fontSize(15).fontColor($r('app.color.text_primary')).maxLines(1)
        Text('批量修改多个订阅的提醒设置').fontSize(12).fontColor($r('app.color.text_secondary')).maxLines(1)
      }.width('100%').padding(12).alignItems(HorizontalAlign.Start).backgroundColor($r('app.color.bg_card')).borderRadius(10)
        .onClick(() => router.pushUrl({ url: 'pages/ReminderBatchPage' }))
      Row({ space: 8 }) {
        TextInput({ text: this.hourText, placeholder: '时' }).type(InputType.Number).fontColor($r('app.color.text_primary')).backgroundColor($r('app.color.bg_card')).width(80).onChange((v: string) => { this.hourText = v; this.saveTime(); })
        Text(':').fontColor($r('app.color.text_primary')).maxLines(1)
        TextInput({ text: this.minuteText, placeholder: '分' }).type(InputType.Number).fontColor($r('app.color.text_primary')).backgroundColor($r('app.color.bg_card')).width(80).onChange((v: string) => { this.minuteText = v; this.saveTime(); })
      }.width('100%').justifyContent(FlexAlign.Start)
      Text('提醒').fontColor($r('app.color.text_primary')).width('100%').textAlign(TextAlign.Start).maxLines(1)
      Button(this.calendarTestLoading ? '正在测试日历同步…' : '测试日历同步').fontColor($r('app.color.text_on_accent')).backgroundColor($r('app.color.accent')).width('100%').enabled(!this.calendarTestLoading).onClick(() => this.testCalendarSync())
      Row({ space: 8 }) {
        Text('系统通知权限').fontColor($r('app.color.text_primary')).layoutWeight(1).maxLines(1)
        Text(this.notificationEnabled ? '已开启' : '未开启').fontColor(this.notificationEnabled ? '#16A34A' : '#B91C1C').maxLines(1)
        if (!this.notificationEnabled) Button('去开启').fontColor($r('app.color.text_on_accent')).backgroundColor($r('app.color.accent')).onClick(() => this.enableNotifications())
      }.width('100%').padding(10).backgroundColor($r('app.color.bg_card')).borderRadius(10).onClick(() => this.enableNotifications())
      Text('汇率更新').fontColor($r('app.color.text_primary')).maxLines(1).width('100%').textAlign(TextAlign.Start)
      Row() {
        Text(this.rateTimeText()).fontSize(13).fontColor($r('app.color.text_secondary')).layoutWeight(1).maxLines(1)
        Button(this.rateLoading ? '更新中…' : '立即更新汇率').fontColor($r('app.color.text_on_accent')).backgroundColor($r('app.color.accent')).enabled(!this.rateLoading).onClick(() => this.refreshRates())
      }.width('100%').padding(10).backgroundColor($r('app.color.bg_card')).borderRadius(10)
      Text('主题').fontColor($r('app.color.text_primary')).maxLines(1).width('100%').textAlign(TextAlign.Start)
      Flex({ wrap: FlexWrap.Wrap }) { ForEach([{v:'SYSTEM',l:'跟随系统'},{v:'LIGHT',l:'浅色'},{v:'DARK',l:'深色'}], (opt: Record<string, string>) => { Text(opt.l).fontSize(13).fontColor(this.theme === opt.v ? $r('app.color.text_on_accent') : $r('app.color.text_primary')).backgroundColor(this.theme === opt.v ? $r('app.color.accent') : $r('app.color.bg_card')).padding({ left: 12, right: 12, top: 9, bottom: 9 }).borderRadius(18).margin({ right: 6, top: 4, bottom: 4 }).maxLines(1).onClick(() => { this.saveTheme(opt.v); }); }, (opt: Record<string, string>) => opt.v) }.width('100%')
      Button('导出 JSON 备份').fontColor($r('app.color.text_on_accent')).backgroundColor($r('app.color.accent')).width('100%').onClick(() => this.backup())
      TextInput({ text: this.importPath, placeholder: '备份 JSON 文件路径' }).fontColor($r('app.color.text_primary')).backgroundColor($r('app.color.bg_card')).width('100%').onChange((value: string) => { this.importPath = value; })
      Button('从路径导入备份').fontColor($r('app.color.text_on_accent')).backgroundColor($r('app.color.accent_info')).width('100%').onClick(() => this.importBackup())
      Button('清空订阅数据').fontColor($r('app.color.text_on_accent')).backgroundColor($r('app.color.accent_danger')).width('100%').onClick(() => {
        AlertDialog.show({
          title: '清空所有订阅数据',
          message: '此操作会删除全部订阅，且不可恢复。建议先导出 JSON 备份。',
          autoCancel: true,
          primaryButton: { value: '取消', action: () => {} },
          secondaryButton: { value: '确认清空', fontColor: '#DC2626', action: () => { this.clearData(); } }
        });
      })
      Text(this.status).fontSize(12).fontColor($r('app.color.text_secondary')).maxLines(2).width('100%')
      if (this.showCalendarDiagnosis) {
        Column({ space: 12 }) {
          Text('日历同步诊断结果').fontSize(18).fontWeight(FontWeight.Bold).fontColor($r('app.color.text_primary')).width('100%')
          Scroll() {
            Column({ space: 8 }) {
              ForEach(this.calendarDiagnosisLogs, (line: string) => {
                Text(line).fontSize(13).fontColor(line.includes('❌') ? '#B91C1C' : (line.includes('✅') || line.includes('🎉') ? '#15803D' : $r('app.color.text_primary'))).width('100%').textAlign(TextAlign.Start)
              }, (line: string, index: number) => `${index}-${line}`)
            }.width('100%').alignItems(HorizontalAlign.Start)
          }.layoutWeight(1).width('100%')
          Button('关闭').fontColor($r('app.color.text_on_accent')).backgroundColor($r('app.color.accent')).width('100%').onClick(() => { this.showCalendarDiagnosis = false; })
        }.width('88%').height('65%').padding(20).backgroundColor($r('app.color.bg_card')).borderRadius(16).alignItems(HorizontalAlign.Center)
          .position({ x: '6%', y: '17%' })
      }
    }.width('100%').constraintSize({ maxWidth: 1000 }).margin({ left: 'auto', right: 'auto' }).padding({ top: 40, bottom: 100, left: 20, right: 20 })
    }
    .width('100%').height('100%').backgroundColor($r('app.color.bg_page')).expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM]).scrollBar(BarState.Off)
  }
  @Builder private currencyChoice(value: string) { Text(value).fontColor(this.currency === value ? $r('app.color.bg_card') : '#374151').backgroundColor(this.currency === value ? $r('app.color.accent') : $r('app.color.bg_card')).padding(10).borderRadius(8).maxLines(1).onClick(() => this.saveCurrency(value)); }
  @Builder private themeChoice(value: ThemeMode, label: string) { Text(label).fontColor(this.theme === value ? $r('app.color.bg_card') : '#374151').backgroundColor(this.theme === value ? $r('app.color.accent') : $r('app.color.bg_card')).padding(9).borderRadius(8).maxLines(1).onClick(async () => { this.theme = value; if (this.manager !== null) await this.manager.setTheme(value); }); }
}
