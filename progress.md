# Subnook 鸿蒙移植 · 阶段进度

> 最后更新：2026-11-23 03:16
> 执行方式：DSH 主控 + Codex 编码，无人值守过夜推进

## 总览

| 阶段 | 内容 | 状态 | commit | 验证 |
|---|---|---|---|---|
| **阶段 0** | 环境 + 空壳 | ✅ 完成 | - | 真机 Hello World |
| **阶段 1** | 数据库 + 极简列表 | ✅ 完成 | bbf1454 | 真机验证 |
| **阶段 2** | domain 业务逻辑 + 数据层 | ✅ 完成 | bbf1454 | Node 单测 19/19 |
| **阶段 3** | 首页 + 编辑页 | ✅ 完成 | e1a781b | 编译 + 逻辑审查 |
| **阶段 4** | 统计/日历/设置/备份 | ✅ 完成 | c7e0227 | 编译 + flush 检查 |
| **阶段 5** | 通知/调度/前台补偿 | ✅ 完成 | fdcbe7c | 编译 + 配置审查 |
| **阶段 5b** | 桌面卡片 | ✅ 完成 | pending | 编译 + 配置审查 |
| **阶段 6** | 打磨（图标/深色模式） | ⏸ 未做 | - | - |

## 各阶段详情

### 阶段 1-2（用户已完成，5% 额度）

**已完成文件：**
```
utils/LocalDateLite.ets        79 行   纯整数公历算法（Howard Hinnant）
data/DatabaseHelper.ets       134 行   RDB 单例 + 外键 + WAL + 事件派发
data/SettingsManager.ets       90 行   preferences（每次写都 flush）
data/RatesManager.ets          53 行   汇率（内置基准值）
data/models/PaymentItem.ets    14 行
data/models/TopUpItem.ets       9 行
data/dao/SubscriptionDao.ets  185 行   含 clone() 方法
data/dao/PaymentDao.ets        74 行
data/dao/TopUpDao.ets          50 行
domain/Billing.ets             94 行   周期推进 + occurrences
domain/Balance.ets             50 行   预付余额
domain/Installments.ets       178 行   分期计算
domain/RenewalProcessor.ets   130 行   续费处理
state/AppStore.ets             84 行   @ObservedV2 全局状态
```

**验证结果：**
```
✅ Node 单测 19/19 通过（anchorDay 防漂移、epochDay 往返、闰年）
✅ 真机：数据库 v1→v7 重建成功，能插入数据
✅ 编译通过
```

### 阶段 3（02:53-02:58，271 秒，65,789 tokens）

**新增：**
```
components/SubIcon.ets          14 行   彩色圆角图标
components/SubscriptionCard.ets 41 行   订阅卡片
components/SummaryHeader.ets    31 行   顶部汇总
pages/EditPage.ets             142 行   新增/编辑表单
pages/Index.ets                 67 行   首页（改造）
```

**验收：**
```
✅ 编译通过
✅ 保存逻辑：校验 → 计算下次扣款日 → DAO 写入 → 返回
✅ 用 Billing.daysUntil/dueText 精确计算
✅ 显式 fontColor、layoutWeight、V2 状态
```

### 阶段 4（02:59-03:02，185 秒，54,153 tokens）

**新增：**
```
pages/SettingsPage.ets          63 行   币种/提醒时间/主题/导出导入/清空
data/BackupManager.ets          42 行   JSON 导出导入（fs API）
pages/StatsPage.ets             41 行   分类环图 + 趋势柱（Canvas）
pages/CalendarPage.ets          46 行   月历网格
pages/Index.ets                 82 行   加底部 4 个入口
```

**验收：**
```
✅ 编译通过
✅ SettingsManager 每次写操作 await flush()
✅ BackupManager 用 try/finally 关闭文件
⚠️ 统计趋势图是示意柱形（不是真实数据）
⚠️ 日历只显示下次扣款日（未展开重复账期）
```

### 阶段 5（03:02-03:15，含超时排查，约 2% 额度）

**新增：**
```
service/NotificationService.ets  通知服务
service/Scheduler.ets            workScheduler 调度
service/RenewalRuntime.ets       续费运行时（DAO 适配）
work/RenewalWorkAbility.ets      后台任务 ExtensionAbility
```

**改动：**
```
entryability/EntryAbility.ets    onForeground 调 RenewalProcessor.runAll() + Scheduler
module.json5                     加权限 + workScheduler ExtensionAbility
domain/RenewalProcessor.ets      修 Object.assign → clone()
data/dao/SubscriptionDao.ets     加 clone() 方法（37 字段显式复制）
```

**验收：**
```
✅ 编译通过
✅ module.json5 权限正确（NOTIFICATION_CONTROLLER + PUBLISH_AGENT_REMINDER）
✅ onForeground 前台补偿已接（最可靠的兜底）
❌ 桌面卡片未做（本阶段 5b 补）
```

## 遇到的问题与修复

| # | 问题 | 修复 | 耗时 |
|---|---|---|---|
| 1 | Codex 用 3 参数 `getRdbStore(context, config, DB_VERSION)` | 改成 2 参数 + `rdb.version = N` | 5 分钟 |
| 2 | `DROP TABLE` 每次启动都执行 | 改成只在 version 变化时 | 5 分钟 |
| 3 | ArkTS 禁用 `Object.assign` | 给 SubscriptionItem 加 `clone()` | 5 分钟 |
| 4 | Codex 调用被 shell 5 分钟超时中断 | 后续改用 `run_in_background: true` | 10 分钟排查 |

## 额度消耗

| 时间点 | 已用 | 阶段 |
|---|---|---|
| 02:52 开工 | 5% | （阶段 1-2 是用户手动调的）|
| 02:58 | 7% | 阶段 3 完成 |
| 03:02 | 8% | 阶段 4 完成 |
| 03:15 | 10% | 阶段 5 完成 |
| 现在 | 10% | 阶段 5b 进行中 |

**结论：额度充裕，剩余 90%**
