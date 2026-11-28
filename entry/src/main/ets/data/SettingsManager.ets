import { preferences } from '@kit.ArkData';
import { common } from '@kit.AbilityKit';

export type SummaryPeriod = 'WEEK' | 'MONTH' | 'YEAR';
export type ThemeMode = 'SYSTEM' | 'LIGHT' | 'DARK';
export type SortOrder = 'NEXT_DATE' | 'AMOUNT' | 'NAME' | 'CATEGORY' | 'CREATED' | 'MANUAL';

/** 应用设置的数据模型。 */
export class AppSettings {
  displayCurrency: string = 'CNY';
  notifyHour: number = 9;
  notifyMinute: number = 0;
  period: SummaryPeriod = 'MONTH';
  sort: SortOrder = 'NEXT_DATE';
  sortAsc: boolean | null = null;
  theme: ThemeMode = 'SYSTEM';
  customCategories: string[] = [];
  customPayMethods: string[] = [];
  /** 极简模式：纯黑底、无光晕（用来对比滚动性能） */
  simpleMode: boolean = false;
}

/** Preferences 设置持久化；每次写操作完成后都等待 flush。 */
export class SettingsManager {
  private static readonly STORE_NAME: string = 'subnook_settings';
  private static readonly SEP: string = '\n';
  private pref: preferences.Preferences;

  private constructor(pref: preferences.Preferences) { this.pref = pref; }

  static async create(context: common.Context): Promise<SettingsManager> {
    const pref = await preferences.getPreferences(context, SettingsManager.STORE_NAME);
    return new SettingsManager(pref);
  }

  async get(): Promise<AppSettings> {
    const out = new AppSettings();
    out.displayCurrency = await this.pref.get('display_currency', 'CNY') as string;
    out.notifyHour = await this.pref.get('notify_hour', 9) as number;
    out.notifyMinute = await this.pref.get('notify_minute', 0) as number;
    out.period = SettingsManager.enumValue(await this.pref.get('period', 'MONTH') as string, ['WEEK', 'MONTH', 'YEAR'], 'MONTH');
    out.sort = SettingsManager.enumValue(await this.pref.get('sort', 'NEXT_DATE') as string,
      ['NEXT_DATE', 'AMOUNT', 'NAME', 'CATEGORY', 'CREATED', 'MANUAL'], 'NEXT_DATE');
    const asc: boolean | string = await this.pref.get('sort_asc', 'unset') as boolean | string;
    out.sortAsc = typeof asc === 'boolean' ? asc : null;
    out.theme = SettingsManager.enumValue(await this.pref.get('theme', 'SYSTEM') as string, ['SYSTEM', 'LIGHT', 'DARK'], 'SYSTEM');
    out.customCategories = SettingsManager.parseList(await this.pref.get('custom_categories', '') as string);
    out.customPayMethods = SettingsManager.parseList(await this.pref.get('custom_pay_methods', '') as string);
    out.simpleMode = await this.pref.get('simple_mode', false) as boolean;
    return out;
  }

  async setCurrency(value: string): Promise<void> { await this.write('display_currency', value); }
  async setTheme(value: ThemeMode): Promise<void> { await this.write('theme', value); }
  async setSimpleMode(value: boolean): Promise<void> {
    this.pref.putSync('simple_mode', value);
    await this.pref.flush();
  }
  async setPeriod(value: SummaryPeriod): Promise<void> { await this.write('period', value); }
  async setSort(value: SortOrder, ascending: boolean): Promise<void> {
    this.pref.putSync('sort', value); this.pref.putSync('sort_asc', ascending); await this.pref.flush();
  }
  async setNotifyTime(hour: number, minute: number): Promise<void> {
    this.pref.putSync('notify_hour', Math.min(23, Math.max(0, hour)));
    this.pref.putSync('notify_minute', Math.min(59, Math.max(0, minute)));
    await this.pref.flush();
  }
  async replace(settings: AppSettings): Promise<void> {
    this.pref.putSync('display_currency', settings.displayCurrency);
    this.pref.putSync('notify_hour', settings.notifyHour); this.pref.putSync('notify_minute', settings.notifyMinute);
    this.pref.putSync('period', settings.period); this.pref.putSync('sort', settings.sort);
    this.pref.putSync('theme', settings.theme);
    this.pref.putSync('custom_categories', settings.customCategories.join(SettingsManager.SEP));
    this.pref.putSync('custom_pay_methods', settings.customPayMethods.join(SettingsManager.SEP));
    if (settings.sortAsc === null) this.pref.deleteSync('sort_asc');
    else this.pref.putSync('sort_asc', settings.sortAsc);
    await this.pref.flush();
  }
  async addCustomCategory(name: string): Promise<void> { await this.addToList('custom_categories', name); }
  async removeCustomCategory(name: string): Promise<void> { await this.removeFromList('custom_categories', name); }
  async addCustomPayMethod(name: string): Promise<void> { await this.addToList('custom_pay_methods', name); }
  async removeCustomPayMethod(name: string): Promise<void> { await this.removeFromList('custom_pay_methods', name); }

  private async write(key: string, value: string): Promise<void> { this.pref.putSync(key, value); await this.pref.flush(); }
  private async addToList(key: string, raw: string): Promise<void> {
    const name = SettingsManager.cleanCategory(raw);
    const list = SettingsManager.parseList(await this.pref.get(key, '') as string);
    if (name.length > 0 && !list.includes(name)) { this.pref.putSync(key, [...list, name].join(SettingsManager.SEP)); await this.pref.flush(); }
  }
  private async removeFromList(key: string, name: string): Promise<void> {
    const list = SettingsManager.parseList(await this.pref.get(key, '') as string);
    this.pref.putSync(key, list.filter((item: string) => item !== name).join(SettingsManager.SEP)); await this.pref.flush();
  }
  static cleanCategory(raw: string): string { return raw.replace(/\n/g, ' ').trim().substring(0, 20); }
  private static parseList(raw: string): string[] { return raw.split(SettingsManager.SEP).map((item: string) => item.trim()).filter((item: string) => item.length > 0); }
  private static enumValue<T extends string>(raw: string, values: T[], fallback: T): T { return values.includes(raw as T) ? raw as T : fallback; }
}
