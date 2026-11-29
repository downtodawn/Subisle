<div align="center">

<img src="docs/screenshots/icon.png" width="120" alt="Subisle icon" />

# Subisle

**HarmonyOS 订阅记账 App · 把你的周期性扣款管得明明白白**

[![Platform](https://img.shields.io/badge/platform-HarmonyOS%20%7C%20API%2026-3b82f6)](https://developer.huawei.com/consumer/cn/)
[![Language](https://img.shields.io/badge/language-ArkTS-7c3aed)](https://developer.huawei.com/consumer/cn/arkts)
[![License](https://img.shields.io/badge/license-MIT-22c55e)](LICENSE)
[![Release](https://img.shields.io/github/v/release/downtodawn/Subisle?color=7c3aed&label=release)](https://github.com/downtodawn/Subisle/releases/latest)

[功能](#功能) · [截图](#截图) · [技术栈](#技术栈) · [快速开始](#快速开始) · [项目结构](#项目结构)

</div>

---

## 这是什么

Subisle 是一款原生 HarmonyOS 订阅制记账应用：记录每一个周期性扣款（会员、云盘、软件订阅…），在扣款前提醒你，扣款后自动对账。

项目基于 Android 记账应用 **Subnook** 的产品思路与数据结构，用 **ArkTS / ArkUI** 从零重写，完整适配 HarmonyOS 的通知、系统日历与本地数据库。

## 功能

| 模块 | 能力 |
|---|---|
| 订阅管理 | 月/季/年/自定义周期，自动续费，分期付款，余额抵扣 |
| 到期提醒 | 首页按「今天 / 3 天内 / 本周」聚合；系统代理提醒（提前 N 天 + 最后一天） |
| 系统日历 | 写入**本应用专属日历**（`Subisle 订阅提醒`），与个人日程隔离，可一键清理过期提醒 |
| 统计 | 本月账单、已扣 / 待扣 / 月均摊薄、分类占比环形图、三色日历（绿=无消费 / 红=已扣 / 琥珀=待扣） |
| 多币种 | CNY · USD · JPY · HKD · SGD · TWD，内置参考汇率，支持在线更新 |
| 数据 | 本地 RDB 存储，导出 / 导入备份，回收站保留 30 天 |
| 外观 | 浅色 / 深色双主题，玻璃拟态卡片 + 悬浮玻璃岛 TabBar |

## 截图

<div align="center">

| 首页 | 统计 | 设置 |
|:---:|:---:|:---:|
| <img src="docs/screenshots/home.jpg" width="240" /> | <img src="docs/screenshots/stats.jpg" width="240" /> | <img src="docs/screenshots/set.jpg" width="240" /> |

</div>

## 技术栈

- **UI**：ArkUI 声明式开发，状态管理 V2（`@ComponentV2` / `@Local` / `@Param` / `@Monitor`）
- **存储**：`@ohos.data.relationalStore`（RDB）
- **系统能力**：`calendarManager`（专属日历读写）、`reminderAgentManager`（代理提醒）、`notificationManager`、`@ohos.net.http`
- **构建**：DevEco Studio + hvigor，HarmonyOS API 26（真机 SGT-AL50 实测）

## 快速开始

```bash
# 1. 用 DevEco Studio 打开本仓库，等待依赖同步完成
# 2. Project Structure → Signing Configs → 勾选自动签名
# 3. 编译（调试包）
hvigorw --mode module -p product=default -p buildMode=debug assembleHap --no-daemon

# 4. 安装到已连接的设备
hdc install -r entry/build/default/outputs/default/entry-default-signed.hap
```

> 发布包把 `buildMode=debug` 换成 `release`，体积更小、滚动更稳。

## 项目结构

```
Subisle/
├── AppScope/                    应用级配置与图标
├── entry/src/main/
│   ├── ets/
│   │   ├── pages/               Index · StatsPage · SettingsPage · EditPage
│   │   │                        PresetPickerPage · TrashPage · ReminderBatchPage
│   │   ├── components/          SummaryHeader · SubscriptionCard · GlassBackdrop · SubIcon
│   │   ├── domain/              Billing（周期推演）· Installments（分期）
│   │   ├── data/                dao/ · DatabaseHelper · Currencies · RatesManager · BackupManager
│   │   ├── service/             CalendarSyncService · NotificationService · Scheduler · BillSyncService
│   │   └── state/               AppStore（全局状态）
│   └── resources/               颜色 / 字符串 / 媒体资源（深浅两套）
├── docs/screenshots/            README 用截图
└── build-profile.json5          构建配置
```

## 已知限制

- 汇率接口依赖公网，离线时回退到内置参考汇率
- 系统日历与通知权限需用户手动授予
- 仅在 HarmonyOS 5 / API 26 真机验证，未覆盖低版本

## 致谢

产品思路与数据结构参考 Android 版 **Subnook**；本项目为 HarmonyOS 端的独立实现。

## License

[MIT](LICENSE)
