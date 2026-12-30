import router from '@ohos.router';
import { common } from '@kit.AbilityKit';
import { window, KeyboardAvoidMode } from '@kit.ArkUI';
import { SubscriptionDao, SubscriptionItem, CycleUnit, InstallmentMethod } from '../data/dao/SubscriptionDao';
import { LocalDateLite } from '../utils/LocalDateLite';
import { CURRENCIES, CurrencyInfo } from '../data/Currencies';
import { RatesManager } from '../data/RatesManager';
import { SettingsManager } from '../data/SettingsManager';
import { Installments } from '../domain/Installments';
import { TopUpDao } from '../data/dao/TopUpDao';
import { TopUpItem } from '../data/models/TopUpItem';
import { formatAmount } from '../data/Currencies';
import { promptAction } from '@kit.ArkUI';
import { BillSyncService } from '../service/BillSyncService';
import { Scheduler } from '../service/Scheduler';
import { PRESET_APPS, PresetApp, findPreset, visiblePresets } from '../data/Presets';
import { hasPresetIcon, presetIcon } from '../data/PresetIcons';
import { SubIcon } from '../components/SubIcon';
import { CalendarSyncService } from '../service/CalendarSyncService';
import { AppStore } from '../state/AppStore';
import { photoAccessHelper } from '@kit.MediaLibraryKit';
import { fileIo as fs } from '@kit.CoreFileKit';
import { ALL_CATEGORIES } from '../data/Categories';

const PRESET_CATEGORIES: string[] = ALL_CATEGORIES.filter((category: string) => category !== '其他');
const PRESET_EMOJIS: string[] = ['🎵','🎬','🎮','📚','☁️','🛒','💬','⚽','🍜','✈️','🏠','💊','📱','💻','🎧','📺','🎨','📷','🔧','🚗','💳','💰','🎁','☕','🍔','🏋️','🎓','📰','🌍','🔒','⚡','💡','🎯','🎭','🎸','🥁','🎹','🎤','📦','🛡️'];

@Entry
@ComponentV2
struct EditPage {
  @Local name: string = '';
  @Local amountText: string = '';
  @Local currency: string = 'CNY';
  @Local cycleCountText: string = '1';
  @Local cycleUnit: CycleUnit = 'MONTH';
  @Local category: string = 'AI';
  @Local payMethod: string = '微信';
  @Local autoRenew: boolean = true;
  @Local remindEnabled: boolean = true;
  @Local remindDaysText: string = '3';
  @Local syncToCalendar: boolean = false;
  @Local note: string = '';
  @Local iconPickerOpen: boolean = false;
  @Local pickingImage: boolean = false;
  /** 自绘日期弹窗：40% 黑蒙层 + 系统 DatePicker 滚轮 */
  @Local datePickerOpen: boolean = false;
  @Local dateDraft: number = 0;
  @Local iconTab: number = 0;
  @Local iconSearch: string = '';
  @Local iconTextInput: string = '';
  /** P1-2：图标类型 TEXT / IMAGE（相册选图） */
  @Local iconType: string = 'TEXT';
  /** P1-1：品牌图标按分类单元切换，'全部' 显示全部预设 */
  @Local presetCategory: string = '全部';
  @Local iconColor: string = '#0F766E';
  @Local iconValue: string = '';
  @Local presetKey: string = '';
  @Local safeTop: number = 0;
  @Local loaded: boolean = false;
  /** 全局显示币种（P0-4：外币时在金额下方标出与人民币的换算参考） */
  @Local displayCurrency: string = 'CNY';
  // ── 类型：订阅 / 分期 ──
  @Local kind: string = 'SUBSCRIPTION';
  @Local instPrincipalText: string = '';
  @Local instTermsText: string = '12';
  @Local instRateText: string = '0';
  @Local instFirstText: string = '';
  @Local instMethod: string = 'INTEREST_FREE';
  /** 首期金额提示（由本金/期数/利率算出） */
  @Local instPreview: string = '';
  // ── 自定义卡片颜色 ──
  // ── 预付余额（充值记录） ──
  @Local balanceValue: number = 0;
  @Local topUps: TopUpItem[] = [];
  @Local topUpText: string = '';
  /** 保存中：防止连点导致同一条订阅被插入多次 */
  @Local saving: boolean = false;
  /** 用户选的扣款日（epochDay），0 表示未选（用默认推算） */
  @Local nextBillingEpoch: number = 0;
  @Local dateChangedByUser: boolean = false;
  @Local originalCycleCount: number = 1;
  @Local originalCycleUnit: CycleUnit = 'MONTH';
  @Local originalNextBillingDay: number = 0;
  @Local originalChargeStartDay: number = 0;
  @Local originalAnchorDay: number = 0;
  private item: SubscriptionItem = new SubscriptionItem();
  private editId: number = 0;

  aboutToAppear(): void {
    // 状态栏与页面同色（#F5F6F8）
    try {
      window.getLastWindow(this.getUIContext().getHostContext()).then((win: window.Window) => {
        win.setWindowSystemBarProperties({ statusBarColor: '#F5F6F8', statusBarContentColor: '#000000' });
      }).catch(() => {});
    } catch (error) { /* 忽略 */ }
    try { this.getUIContext().setKeyboardAvoidMode(KeyboardAvoidMode.RESIZE); }
    catch (error) { /* 低版本忽略 */ }
    this.initSafeTop();
    // getParams() 在没有参数时返回的是 undefined（不是 null）——只判 null 会崩
    // 2026-11-25 真机崩溃：TypeError: Cannot load property of null or undefined（EditPage aboutToAppear）
    const rawParams: Object | undefined = router.getParams() as Object | undefined;
    const params: Record<string, Object> = (rawParams === undefined || rawParams === null)
      ? {} : rawParams as Record<string, Object>;
    const idValue: Object | undefined = params['id'];
    this.editId = (idValue === undefined) ? 0 : (idValue as number);
    if (this.editId > 0) {
      this.loadItem();
    } else {
      // 从「添加订阅 → 选服务」带过来的预设，直接填好名称/分类/图标
      const presetValue: Object | undefined = params['presetKey'];
      const presetKey: string = (presetValue === undefined) ? '' : `${presetValue}`;
      if (presetKey.length > 0) this.applyPreset(presetKey);
      this.loaded = true;
    }
    this.loadDisplayCurrency();
    this.loadExtras();
  }

  /** 选中预设后填充表单（名称/分类/品牌色/图标） */
  private applyPreset(presetKey: string): void {
    const preset = findPreset(presetKey);
    if (preset === undefined) return;
    this.name = preset.name;
    this.category = preset.category;
    if (preset.cycleUnit === 'DAY' || preset.cycleUnit === 'WEEK' || preset.cycleUnit === 'MONTH' || preset.cycleUnit === 'YEAR') {
      this.cycleUnit = preset.cycleUnit as CycleUnit;
    }
    if (preset.cycleCount !== undefined && preset.cycleCount > 0) this.cycleCountText = `${preset.cycleCount}`;
    this.currency = 'CNY';
    this.iconColor = preset.color;
    this.presetKey = preset.key;
    if (hasPresetIcon(preset.key)) { this.iconType = 'PRESET'; this.iconValue = preset.key; }
    else { this.iconType = 'TEXT'; this.iconValue = preset.short; }
  }

  /** 读取分期字段 / 卡片颜色 / 余额与充值记录 */
  private async loadExtras(): Promise<void> {
    const context = this.getUIContext().getHostContext() as common.UIAbilityContext;
    try {
      const found = this.editId > 0 ? await SubscriptionDao.get(context, this.editId) : null;
      if (found !== null) {
        this.kind = found.kind;
        this.balanceValue = found.balance;
        if (found.isInstallment) {
          this.instPrincipalText = Number.isInteger(found.instPrincipal) ? `${found.instPrincipal}` : found.instPrincipal.toFixed(2);
          this.instTermsText = `${found.instTerms}`;
          this.instRateText = `${found.instRate}`;
          this.instMethod = found.instMethod;
          this.instFirstText = found.instFirstAmount === null ? '' : `${found.instFirstAmount}`;
        }
        this.topUps = await TopUpDao.getForSubscription(context, found.id);
      }
    } catch (error) {
      console.error('读取扩展字段失败:', JSON.stringify(error));
    }
  }

  /** 分期首期金额/总额预览 */
  private refreshInstPreview(): void {
    const principal = Math.max(0, Number(this.instPrincipalText) || 0);
    const terms = Math.max(1, Math.floor(Number(this.instTermsText) || 1));
    const rate = Math.max(0, Number(this.instRateText) || 0);
    if (principal <= 0) { this.instPreview = ''; return; }
    const first = this.instFirstText.trim().length > 0 ? Number(this.instFirstText) || 0 : null;
    const parts = Installments.parts(principal, terms, rate, this.instMethod as InstallmentMethod, 1, 'MONTH', 2, first);
    if (parts.length === 0) { this.instPreview = ''; return; }
    const per = parts[0].payment;
    const total = parts.reduce((sum: number, part) => sum + part.payment, 0);
    this.instPreview = `${terms} 期 · 每期约 ${formatAmount(per, this.currency)} · 合计 ${formatAmount(total, this.currency)}`;
  }

  private async addTopUp(): Promise<void> {
    const amount = Math.max(0, Number(this.topUpText) || 0);
    if (amount <= 0 || this.editId <= 0) return;
    const context = this.getUIContext().getHostContext() as common.UIAbilityContext;
    const item = new TopUpItem();
    item.subscriptionId = this.editId; item.day = LocalDateLite.today().toEpochDay();
    item.amount = amount; item.currency = this.currency; item.recordedAt = Date.now();
    await TopUpDao.insert(context, item);
    const sub = await SubscriptionDao.get(context, this.editId);
    if (sub !== null) {
      sub.balance = sub.balance + amount;
      await SubscriptionDao.update(context, sub);
      this.balanceValue = sub.balance;
    }
    this.topUps = await TopUpDao.getForSubscription(context, this.editId);
    this.topUpText = '';
    await AppStore.getInstance().reloadAll();
  }

  private async removeTopUp(item: TopUpItem): Promise<void> {
    const context = this.getUIContext().getHostContext() as common.UIAbilityContext;
    await TopUpDao.deleteById(context, item.id);
    const sub = await SubscriptionDao.get(context, this.editId);
    if (sub !== null) {
      sub.balance = Math.max(0, sub.balance - item.amount);
      await SubscriptionDao.update(context, sub);
      this.balanceValue = sub.balance;
    }
    this.topUps = await TopUpDao.getForSubscription(context, this.editId);
    await AppStore.getInstance().reloadAll();
  }

  private async loadDisplayCurrency(): Promise<void> {
    try {
      const manager = await SettingsManager.create(this.getUIContext().getHostContext() as common.UIAbilityContext);
      this.displayCurrency = (await manager.get()).displayCurrency;
    } catch (e) {
      this.displayCurrency = 'CNY';
    }
  }

  /** P0-4：所选币种与显示币种不同时，给出「1 外币 ≈ X 人民币」参考（2 位小数） */
  private currencyHint(): string {
    if (this.currency === 'CNY') return '';
    const rates = RatesManager.getInstance().current;
    const value = rates.convert(1, this.currency, 'CNY');
    if (!Number.isFinite(value) || value <= 0) return '';
    return `1 ${this.currency} ≈ ${value.toFixed(2)} CNY`;
  }

  private async loadItem(): Promise<void> {
    try {
      const found = await SubscriptionDao.get(this.context(), this.editId);
      if (found !== null) {
      this.item = found;
      this.originalCycleCount = found.cycleCount;
      this.originalCycleUnit = found.cycleUnit;
      this.originalNextBillingDay = found.nextBillingDay;
      this.originalChargeStartDay = found.chargeStartDay;
      this.originalAnchorDay = found.anchorDay;
      this.name = found.name; this.amountText = Number.isInteger(found.amount) ? `${found.amount}` : found.amount.toFixed(2); this.currency = found.currency; this.iconType = found.iconType;
      this.cycleCountText = `${found.cycleCount}`; this.cycleUnit = found.cycleUnit;
      this.category = ALL_CATEGORIES.includes(found.category) ? found.category : '其他';
      this.payMethod = found.payMethod === 'BALANCE' ? '余额抵扣'
        : (['微信', '支付宝', '银行卡', 'Google Play', '余额抵扣', '其他'].includes(found.payMethod) ? found.payMethod : '其他');
      this.iconValue = found.iconValue; this.iconColor = `#${(found.color >>> 0).toString(16).slice(2)}`;
      this.presetKey = found.presetKey === null ? '' : found.presetKey;
      this.autoRenew = found.autoRenew; this.remindEnabled = found.remindEnabled;
      this.syncToCalendar = found.syncToCalendar;
        this.remindDaysText = `${found.remindDaysBefore}`; this.note = found.note; this.nextBillingEpoch = found.nextBillingDay;
      }
    } catch (e) {
      console.error('加载订阅失败:', JSON.stringify(e));
    } finally {
      this.loaded = true;
    }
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

  private context(): common.UIAbilityContext {
    return this.getUIContext().getHostContext() as common.UIAbilityContext;
  }

  @Builder
  private selectedChip(label: string, selected: boolean, action: () => void) {
    Text(label).fontSize(13).fontColor(selected ? $r('app.color.bg_card') : '#374151')
      .backgroundColor(selected ? $r('app.color.accent') : $r('app.color.bg_page')).borderRadius(18)
      .padding({ left: 13, right: 13, top: 8, bottom: 8 }).maxLines(1).onClick(action);
  }

  @Builder
  private sectionTitle(title: string) {
    Text(title).fontSize(14).fontWeight(FontWeight.Medium).fontColor($r('app.color.text_primary')).maxLines(1).width('100%').textAlign(TextAlign.Start).margin({ top: 12, bottom: 6 });
  }

  @Builder
  private presetTile(preset: PresetApp) {
    Column({ space: 4 }) {
      if (hasPresetIcon(preset.key)) {
        Image(presetIcon(preset.key)).width(48).height(48).borderRadius(12).objectFit(ImageFit.Cover)
      } else {
        Text(preset.short).fontSize(18).fontWeight(FontWeight.Bold).fontColor($r('app.color.text_on_accent')).width(48).height(48).textAlign(TextAlign.Center).borderRadius(12).backgroundColor(preset.color)
      }
      Text(preset.name).fontSize(10).fontColor($r('app.color.text_primary')).maxLines(1)
        .textOverflow({ overflow: TextOverflow.Ellipsis }).width('100%').textAlign(TextAlign.Center)
    }.width('25%').padding({ top: 8, bottom: 10 }).onClick(() => {
      this.name = preset.name;
      this.category = preset.category;
      this.iconColor = preset.color;
      this.presetKey = preset.key;
      // 有官方图就用 PRESET 图标，否则退回首字文字图标
      if (hasPresetIcon(preset.key)) { this.iconType = 'PRESET'; this.iconValue = preset.key; }
      else { this.iconType = 'TEXT'; this.iconValue = preset.short; }
      this.iconPickerOpen = false;
    });
  }

  /** 计算当前应显示的扣款日：用户选过就用它；新增默认「今天」；编辑沿用原值 */
  private effectiveNextDate(): LocalDateLite {
    if (this.nextBillingEpoch > 0) return LocalDateLite.fromEpochDay(this.nextBillingEpoch);
    if (this.editId > 0) return LocalDateLite.fromEpochDay(this.item.nextBillingDay);
    return LocalDateLite.today();
  }

  /** 保存后的后台任务：系统日历 / 代理提醒 / 账单重算 / 刷新首页（不阻塞返回） */
  private runBackgroundSync(): void {
    const context = this.context();
    const item: SubscriptionItem = this.item;
    setTimeout(() => {
      void (async () => {
        try {
          if (item.syncToCalendar) {
            item.calendarEventId = item.calendarEventId.length === 0
              ? await CalendarSyncService.addBillEvent(context, item)
              : await CalendarSyncService.updateBillEvent(context, item);
          } else if (item.calendarEventId.length > 0) {
            await CalendarSyncService.removeBillEvent(context, item.calendarEventId);
            item.calendarEventId = '';
          }
          if (item.id > 0) await SubscriptionDao.update(context, item);
        } catch (calendarError) {
          console.error('后台同步日历失败:', JSON.stringify(calendarError));
        }
        try { await Scheduler.schedule(context); }
        catch (notifyError) { console.error('后台重排提醒失败:', JSON.stringify(notifyError)); }
        try { await BillSyncService.resyncSubscription(context, item.id); }
        catch (syncError) { console.error('后台账单重算失败:', JSON.stringify(syncError)); }
        try { await AppStore.getInstance().reloadAll(); }
        catch (reloadError) { console.error('后台刷新失败:', JSON.stringify(reloadError)); }
      })();
    }, 30);
  }

  private async save(): Promise<void> {
    if (this.saving) return;   // 上一次还没存完，忽略这次点击
    if (!this.loaded) {
      promptAction.showToast({ message: '数据还在读取，请稍等' });
      return;
    }
    if (this.name.trim().length === 0) {
      promptAction.showToast({ message: '请先填写订阅名称' });
      return;
    }
    this.saving = true;
    const today = LocalDateLite.today();
    const count = Math.max(1, Number(this.cycleCountText) || 1);
    this.item.name = this.name.trim();
    this.item.amount = Math.min(1000000, Math.max(0, Number(this.amountText) || 0));
    this.item.kind = this.kind === 'INSTALLMENT' ? 'INSTALLMENT' : 'SUBSCRIPTION';
    if (this.item.kind === 'INSTALLMENT') {
      const principal = Math.max(0, Number(this.instPrincipalText) || 0);
      const terms = Math.max(1, Math.min(360, Math.floor(Number(this.instTermsText) || 1)));
      const rate = Math.max(0, Number(this.instRateText) || 0);
      const first: number | null = null;   // 不再支持首期自定义，统一按本金均摊，避免总额被算高
      const parts = Installments.parts(principal, terms, rate, this.instMethod as InstallmentMethod, 1, 'MONTH', 2, first);
      this.item.instPrincipal = principal;
      this.item.instTerms = terms;
      this.item.instRate = rate;
      this.item.instMethod = this.instMethod as InstallmentMethod;
      this.item.instFirstAmount = first;
      this.item.instStartDay = LocalDateLite.today().toEpochDay();
      this.item.instTermOffset = 0;
      this.item.instPaidBefore = 0;
      this.item.instPrincipalBefore = 0;
      this.item.instPaidOffDay = null;
      this.item.balance = 0;
      this.item.cycleCount = 1; this.item.cycleUnit = 'MONTH';
      // 首期今天入账，下一期往后推一个月
      this.item.nextBillingDay = LocalDateLite.today().plusMonthsWithAnchor(1, LocalDateLite.today().day).toEpochDay();
      if (parts.length > 0) this.item.amount = parts[0].payment;
    }
    this.item.iconValue = this.iconValue.length > 0 ? this.iconValue : this.name.trim().substring(0, 1).toUpperCase();
    this.item.color = Number.parseInt(this.iconColor.replace('#', ''), 16) | 0xFF000000;
    this.item.presetKey = this.presetKey.length > 0 ? this.presetKey : null;
    this.item.currency = this.currency; this.item.cycleCount = count; this.item.cycleUnit = this.cycleUnit;
    // 扣款日就是用户在表单里选的那天（新增默认今天），不随周期自动往后跳
    const cycleChanged = this.editId > 0 && this.item.kind !== 'INSTALLMENT' &&
      (count !== this.originalCycleCount || this.cycleUnit !== this.originalCycleUnit);
    const reanchorForCycleChange = cycleChanged && !this.dateChangedByUser;
    let startAnchor: LocalDateLite | null = null;
    if (reanchorForCycleChange) {
      const todayEpoch = today.toEpochDay();
      const storedStart = this.originalChargeStartDay;
      if (this.originalNextBillingDay > 0) {
        let candidate = LocalDateLite.fromEpochDay(this.originalNextBillingDay);
        let guard = 0;
        do {
          candidate = this.shiftDate(candidate, -this.originalCycleCount, this.originalCycleUnit, this.originalAnchorDay);
          guard++;
        } while (candidate.toEpochDay() > todayEpoch && guard < 400);
        const candidateEpoch = candidate.toEpochDay();
        if (candidateEpoch > 0) {
          startAnchor = candidate;
        } else if (storedStart > 0 && storedStart <= todayEpoch) {
          startAnchor = LocalDateLite.fromEpochDay(storedStart);
        } else {
          startAnchor = today;
        }
      } else if (storedStart > 0 && storedStart <= todayEpoch) {
        startAnchor = LocalDateLite.fromEpochDay(storedStart);
      } else {
        startAnchor = today;
      }
    }
    const next = this.nextBillingEpoch > 0
      ? LocalDateLite.fromEpochDay(this.nextBillingEpoch)
      : (this.editId > 0 ? LocalDateLite.fromEpochDay(this.item.nextBillingDay) : today);
    const chargeAnchor = startAnchor === null ? next : startAnchor;
    this.item.chargeStartDay = chargeAnchor.toEpochDay();
    // 补记过去的日期：账单仍记在那天（日历显示已扣），但「下次扣款」要顺延到今天之后，避免误报已逾期
    let displayNext = chargeAnchor;
    if (reanchorForCycleChange) {
      let guard = 0;
      while (displayNext.toEpochDay() <= today.toEpochDay() && guard++ < 400) {
        displayNext = this.shiftDate(displayNext, count, this.cycleUnit, chargeAnchor.day);
      }
    } else if (this.autoRenew) {
      let guard = 0;
      while (displayNext.toEpochDay() <= today.toEpochDay() && guard++ < 400) {
        displayNext = this.shiftDate(displayNext, count, this.cycleUnit);
      }
    }
    this.item.nextBillingDay = displayNext.toEpochDay();
    this.item.anchorDay = chargeAnchor.day;
    this.item.category = this.category;
    // 「余额抵扣」在库里用 BALANCE 表示（Balance.usesBalance 依赖它）
    this.item.payMethod = this.payMethod === '余额抵扣' ? 'BALANCE' : this.payMethod;
    this.item.autoRenew = this.autoRenew; this.item.remindEnabled = this.remindEnabled;
    this.item.remindDaysBefore = Math.min(30, Math.max(0, Number(this.remindDaysText) || 0));
    this.item.syncToCalendar = this.syncToCalendar;
    this.item.iconType = this.iconType; this.item.note = this.note; this.item.active = true;
    try {
      if (this.editId > 0) {
        // 关键：编辑页只负责「表单字段」，余额/创建时间/排序/分期进度/日历事件号这些
        // 必须从数据库里最新的那行带回来，否则会被 this.item 里的旧快照覆盖
        // （2026-11-25 真机踩到：充值 130 后点保存，余额被写回 0）
        const fresh = await SubscriptionDao.get(this.context(), this.editId);
        if (fresh !== null) {
          this.item.balance = fresh.balance;
          this.item.createdAt = fresh.createdAt;
          this.item.sortIndex = fresh.sortIndex;
          this.item.remindedForDay = fresh.remindedForDay;
          this.item.overdueNotifiedDay = fresh.overdueNotifiedDay;
          this.item.instTermOffset = fresh.instTermOffset;
          this.item.instPaidBefore = fresh.instPaidBefore;
          this.item.instPrincipalBefore = fresh.instPrincipalBefore;
          this.item.instPaidOffDay = fresh.instPaidOffDay;
          if (this.item.calendarEventId.length === 0) this.item.calendarEventId = fresh.calendarEventId;
        }
        this.item.id = this.editId;
        const rows = await SubscriptionDao.update(this.context(), this.item);
        if (rows <= 0) {
          console.error('更新订阅影响 0 行，id=' + this.editId);
          promptAction.showToast({ message: '保存失败：未找到这条订阅' });
          return;
        }
      } else {
        await SubscriptionDao.insert(this.context(), this.item);
      }
      // 立即返回：日历/提醒等跨进程 IPC 全部丢到后台，避免卡 5~10 秒
      router.back({ url: 'pages/Index' });
      this.saving = false;
      this.runBackgroundSync();
      return;
    } catch (e) {
      console.error('保存订阅失败:', JSON.stringify(e));
      promptAction.showToast({ message: '保存失败，请重试' });
    } finally {
      this.saving = false;
    }
  }

  private shiftDate(date: LocalDateLite, count: number, unit: CycleUnit, anchorDay: number = date.day): LocalDateLite {
    if (unit === 'DAY') return date.plusDays(count);
    if (unit === 'WEEK') return date.plusDays(count * 7);
    if (unit === 'MONTH') return date.plusMonthsWithAnchor(count, anchorDay);
    return new LocalDateLite(date.year + count, date.month, Math.min(anchorDay, LocalDateLite.daysInMonth(date.year + count, date.month)));
  }

  /** P1-2：从相册选图并复制进 App 沙箱（相册 URI 可能过期，必须落成本地文件） */
  private async pickImageFromAlbum(): Promise<void> {
    if (this.pickingImage) return;
    this.pickingImage = true;
    try {
      const picker = new photoAccessHelper.PhotoViewPicker();
      const options = new photoAccessHelper.PhotoSelectOptions();
      options.MIMEType = photoAccessHelper.PhotoViewMIMETypes.IMAGE_TYPE;
      options.maxSelectNumber = 1;
      const result = await picker.select(options);
      if (result.photoUris.length === 0) return;
      const uri: string = result.photoUris[0];
      const context = this.getUIContext().getHostContext() as common.UIAbilityContext;
      const dir: string = `${context.filesDir}/icons`;
      if (!(await fs.access(dir))) await fs.mkdir(dir);
      const dest: string = `${dir}/icon_${Date.now()}.jpg`;
      const srcFile: fs.File = await fs.open(uri, fs.OpenMode.READ_ONLY);
      try {
        const destFile: fs.File = await fs.open(dest, fs.OpenMode.READ_WRITE | fs.OpenMode.CREATE);
        try {
          await fs.copyFile(srcFile.fd, destFile.fd);
        } finally {
          await fs.close(destFile);
        }
      } finally {
        await fs.close(srcFile);
      }
      // ArkUI 的 Image 加载沙箱文件需要 file:// 前缀（纯绝对路径在部分版本上会显示空白）
      this.iconValue = 'file://' + dest;
      this.iconType = 'IMAGE';
      this.presetKey = '';
      this.iconPickerOpen = false;
    } catch (error) {
      console.error('相册选图失败:', JSON.stringify(error));
    } finally {
      this.pickingImage = false;
    }
  }

  aboutToDisappear(): void {
    try {
      window.getLastWindow(this.getUIContext().getHostContext()).then((win: window.Window) => {
        win.setWindowSystemBarProperties({ statusBarColor: '#EBE1FA', statusBarContentColor: '#000000' });
      }).catch(() => {});
    } catch (error) { /* 忽略 */ }
  }

  build() {
    Stack({ alignContent: Alignment.TopStart }) {
    // 页面底色延伸到状态栏，避免顶部出现异色条
    Row().width('100%').height('100%').backgroundColor($r('app.color.bg_page'))
      .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM])
      .hitTestBehavior(HitTestMode.None)
    Column({ space: 10 }) {
      Row() {
        Text('取消').fontSize(15).fontColor($r('app.color.accent')).maxLines(1).onClick(() => router.back())
        Text(this.editId > 0 ? '编辑订阅' : '新增订阅').fontSize(18).fontWeight(FontWeight.Bold).fontColor($r('app.color.text_primary')).maxLines(1).layoutWeight(1).textAlign(TextAlign.Center)
        // 数据还没读完就点保存会把表单默认值（周期=1 月等）写回数据库 —— 2026-11-25 真机把「山姆 300/年」写成了 300/月
        Text(this.saving ? '保存中…' : '保存').fontSize(15).fontWeight(FontWeight.Bold)
          .fontColor((!this.loaded || this.saving) ? $r('app.color.text_secondary') : $r('app.color.accent')).maxLines(1)
          .enabled(this.loaded && !this.saving)
          .onClick(() => this.save())
      }.width('100%').constraintSize({ maxWidth: 1000 }).margin({ left: 'auto', right: 'auto' }).padding({ top: 12, bottom: 10 })
      if (!this.loaded) {
        Text('正在读取订阅…').fontColor($r('app.color.text_secondary')).maxLines(1)
      } else {
        Scroll() {
          Column({ space: 8 }) {
            this.sectionTitle('选择图标')
            Row({ space: 12 }) {
              SubIcon({ name: this.name, value: this.iconValue, iconType: this.iconType, color: this.iconColor })
              Text('更换图标').fontSize(14).fontColor($r('app.color.accent')).padding(10).backgroundColor($r('app.color.bg_card')).borderRadius(8).onClick(() => { this.iconTextInput = this.iconValue.length > 0 ? this.iconValue : this.name.substring(0, 1).toUpperCase(); this.iconPickerOpen = true; })
            }.width('100%')
            this.sectionTitle('类型')
            Row({ space: 8 }) {
              ForEach([{ v: 'SUBSCRIPTION', l: '订阅' }, { v: 'INSTALLMENT', l: '分期' }], (opt: Record<string, string>) => {
                Text(opt.l).fontSize(13).maxLines(1)
                  .fontColor(this.kind === opt.v ? $r('app.color.text_on_accent') : $r('app.color.text_primary'))
                  .backgroundColor(this.kind === opt.v ? $r('app.color.accent') : $r('app.color.bg_card'))
                  .borderRadius(18).padding({ left: 14, right: 14, top: 8, bottom: 8 })
                  .onClick(() => { this.kind = opt.v; this.refreshInstPreview(); });
              }, (opt: Record<string, string>) => opt.v)
              Text(this.kind === 'INSTALLMENT' ? '按总本金 + 期数分摊' : '按周期扣费').fontSize(11)
                .fontColor($r('app.color.text_secondary')).maxLines(1)
            }.width('100%').justifyContent(FlexAlign.Start)
            this.sectionTitle('名称')
            TextInput({ text: this.name, placeholder: '例如：音乐会员' }).fontColor($r('app.color.text_primary')).backgroundColor($r('app.color.bg_card')).onChange((value: string) => { this.name = value; })
            if (this.kind === 'INSTALLMENT') {
              this.sectionTitle('分期信息')
              Row({ space: 8 }) {
                TextInput({ text: this.instPrincipalText, placeholder: '总本金' }).type(InputType.Number)
                  .fontColor($r('app.color.text_primary')).backgroundColor($r('app.color.bg_card')).layoutWeight(1)
                  .onChange((v: string) => { this.instPrincipalText = v; this.refreshInstPreview(); })
                TextInput({ text: this.instTermsText, placeholder: '期数' }).type(InputType.Number)
                  .fontColor($r('app.color.text_primary')).backgroundColor($r('app.color.bg_card')).width(90)
                  .onChange((v: string) => { this.instTermsText = v; this.refreshInstPreview(); })
                TextInput({ text: this.instRateText, placeholder: '年利率%' }).type(InputType.Number)
                  .fontColor($r('app.color.text_primary')).backgroundColor($r('app.color.bg_card')).width(100)
                  .onChange((v: string) => { this.instRateText = v; this.refreshInstPreview(); })
              }.width('100%')
              Flex({ wrap: FlexWrap.Wrap }) {
                ForEach([{ v: 'INTEREST_FREE', l: '免息' }, { v: 'EQUAL_PAYMENT', l: '等额本息' }, { v: 'EQUAL_PRINCIPAL', l: '等额本金' }, { v: 'FEE', l: '手续费' }],
                  (opt: Record<string, string>) => {
                    Text(opt.l).fontSize(12).maxLines(1)
                      .fontColor(this.instMethod === opt.v ? $r('app.color.text_on_accent') : $r('app.color.text_primary'))
                      .backgroundColor(this.instMethod === opt.v ? $r('app.color.accent') : $r('app.color.bg_card'))
                      .borderRadius(16).padding({ left: 12, right: 12, top: 7, bottom: 7 }).margin({ right: 6, top: 4 })
                      .onClick(() => { this.instMethod = opt.v; this.refreshInstPreview(); });
                  }, (opt: Record<string, string>) => opt.v)
              }.width('100%').margin({ top: 4 })
              if (this.instPreview.length > 0) {
                Text(this.instPreview).fontSize(12).fontColor($r('app.color.accent')).width('100%').maxLines(2).textAlign(TextAlign.Start);
              }
            }
            this.sectionTitle('金额与币种')
            if (this.kind === 'INSTALLMENT') {
              // 分期不需要手填金额（上面「分期信息」已经算好每期金额并显示了），这里只留币种
              Text('金额由分期信息自动计算').fontSize(11)
                .fontColor($r('app.color.text_secondary')).width('100%').maxLines(1).textAlign(TextAlign.Start)
            } else {
              TextInput({ text: this.amountText, placeholder: '0.00' }).type(InputType.Number).fontColor($r('app.color.text_primary')).backgroundColor($r('app.color.bg_card')).onChange((value: string) => { this.amountText = value; })
            }
            Flex({ wrap: FlexWrap.Wrap }) {
              ForEach(CURRENCIES, (currencyInfo: CurrencyInfo) => {
                Text(currencyInfo.code).fontSize(13).fontColor(this.currency === currencyInfo.code ? $r('app.color.text_on_accent') : $r('app.color.text_primary')).backgroundColor(this.currency === currencyInfo.code ? $r('app.color.accent') : $r('app.color.bg_card')).borderRadius(18).padding({ left: 12, right: 12, top: 8, bottom: 8 }).margin({ right: 6, top: 4, bottom: 4 }).maxLines(1).onClick(() => { this.currency = currencyInfo.code; });
              }, (currencyInfo: CurrencyInfo) => currencyInfo.code)
            }.width('100%').margin({ top: 6 })
            if (this.currencyHint().length > 0) {
              Text(this.currencyHint() + '（参考汇率，仅作换算提示）').fontSize(11)
                .fontColor($r('app.color.text_secondary')).width('100%').maxLines(2).textAlign(TextAlign.Start);
            }
            this.sectionTitle('周期')
            Row({ space: 8 }) {
              TextInput({ text: this.cycleCountText, placeholder: '1' }).type(InputType.Number).fontColor($r('app.color.text_primary')).backgroundColor($r('app.color.bg_card')).width(72).onChange((value: string) => { this.cycleCountText = value; })
              ForEach(['DAY','WEEK','MONTH','YEAR'], (u: string) => { Text(u === 'DAY' ? '天' : (u === 'WEEK' ? '周' : (u === 'MONTH' ? '月' : '年'))).fontSize(13).fontColor(this.cycleUnit === u ? $r('app.color.bg_card') : $r('app.color.text_primary')).backgroundColor(this.cycleUnit === u ? $r('app.color.accent') : $r('app.color.bg_card')).borderRadius(18).padding({ left: 12, right: 12, top: 8, bottom: 8 }).margin({ right: 6 }).maxLines(1).onClick(() => { this.cycleUnit = u as CycleUnit; }); }, (u: string) => u)
            }.width('100%').justifyContent(FlexAlign.Start)
            Row({ space: 8 }) {
              Text('季付').fontSize(13)
                .fontColor(this.cycleUnit === 'MONTH' && this.cycleCountText === '3' ? $r('app.color.bg_card') : $r('app.color.text_primary'))
                .backgroundColor(this.cycleUnit === 'MONTH' && this.cycleCountText === '3' ? $r('app.color.accent') : $r('app.color.bg_card'))
                .borderRadius(18).padding({ left: 12, right: 12, top: 8, bottom: 8 }).maxLines(1)
                .onClick(() => { this.cycleUnit = 'MONTH'; this.cycleCountText = '3'; })
              Text('半年付').fontSize(13)
                .fontColor(this.cycleUnit === 'MONTH' && this.cycleCountText === '6' ? $r('app.color.bg_card') : $r('app.color.text_primary'))
                .backgroundColor(this.cycleUnit === 'MONTH' && this.cycleCountText === '6' ? $r('app.color.accent') : $r('app.color.bg_card'))
                .borderRadius(18).padding({ left: 12, right: 12, top: 8, bottom: 8 }).maxLines(1)
                .onClick(() => { this.cycleUnit = 'MONTH'; this.cycleCountText = '6'; })
            }.width('100%').margin({ top: 8 }).justifyContent(FlexAlign.Start)
            this.sectionTitle('分类')
            Flex({ wrap: FlexWrap.Wrap, justifyContent: FlexAlign.Start, alignItems: ItemAlign.Start }) {
              ForEach(ALL_CATEGORIES, (c: string) => { Text(c).fontSize(13).fontColor(this.category === c ? $r('app.color.bg_card') : $r('app.color.text_primary')).backgroundColor(this.category === c ? $r('app.color.accent') : $r('app.color.bg_card')).borderRadius(18).padding({ left: 12, right: 12, top: 8, bottom: 8 }).margin({ right: 6, bottom: 6 }).maxLines(1).onClick(() => { this.category = c; }); }, (c: string) => c)
            }.width('100%')
            this.sectionTitle('付款方式')
            Flex({ wrap: FlexWrap.Wrap, justifyContent: FlexAlign.Start }) {
              ForEach(['微信','支付宝','银行卡','Google Play','余额抵扣','其他'], (pm: string) => { Text(pm).fontSize(13).fontColor(this.payMethod === pm ? $r('app.color.bg_card') : $r('app.color.text_primary')).backgroundColor(this.payMethod === pm ? $r('app.color.accent') : $r('app.color.bg_card')).borderRadius(18).padding({ left: 12, right: 12, top: 8, bottom: 8 }).margin({ right: 6, bottom: 6 }).maxLines(1).onClick(() => { this.payMethod = pm; }); }, (pm: string) => pm)
            }.width('100%')
            this.sectionTitle('扣款日期')
            Text(this.effectiveNextDate().toIsoString() + '  ▸')
              .fontSize(15).fontColor($r('app.color.text_primary')).maxLines(1).padding(14).width('100%').backgroundColor($r('app.color.bg_card')).borderRadius(10)
              .onClick(() => {
                this.dateDraft = this.effectiveNextDate().toEpochDay();
                this.datePickerOpen = true;
              })
            Column() {
              Row() {
                Text('自动续费').fontColor($r('app.color.text_primary')).layoutWeight(1).maxLines(1)
              Toggle({ type: ToggleType.Switch, isOn: this.autoRenew }).onChange((value: boolean) => { this.autoRenew = value; })
              }.width('100%')
              Text('到期自动记账并顺延下个周期（取消会员后记得关闭）').fontSize(12).fontColor($r('app.color.text_secondary')).width('100%')
            }.width('100%').padding({ top: 8, bottom: 8 })
            Row() {
              Text('开启扣款提醒').fontColor($r('app.color.text_primary')).layoutWeight(1).maxLines(1)
              Toggle({ type: ToggleType.Switch, isOn: this.remindEnabled }).onChange((value: boolean) => { this.remindEnabled = value; })
            }.width('100%').padding({ top: 8, bottom: 8 })
            Row({ space: 8 }) {
              Text('提前天数').fontColor($r('app.color.text_primary')).maxLines(1)
              TextInput({ text: this.remindDaysText, placeholder: '3' }).type(InputType.Number).fontColor($r('app.color.text_primary')).backgroundColor($r('app.color.bg_card')).width(72).onChange((value: string) => { this.remindDaysText = value; })
            }.width('100%').justifyContent(FlexAlign.Start)
            // 「同步账单到系统日历」放在「提前天数」下方、「备注」标题上方（2026-11-27 修正位置）
            Row() {
              Text('同步账单到系统日历').fontColor($r('app.color.text_primary')).layoutWeight(1).maxLines(1)
              Toggle({ type: ToggleType.Switch, isOn: this.syncToCalendar }).onChange((value: boolean) => { this.syncToCalendar = value; })
            }.width('100%').padding({ top: 10, bottom: 2 })
            Text('扣款日自动添加到系统日历，到期提醒').fontSize(12).fontColor($r('app.color.text_secondary')).width('100%')
            this.sectionTitle('备注')
            TextArea({ text: this.note, placeholder: '可选' }).fontColor($r('app.color.text_primary')).backgroundColor($r('app.color.bg_card')).height(90).onChange((value: string) => { this.note = value; })
          }
          .width('100%').constraintSize({ maxWidth: 1000 }).margin({ left: 'auto', right: 'auto' }).padding({ left: 16, right: 16, bottom: 280 })
        }.layoutWeight(1).clip(true)
      }
      if (this.iconPickerOpen) {
        Stack({ alignContent: Alignment.Center }) {
          Column({ space: 10 }) {
            Row() {
              Text('选择图标').fontSize(18).fontWeight(FontWeight.Bold).fontColor($r('app.color.text_primary')).layoutWeight(1)
              Text('关闭').fontColor($r('app.color.accent')).onClick(() => { this.iconPickerOpen = false; })
            }
            // 4 个 tab 等宽平分一行（真机 1280 宽时原来第 4 个「相册」会被裁掉）
            Row() {
              ForEach(['品牌图标', '设计图标', '文字图像', '相册'], (tab: string, index: number) => {
                Text(tab).fontSize(13).maxLines(1).textAlign(TextAlign.Center).layoutWeight(1)
                  .fontColor(this.iconTab === index ? $r('app.color.accent') : $r('app.color.text_secondary'))
                  .padding({ top: 8, bottom: 8 }).onClick(() => { this.iconTab = index; })
              }, (tab: string) => tab)
            }.width('100%')
            if (this.iconTab === 0) {
              TextInput({ text: this.iconSearch, placeholder: '搜索品牌' }).fontColor($r('app.color.text_primary')).placeholderColor($r('app.color.text_secondary')).backgroundColor($r('app.color.bg_page')).border({ width: 1, color: $r('app.color.bg_card') }).onChange((value: string) => { this.iconSearch = value; })
              // P1-1：分类单元（全部 / 各分类），点分类只看该分类的预设
              // 分类芯片：自动换行（原来横向滚动会把最后一个「购物」裁掉）
              Flex({ wrap: FlexWrap.Wrap }) {
                ForEach(['全部'].concat(PRESET_CATEGORIES), (category: string) => {
                  Text(category).fontSize(12).maxLines(1)
                    .fontColor(this.presetCategory === category ? $r('app.color.text_on_accent') : $r('app.color.text_primary'))
                    .backgroundColor(this.presetCategory === category ? $r('app.color.accent') : $r('app.color.bg_page'))
                    .padding({ left: 10, right: 10, top: 6, bottom: 6 }).borderRadius(14)
                    .margin({ right: 6, bottom: 6 })
                    .onClick(() => { this.presetCategory = category; })
                }, (category: string) => category)
              }.width('100%')
              Scroll() {
                Column() {
                  // 用 Flex 换行做 4 列等宽（Grid 在分类筛选后条目少时会被拉伸、图标散落到最下面）
                  Flex({ wrap: FlexWrap.Wrap, justifyContent: FlexAlign.Start }) {
                    ForEach(visiblePresets().filter((preset: PresetApp) => {
                      const hitCategory: boolean = this.presetCategory === '全部' || preset.category === this.presetCategory;
                      const keyword: string = this.iconSearch.trim().toLowerCase();
                      const hitKeyword: boolean = keyword.length === 0 || preset.name.toLowerCase().includes(keyword) || preset.category.toLowerCase().includes(keyword);
                      return hitCategory && hitKeyword;
                    }), (preset: PresetApp) => {
                      this.presetTile(preset)
                    }, (preset: PresetApp) => preset.key)
                  }.width('100%')
                if (this.iconSearch.trim().length > 0 && visiblePresets().filter((p: PresetApp) => p.name.toLowerCase().includes(this.iconSearch.trim().toLowerCase()) || p.category.toLowerCase().includes(this.iconSearch.trim().toLowerCase())).length === 0) {
                  Text(`+ 自定义“${this.iconSearch.trim()}”`).fontColor($r('app.color.accent')).padding(14).width('100%').backgroundColor($r('app.color.bg_page')).borderRadius(10).onClick(() => { this.name = this.iconSearch.trim(); this.presetKey = ''; this.iconValue = this.name.substring(0, 1).toUpperCase(); this.iconType = 'TEXT'; this.iconPickerOpen = false; })
                }
                }.width('100%')
              }.layoutWeight(1).align(Alignment.TopStart)
            } else if (this.iconTab === 1) {
                Flex({ wrap: FlexWrap.Wrap, justifyContent: FlexAlign.Start }) {
                ForEach(PRESET_EMOJIS, (emoji: string) => {
                  Text(emoji).fontSize(26).width(46).height(46).textAlign(TextAlign.Center).borderRadius(10)
                    .backgroundColor($r('app.color.bg_page')).margin({ right: 6, bottom: 6 })
                    .onClick(() => { this.iconValue = emoji; this.iconTextInput = emoji; this.presetKey = ''; this.iconType = 'TEXT'; this.iconPickerOpen = false; })
                }, (emoji: string) => emoji)
              }.width('100%')
            } else if (this.iconTab === 2) {
              Text(this.iconTextInput.length > 0 ? this.iconTextInput : this.name.substring(0, 1).toUpperCase()).fontSize(28).fontWeight(FontWeight.Bold).fontColor($r('app.color.text_on_accent')).width(72).height(72).textAlign(TextAlign.Center).borderRadius(18).backgroundColor(this.iconColor).alignSelf(ItemAlign.Center)
              TextInput({ text: this.iconTextInput, placeholder: '输入 1-2 个字符' }).maxLength(2).fontSize(15)
                .fontColor($r('app.color.text_primary')).placeholderColor($r('app.color.text_secondary'))
                .backgroundColor($r('app.color.bg_page')).border({ width: 1, color: $r('app.color.bg_card') })
                .width(200).height(42).textAlign(TextAlign.Center)
                .onChange((v: string) => { this.iconTextInput = v; this.iconValue = v; this.presetKey = ''; })
              Row() {
                ForEach(['#0F766E', '#4F46E5', '#DB2777', '#EA580C', '#2563EB', '#16A34A'], (color: string) => {
                  Text(' ').width(34).height(34).borderRadius(17).backgroundColor(color).margin({ right: 8 }).onClick(() => { this.iconColor = color; this.iconValue = this.iconTextInput.length > 0 ? this.iconTextInput : this.name.substring(0, 1).toUpperCase(); this.presetKey = ''; })
                }, (color: string) => color)
              }
              Button('使用此图标').fontColor($r('app.color.text_on_accent')).backgroundColor($r('app.color.accent')).onClick(() => { this.iconValue = this.iconTextInput.length > 0 ? this.iconTextInput : this.name.substring(0, 1).toUpperCase(); this.presetKey = ''; this.iconType = 'TEXT'; this.iconPickerOpen = false; })
            } else {
              // P1-2：自定义订阅 —— 从系统相册挑一张图做图标（不依赖设计资源）
              Column({ space: 12 }) {
                if (this.iconType === 'IMAGE' && this.iconValue.length > 0) {
                  Image(this.iconValue).width(96).height(96).borderRadius(22).objectFit(ImageFit.Cover)
                } else {
                  Text('相册').fontSize(15).fontColor($r('app.color.text_secondary'))
                }
                Text('从手机相册选一张图，自动裁成正方形显示；不选则用「首字 + 纯色底」兜底。').fontSize(12)
                  .fontColor($r('app.color.text_secondary')).maxLines(3).textAlign(TextAlign.Center)
                Button('从相册选择').fontColor($r('app.color.text_on_accent')).backgroundColor($r('app.color.accent')).onClick(() => { this.pickImageFromAlbum(); })
                if (this.iconType === 'IMAGE') {
                  Button('改用文字图标').fontColor($r('app.color.text_primary')).backgroundColor($r('app.color.bg_page'))
                    .onClick(() => { this.iconType = 'TEXT'; this.iconValue = this.name.substring(0, 1).toUpperCase(); this.iconPickerOpen = false; })
                }
              }.width('100%').alignItems(HorizontalAlign.Center).padding({ top: 20 })
            }
          }.width('100%').height('88%').padding(18).borderRadius(20)
            .enabled(!this.pickingImage)
            .backgroundColor($r('app.color.card_solid'))
            .clip(true)
            .border({ width: 0.8, color: $r('app.color.glass_stroke') })
            .shadow({ radius: 30, color: $r('app.color.glass_shadow'), offsetY: 10 })
        }.width('100%').height('100%').backgroundColor('#99000000').padding(14)
      }
    }
    .width('100%').height('100%').padding({ top: this.safeTop + 8, bottom: 36, left: 16, right: 16 })

    // 扣款日期弹窗：40% 黑蒙层 + 滚轮（避免和下方表单文字叠在一起发花）
    if (this.datePickerOpen) {
      Column() {
        Column({ space: 10 }) {
          Text('选择扣款日期').fontSize(16).fontWeight(FontWeight.Bold)
            .fontColor($r('app.color.text_primary')).maxLines(1)
          DatePicker({
            start: new Date(this.effectiveNextDate().year - 10, 0, 1),
            end: new Date(this.effectiveNextDate().year + 10, 11, 31),
            selected: new Date(LocalDateLite.fromEpochDay(this.dateDraft).year,
              LocalDateLite.fromEpochDay(this.dateDraft).month - 1,
              LocalDateLite.fromEpochDay(this.dateDraft).day)
          })
            .onChange((value: DatePickerResult) => {
              const y: number = value.year ?? LocalDateLite.fromEpochDay(this.dateDraft).year;
              const m: number = value.month ?? 0;
              const d: number = value.day ?? 1;
              this.dateDraft = new LocalDateLite(y, m + 1, d).toEpochDay();
            })
          Row({ space: 10 }) {
            Text('取消').fontSize(15).fontColor($r('app.color.text_secondary'))
              .layoutWeight(1).textAlign(TextAlign.Center).height(42).borderRadius(21)
              .backgroundColor($r('app.color.bg_page'))
              .onClick(() => { this.datePickerOpen = false; })
            Text('确定').fontSize(15).fontWeight(FontWeight.Medium).fontColor($r('app.color.text_on_accent'))
              .layoutWeight(1).textAlign(TextAlign.Center).height(42).borderRadius(21)
              .backgroundColor($r('app.color.accent'))
              .onClick(() => {
                this.nextBillingEpoch = this.dateDraft;
                this.dateChangedByUser = true;
                this.datePickerOpen = false;
              })
          }.width('100%')
        }
        .width('86%').constraintSize({ maxWidth: 520 }).padding(18)
        .backgroundColor($r('app.color.card_solid')).borderRadius(20)
      }
      .width('100%').height('100%')
      .justifyContent(FlexAlign.Center)
      .backgroundColor('#66000000')
    }
    }
    .width('100%').height('100%')
  }
}
