# 阶段 4 计划（统计、日历、设置、备份）

> 基线：e1a781b（阶段 3 完成，编译通过）
> 开始：2026-11-23 02:59

## 目标

补齐四个功能页，让 App 从「能记账」变成「能看数据、能配置」。

## 原项目参考

| 原文件 | 行数 | 移植目标 |
|---|---|---|
| `ui/stats/StatsScreen.kt` | 489 | `pages/StatsPage.ets` |
| `ui/calendar/CalendarScreen.kt` | 289 | `pages/CalendarPage.ets` |
| `ui/settings/SettingsScreen.kt` | 351 | `pages/SettingsPage.ets` |
| `data/BackupManager.kt` | - | `data/BackupManager.ets` |

## 要建的文件

```
entry/src/main/ets/
├── pages/
│   ├── StatsPage.ets       统计：分类占比 + 月度趋势
│   ├── CalendarPage.ets    日历：月度账单视图
│   └── SettingsPage.ets    设置：币种、通知时间、主题、备份
└── data/
    └── BackupManager.ets   JSON 导出/导入

entry/src/main/ets/pages/Index.ets   改造：加底部 Tab（首页/统计/日历/设置）
```

## 优先级（时间不够时按此顺序砍）

1. **SettingsPage** —— 最简单，用户需要配置
2. **BackupManager** —— JSON 导出导入，防止数据丢失
3. **StatsPage** —— 分类占比 + 月度趋势（用 Canvas 手绘，不引第三方库）
4. **CalendarPage** —— 日历视图

## 约束（同阶段 3）

- 所有 Text 显式 `.fontColor()`
- Row 里伸缩用 `.layoutWeight(1)`
- 单行文本 `.maxLines(1)`
- 不用 any/unknown
- 不引第三方库
- V2 状态管理（@ComponentV2 + @Local + @Param）
- 注释中文
- 不改 build-profile.json5

## 简化策略（减少工作量）

- **统计**：只做「分类占比环形图 + 月度柱状图」，用 Canvas 手绘
- **日历**：只做「月视图 + 每天汇总金额」，不做点击详情
- **设置**：币种、通知时间、主题、清空数据、导出导入
- **备份**：JSON 文件读写，用 @ohos.file.fs

## 验收

1. 编译通过
2. 四个页面能进入、能返回
3. 设置能保存（重启后还在）
4. 备份能导出 JSON 文件
5. 底部 Tab 能切换

## 时间预算

- 03:00 派 Codex
- 03:40 收回，验证
- 04:10 修完
- 04:30 验收 + commit
