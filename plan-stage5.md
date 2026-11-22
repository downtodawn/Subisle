# 阶段 5 计划（系统服务：通知、后台调度、桌面卡片）

> 基线：c7e0227（阶段 4 完成）
> 开始：2026-11-23 03:03

## 目标

接系统能力：到期提醒、后台自动记账、桌面卡片。

## 原项目参考

| 原文件 | 行数 | 移植目标 |
|---|---|---|
| `notify/Notifier.kt` | - | `service/NotificationService.ets` |
| `notify/Scheduling.kt` | - | `service/Scheduler.ets` |
| `widget/SubnookWidget.kt` | 413 | `entryformability/` + `widget/pages/WidgetCard.ets` |
| `domain/RenewalProcessor.kt` | 183 | 已有，接入调用 |

## 优先级（重要：做不完按此顺序砍）

1. **NotificationService**（到期提醒，最核心）
2. **Scheduler + onForeground 补偿**（自动记账）
3. **桌面卡片**（最复杂，做不完就跳过）

## 技术要点

### 通知
```typescript
import { notificationManager } from '@kit.NotificationKit';
// 申请权限：ohos.permission.NOTIFICATION_CONTROLLER
// 发布通知：notificationManager.publish(...)
```

### 定时提醒（推荐用 reminderAgentManager，系统托管，App 被杀也能响）
```typescript
import { reminderAgentManager } from '@kit.BackgroundTasksKit';
// 需要权限：ohos.permission.PUBLISH_AGENT_REMINDER
```

### 后台调度
```typescript
import { workScheduler } from '@kit.BackgroundTasksKit';
// 建 WorkSchedulerExtensionAbility
// 每日检查到期订阅 → RenewalProcessor.runAll()
```

### 前台补偿（最可靠）
```
EntryAbility.onForeground() 里调 RenewalProcessor.runAll()
→ App 一打开就补记漏掉的账单
```

### 桌面卡片（FormExtension）
```
entry/src/main/ets/entryformability/EntryFormAbility.ets
entry/src/main/ets/widget/pages/WidgetCard.ets
entry/src/main/resources/base/profile/form_config.json
module.json5 加 extensionAbilities
```

## 必须改的配置

- `entry/src/main/module.json5`：加权限 + extensionAbilities（workScheduler、form）
- `entry/src/main/resources/base/profile/form_config.json`（卡片配置）

## 约束

- 不改 build-profile.json5
- 所有 Text 显式 fontColor
- 不用 any/unknown
- 注释中文
- 文档：鸿蒙权限声明格式要和 API 26 一致

## 验收

1. 编译通过
2. 通知能发（真机验证留给早上）
3. EntryAbility.onForeground 调了 RenewalProcessor
4. 卡片能编译（能显示留给早上）
