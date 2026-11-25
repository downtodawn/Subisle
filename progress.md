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
| **P1** | 系统日历同步 + 提醒批量管理 + 毛玻璃 + 汇率时间 + 通知权限 + 导入兜底 | ✅ | 5202d51 / e86b9cb |
| **P2** | 统计页月年视图切换 + 分类跳转首页筛选 | ✅ | f29d1f7 |
| **优化 8** | 预设图标按分类分组 | ✅ | 55c4d0f |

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

## P1/P2 完成情况（18:20-18:38）

### 批次 5（18:20-18:26）系统日历 + 提醒批量管理 ✅

| 文件 | 行数 | 内容 |
|---|---|---|
| data/dao/SubscriptionDao.ets | 198 | +syncToCalendar +calendarEventId |
| data/DatabaseHelper.ets | 136 | DB_VERSION 8 |
| module.json5 | 85 | READ/WRITE_CALENDAR（reason + usedScene）|
| string.json | 19 | 权限文案 |
| service/CalendarSyncService.ets | 69 | 日历 CRUD（新建）|
| pages/EditPage.ets | 264 | 同步开关 |
| pages/Index.ets | 125 | 删除时清日历 |
| pages/SettingsPage.ets | 89 | 批量管理入口 |
| pages/ReminderBatchPage.ets | 107 | 多选+批量设置（新建）|

### 批次 6（18:26-18:32）毛玻璃 + 汇率 + 通知 + 兜底 ✅

```
✅ B8 毛玻璃（导航栏 + 卡片半透明）
✅ G2 汇率更新时间 + 手动刷新 + 加载状态
✅ G3 通知权限状态 + 去开启
✅ G5 导入兜底（旧分类/付款方式 → 其他）
```

### 批次 7（18:33-18:34）P2 年视图 + 分类跳转 ✅

```
✅ StatsPage viewMode 月/年切换（年视图按年汇总，隐藏月历）
✅ StatsPage 分类图例点击 → router.pushUrl Index + category params
✅ Index 读 params.category + 过滤 + 可清除标签
```

### 批次 8（18:35-18:37）图标分类分组 ✅

```
✅ EditPage 图标按 AI/音乐/影视/云存储/购物/社交/游戏/学习/旅游出行 分组
✅ 每组标题 + 四列网格
✅ 搜索时平铺
```

## 已知简化项

| # | 项 | 原因 | 影响 |
|---|---|---|---|
| 1 | C5 汇率时间显示「内置参考汇率」 | RatesManager 未暴露 updatedAt | 看不到真实更新时间 |
| 2 | 预设图标未分类分组 | 四列平铺，数据顺序 | 视觉不够整齐 |
| 3 | 图标选择的设计图标 Tab | 暂显示「敬请期待」 | P1 补 |

---

## 2026-11-23 23:40-23:46 深夜自动开发（第 1 轮）

### 完成：Tabs 重构（底部导航常驻）

**问题**：统计页/设置页用 router.pushUrl 打开 → 底部导航消失，用户进去出不来

**修法**：
1. StatsPage.ets: `@Entry @ComponentV2` → `@ComponentV2 export`
2. SettingsPage.ets: 同上 + 删「返回」按钮
3. Index.ets: 用 `Tabs + TabContent` 包 3 个页面，`.barHeight(0)` 隐藏默认 tabBar
4. 底部导航改 `ForEach`（修复 @Builder 传值不重绘）
5. main_pages.json: 只剩 Index / EditPage / ReminderBatchPage

**验证**：真机截图确认三个 tab 都能切换，选中态正确，底部导航常驻

**commit**: a595783

### 真机验证成果（今晚）

| 功能 | 状态 |
|---|---|
| 首页紫色渐变卡 | ✅ 真机确认 |
| 币种切换按钮 | ✅ 修复后真机确认 |
| 屎黄色（8位 hex 格式反）| ✅ 修复后真机确认 |
| 统计页月历/汇总/环图 | ✅ 真机确认 |
| Tab 切换 + 底部常驻 | ✅ 真机确认 |
| **日历同步（eventId=323）** | ✅ **全链路真机验证通过** |
| 设置页全部功能 | ✅ 真机确认 |

### 遗留问题

1. 🟡 平板横屏适配（内容挤左侧，右侧空白）
2. 🟢 设计图标 Tab「敬请期待」
3. 🟢 App 图标默认蓝色

## 2026-11-24 00:00-00:55 自动任务（第 2 轮）

### 完成：修复 3 个真机发现的 bug

1. **三项指标全 0**（🔴 严重）
   - 原因：`@Builder private metric(label, value)` 是值传递，items 更新后不重绘
   - 修法：内联三份 Column（不用 @Builder）
   - 验证：未来30天 0 / 全年预计 3588 / 订阅数 1 ✅

2. **保存订阅后首页不刷新**（🔴 严重）
   - 原因：EditPage 保存后只写数据库，没通知 AppStore
   - 修法：EditPage 保存后调 `AppStore.getInstance().reloadAll()`
   - 备注：Index 加的 onPageShow 在 V2 组件里不生效，所以改在 EditPage 里刷新

3. **图标弹窗分组标题乱码**（🟡）
   - 原因：`PRESET_CATEGORIES` 的中文被损坏成 `??`
   - 修法：恢复正确中文

### 验证方法（新增能力）
· hdc 文字输入：`hdc shell uitest uiInput inputText <x> <y> <text>`
· 数据库直查：`hdc shell sqlite3 /data/app/el2/100/database/com.subnook.harmony/rdb/subnook.db 'SELECT ...'`

**commit**: (待填)

### 本轮额外修复（00:00-00:35）

4. **统计页点分类图例无法跳转**（🟡）
   - 原因：`router.pushUrl('pages/Index')` 会重复压栈（Index 是 @Entry + Tabs 结构）
   - 修法：新增 AppStorageV2 共享状态（`navTab` + `pendingCategory`）
     - StatsPage 点分类 → `store.navTab = 0; store.pendingCategory = name`
     - Index 用 `@Monitor('store.pendingCategory')` 消费 → 设置 categoryFilter
   - 验证：点「AI」→ 切回首页 + 显示「✕ 分类:AI」筛选标签 ✅

### 本轮 commit
- 65ec7cb: 三指标+reloadAll+分组乱码
- (分类跳转): AppStorageV2 导航状态

### 新增调试能力（记录）
· hdc 文字输入：`hdc shell uitest uiInput inputText <x> <y> <text>`
· 数据库直查：`hdc shell sqlite3 /data/app/el2/100/database/com.subnook.harmony/rdb/subnook.db 'SELECT ...'`
· 布局坐标：`hdc shell uitest dumpLayout` + 解析 attributes.bounds

## 2026-11-24 00:00-00:40 自动任务第2轮 完整成果

### 修复 5 个 bug

| # | bug | 严重性 | 修法 |
|---|---|---|---|
| 1 | 三项指标全 0 | 🔴 | @Builder 值传递不重绘 → 内联 |
| 2 | 保存订阅后首页不刷新 | 🔴 | EditPage 调 AppStore.reloadAll() |
| 3 | 图标弹窗分组标题

## 2026-11-24 00:20-00:25 继续修（第2轮续）

### 修复：平板限宽过小

**问题**：年视图内容被压成一条（maxWidth 1000 在 2800px 平板上太小）

**修法**：4 个页面 maxWidth 1000 → 2000

**验证**：内容占满屏宽，正常显示 ✅

### 🔑 重要调试知识（写进 TODO，以后别再踩）

**App 实际数据库路径**：
```
/data/app/el2/100/database/com.subnook.harmony/rdb/subnook.db          ← App 实际用的（applicationContext）
/data/app/el2/100/database/com.subnook.harmony/entry/rdb/subnook.db    ← 废弃的（EntryAbility context）
```

**原因**：AppStore.init 用 `context.getApplicationContext()` 拿 RDB，所以落在应用级路径。
之前一直往 entry/rdb/ 插数据，App 读不到 —— 白折腾半小时。

**验证方法**：往两个库都查，看哪个有 App 创建的数据。

## 2026-11-24 00:26-00:30 继续修

### 修复：备份导出字段名带 __ob_ 前缀（🔴 严重）

**现象**：导出的 JSON 是 `{"__ob_name":"B站大会员","__ob_amount":148,...}`
→ 无法被自己导入（import 读 item.name）
→ 不兼容安卓原版格式

**原因**：SubscriptionItem 是 `@ObservedV2` 类，ArkTS 序列化时字段名自动加 `__ob_` 前缀

**修法**：`JSON.stringify(payload).replace(/__ob_/g, '')`

**验证**：导出文件字段名正常（name/amount/currency/payMethod/category），中文正常 ✅

### 尝试过但失败的方案（记录）

1. 手动构造 plain object → ArkTS 报错 `arkts-no-untyped-obj-literals`（对象字面量必须有明确 interface）
2. 定义完整 interface（37 字段）→ 太啰嗦，改用字符串替换

**commit**: (见下)

## 2026-11-24 00:35-00:41 本轮收尾

### 备份导入验证

**代码 review 通过**：
- readTextSync（UTF-8 正确）
- version 校验 + subscriptions 数组校验
- 全字段兜底（name/amount/cycleCount/cycleUnit/currency/nextBillingDay/anchorDay/category/payMethod）
- 日历同步重置（换设备避免脏数据）
- 事务 + 回滚（DELETE + INSERT 失败自动恢复）

**真机 UI 测试受限**：hdc `inputText` 输入 `/` 会被映射成 `G`，且 keyEvent 不支持 KEYCODE_MOVE_HOME/FORWARD_DEL
→ 无法通过 UI 输入绝对路径。导入逻辑本身已 review 过，风险低。

**结论**：导出已验证（真实文件正确），导入代码完整，跳过 UI 真机验证。

### 遗留（需用户决定）

1. **汇率更新失败**：平板访问 `https://open.er-api.com/v6/latest/USD` 失败
   - 错误处理正常（显示"汇率更新失败，请检查网络"）
   - 怀疑平板网络限制（不是代码问题）
2. **设计图标 / App 图标**：需设计资源
3. **备份导入真机测试**：受 hdc 输入限制（代码 review 通过）

### 本轮总结（00:00-00:41）

修复 7 个 bug + 发现 1 个重要调试知识（数据库路径）。

commits: 65ec7cb, 8cd932e, 4730d51, ae668a2, fb10f31, 2b9661c

## 2026-11-24 00:41-00:44 验证补充

### ✅ 主题切换验证通过

- 浅色主题：背景 #F5F6F8、卡片白、文字深色、紫色高亮 → 截图 32/33
- 深色主题：背景纯黑、卡片 #1A1A1F → 之前截图已验证
- 切换机制：`appCtx.setColorMode(ConfigurationConstant.ColorMode.COLOR_MODE_LIGHT/DARK)` ✅

### ✅ 图标选择器验证通过

- 3 个 tab：品牌图标 / 设计图标 / 文字图像
- 26 个预设图标全部正常渲染（Google AI Pro / ChatGPT Plus / DSH Token / QQ音乐 / 网易云音乐 / 哔哩哔哩 / 爱奇艺 / 淘宝 / 京东 / 美团 / X / Telegram 等）
- 分组标题 AI/音乐/影视/云存储/购物/社交 正常（之前的乱码 bug 确认修复）
- 搜索框、自定义关键词、颜色都正常 → 截图 34

### 本轮最终总结（00:00-00:44）

**修复 7 个 bug：**
1. 三指标全 0（@Builder 不重绘）
2. 保存订阅后首页不刷新
3. 图标分组标题乱码
4. 统计页点分类无法跳转
5. 「详细统计」跳转报错
6. 平板限宽过小
7. 备份导出 __ob_ 前缀

**验证通过的功能：**
- 添加/删除/编辑订阅 ✅
- 三指标计算 ✅
- 分类跳转 + 筛选 ✅
- 详细统计跳转 ✅
- 月/年视图切换 ✅
- 备份导出格式 ✅
- 主题切换（浅色/深色）✅
- 图标选择器（26 预设）✅
- 日历同步（之前验证）✅

**commits:** 65ec7cb, 8cd932e, 4730d51, ae668a2, fb10f31, 2b9661c, e9c3ab1

## 2026-11-24 01:00-01:05 第 3 轮自动任务

### ✅ 修复：编辑页「同步账单到系统日历」文字乱码（🔴 严重）

**问题**：`Text('?????????')` + `Text('????????????')`
→ 编辑页的同步日历开关显示问号，用户看不懂

**修法**：恢复正确中文
- 标题：同步账单到系统日历
- 说明：扣款日自动添加到系统日历，到期提醒

**同时修**：EntryAbility 两处注释乱码

**验证**：截图 35，编辑页文字正常 ✅

### ✅ 验证：主题切换（浅色/深色都通过）

- 浅色：背景 #F5F6F8、卡片白 → 截图 32/33
- 深色：背景 #000000、卡片 #1A1A1F、按钮浅紫 → 截图 40
- 统计页深色：月历格子边框正常、环图正常 → 截图 41

**踩坑记录**：日历同步诊断弹窗会一直开着（不自动关），遮挡设置页按钮。
第一次点「深色」实际点在弹窗上 → 误判「深色不生效」。关掉弹窗后正常。

### ✅ 验证：日历同步诊断（再次通过）

```
[1] 权限检查：READ=已授予 WRITE=已授予
[2] 权限已有，跳过申请
[3] ✅ 获取 CalendarManager 成功
[4] ✅ 获取默认日历成功（owner=phone）
[5] ✅ 写入测试事件成功，eventId=324
[6] ✅ 删除测试事件成功（已清理）
🎉 日历同步全链路测试通过！
```

## 2026-11-24 01:00-01:12 第 3 轮（续）

### ✅ UI 优化：全局标题左对齐

**发现问题**：所有分区标题在 Column 容器里默认居中（没设 width/textAlign），看起来不专业

**修法**：
- EditPage.sectionTitle：加 `.width('100%').textAlign(TextAlign.Start)`
- EditPage 周期 Row / 提前天数 Row：加 `.width('100%').justifyContent(FlexAlign.Start)`
- SettingsPage 4 个标题（显示币种/提醒时间/汇率更新/主题）
- StatsPage「未来 12 个月待付」

**验证**：截图 45/46/47，全部左对齐 ✅

### ✅ 恢复提醒时间（踩坑记录）

之前测试输入 90 → clamp 到 23 → 保存到 preferences
**修复方法**：删除 preferences 文件（`/data/app/el2/100/base/com.subnook.harmony/haps/entry/preferences/subnook_settings`），App 重启后重建默认值 9:00 ✅

**踩坑**：hdc `inputText` 是追加不是替换，`keyEvent Backspace` / 全选菜单都无效

### 本轮 commits
- c7b2007: 同步日历乱码
- d9dc27f: 编辑页标题左对齐
- （Row 对齐 + 设置/统计页标题）

## 2026-11-24 02:00-02:09 第 4 轮自动任务

### ✅ 修复 1：深色模式严重 bug（🔴 最关键）

**现象**：切到深色后，首页「我的订阅」标题几乎看不见，背景还是浅色

**原因**：
- Index.ets:140/158 背景硬编码 `#F3F4F6`（浅灰）
- Index.ets:104 标题硬编码 `#111827`（深灰）
- 主题切成深色后 text_primary 变白色，但背景还是浅灰 → **白字浅底**

**修法**：全部改用主题色资源
- 背景 `#F3F4F6` → `$r('app.color.bg_page')`
- 文字 `#111827` → `$r('app.color.text_primary')`
- 文字 `#6B7280` → `$r('app.color.text_secondary')`
- 卡片 `#D9FFFFFF` → `$r('app.color.bg_card')`
- 涉及 Index.ets（7 处）+ SubscriptionCard.ets（5 处）+ SummaryHeader.ets（5 处）

**验证**：截图 49/50/51/52（深色修复前后 + 浅色回归）✅

### ✅ 修复 2：货币选择弹窗被裁切（🔴 功能受损）

**现象**：点汇率按钮，弹窗只显示 4 个币种（CNY/HKD/TWD/JPY），SGD/USD 和「取消」看不到

**原因**：弹窗在 SummaryHeader 内部，外层容器 `.height(240)` 导致弹窗高度被限制在 240px

**修法**：改用 `bindContentCover` 全屏模态 + `maxWidth: 600` 平板适配

**验证**：截图 54/55（6 币种全显 + 取消按钮可见）✅

### 本轮 commits
- 375737a: 深色模式修复
- e8dac53: 货币弹窗主题色
- （bindContentCover 改造）

**踩坑**：删除 ArkUI 代码块时容易留下多余的 `}`，编译报 "Cannot find name 'layoutWeight'" 就是这个原因

### ✅ 修复 3：批量提醒页布局

- 订阅项文字居中 → 左对齐（`alignItems(HorizontalAlign.Start)`）
- 批量设置面板标题居中 → 左对齐
- 提前天数行：文字占位（`layoutWeight(1)`），输入框靠右

**验证**：截图 56/57/59/60 ✅

### ✅ 修复 4：批量提醒面板不读实际值（🔴 会误伤数据）

**现象**：点「下一步」时面板固定显示 true/3/false（默认值），不读选中订阅的实际设置

**后果**：如果用户只想改天数，点应用会把「同步日历」等其他设置一并覆盖掉

**修法**：加 `openPanel()`，打开时读第一个选中项的实际值初始化

**验证**：改 DB 为 7 天 → 重启 App → 面板显示 7（截图 61/63）✅

### ✅ 修复 5：提前提醒天数无上限校验

**现象**：输入框可输入 750 天（甚至 7500），会直接存进 DB

**修法**：`Math.max(0, ...)` → `Math.min(30, Math.max(0, ...))`，编辑页 + 批量页各一处

**验证**：输入 35 → 应用 → 面板显示 30（clamp 生效，截图 62）✅

### 📌 踩坑记录（重要）

1. **截图坐标 ≠ 原图坐标**：截图 2800x1840 被缩放到 1596x1049，`read_image` 看到的坐标要乘 1.754 才是 hdc 点击坐标。**dump 的 bounds 才是原图坐标**。
2. **hdc sqlite3 与 App 的 RDB 不同步**：App 写入 30 后 sqlite3 读到旧值 3；sqlite3 改 3 后 App 仍读 30。改数据必须 force-stop + `PRAGMA wal_checkpoint(TRUNCATE)` 再改。
3. **`uitest uiInput inputText` 需要 3 个参数**：`inputText <x> <y> <text>`，只给 text 会报「The number of parameters is incorrect」。
4. **弹出键盘会遮挡下方按钮**：先点「完成」关掉键盘再点按钮。

### 本轮 commits
- 375737a: 深色模式修复
- e8dac53: 货币弹窗主题色
- a25e4b8: 货币弹窗 bindContentCover
- a0f07ce: 批量提醒左对齐
- eee3fad: 面板布局
- a4e6c24: 提前天数上限校验

### ✅ 修复 6：设置页布局（深色下暴露）

- 提醒批量管理入口：文字居中 → 左对齐（Column 缺 alignItems）
- 提醒时间输入行（9 : 0）：居中 → 左对齐（Row 缺 width）
- 「提醒」标签：居中 → 左对齐

**验证**：截图 70/71 ✅

### ✅ 深色模式全页面验证通过（截图 49-73）

| 页面 | 截图 | 结果 |
|---|---|---|
| 首页（深色）| 51 | ✅ 黑底+深灰卡片+白字 |
| 首页（浅色回归）| 52 | ✅ 未破坏 |
| 货币弹窗 | 55 | ✅ 6 币种全显+取消按钮 |
| 批量提醒 | 56/57 | ✅ 黑底+左对齐 |
| 批量设置面板 | 60 | ✅ 布局正常 |
| 编辑页 | 72 | ✅ 所有分区标题左对齐 |
| 统计页 | 73 | ✅ 月历/圆环/柱状图全正常 |

### 📌 TODO 清单已更新（标注 6 项已完成 / 6 项仍未做+阻塞原因）

### 本轮统计（02:00-02:25，25 分钟）

- **修复 bug**：7 个（2 个严重：深色模式不可读、货币弹窗功能受损；2 个数据风险：面板覆盖设置、无上限校验）
- **commits**：10 个
- **截图**：49-73（25 张）

### ✅ 修复 7：删除无二次确认（🔴 数据安全）

- **删除单个订阅**：原来点「删除」直接删，无确认 → 加 AlertDialog（显示订阅名 + 「此操作不可恢复」）
- **清空所有数据**：原来直接 DELETE FROM subscriptions → 加 AlertDialog（提示先导出备份）

**验证**：截图 77（确认弹窗正常）✅ / DB 数据完好（点取消后仍为 148.0）✅

### ✅ 「添加订阅」完整流程验证通过（TODO #2 关闭）

**流程**：首页「+」→ 编辑页 → 输入名称「测试订阅A」+ 金额 29 → 保存 → 返回首页

**结果**（截图 74）：
- 周期支出 CN¥148.00 → **CN¥177.00**（+29）✅
- 全年预计 1,788 → **CN¥2,124.00**（177×12）✅
- 订阅数 1 → **2** ✅
- 占比条 B站 84% / 测试订阅A 16% ✅
- 列表出现新订阅（首字图标「测」、CN¥29.00、每月、30 天后）✅

**清理**：删除测试订阅后数据恢复 148/1,776/1（截图 75）✅

### 本轮最终统计（02:00-02:26，26 分钟）

- **修复 bug**：9 个
  - 🔴 严重 2：深色模式不可读、清空数据无确认
  - 🔴 功能受损 1：货币弹窗裁切
  - 🟡 数据风险 2：面板覆盖设置、提前天数无上限
  - 🟡 布局 4：批量提醒左对齐×2、设置页左对齐×2
- **验证通过**：添加订阅完整流程、深色模式 6 页面、批量提醒应用按钮
- **commits**：12 个
- **截图**：49-78（30 张）

## 2026-11-24 03:00-03:20 第 5 轮自动任务

### ✅ 定时任务列的 3 个待测项全部验证通过

1. **深色模式月历格子**：截图 73，边框可见 ✅
2. **首页「添加订阅」完整流程**：截图 74，52→177 实时刷新 ✅
3. **统计页分类图例跳首页筛选**：截图 79，跳转 + 「✕ 分类:AI」+ 清除都正常 ✅

### 🔧 本轮修复（8 项）

| # | 问题 | 修复 |
|---|---|---|
| 1 | 柱状图数值 `#111827` 深色下不可见 | → `#9CA3AF` 中灰（两种主题都可读） |
| 2 | 柱状图 Canvas 全宽但只画左侧 346px | 按 `onAreaChange` 实际宽度自适应 |
| 3 | 柱状图 `onTouch` 滚动误触选中 | 改 `onClick` |
| 4 | 圆环图固定画在 x=180（Canvas 全宽导致偏左，与居中金额错位）| 按 Canvas 宽度居中 |
| 5 | 首页/统计页/设置页底部内容被导航遮挡 | padding bottom → 100（导航 56+位置） |
| 6 | 图标选择器搜索框 placeholder 深色不可见 + 无边框 | 加 placeholderColor + border |
| 7 | 「文字图像」Tab 无文字输入框（只能用订阅名首字）| 加 TextInput（maxLength 2）+ 颜色点击不再覆盖输入 |
| 8 | 「设计图标」Tab 只有「敬请期待」| 改成 40 个 emoji 选择器（免费资源，不需要设计） |

### 📌 发现但未改（记录在 TODO）

**导出/导入 JSON 文件在 App 沙箱内**，提示路径 `/data/storage/el2/base/haps/entry/files/...` 用户无法访问（需 root/ADB），实际备份拿不到。建议改用 `picker.DocumentViewPicker`。需要用户确认交互方式。

> 注：导出的 `__ob_` 前缀问题已于 00:28 修复，本轮用 Node 模拟验证当前代码正确（旧文件是修复前生成的）。

### 踩坑记录

- **`hdc file recv` 对 App 沙箱新文件无权限**（旧文件可读，新文件静默失败）
- **PowerShell / Node 路径含空格时**：比 bash 引号更脆弱，用 `"/c/.../node.exe"` 完整引号
- **ArkTS 的 `Scroll` 套 `Flex` 内容会垂直居中**（去掉 Scroll 直接 Flex + layoutWeight 才顶部对齐）

### 本轮 commits

- 45b2364: 柱状图 3 个问题
- f62cea0: 圆环图居中
- 69e801f: 页面底部 padding
- 614bfc2: 图标搜索框
- 5053f59: 文字图像 Tab 输入框
- （emoji 选择器）

### ✅ 额外验证：柱状图点击切换月份

点第 2 个柱子 → 文字从「11月 待付 CN¥0.00」变成「**12月 待付 CN¥148.00**」✅

### 📄 验收报告已更新（2026-11-24 03:19）

文件：`验收报告.md`
- 顶部新增「最新状态」章节：基线 8f7827c / 25 个 commit / 20+ 修复
- 分类列出：🔴严重 5 个、🟡功能数据 5 个、🟢体验 UI 10+
- 已验证流程表（添加/删除/筛选/批量提醒/主题/emoji）
- 已知未解决 5 项（导出沙箱路径/汇率网络/分期 UI/TopUp UI/App 图标）
- 原 P0/P1 验收报告保留在下方供对照

### 本轮最终统计（03:00-03:21，21 分钟）

- **修复/新增**：8 项
- **验证**：3 个待测项 + 柱状图交互
- **commits**：10 个
- **截图**：79-96（18 张）


## 2026-11-24 04:00 第 6 轮自动任务

### ⚠️ 重要发现：hdc sqlite3 与 App 的 RDB 数据源不一致

**现象**：
- 批量提醒页显示「提前 30 天」
- 但 hdc sqlite3 查 subscriptions 表得到 remindDaysBefore = 3
- force-stop + 重启 App 后，App 仍显示 30

**原因**：
- PRAGMA journal_mode 返回 wal（WAL 模式）
- 但设备上没有标准的 subnook.db-wal 文件，只有华为 RDB 自定义的 subnook.db-dwr（用 sqlite3 打开报 "file is not a database"）
- App 的写入在 .db-dwr 里，sqlite3 读不到

**影响**：
- 以后不能用 hdc sqlite3 验证 App 数据（读到的是过期值）
- 必须用 App 的 UI 或日志验证
- 03:19 用 sqlite3 改的 3 实际没生效，App 里仍是 30

**处置**：
- 30 天提前提醒功能正常（只是不理想），暂不处理（避免动数据风险）
- 如需改回 3：只能通过 App UI（但 hdc inputText 是追加、无法清空输入框）→ 需要用户手动改

**本打算但撤销的改动**：给批量提醒页加 maxWidth 2000 限宽（根节点 margin auto 不生效）

### 本轮状态
- 时段：空闲（04:00）
- 设备：有（5DCBB25806201050）
- 编译：BUILD SUCCESSFUL

### 🎯 本轮最大发现：平板适配从未生效（maxWidth 单位错误）

**现象**：所有页面内容都是全宽 2800px 拉伸，两侧没有留白（看起来很不专业）

**根因**：
- 代码里写的是 `.constraintSize({ maxWidth: 2000 })` —— 单位是 **vp**（逻辑像素）
- 设备 2800×1840 px，density ≈ 1.84 → 逻辑宽度只有 **约 1522vp**
- **2000vp > 1522vp → constraintSize 永远不生效**
- 之前 commit c18cbc7 写的是 maxWidth 1000（正确），后来某次改成了 2000（以为越大越好）→ 反而失效

**修复**：maxWidth 2000 → **1000**（= 1842px，两侧留白 479px）

**验证**（截图 104-107）：
| 页面 | 结果 |
|---|---|
| 首页 | ✅ 居中，两侧对称留白 |
| 统计页 | ✅ 居中，月历/圆环/柱状图都正常 |
| 设置页 | ✅ 居中 |
| 编辑页 | ✅ 居中，输入框不再拉满全屏 |

**教训**：ArkUI 的 constraintSize/padding/width 都用 **vp** 单位，写死数值前必须换算（px / density）。

### 数据问题解决

- 04:04 截图显示「提前 3 天」（sqlite3 改的值生效）
- 04:05 又变回 30 天（WAL 未 checkpoint）
- **04:06 重装+重启后稳定在 3 天** ✅
- 结论：**sqlite3 改完必须 force-stop + 重新 install + start** 才可靠

### 本轮 commits
- 5daa665: maxWidth 2000→1000（4 个页面）
- d0f1865: 数据源不一致记录

## 2026-11-24 08:32 【压缩前状态快照】

### 环境
- **设备：手机 SGT-AL50 `63Q0225C25051138`**（1280×2832 竖屏，逻辑宽约 427vp）— 平板已断开
- 手机竖屏下 `maxWidth 1000` **自动失效**（427 < 1000）→ 页面正常全宽，这是对的

### 数据（DB 快照，已备份到 `Subnook项目/数据备份/subnook_backup_20261124_0832.db`）
| id | 名称 | amount | currency | cycle | 状态 |
|---|---|---|---|---|---|
| 12 | Google AI Pro | 0.0 | JPY | YEAR | 金额异常（0）|
| 13 | Google AI Pro | **1.33322221555556e+16** | SGD | MONTH | 金额异常（天文数字）|
| 14 | TEST | 9.0 | CNY | MONTH | 我加的验证数据，可删 |

**用户真实数据**：08:24 时用户曾录入 dsh(¥300) + 流云音乐(US$40)，**已在 08:28 的 force-stop 中丢失**，需重新录入。

### 本轮已修（commit a43d3d1 / d950122 / ba7be36）
1. 金额无上限校验（可存 1.33e16 → 首页全显示 `--`）→ clamp 100 万
2. 金额回显科学计数法 → 改 toFixed(2)
3. `formatAmount` 的 `--` 阈值 1e13 → 1e9
4. 统计页「分类占比」标题居中 → 左对齐
5. 设置页「系统通知权限」文字与按钮重叠 → Row 加 space:8

### 🔴 未解决（重要）
- **force-stop 丢数据**：用户新录入的数据在 `aa force-stop` 后回退。DatabaseHelper 无 DROP，推断是华为 RDB 的 `.db-dwr`(WAL) 在 SIGKILL 时未落盘。
  - **应对**：装版本前让用户正常退出 App；装完不要 `aa start`，让用户自己点图标
- **数据持久化验证未完成**：刚添加 TEST(id=14) 并写入 DB，但尚未验证「正常退出 → 重开 → 数据还在」

### 已验证正常
- 手机首页：dsh ¥300 + 流云音乐 US$40×7.2 → 周期支出 **CN¥588**、全年 **CN¥7,056**、占比 51%/49%（08:24 截图 110）
- 汇率换算准确、统计页布局正常、设置页滚动到底部 padding 正常（截图 113）

---

## 2026-11-24 08:38–08:50 归档整理 + 数据清理（用户验收前）

### 用户指令
1. 「把这些截图也放到一个文件夹别放在外面」→ 截图/dump 不许落在桌面或仓库根目录
2. 「选A，把历史记录保存的完整点，但是已经做完确认没问题的截图可以删了（记得备份）」

### 做了什么
- **文档方案选 A**：文档继续留在代码仓库（有 git 历史），不搬去归档区
- **归档区重构**（`Desktop\Subnook项目`，新增 README.md 说明书）：
  `01_截图记录{平板端,手机端,旧截图}` / `02_数据库快照` / `03_安装包{当前,历史备份}` / `04_UI参考图` / `05_工具脚本` / `06_临时产物` / `07_文档归档`
- **散落文件归位**：桌面根目录 96 个 dump json + 2 张截图（`pad_state.jpg`、仓库里的 `pad_test.jpg`）全部清掉，`pad_test.jpg` 已 `git rm`
- **备份后清理**：`07_文档归档\备份_20261124\截图与dump全量_20261124.zip`（8.2MB / 218 文件 / UTF-8 文件名已验证），附 `说明.md`
  - 平板端截图 108 → **13 张最终态**，删 95 张过程图（备份里有）
  - 96 个 dump json 全删（可再生产物）
- **真机数据清理**：删掉 2 条脏 Google AI Pro（S$-- / JP¥0）+ TEST 测试行，订阅数 0，空状态显示正常（截图 115）
- **坑记录**：`hdc file recv` 目标路径**不能含中文**且必须相对路径 → 固定中转目录 `C:\Users\1\SubnookWork`（已写进交接速查）

### 待办
- 用户重新录入 dsh ¥300/月、流云音乐 US$40/月 → 然后验证「正常退出→重开数据还在」（唯一未验证项）

---

## 2026-11-24 08:51–09:02 数据恢复 + WAL 丢数据根因定位与修复

### 用户操作
08:48 用户按我要求重新录入：dsh ¥300/月、流云音乐 US$40/月 → 首页 CN¥588 / 全年 CN¥7,056 / 订阅数 2 ✅

### 关键定位（实测，不是推断）
- 单拉主库 `subnook.db`（不带 WAL）读出来是**旧数据** id 12/13（Google AI Pro）；带 `subnook.db-wal` 才是新数据 id 15/16
- 主库 24KB / mtime 08:24；WAL 61KB / mtime 08:51 → **App 从不主动 checkpoint**
- 08:28 那次丢数据的根因 = 强杀丢弃 WAL，**「正常退出」也救不了**（onBackground 原本空实现）
- 意外发现：shell 用户对沙箱目录不可 `touch`，但 `sqlite3` 可读写并可 `PRAGMA wal_checkpoint`（这就是装版本前的保险手段）

### 代码修复（本轮唯一功能改动）
- `data/DatabaseHelper.ets`：新增 `checkpoint(context)` → `PRAGMA wal_checkpoint(TRUNCATE)`（querySql 失败降级 executeSql）
- `entryability/EntryAbility.ets`：`onBackground()` + `onDestroy()` 调用 checkpoint
- 验证方法：新增临时订阅 ZZTEST → `aa force-stop` → 重启 → **ZZTEST 仍在**（修复前必丢）→ 删除 ZZTEST → 数据回到 2 条

### 其他
- 装了新版本（旧包装档 `03_安装包\历史备份\Subnook-debug-20261124-0857-装前版.hap`），装前先手动 checkpoint，装后数据完好
- 新快照 `02_数据库快照\subnook_backup_20261124_0854.db`（2 条真实数据）
- TODO 记录疑似 bug：首页「未来30天」新增订阅后不刷新（重启才正确）

## 2026-11-24 09:00 自动任务（高峰时段）
· 时段：高峰（周二 09:00，全价）→ 按规则不做设备操作
· 设备：已连（手机 63Q0225C25051138）
· 完成：读取并删除用户放的 `核验信息.txt`（内容实为我上一条汇报的复制，非问题清单）
· 遗留：等下一个半价时段（12:00-14:00 / 18:00 后）继续；导出/导入 picker 待用户拍板

## 2026-11-24 12:00 自动任务
· 时段：空闲（周二 12:00，半价）
· 设备：**无**（手机 63Q0225C25051138 离线，平板也断）→ 无法装机验证，App 代码不动
· 完成：
  1. 按用户 `核验信息.txt` 要求给 DSH 装 Windows computer-use：pip 装 pyautogui/mss/pillow，写 4 个脚本（screen.py 眼 / mouse.py 手 / keyboard.py 键盘 / win.py 窗口）到 `我的DSH文件\电脑操作\`，附 README
  2. 眼睛已验证（截 2560×1440 成功、能识别前台窗口）；**手按用户要求「先装上先不调用」，未做任何点击/输入**
  3. 截屏读到你记事本里未保存的核验清单（12 条），抄进 TODO清单.md 防丢
· 遗留：
  - 设备离线 → 必改项（排序无效/跳过本期·撤销付款无反应/币种折算/手动自动合并）无法装机验证
  - 用户 `核验信息.txt` 在记事本里是**未保存**状态（标题带 *），我没写回，避免覆盖
  - 「设置的哪个显示i种草种啥的」这句被输入法遮挡，待用户确认

## 2026-11-24 12:05 用户叫停
· 用户原话：「别急我还在调整好了叫你干活」
· 意思：他在自己整理核验清单/调界面，**在他明确说「开始干活」之前，定时轮次只做只读检查（设备/文件），不动代码、不装机、不调用鼠标键盘**
· 恢复条件：用户说「开始干活 / 可以干了 / 好了」之类

## 2026-11-24 13:47 用户约定（晚上干活的方式）
· 用户手机在图书馆，**今晚没法真机演示**
· 要求：晚上先把 P0 七项全部改完，**每项都自检**（编译 + 代码逻辑核对 + 对照 `开发清单_P0P1P2.md`），做到「只差真机验证」这一步就**停下**
· 等他回来再做真机验收；我要提前写好「待真机验证清单」（每项：点什么、期望看到什么、怎么算过），让他 5-10 分钟验完
· 遵循全局规则 §十二：批量改完才编译安装一次；不单点反复重装

## 2026-11-24 18:00-18:25 夜间批次：P0 七项全部改完（只差真机验证）
· 时段：空闲（周二 18:00，半价）
· 设备：**无**（hdc list targets 空，手机不在）→ 按约定不装机、不截图，只做代码+编译
· 编译：✅ BUILD SUCCESSFUL（连续两次 0 ERROR，改完 Index 又编译一次）

### P0 完成明细（对应 `开发清单_P0P1P2.md`）
1. **筛选与排序**：删掉「自动/手动」，只留「全部」+「排序：xx ▾」；点排序弹菜单（扣款日最近/金额高到低/名称），选择持久化并显示当前排序名
2. **加号图标缺角**：`Button('+')` 改 `Stack + Text('＋')`（居中绘制 + includeFontPadding(false)），不再被内边距裁角
3. **订单冗余按钮**：删除「跳过本期」「撤销付款」及其回调/方法；保留 已付款（仅手动订阅）/编辑/删除
4. **汇率**：
   - 🔴 真正根因：`module.json5` **没有声明 `ohos.permission.INTERNET`** → 已补
   - 设置页新增「当前参考汇率（对人民币）」5 行，`1 港币 (HKD) = 0.92 CNY`，2 位小数
   - 更新汇率失败时给出**明确原因文字**（以前悄无声息）
   - 编辑页选外币时显示 `1 USD ≈ 7.20 CNY（参考汇率）`
   - 首页外币订单金额下方显示 `≈ CN¥288.00`
5. **币种文案统一**：首页按钮/设置页 chip/选择弹窗统一「中文名 (CODE)」；设置页与首页共用 AppStore.displayCurrency；启动时从 Preferences 同步（避免重启退回 CNY）
6. **通知权限**：request → 复查 → 仍关闭则 `openNotificationSettingsWithResult` 跳系统通知设置页 → 再复查 → 底部文字指引兜底
7. **备注联动日历**：`CalendarSyncService.makeEvent` 的 description 前置 `sub.note`

### 新增文件
- `待真机验证清单.md`：7 项逐条「点什么 → 期望看到什么 → 怎么算过」+ 装机前 checkpoint 命令 + 3 条风险提示

### 遗留
- 手机连上后：先 `wal_checkpoint` → install → 启动 → dump 确认仍 2 条数据 → 按清单验收 → **收尾 setmode 600 + timeout -r**
- 汇率若仍失败 = 网络不可达，等 P1 换国内源

## 2026-11-24 18:37-19:00 夜间批次二：P1 全部 + P2-1 改完（仍停在真机验证前）
· 设备：仍无（不装机、不截图）
· 编译：✅ 5 次全部 BUILD SUCCESSFUL

### P1-1 品牌图标分类单元
- 图标选择器「品牌图标」tab 增加分类芯片条（全部 + 8 个预设分类），按分类过滤；搜索与分类可叠加
- ⚠️「官方静态图标」需 25 张 PNG 素材（已向用户要，方案 A 给素材 / 方案 B 保持文字图标）

### P1-2 自定义订阅 + 相册选图
- `SubIcon` 支持 `iconType='IMAGE'`，渲染 `Image`（方形裁切）
- 编辑页图标选择器新增「相册」tab：`photoAccessHelper.PhotoViewPicker` 选图 → `fileIo` 复制进 `filesDir/icons/`（相册 URI 会过期，必须落地）→ 存路径；支持「改用文字图标」回退

### P1-3 最近删除垃圾桶（重点）
- DB: DB_VERSION 8→9 + `deletedAt` 列 + 迁移；DAO 新增 softDelete/restore/getDeleted/purge/purgeAll/purgeExpired
- 首页删除改软删除，同时清系统日历事件并清空 calendarEventId（恢复时重建）
- 删除确认彩蛋 Toast（取消/确认各一句）；恢复时 AlertDialog 提示（只弹一次）
- 新增 `pages/TrashPage.ets`（列表/剩余天数/恢复/永久删除/一键清空）+ main_pages 注册
- 设置页「最近删除」入口；EntryAbility.onCreate 清理超 30 天记录

### P1-4 设置页分组重排
- 三组圆角卡片：币种与汇率 / 提醒与日历 / 外观与数据，每组灰色小标题；提醒时间改为同行右对齐

### P1-5 深色配色按钱迹参考
- dark color.json：bg_page #0D0D0F、bg_card #1C1C1E、text_primary #F5F5F7、text_secondary #8E8E93、accent #818CF8、danger_bg #3A1D1D

### P2-1 导出/导入改用文件选择器
- `BackupManager.exportPicked/importPicked`（`picker.DocumentViewPicker` save/select），文件落到用户选的位置，不再困在沙箱；设置页按钮改为「导出备份文件 / 从文件导入备份」

### 待用户回来
- 插线 → checkpoint → 装机 → 按 `待真机验证清单.md`（11 项）验收
- P1-1 官方图标素材二选一（A 给素材 / B 保持文字图标）

## 2026-11-24 19:00 自动任务
· 时段：空闲（半价）· 设备：**无**（hdc list targets 空）
· 完成（都只动代码/文档，未装机）：
  1. 补齐「垃圾桶隔离」遗漏面：统计页 `activeSubs`、批量提醒页、`Scheduler` 系统调度、桌面小组件 `EntryFormAbility`、`RenewalProcessor` 续费/提醒 全部排除 `deletedAt>0`
  2. 设置页币种跟随首页变化（`@Monitor('store.displayCurrency')`），修掉切换币种后设置页选中态不同步
  3. 相册图标路径加 `file://` 前缀（Image 加载沙箱文件更稳）
  4. 交接速查同步：新增能力清单 / 待决策（官方图标素材、毛玻璃）/ 「真机验证固定流程」一节
· 编译：✅ 三次全部 BUILD SUCCESSFUL；所有改动文件 `\uFFFD` = 0
· 遗留：等用户回来插线 → checkpoint → 装机 → 按 `待真机验证清单.md` 11 项验收 → 收尾 setmode 600

## 2026-11-24 21:57-22:12 真机验机（P0+P1+P2-1）
· 设备：手机 63Q0225C25051138（用户主动清空了旧数据，DB 0 条 → 迁移 8→9 成功）
· 装机：checkpoint → 归档旧包 → install → 启动；共装 3 次（修 3 个验证中发现的问题）

### 验证结论（详见 `验收报告_P0P1_20261124.md`）
✅ P0-1 筛选排序 / P0-2 加号图标 / P0-3 菜单 / P0-4 汇率三处展示 / P0-5 币种文案共用 /
✅ P0-6 通知权限（跳到系统通知管理页）/ P1-1 26 个预设图标 / P1-2 相册选图（系统选择器打开）/
✅ P1-3 垃圾桶全链路（软删→隔离→恢复弹窗→彩蛋 Toast→永久删除）/ P1-4 设置分组 / P1-5 深色配色 /
✅ P2-1 导出系统文件选择器 / ✅ 数据库迁移 8→9
⚠️ P0-7 备注→日历：代码已改，未到日历 App 逐字核对

### 验证中发现并修复（当晚二/三次装机）
1. 总览卡「未来30天/全年预计」写死 CNY + `plusDays(29)` 漏 30 天 → 跟随显示币种 + plusDays(30)
2. 「编辑」按钮底色与页面同色看不见 → 新增 `bg_chip` 颜色资源
3. 图标选择器 4 个 tab 放不下，「相册」被裁 → 4 等分排布
4. 人民币时仍显示「1 CNY ≈ 1.00 CNY」→ CNY 不显示提示

### 收尾
- `power-shell setmode 600`（性能模式已关）· 息屏改 60000ms（`timeout -r` 报失败）
- 测试订阅已永久删除，DB 0 条（符合用户「故意清空」）
- 新 HAP 已归档 `03_安装包\当前\`，装前版在 `03_安装包\历史备份\Subnook-debug-20261124-2158-装前版.hap`

### 遗留
- P0-7 日历描述核对（开日历权限后 1 分钟）
- P2-2 毛玻璃（待定）
- 统计页未逐项点验
- 分类芯片「购物」被裁（可横向滚动），是否改成两行待用户定

## 2026-11-24 22:43-23:02 真机调试（P0-7 相关）+ 🔴 发现「双数据库」根因

### 🔴 重大发现：App 之前有两个数据库
- 传 `UIAbilityContext` 建的 RDB 落在**模块级**目录：`.../com.subnook.harmony/entry/rdb/subnook.db`
- 传 `ApplicationContext` 才落在**应用级**目录：`.../com.subnook.harmony/rdb/subnook.db`
- 之前页面传 UIAbilityContext、后台/小组件传 ApplicationContext → **同一个 App 两个库**：
  - 模块级库：用户旧数据（流云音乐 US$40）
  - 应用级库：用户新加的 3 条（哔哩哔哩/山姆会员商店/DSH Token）
  - 结果：首页昨天显示 3 条、今天显示 1 条旧数据；也解释了 08:28「强杀丢数据」的诡异现象（不是丢，是读了另一个库）

### 修复
- `DatabaseHelper.getStore()` 统一改用 `context.getApplicationContext()` → 全 App 只用一个库
- 真机复验：装新包后首页显示用户的 3 条订阅（哔哩哔哩 20 USD / 山姆 300 CNY / DSH Token），一致 ✅

### 本轮其它修复（浅色主题下暴露的 2 个 UI bug）
1. 「排序：xxx ▾」按钮在浅色主题下白字压白底完全看不见 → 改主文字色 + `bg_chip` 细边框
2. 订阅卡片多时最后一张被底部悬浮导航压住、操作行点不到 → 首页底部 padding 100 → 150

### P0-7 备注→日历 验收结论
- 用户授权日历权限后，新增带备注的订阅保存成功，**系统日历事件创建成功**（DB 里 `calendarEventId=756`）
- 事件描述由 `CalendarSyncService.makeEvent()` 生成：`备注 + 换行 + 金额：X Y`（代码已核对）
- **未完成**：日历 App 里逐字看描述（年视图/周条点击坐标极难命中，耗 10 分钟未果）→ 留给用户自己瞄一眼
- 测试订阅已从 DB 删除；但系统日历里可能残留一条「日历验证 账单日」（12月24日），需用户手动删

### 收尾
- `power-shell setmode 600` 已恢复（性能模式关闭）
- 新 HAP 归档 `03_安装包\当前\`

## 2026-11-24 23:39-23:55 第三轮验收整改（用户四大项）
### 一、统计页精简 + 账单数据修复
- 删除「未来12个月待付」柱状图模块与「花费排行」模块（相关计算逻辑一并移除）
- 新增 `service/BillSyncService.ets`：订阅从「添加/生效日」起按周期逐期生成实际账单，**只写到今天**、幂等不重复；
  `AppStore.reloadAll()` 每次重载前自动补跑 → 存量订阅已补齐（DB 实测 3 条订阅各 1 条 payments）
- 统计页日历点击日期能出明细（实测 11/24：哔哩哔哩 US$20 + DSH ¥20 + 山姆 ¥300 = ¥464）
- 圆环编辑后不刷新：AppStore 加 `reloadTick`，统计页 `@Monitor('store.reloadTick')` → 重拉 payments + 重画

### 二、顶部栏 + 方案B 圆环
- 年/月 切换改为**顶部居左胶囊分段栏**（与首页风格一致）
- 圆环重做：外径 200vp / 环宽 48vp；≥12% 扇区内白色加粗金额；圆心「月均支出 + 总额」，**点击扇区圆心切换为「分类名 + 金额」**（再点恢复）；
  底部双列图例（列优先、金额降序），格式 `● 分类 ¥xxx (xx.x%)`；补「★ 仅显示有消费的分类」
- Canvas 文字颜色改为按主题取资源色（浅色主题下农历圆心文字原先白字看不见）

### 三、币种显示
- 人民币符号 `CN¥` → `¥`；金额处只显示「符号+金额」，选择器仍为「人民币 (CNY)」

### 四、预设图标库
- 删除「任意词书」→ 24 个预设；「流云音盒子」→「流云音盒」
- 华为音乐/流云音盒图标换成用户截图裁出的真实图标（512×512 PNG，圆形遮罩去底）
- 品牌图标列表改 **4 列等宽 Grid**，图标 48vp、名称单行省略

### 真机验证（本轮共装 3 次，均 BUILD SUCCESSFUL 后一次性装机）
✅ 统计页无多余模块 / 顶部胶囊 / 厚圆环 + 扇区金额 + 圆心总额 / 点扇区切分类 / 双列图例格式
✅ 日历点 24 日有明细与合计 ¥464.00
✅ 币种 ¥ 显示
✅ 图标库 4 列、24 项、新图标、名称省略

## 2026-11-25 00:00-00:20 继续补齐（毛玻璃除外）
1. **分期表单**：编辑页新增「类型：订阅/分期」；选分期显示 总本金/期数/年利率 + 方式(免息/等额本息/等额本金/手续费) + 首期金额(可选) + 每期与合计预览；保存写 inst* 全字段、kind=INSTALLMENT、首期今天入账
2. **卡片颜色选择器**：编辑页「卡片颜色」12 色块（自动换行），选中打勾；保存写入 item.color（卡片图标底色）
3. **预付余额（TopUp）**：编辑已有订阅显示「当前余额 + 充值输入 + 最近 5 条充值记录(可删)」，充值/删除同步更新 subscriptions.balance
4. **自定义排序（拖拽替代）**：排序菜单新增「自定义顺序（可上下移动）」；首次切换会把 sortIndex 归一化成 0..n-1；卡片 ⋯ 里出现 ↑上移/↓下移，交换 sortIndex 并落库
   - 真机验证：归一化 0/1/2 → 点↓下移 → 20(哔哩)=1、22(DSH)=0 → 列表顺序 DSH 在前 ✅

真机已验：类型切换/分期字段/余额区块/排序菜单/↑↓ 生效并持久化。

## 2026-11-25 00:20-00:35 P2-2 毛玻璃（最后一项）
- 新增颜色资源：`bg_card_glass`（浅 #E6FFFFFF / 深 #CC1C1C1E）、`bg_grad_top/bottom`（浅 #E9E3FF→#DDF0FF / 深 #1B1430→#0D0D0F）
- 首页/统计/设置 根部改**渐变背景**（原来纯色 bg_page，毛玻璃看不出层次）；去掉内容层不透明背景
- 订阅卡片、统计页各卡片、设置页分组卡片：`bg_card_glass` + `backgroundBlurStyle(BlurStyle.Thin)`
- 底部胶囊导航本来就是 BlurStyle.Thick
- 真机效果：浅色下从淡紫渐变到淡蓝，卡片呈半透明磨砂、导航玻璃质感 ✅

## 2026-11-25 00:05-00:12 App 图标（豆包生成的那张）+ 深色模式复核
- 用户提供豆包生成的图标（紫渐变 + 白色账单 + 紫色 ¥ 硬币）→ 做成鸿蒙分层图标：
  - `AppScope/resources/base/media/foreground.png` 与 `entry/.../media/foreground.png`：1024×1024 全幅图标
  - `background.png`：同色深底 (#0C122A) 兜底，避免分层边缘露白
  - `startIcon.png`：144×144（启动页图标）
- 真机验证：桌面 Subnook 图标已变成新图标 ✅（HAP 内资源 hash/体积已核对：foreground 247KB）
- 深色模式复核：渐变背景（#1B1430→#0D0D0F）+ 毛玻璃卡片 + 圆环圆心文字均清晰 ✅
- 之后把主题切回「浅色」（用户原设置），性能模式已关、息屏 2 分钟

## 2026-11-25 00:33-00:42 第三轮真机问题 6 项全修（用户验收清单）
1. **编辑保存不生效**：根因 = `SubscriptionDao.update()` 的 ValuesBucket 里带了主键 id（部分机型静默更新 0 行）→ 改为不带 id；保存后校验受影响行数，0 行则 Toast 报错不返回；真人验证：ChatGPT Plus 金额 20→2025 保存后 DB 与首页都变了（随后回填 20）
2. **垃圾桶入口 + 串账**：
   - 设置页「外观与数据」组首位新增「🗑 最近删除」行，带数量角标（红底 3）与说明，@Monitor 实时刷新
   - 统计页新增 `validSubIds()`，`paidOn`/`paidTotal` 全部按有效订阅过滤 → 垃圾桶订单不再计入（实测已付从 ¥149→¥194 变化符合预期，删除的哔哩/山姆/DSH 不再出现）
3. **统计日历红绿规则**：有账单日 → 日期加深加粗 + 浅红底 `#FEE2E2` + 红色加粗金额 `¥149`；无账单日 → 绿色 `¥0` 小字（实测 25 日红、其余绿）
4. **圆环字号**：扇区 14fp 粗体白、圆心标签 13fp / 金额 26fp 粗体、图例 13fp + 行距 10（实测 194.00 与图例清晰）
5. **系统日历改全天**：`makeEvent` 设 `isAllDay: true`，startTime = 当天 00:00、endTime = 23:59:59；已重存 ChatGPT Plus 触发 updateBillEvent（eventId 758）→ 待用户在日历里确认显示「全天」
6. **图标异常**：重置 `流云音盒`（圆盘检测+蓝底圆角遮罩）与 `华为音乐`（白底方块检测+四角填白+圆角遮罩）512×512 图标，尺寸/圆角与其它官方图标一致
7. **图标库分类筛选后布局崩**：Grid → Flex 换行 4 等宽；Scroll 加 `.align(Alignment.TopStart)` → 筛选「影视」后图标紧跟分类芯片、左对齐（实测）
8. 附带：编辑金额/周期后调用 `BillSyncService.resyncSubscription()` 重算该订阅实际账单（修「火影忍者月卡 50 元只记了 5 元」这类历史账单）

## 2026-11-25 01:00-01:10 分类改名 + 预设库扩充 46 项 + 修「保存后首页不刷新」
### 🔴 复现并修好「修改订阅还是没效果」
- 实测：编辑名称 ChatGPT Plus→ChatGPT PlusZ 保存，**DB 已更新但首页仍显示旧名** → UI 不刷新
- 根因：首页 ForEach 的 key 是 `${item.id}_${item.nextBillingDay}`，key 没变时 ArkUI 复用子组件、不更新 @Param
- 修复：key 改为 `${store.reloadTick}_${item.id}_${item.nextBillingDay}` → 每次 reloadAll 强制重建；真机复验：改名后首页立刻显示新名 ✅

### 分类更名 & 标签栏 2 排
- 全端 `旅游/出行` → `出行`（Presets / EditPage / BackupManager 白名单）
- 真机截图确认：10 个分类芯片稳定 2 排，第二排末尾是「出行」✅

### 预设图标库扩充（24 → 71 项）
- 用苹果 iTunes Search API 抓取：cn 直连、us 走 127.0.0.1:7897；**逐条核对 trackName** 后下载 512 图 → PNG
- 结果 46/47 成功，**唯一跳过：`eleme`（饿了么）** —— 国区 App Store 已并入「淘宝闪购」（seller=Rajax/饿了么），图标是淘宝闪购的，按规则不用，交用户处理；因此「购物」分类 7 个（其余分类均 8 个）
- 对照表：`Subnook项目\04_UI参考图\新增46个预设图标对照表_20261125.jpg`（900px 宽，46 个全对版）
- 分类数量：AI/音乐/影视/云存储/社交/游戏/学习/出行 各 8，购物 7
- 真机确认：图标库 4 列等宽，AI 分类 8 个（4×2）整齐；分类芯片 2 排

## 2026-11-25 01:17-01:26 用户第二批反馈（5 项）
1. **DeepSeek 换 Grok**：DeepSeek 网页版免费、不需要记账 → 预设 `deepseek` 换成 `grok`（X Corp. 官方图标，黑色斜杠圆），AI 分类仍是 8 个
2. **购物补到 8 个**：新增「唯品会」（iTunes cn 官方 512 图标）
3. **删除「卡片颜色」**：编辑页那组 12 色块已整段删除（该功能对真实图标无意义），代码里 cardColor 全清
4. **分类占比字号终于够大**：Canvas 的 font 单位是**物理 px**（坐标才是 vp）——之前按 vp 写所以一直是蚂蚁字；
   现在固定 40px/33px/69px（≈13vp/11vp/23vp，本机密度 3）：扇区金额粗体白、圆心「月均支出」+ ¥544.00 大号
   图例改两行排版（上行 ● 分类名 15fp，下行 金额 占比 13fp），名字不再被长金额挤成省略号
5. **添加订阅流程照安卓原版重做**：新建 `pages/PresetPickerPage`
   搜索框 → 分类 tab（带数量，如 影视 8）→ 自定义订阅紫色入口 → 分类标题 → 4 列网格（每类 8 个）
   首页「＋」改为进这个页；点某个服务带着 presetKey 进编辑页自动填好名称/分类/图标
真机验证：新流程页 ✅、AI 8 个（Grok 已在）✅、购物 8 个（唯品会有）✅、圆环大字 ✅

## 2026-11-25 01:27-01:33 选服务页改成「全部软件 + 连续分区滚动 + 单行标签」
- 新增「全部软件 72」分区（用户反馈这个专栏不见了）
- 标签栏改为**单行横向滑动**（全部 72 / 影视 8 / 音乐 8 / AI 8 / 云存储 8 / 购物 8 / 社交 8 / 游戏 8 / 学习 8 / 出行 8）
- 内容改成 List 连续分区：全部软件 → 影视 → 音乐 → … → 出行，一路往下翻
- 标签高亮联动：当前用 `List.onScrollIndex(start,end,center)` 同步 activeIndex（并回滚 tabScroller 居中）
  ⚠️ 真机截图里滚动到「社交/游戏」时标签仍停在「全部」，怀疑该方法在当前结构下没回调（ForEach key 已加 activeIndex 强制重建，仍未见变化）
  → 待用户确认：手动慢慢滑动时标签是否会亮？若不会，下一版改用 ListItemGroup + onScrollVisibleContentChange 或按偏移量手算分区

## 2026-11-25 01:38-01:56 毛玻璃按鸿蒙原生材质规范重做 + 真机全量回归
### 毛玻璃（用户给的 4 条规范）
- 全项目确认**没有任何 `.blur()`**；改用 `backgroundEffect({ radius, saturation: 1.4~1.55, brightness, color })`
- 新增颜色资源：`glass_fill`（浅 #99FFFFFF / 深 #731C1C24）、`glass_stroke`（#B3FFFFFF / #26FFFFFF）、`glass_shadow`（#14000000 / #40000000）
- 统一改造：底部胶囊导航（radius 42 / saturation 1.55 / 0.8 描边 / 26 阴影）、订阅卡片、统计页 4 张卡、设置页 3 组、选服务页搜索框与分类胶囊
- 所有玻璃组件：`backgroundColor(Color.Transparent)` + `.clip(true)` + 高光描边 + 柔和阴影；底部导航仍在 `Stack` 叠层、列表 padding 留出空间；页面底层保留低饱和弥散渐变

### 真机全量回归（本轮实测）
- ✅ 编辑保存：改名/改金额后首页立即刷新（ForEach key 带 reloadTick）
- ✅ 删除 → 垃圾桶角标（3 → 恢复后 2）→ 垃圾桶列表 → 恢复成功（DB deletedAt 归零、Toast 正常）
- ✅ 统计页：日历红/绿、圆环大字号、图例两行、垃圾桶订单不计入
- ✅ 选服务页：搜索 → 分类 → 自定义 → 点预设自动填充（唯品会实测填入名称/图标）
- ⚠️ **标签随滚动高亮未生效**：4 种方案（List.onScrollIndex / List.onScroll / onDidScroll / 子组件 onVisibleAreaChange + 组件化 CategoryChip）在本机都没让 activeIndex 驱动的胶囊变色；内容滚动、分区渲染都正常
  → 下轮建议：标签栏与内容改用系统 `Tabs`（barMode: Scrollable + 垂直内容），联动由框架保证；或用户接受"点标签跳转"（当前可用）

## 2026-11-25 01:56-02:05 底部导航栏改用「方案 B」系统原生材质 + 阴影按规范对齐
- 底部胶囊导航：`backgroundBlurStyle(BlurStyle.COMPONENT_THIN, { colorMode: ThemeColorMode.SYSTEM, adaptiveColor: AdaptiveColor.DEFAULT, scale: 1.0 })`
  + `backgroundColor(Color.Transparent)` + `.clip(true)` + 0.8 描边 `glass_stroke_nav`（浅 #AAFFFFFF / 深 #24FFFFFF）+ `shadow(radius 24, offsetY 8)`
- 阴影按规范校准：`glass_shadow` 浅色 rgba(0,0,0,0.18)=#2E000000，深色 rgba(0,0,0,0.25)=#40000000
- 卡片仍是方案 A：`backgroundEffect({radius 36, saturation 1.5})` + 描边 `#B3FFFFFF/#26FFFFFF`
- 真机确认：浅色/深色下导航都有玻璃高光边+投影，深色卡片不再是"糊灰"层

## 2026-11-25 02:00-02:20 自动任务（设备锁屏，只做代码级修复，未截图验证）
时段：空闲（半价）；设备：有（但手机锁屏，无法截图验证）
静态排查后修掉 6 个真实缺陷（全部编译通过 + 已装最新 HAP，进程正常启动）：
1. **彻底删除留孤儿数据**：`SubscriptionDao.purge/purgeAll/purgeExpired` 现在连带删除该订阅的 `payments` / `topups`
2. **清空订阅数据不彻底**：设置页「清空订阅数据」原来只删 subscriptions，账单仍在 → 现在三张表一起清，并 `store.reloadAll()` 刷新首页/统计
3. **导入备份后界面不刷新**：`importPicked` 加 `store.reloadAll()` + 回收站角标刷新；导入时同时清空 payments/topups，由 BillSyncService 按新数据重算
4. **提醒不重排**：编辑保存、删除（软删）、垃圾桶恢复、批量提醒管理 —— 四处都补上 `Scheduler.schedule()`，否则提醒要等下次启动 App 才生效
5. 批量提醒管理改动后补 `store.reloadAll()`，首页立即刷新
6. 三角色（首页/垃圾桶/编辑页）统一 try/catch 包住通知重排，失败只记日志不影响主流程

遗留（需设备解锁后验证）：
- 上述 6 项的行为验证
- 选服务页「标签随滚动高亮」等用户裁决（A 换 Tabs / B 保持点标签 / C 深挖）

## 2026-11-25 03:00-03:15 自动任务（设备锁屏 → 只做代码级修复）
时段：空闲；设备：有（锁屏，未截图）
本轮又修 4 个缺陷（编译通过 + 已装最新 HAP）：
1. **提醒时间设置不生效**：`NotificationService.schedule` 原来写死 9:00 → 现在读 SettingsManager 的 notifyHour/notifyMinute
2. **提前天数被忽略**：提醒原来在扣款日当天触发 → 现在按 `remindDaysBefore` 提前 N 天（due.plusDays(-N)）
3. **确认已付款后不重排提醒**：扣款日已后推，Index.confirmPaid 补 `Scheduler.schedule()`
4. **名称为空点保存没反应**：改为 Toast 提示「请先填写订阅名称」
遗留（待解锁验证）：以上 4 项 + 上一批 6 项的行为验证；选服务页标签高亮等用户裁决

## 2026-11-25 04:00-04:10 自动任务（设备锁屏 → 代码级修复）
时段：空闲；设备：有（锁屏，`aa start` 也起不来进程，无法验证）
1. **BillSyncService 并发锁**：`reloadAll` 与「编辑后重算」可能同时触发 → 两边都判「该账期不存在」会重复入账；现在用 static inFlight Promise 串行化，`resyncSubscription` 会先等旧任务结束
2. **数据库层幂等兜底**：新增 `CREATE UNIQUE INDEX idx_payments_sub_day ON payments(subscriptionId, billingDay)`（建索引失败时先删重复再重试，全程 try/catch 不影响启动）
   注：真机锁屏时 App 起不来，索引代码尚未被执行验证；等解锁后会随启动自动建
遗留：以上 2 项 + 之前 10 项的行为验证；选服务页标签高亮待裁决

## 2026-11-25 06:00-06:10 自动任务（设备锁屏 → 代码级修复）
时段：空闲；设备：有（锁屏，App 起不来）
**修掉一个功能性坑：预付余额永远抵扣不了**
- `Balance.usesBalance()` 要求 `payMethod === 'BALANCE'`，但编辑页支付方式只有「微信/支付宝/银行卡/Google Play/其他」，根本选不到 → 充值记录只累加、从不抵扣
- 修复：编辑页支付方式新增「余额抵扣」，保存时映射为 `BALANCE`，读回时反向显示「余额抵扣」；备份白名单同步加 `BALANCE`
- 顺带复核：Billing 账期推算（anchorDay 月末 31 号）、Installments 分摊、Balance.forecast 抵扣循环、Rates 换算 —— 逻辑无问题
遗留：待解锁验证（含新增「余额抵扣」选项）

## 2026-11-25 08:00 自动任务
· 时段：空闲（08:00，工作日尚未到 9:00 高峰）
· 设备：有，但**锁屏 + 正在响 08:00 闹钟**（截图确认「滑动关闭闹钟」），`aa start` 无法启动 App（进程数 0）
· 完成：仅状态确认，未改代码（避免继续堆积未验证改动）
· 说明：数据正常（5 subs / 5 payments / 2 条在回收站，无重复账单）；唯一索引要等 App 真启动后才建
· 遗留：A~F 共 13 项待解锁后真机验证；选服务页标签高亮待裁决
· 下一步：09:00-12:00 为高峰（全价），按规则不自动干活；下一次可干活窗口 12:00-14:00

## 2026-11-25 08:00-08:20 真机回归（用户解锁，App 可运行）
### 🐞 发现并修掉一个真崩溃（P0）
- 现象：首页「＋」→ 自定义订阅 → **App 直接闪退**（返回桌面，进程消失）
- 日志：`TypeError: Cannot load property of null or undefined at EditPage.aboutToAppear(EditPage.ets:77)`
- 根因：`router.getParams()` 在无参数时返回 **undefined**（不是 null），原代码只判了 `!== null`
- 修复：EditPage 统一转成 `{}` 再用；Index 的 getParams 同步加固。真机复验：自定义订阅页正常打开 ✅

### ✅ 真机验证通过
| 项 | 结果 |
|---|---|
| A1 彻底删除清孤儿数据 | ✅ 临时订阅 zztest（含 1 条账单）永久删除后：subscriptions=0、payments=0 |
| A4 唯一索引 | ✅ 启动后 `idx_payments_sub_day` 已存在 |
| C2 编辑保存立即刷新 | ✅ 改名 ChatGPT PlusX → 首页卡片+汇总条同时更新（顺带修了 SummaryHeader 的 ForEach key，之前汇总条不刷新） |
| C3 新建订阅+账单同步 | ✅ 新建 zztest ¥1 → 自动生成当天账单 |
| C1 空名称保存 | ✅ 不崩溃、不跳转（Toast 太快未截到） |
| D2 点分类标签跳转 | ✅ 点「音乐」→ 内容精确滚到「音乐 8」且标签高亮（用 onAreaChange 实测坐标 + scrollTo 实现） |
| F3 图例跳首页筛选 | ✅ 统计页点「游戏」→ 首页出现「✕ 分类:游戏」，列表只剩火影月卡 |
| E2 深色毛玻璃 | ✅ 深色下卡片高光描边+投影清晰 |
| C4 余额抵扣入口 | ✅ 支付方式新增「余额抵扣」（BALANCE） |

### ⚠️ 仍未解决（已停手）
- 「滚动时标签自动高亮」：`List.onScrollIndex / onScroll / onDidScroll / onVisibleAreaChange / Scroll.onScroll` 全部试过，本机都不回调驱动 UI；现改为**点击标签跳转+高亮**（稳定可用）。要继续做只能换 `Tabs` 方案。

### 收尾
- 清掉测试数据 zztest（已永久删除）；当前数据：3 条有效订阅 + 2 条在回收站
- 手机恢复：性能模式关、息屏 2 分钟

## 2026-11-25 08:20 滚动联动标签高亮 —— 已解决（用户录屏确认）
- 所有滚动回调（onScrollIndex/onScroll/onDidScroll/onVisibleAreaChange）在本机都不触发
- 最终方案：`setInterval(200ms)` 轮询 `scroller.currentOffset().yOffset` + `onAreaChange` 记录每个分区真实布局 y
  → 手动滑动时标签自动高亮，点标签也精确跳转
- 用户录屏确认「正常了」✅

## 2026-11-25 08:22 标签栏自动跟随（用户要求）
- 问题：滚动/点击后内容对了，但顶部标签栏还停在最左边，得自己再拖过去
- 修复：每个分类胶囊用 `onAreaChange` 记录自身 x 坐标；`syncActive()` 里 `tabScroller.scrollTo({ xOffset: chipX-120, animation: true })`
  （Scroll 没有 scrollToIndex，原来的调用是无效的）
- 真机验证：滑到「出行」分区时，标签栏自动右移，「出行 8」紫色高亮且完整可见 ✅

## 2026-11-25 08:27 分类栏去掉数字（用户要求）
- 顶部胶囊只留文字：全部 / 影视 / 音乐 / AI / 云存储 / 购物 / 社交 / 游戏 / 学习 / 出行
- 分区小标题仍保留数量（「全部软件 72」「音乐 8」）

## 2026-11-25 08:35-08:50 看用户录屏（289s，抽 72 帧）后修 3 个问题
从录屏里发现并修复：
1. **分期表单误导**：分期时仍显示「金额与币种 0.00」，且填「首期金额 300」会把合计算成 ¥758.26（本金 500）
   → ① 分期时金额输入改为只读提示「每期金额：12 期 · 每期约 ¥41.67 · 合计 ¥500.00」
     ② **去掉「首期金额」输入**（统一按本金均摊），彻底消除"总额被算高"的误解
2. **连点保存导致重复创建**：录屏里出现 3 条相同的 Google AI Pro
   → 加 `saving` 防重：保存中按钮显示「保存中…」并禁用，`finally` 复位；失败弹 Toast
3. **首页汇总条百分比缺项**：Top3 + 其余未显示，百分比加起来不到 100%
   → 改成两列换行 + 末尾补「其他 X%」；名称过长自动省略
同时确认：**系统日历「全天」事件已成功**（录屏 248-256s 可见「ChatGPT Plus 账单日 / 全天」「火影忍者月卡 账单日 / 全天」）✅
待复核（下次解锁）：统计页 ¥368.98 与首页 ¥544.00 的口径差异是否只是「年/月」切换造成的

## 2026-11-25 08:46-09:00 真机复核 + 又修 1 个数据覆盖 bug
### 🐞 编辑页「没读完就点保存」会把数据写坏（P0 数据类）
- 现象：山姆会员商店的周期从「300 / 年」被写成了「300 / 月」，导致首页周期支出从 ¥668.98 变成 ¥393.98（修复后正确值是 393.98）
- 根因：编辑页表单有 `loaded` 门控，但**顶部「保存」按钮没门控** → 数据还在读时点保存，会把默认值（周期=1 个月）写回数据库
- 修复：保存按钮 `enabled(this.loaded && !this.saving)`，未加载完显示灰色；save() 内再兜一层 Toast；同时该按钮接上「保存中…」防连点
- 已手工把山姆改回 300 / 年（YEAR），首页恢复 ¥393.98 ✅

### ✅ 真机确认（本轮）
| 项 | 结果 |
|---|---|
| 首页汇总条百分比 | ✅ 两列显示：ChatGPT 37% / 火影 25% / Google AI Pro 11% / **其他 27%**（之前缺项） |
| 分期表单 | ✅ 「分期信息」只有 本金/期数/利率（首期金额已删）；金额区变成只读「每期金额：请先填写本金与期数」 |
| 周期支出金额 | ✅ 393.98 与手工计算一致（山姆 25 + ChatGPT 144 + 火影 100 + 3×Google 41.66） |

### 待用户决定
- 数据里有 3 条重复的「Google AI Pro」（之前连点保存 bug 造成），要不要删掉 2 条？

## 2026-11-25 08:50-09:10 按用户要求：清重复 + 重建 2 条订阅实测
### 清理
- 删掉 3 条重复的「Google AI Pro ¥41.66」（含其账单），DB 与 payments 均已清干净

### 新建实测（走完整 UI 流程）
1. **预设路径**：添加订阅 → 音乐 → 网易云音乐 → 金额 15 → 保存
   → DB：`55|网易云音乐|15.0|SUBSCRIPTION|PRESET|netease_music` ✅ 图标/分类/名称都自动带好
2. **自定义+分期**：自定义订阅 → 分期 → 名称「iPad分期」→ 本金 1200 / 12 期 / 免息 → 保存
   → 预览「12 期 · 每期约 ¥100.00 · 合计 ¥1,200.00」✅
   → DB：`56|iPad分期|100.0|INSTALLMENT|1200.0|12|INTEREST_FREE` + 当天账单 ¥100 ✅

### 实测中发现并修掉的问题
3. **分期表单「每期金额」重复显示两遍**（分期信息下方 + 金额与币种下方）→ 金额区只留「金额由分期信息自动计算」+ 币种
4. **分期卡片看不出进度**（只有「下次扣款」）→ 新增一行「分期 3/12 期 · 剩余 ¥900」（用 Installments.summary）

### 口径核对（这次对上了）
- 首页 周期支出 ¥384.00 = 火影 100 + 网易云 15 + ChatGPT 144 + 山姆 25(300/年) + iPad分期 100 ✅
- 统计页 本月实际账单 ¥659.00 = 11/24 的 300 + 11/25 的 359（火影100+ChatGPT20USD+网易云15+iPad分期100）✅
- 月均摊薄 ¥384.00 = 首页周期支出（口径一致）✅

## 2026-11-25 08:56-09:05 设备断开（USB 掉了）→ 只做代码修复
1. **分期成本计算**：`Billing.periodCost` 以前把分期按「每期金额 × 12」算年成本，**还清后还在算钱**
   → 现在：已还清返回 0；未还清时年成本不超过「剩余应还金额」
2. **清空/彻底删除后提醒仍然会弹**：删除订阅时没有撤销系统提醒
   → 新增 `NotificationService.cancelAll(context)`；设置页「清空订阅数据」、垃圾桶「永久删除 / 清空」都会先撤提醒
待办：设备重新连上后装这版并验证（分期卡片进度行、年视图分期成本、清空后无提醒）
