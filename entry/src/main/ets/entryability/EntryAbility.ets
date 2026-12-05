import { AbilityConstant, ConfigurationConstant, UIAbility, Want } from '@kit.AbilityKit';
import { window } from '@kit.ArkUI';
import { SettingsManager, ThemeMode } from '../data/SettingsManager';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { RenewalProcessor } from '../domain/RenewalProcessor';
import { DatabaseHelper } from '../data/DatabaseHelper';
import { SubscriptionDao } from '../data/dao/SubscriptionDao';
import { RenewalRuntime } from '../service/RenewalRuntime';
import { Scheduler } from '../service/Scheduler';

const DOMAIN = 0x0000;

export default class EntryAbility extends UIAbility {
  onCreate(want: Want, launchParam: AbilityConstant.LaunchParam): void {
    hilog.info(DOMAIN, 'testTag', '%{public}s', 'Ability onCreate');
    // 启动时应用用户上次选的主题（不然重启就丢了）
    this.applySavedTheme();
    // P1-3：清理「最近删除」里超过 30 天的记录
    SubscriptionDao.purgeExpired(this.context).catch((err: Error) => {
      hilog.error(DOMAIN, 'Subnook', '清理最近删除失败: %{public}s', err.message);
    });
  }

  onDestroy(): void {
    hilog.info(DOMAIN, 'testTag', '%{public}s', 'Ability onDestroy');
    // 进程随时可能被系统回收，销毁前把 WAL 落盘
    DatabaseHelper.checkpoint(this.context).catch((err: Error) => {
      hilog.error(DOMAIN, 'Subnook', 'WAL落盘失败(onDestroy): %{public}s', err.message);
    });
  }

  /** 读取已保存的主题并应用 */
  private async applySavedTheme(): Promise<void> {
    try {
      const manager = await SettingsManager.create(this.context);
      const settings = await manager.get();
      const mode: ThemeMode = settings.theme;
      if (mode === 'LIGHT') {
        this.context.getApplicationContext().setColorMode(ConfigurationConstant.ColorMode.COLOR_MODE_LIGHT);
      } else if (mode === 'DARK') {
        this.context.getApplicationContext().setColorMode(ConfigurationConstant.ColorMode.COLOR_MODE_DARK);
      } else {
        this.context.getApplicationContext().setColorMode(ConfigurationConstant.ColorMode.COLOR_MODE_NOT_SET);
      }
    } catch (e) {
      hilog.error(DOMAIN, 'Subnook', '应用主题失败');
    }
  }

  /** 窗口级沉浸式：全屏 + 纯透明系统栏 + 实测安全区高度写入 AppStorage */
  private async applyStatusBarStyle(win: window.Window): Promise<void> {
    try {
      await win.setWindowLayoutFullScreen(true);
      const manager = await SettingsManager.create(this.context);
      const settings = await manager.get();
      const dark: boolean = settings.theme === 'DARK';
      await win.setWindowSystemBarProperties({
        statusBarColor: '#00000000',
        navigationBarColor: '#00000000',
        statusBarContentColor: dark ? '#FFFFFF' : '#18181B',
        navigationBarContentColor: dark ? '#FFFFFF' : '#18181B'
      });
      // 安全区高度（vp）供页面内容避让；背景不参与
      const sys = win.getWindowAvoidArea(window.AvoidAreaType.TYPE_SYSTEM);
      const nav = win.getWindowAvoidArea(window.AvoidAreaType.TYPE_NAVIGATION_INDICATOR);
      AppStorage.setOrCreate<number>('topSafeHeight', sys.topRect.height);
      AppStorage.setOrCreate<number>('bottomSafeHeight', nav.bottomRect.height);
      win.on('avoidAreaChange', (data: window.AvoidAreaOptions) => {
        if (data.type === window.AvoidAreaType.TYPE_SYSTEM) {
          AppStorage.setOrCreate<number>('topSafeHeight', data.area.topRect.height);
        } else if (data.type === window.AvoidAreaType.TYPE_NAVIGATION_INDICATOR) {
          AppStorage.setOrCreate<number>('bottomSafeHeight', data.area.bottomRect.height);
        }
      });
    } catch (error) {
      hilog.error(DOMAIN, 'Subnook', '沉浸式设置失败');
    }
  }

  onWindowStageCreate(windowStage: window.WindowStage): void {
    // 全屏布局（沉浸式状态栏）
    const mainWindow = windowStage.getMainWindowSync();
    mainWindow.setWindowLayoutFullScreen(true);
    this.applyStatusBarStyle(mainWindow);
    // 输出日志
    hilog.info(DOMAIN, 'testTag', '%{public}s', 'Ability onWindowStageCreate');

    windowStage.loadContent('pages/Index', (err) => {
      if (err.code) {
        hilog.error(DOMAIN, 'testTag', 'Failed to load the content. Cause: %{public}s', JSON.stringify(err));
        return;
      }
      hilog.info(DOMAIN, 'testTag', 'Succeeded in loading the content.');
    });
  }

  onWindowStageDestroy(): void {
    // Main window is destroyed, release UI related resources
    hilog.info(DOMAIN, 'testTag', '%{public}s', 'Ability onWindowStageDestroy');
  }

  onForeground(): void {
    hilog.info(DOMAIN, 'testTag', '%{public}s', 'Ability onForeground');
    const context = this.context;
    const runtime = new RenewalRuntime(context);
    new RenewalProcessor(runtime, runtime).run().catch(() => {
      hilog.error(DOMAIN, 'Subnook', '前台续费补偿失败');
    });
    Scheduler.schedule(context).catch(() => {
      hilog.error(DOMAIN, 'Subnook', '系统任务登记失败');
    });
  }

  onBackground(): void {
    // Ability has back to background
    hilog.info(DOMAIN, 'testTag', '%{public}s', 'Ability onBackground');
    // 关键：退后台时把 WAL 落盘，否则强杀进程会丢用户刚录的数据（2026-11-24 事故）
    DatabaseHelper.checkpoint(this.context).catch((err: Error) => {
      hilog.error(DOMAIN, 'Subnook', 'WAL落盘失败(onBackground): %{public}s', err.message);
    });
  }
}
