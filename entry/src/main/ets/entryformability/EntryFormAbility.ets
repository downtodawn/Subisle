import FormExtensionAbility from '@ohos.app.form.FormExtensionAbility';
import formBindingData from '@ohos.app.form.formBindingData';
import formProvider from '@ohos.app.form.formProvider';
import Want from '@ohos.app.ability.Want';
import { common } from '@kit.AbilityKit';
import { SubscriptionDao, SubscriptionItem } from '../data/dao/SubscriptionDao';
import { LocalDateLite } from '../utils/LocalDateLite';
import { Billing } from '../domain/Billing';

interface WidgetItem {
  name: string;
  date: string;
}

interface WidgetData {
  total: string;
  item1: string;
  date1: string;
  item2: string;
  date2: string;
  item3: string;
  date3: string;
}

/** 桌面卡片数据提供能力，只读取本地订阅数据库。 */
export default class EntryFormAbility extends FormExtensionAbility {
  onAddForm(want: Want): formBindingData.FormBindingData {
    const data: WidgetData = EntryFormAbility.emptyData();
    const formId = want.parameters?.['ohos.extra.param.key.form_identity'] as string;
    if (formId !== undefined) {
      this.refreshForm(formId);
    }
    return formBindingData.createFormBindingData(data);
  }

  onUpdateForm(formId: string): void {
    this.refreshForm(formId);
  }

  onFormEvent(formId: string, message: string): void {
    this.refreshForm(formId);
  }

  private async refreshForm(formId: string): Promise<void> {
    try {
      const context: common.Context = this.context;
      const all: SubscriptionItem[] = await SubscriptionDao.getAll(context);
      // P1-3：小组件不显示已进入垃圾桶的订单
      const subs: SubscriptionItem[] = all.filter((item: SubscriptionItem) => item.deletedAt === 0);
      const data: WidgetData = EntryFormAbility.buildData(subs);
      await formProvider.updateForm(formId, formBindingData.createFormBindingData(data));
    } catch (_error) {
      // 数据库暂不可用时保留卡片当前内容，后续系统刷新会再次尝试。
    }
  }

  private static emptyData(): WidgetData {
    return { total: '¥0.00', item1: '', date1: '', item2: '', date2: '', item3: '', date3: '' };
  }

  private static buildData(subs: SubscriptionItem[]): WidgetData {
    const today: LocalDateLite = LocalDateLite.today();
    const monthStart: LocalDateLite = new LocalDateLite(today.year, today.month, 1);
    const nextMonth: LocalDateLite = monthStart.plusMonthsWithAnchor(1, 1);
    const due: WidgetItem[] = [];
    let total: number = 0;
    const active: SubscriptionItem[] = subs.filter((sub: SubscriptionItem) => sub.active);
    for (const sub of active) {
      const dates: LocalDateLite[] = Billing.occurrences(sub, monthStart, nextMonth.plusDays(-1));
      for (const date of dates) {
        total += Billing.amountOn(sub, date);
      }
      const nextDay: LocalDateLite = LocalDateLite.fromEpochDay(sub.nextBillingDay);
      if (nextDay.toEpochDay() >= today.toEpochDay()) {
        due.push({ name: sub.name, date: `${String(nextDay.month).padStart(2, '0')}-${String(nextDay.day).padStart(2, '0')}` });
      }
    }
    due.sort((a: WidgetItem, b: WidgetItem) => a.date.localeCompare(b.date));
    const data: WidgetData = EntryFormAbility.emptyData();
    data.total = `¥${total.toFixed(2)}`;
    if (due.length > 0) { data.item1 = due[0].name; data.date1 = due[0].date; }
    if (due.length > 1) { data.item2 = due[1].name; data.date2 = due[1].date; }
    if (due.length > 2) { data.item3 = due[2].name; data.date3 = due[2].date; }
    return data;
  }
}
