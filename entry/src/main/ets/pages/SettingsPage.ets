import router from '@ohos.router';
import { common } from '@kit.AbilityKit';
import { AppSettings, SettingsManager, ThemeMode } from '../data/SettingsManager';
import { BackupManager } from '../data/BackupManager';
import { DatabaseHelper } from '../data/DatabaseHelper';

@Entry
@ComponentV2
struct SettingsPage {
  @Local currency: string = 'CNY';
  @Local hourText: string = '9';
  @Local minuteText: string = '0';
  @Local theme: ThemeMode = 'SYSTEM';
  @Local status: string = '';
  @Local importPath: string = '';
  private manager: SettingsManager | null = null;

  aboutToAppear(): void { this.load(); }
  private context(): common.UIAbilityContext { return this.getUIContext().getHostContext() as common.UIAbilityContext; }
  private async load(): Promise<void> {
    this.manager = await SettingsManager.create(this.context());
    const value: AppSettings = await this.manager.get();
    this.currency = value.displayCurrency; this.hourText = `${value.notifyHour}`;
    this.minuteText = `${value.notifyMinute}`; this.theme = value.theme;
  }
  private async saveCurrency(value: string): Promise<void> {
    if (this.manager !== null) { await this.manager.setCurrency(value); this.currency = value; }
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
    const store = await DatabaseHelper.getStore(this.context());
    await store.executeSql('DELETE FROM subscriptions;'); this.status = '订阅数据已清空';
  }
  build() {
    Column({ space: 14 }) {
      Row() { Text('设置').fontSize(22).fontWeight(FontWeight.Bold).fontColor('#111827').layoutWeight(1).maxLines(1); Text('返回').fontColor('#0F766E').maxLines(1).onClick(() => router.back()); }
      Text('显示币种').fontColor('#374151').maxLines(1)
      Row({ space: 8 }) { this.currencyChoice('CNY'); this.currencyChoice('HKD'); this.currencyChoice('USD'); }
      Text('提醒时间（24 小时制）').fontColor('#374151').maxLines(1)
      Row({ space: 8 }) {
        TextInput({ text: this.hourText, placeholder: '时' }).type(InputType.Number).fontColor('#111827').backgroundColor('#FFFFFF').width(80).onChange((v: string) => { this.hourText = v; this.saveTime(); })
        Text(':').fontColor('#374151').maxLines(1)
        TextInput({ text: this.minuteText, placeholder: '分' }).type(InputType.Number).fontColor('#111827').backgroundColor('#FFFFFF').width(80).onChange((v: string) => { this.minuteText = v; this.saveTime(); })
      }
      Text('主题').fontColor('#374151').maxLines(1)
      Row({ space: 8 }) { this.themeChoice('SYSTEM', '跟随系统'); this.themeChoice('LIGHT', '浅色'); this.themeChoice('DARK', '深色'); }
      Button('导出 JSON 备份').fontColor('#FFFFFF').backgroundColor('#0F766E').width('100%').onClick(() => this.backup())
      TextInput({ text: this.importPath, placeholder: '备份 JSON 文件路径' }).fontColor('#111827').backgroundColor('#FFFFFF').width('100%').onChange((value: string) => { this.importPath = value; })
      Button('从路径导入备份').fontColor('#FFFFFF').backgroundColor('#2563EB').width('100%').onClick(() => this.importBackup())
      Button('清空订阅数据').fontColor('#FFFFFF').backgroundColor('#B91C1C').width('100%').onClick(() => this.clearData())
      Text(this.status).fontSize(12).fontColor('#6B7280').maxLines(2).width('100%')
    }.width('100%').height('100%').padding(20).backgroundColor('#F3F4F6')
  }
  @Builder private currencyChoice(value: string) { Text(value).fontColor(this.currency === value ? '#FFFFFF' : '#374151').backgroundColor(this.currency === value ? '#0F766E' : '#FFFFFF').padding(10).borderRadius(8).maxLines(1).onClick(() => this.saveCurrency(value)); }
  @Builder private themeChoice(value: ThemeMode, label: string) { Text(label).fontColor(this.theme === value ? '#FFFFFF' : '#374151').backgroundColor(this.theme === value ? '#0F766E' : '#FFFFFF').padding(9).borderRadius(8).maxLines(1).onClick(async () => { this.theme = value; if (this.manager !== null) await this.manager.setTheme(value); }); }
}
