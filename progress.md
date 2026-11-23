# Subnook 鸿蒙移植 · 阶段进度

> 最后更新：2026-11-23 18:22
> 执行方式：DSH 主控 + Codex 编码

## 总览

| 阶段 | 内容 | 状态 | commit |
|---|---|---|---|
| 阶段 0 | 环境 + 空壳 | ✅ | - |
| 阶段 1 | 数据库 + 极简列表 | ✅ | bbf1454 |
| 阶段 2 | domain + 数据层 | ✅ | bbf1454 |
| 阶段 3 | 首页 + 编辑页（初版） | ✅ | e1a781b |
| 阶段 4 | 统计/日历/设置/备份（初版） | ✅ | c7e0227 |
| 阶段 5 | 通知/调度/卡片 | ✅ | 7e6bbd5 |
| 阶段 6 | 安全区 + 深色模式 | ✅ | 55c8ebb |
| 阶段 7 | 核心交互（付款/跳过/撤销） | ✅ | 116b624 |
| 阶段 8 | 统计真实数据 + 排序 | ✅ | 6026844 |
| 阶段 9 | 日历统计合并 | ✅ | e708eef |
| **P0-1** | 业务字典（6币种/5付款/11分类/26预设） | ✅ | f48cc18 |
| **P0-2** | 紫色渐变卡 + 胶囊导航 + 占比条 + 三指标 + 筛选 | ✅ | 693a223 |
| **P0-3** | 编辑页图标选择弹层 + 搜索自定义 + 续费副标题 | ✅ | 83c0349 |
| **P0-4** | 统计页修复历史账单日 bug | ✅ | 已提交 |
| **P1** | 系统日历同步 + 提醒批量管理 | 🔄 进行中 | - |

## P0 完成详情（18:05-18:20，15 分钟）

### 批次 1（18:05-18:09）业务字典

**新建：**
```
data/Currencies.ets    29 行   6 种货币 + formatAmount + currencyName
data/Presets.ets       39 行   26 个预设软件（品牌色 + 首字）
```

**修改：**
```
pages/EditPage.ets        174 行   分类11个/付款5种/币种6种
pages/SettingsPage.ets     84 行   显示币种
data/RatesManager.ets      53 行   补 TWD/SGD 汇率
```

**验证：**
```
✅ 6 种货币全对（含 JPY decimals:0）
✅ 26 个预设软件全对
✅ 11 分类（含「旅游/出行」斜杠）
✅ 5 付款方式
✅ 编译通过
```

### 批次 2（18:10-18:15）全局视觉 + 首页

**修改：**
```
pages/Index.ets                      117 行  首页结构+筛选+悬浮导航
components/SummaryHeader.ets         121 行  渐变卡+周期+币种+占比条+三指标
components/SubscriptionCard.ets       49 行  金额格式化+周期文字
resources/base/element/color.json     46 行  紫色强调色
```

**关键实现：**
```typescript
// 紫色渐变卡
.linearGradient({ angle: 135, colors: [['#A855F7', 0], ['#6366F1', 1]] })
.borderRadius(24).shadow({ radius: 20, color: '#4F46E5', offsetY: 8 })

// 底部胶囊导航
Stack({ alignContent: Alignment.Bottom })

// 三项指标
future30()      // Σ upcomingCost(today, today+29)
yearly()        // Σ periodCost(SUBS, YEAR) + Σ upcomingCost(INST, today, today+1年)
subscriptionsCount() / installmentCount()

// 彩色占比条
share(item)     // 占比百分比
ranked()        // 排序
color(item)     // 订阅颜色
```

**验证：**
```
✅ 紫色渐变卡（linearGradient）
✅ 胶囊导航（Stack 底部）
✅ CalendarPage 已删 + 路由已清
✅ 占比条 + 前3图例
✅ 三项指标
✅ 筛选标签（全部/自动/手动，ForEach）
⚠️ C5 简化：汇率时间显示「内置参考汇率」（RatesManager 没暴露 updatedAt）
```

### 批次 3（18:15-18:18）编辑页

**修改：**
```
pages/EditPage.ets  +67 行  图标选择弹层 + 26预设搜索 + 自定义 + 文字图标+6背景色
```

**验证：**
```
✅ D1 图标选择弹层
✅ D2 搜索无匹配 → 自定义名称
✅ D4 自动续费副标题
✅ G4/G6 已确认（主题实现，无旧项）
⚠️ 简化：预设图标未按分类分组（四列平铺）
```

### 批次 4（18:18-18:20）统计页修 bug

**修改：**
```
pages/StatsPage.ets  修正 predictedOn
```

**关键修复：**
```typescript
private predictedOn(date: LocalDateLite): SubscriptionItem[] {
  const epoch = date.toEpochDay();
  return this.activeSubs().filter((sub: SubscriptionItem) =>
    epoch >= sub.nextBillingDay &&                    // ← 新增：只算未来
    Billing.occurrences(sub, date, date).length > 0
  );
}
```

**验证：**
```
✅ F3-1 历史账单日 bug 修复
✅ F1 切月只联动 F2/F3/F4
✅ F5/F6/F7 符合要求
✅ 金额统一 formatAmount
```

## 额度消耗

| 时间 | 已用 | 说明 |
|---|---|---|
| 18:05 开工 | 19% | - |
| 18:20 P0 完成 | 待查 | 4 批 Codex 调用 |

## 待做（P1/P2）

```
P1：B8 毛玻璃 + D3 相册 + D5 系统日历 + G2/G3/G5 + G7 提醒批量管理
P2：年视图 + 分类点击跳转
```

## 已知简化项

| # | 项 | 原因 | 影响 |
|---|---|---|---|
| 1 | C5 汇率时间显示「内置参考汇率」 | RatesManager 未暴露 updatedAt | 看不到真实更新时间 |
| 2 | 预设图标未分类分组 | 四列平铺，数据顺序 | 视觉不够整齐 |
| 3 | 图标选择的设计图标 Tab | 暂显示「敬请期待」 | P1 补 |
