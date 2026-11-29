# Subisle（屿记）

> 一款为 **HarmonyOS** 从零移植的订阅制记账 App：把一个个"周期性扣款"记下来，提前提醒，到点对账。
> 项目基于 Android 记账应用 **Subnook** 的思路与数据结构，在 ArkTS / ArkUI 上重写。

![首页](docs/screenshots/home.jpg)

## 功能

- **订阅管理**：月付/季付/年付/自定义周期，自动续费、分期、余额抵扣
- **到期提醒**：首页按「今天／3 天内／本周」分组；系统代理提醒（提前 N 天 + 最后一天）
- **系统日历同步**：写入**本应用专属日历**（`Subisle 订阅提醒`），不污染个人日程；支持一键清理过期提醒
- **统计**：本月账单、已扣／待扣／月均摊薄、分类占比环形图、三色日历（绿=无消费 / 红=已扣 / 琥珀=待扣）
- **多币种**：CNY/USD/JPY/HKD/SGD/TWD，内置参考汇率，可在线更新
- **数据安全**：本地 RDB 存储，导出／导入备份文件，回收站（30 天）
- **外观**：浅色 / 深色双主题，玻璃拟态卡片 + 悬浮玻璃岛 TabBar

## 截图

| 首页 | 统计 | 设置 |
|---|---|---|
| ![首页](docs/screenshots/home.jpg) | ![统计](docs/screenshots/stats.jpg) | ![设置](docs/screenshots/set.jpg) |

## 技术栈

- **语言**：ArkTS（ArkUI 声明式，状态管理 V2：`@ComponentV2` / `@Local` / `@Param` / `@Monitor`）
- **存储**：`@ohos.data.relationalStore`（RDB）
- **系统能力**：`calendarManager`（专属日历读写）、`reminderAgentManager`（代理提醒）、`notificationManager`、`http`
- **构建**：DevEco Studio + hvigor，HarmonyOS API 26（真机 SGT-AL50 验证）

## 目录结构

```
entry/src/main/ets/
├── pages/         Index（首页）· StatsPage（统计）· SettingsPage · EditPage（新增/编辑）
│                 PresetPickerPage（添加订阅）· TrashPage · ReminderBatchPage
├── components/    SummaryHeader · SubscriptionCard · GlassBackdrop · SubIcon
├── domain/        Billing（周期推演）· Installments（分期）
├── data/          dao/（SubscriptionDao · PaymentDao · TopUpDao）· DatabaseHelper
│                 Currencies · RatesManager · SettingsManager · BackupManager
├── service/       CalendarSyncService · NotificationService · Scheduler · BillSyncService
└── state/         AppStore（全局状态）
```

## 本地构建

1. 用 **DevEco Studio** 打开本目录，等待依赖同步
2. 配置签名（`Project Structure → Signing Configs`，选自动签名）
3. 连接 HarmonyOS 真机或模拟器后运行：

```bash
# 调试包
hvigorw --mode module -p product=default -p buildMode=debug assembleHap --no-daemon

# 发布包（体积更小、帧率更稳）
hvigorw --mode module -p product=default -p buildMode=release assembleHap --no-daemon
```

4. 安装到手机：

```bash
hdc install -r entry/build/default/outputs/default/entry-default-signed.hap
```

> 应用包名为 `com.subnook.harmony`（沿用移植前的标识，避免历史数据迁移问题）。

## 已知限制

- 汇率接口依赖公网，离线时使用内置参考汇率
- 系统日历 / 通知权限需用户手动授予
- 仅在 HarmonyOS 5 / API 26 真机验证，未做低版本兼容

## License

MIT
