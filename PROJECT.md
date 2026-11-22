# Subnook 鸿蒙移植项目说明

> 给 AI 编码助手（Codex / DevEco CodeGenie）的上下文文件
> 每次开工前先读这个

---

## 项目目标

把安卓开源记账应用 **Subnook** 移植到 **HarmonyOS（ArkTS + ArkUI）**。

- 原项目：https://github.com/capllen/Subnook
- 原项目许可：**PolyForm Noncommercial 1.0.0**（禁止商用，可以个人使用/修改/免费分享）
- 原项目技术栈：Kotlin 2.2.21 + Jetpack Compose + Room + WorkManager + Glance
- 目标平台：HarmonyOS API 26（Mate 80 Pro，系统 7.0.0.111）

---

## 当前工程位置

```
C:\Users\1\Desktop\Myapp\SubnookHarmony
```

**⚠️ 路径必须全英文** —— hvigor 不允许中文路径。

---

## 已完成（环境验证）

- [x] DevEco Studio 26.0.1.290
- [x] HarmonyOS SDK 26.0.1 (API 26, Beta1)
- [x] 工程创建（从 DevEco 内置模板改造）
- [x] ArkTS 编译通过
- [x] HAP 生成（118 KB）
- [x] HoKit 签名 + 安装到真机
- [x] 启动显示 "Hello World"

---

## 关键配置（不要乱改）

### build-profile.json5

```json5
{
  "app": {
    "products": [
      {
        "name": "default",
        "signingConfig": "default",
        "compatibleSdkVersion": "6.0.0(20)",   // ← 这个格式才对，不能写 "26" 或 "26.0.1"
        "targetSdkVersion": "6.0.0(20)",
        "runtimeOS": "HarmonyOS"
      }
    ]
  }
}
```

**踩过的坑：**
```
❌ "26"            → 报错 00306042
❌ "26.0.1"        → 能编译，但 minAPIVersion = 260001026，装不上
❌ "26.0.1(26)"    → 报错 00308018
❌ "7.0.0(26)"     → 报错
✅ "6.0.0(20)"     → 正常，minAPIVersion = 60000020
✅ "5.0.0(12)"     → 也能编译，minAPIVersion = 50000012
```

### AppScope/app.json5

```json5
{
  "app": {
    "bundleName": "com.subnook.harmony",
    "versionCode": 1003001,
    "versionName": "1.3.1"
  }
}
```

### 入口页面配置

```
entry/src/main/resources/base/profile/main_pages.json
  { "src": ["pages/Index"] }

⚠️ 不要指向 generated/Index —— 那是预览器的占位页，会黑屏
```

---

## 技术栈映射表（安卓 → 鸿蒙）

| Android | HarmonyOS | 难度 |
|---|---|---|
| Kotlin | ArkTS（TypeScript 超集） | 🟢 低 |
| Jetpack Compose | ArkUI 声明式（@Component + build） | 🟡 中 |
| Room (SQLite ORM) | @ohos.data.relationalStore | 🔴 高 |
| DataStore Preferences | @ohos.data.preferences | 🟡 中 |
| WorkManager | @ohos.resourceschedule.workScheduler | 🔴 高 |
| Glance AppWidget | FormExtension（卡片） | 🔴 高 |
| Android Notification | @ohos.notificationManager | 🟡 中 |
| OkHttp | @ohos.net.http | 🟢 低 |
| kotlinx-serialization | 同样可用（JSON.parse） | 🟢 低 |
| Context / Application | UIAbility / AbilityContext | 🟡 中 |
| Intent | Want | 🟡 中 |
| SharedPreferences | @ohos.data.preferences | 🟢 低 |
| 文件读写 | @ohos.file.fs | 🟡 中 |
| 图片加载 | Image 组件 + @ohos.multimedia.image | 🟡 中 |

---

## 安卓源码结构（对照用）

```
Subnook/app/src/main/java/com/subnook/app/
├── App.kt                      应用入口
├── MainActivity.kt             主 Activity
├── data/                       数据层（11 个文件）
│   ├── Database.kt             ← Room 数据库定义 🔴 重写
│   ├── Model.kt                ← 实体类 🟡 改写
│   ├── Settings.kt             ← DataStore 🟡 改写
│   ├── BackupManager.kt        ← 备份
│   ├── CloudBackup.kt          ← 云备份
│   ├── WebDav.kt               ← WebDAV 客户端
│   ├── WebDavSettings.kt
│   ├── Currencies.kt           ← 货币数据
│   ├── PresetCatalog.kt        ← 预设分类
│   ├── RatesRepository.kt      ← 汇率
│   └── UpdateChecker.kt        ← 更新检查
├── domain/                     业务逻辑（4 个文件）🟢 最容易！
│   ├── Balance.kt              ← 余额计算
│   ├── Billing.kt              ← 账期计算
│   ├── Installments.kt         ← 分期计算
│   └── RenewalProcessor.kt     ← 续费处理
├── notify/                     通知（2 个文件）🔴 重写
│   ├── Notifier.kt
│   └── Scheduling.kt           ← WorkManager
├── ui/                         界面（22 个文件）🟡 最大工作量
│   ├── MainViewModel.kt
│   ├── calendar/CalendarScreen.kt
│   ├── components/             ← 通用组件（9 个）
│   ├── edit/                   ← 编辑页（7 个）
│   ├── home/HomeScreen.kt      ← 主页
│   ├── settings/SettingsScreen.kt
│   ├── stats/StatsScreen.kt
│   └── theme/Theme.kt
└── widget/SubnookWidget.kt     ← Glance 小组件 🔴 重写
```

**规模：9,143 行 Kotlin / 42 个源文件 / 261 个资源**

---

## 移植顺序建议

### 阶段 1：domain 层（4 个文件，约 1000 行）🟢 先做这个

```
Balance.kt / Billing.kt / Installments.kt / RenewalProcessor.kt
→ 纯 Kotlin 逻辑，无 Android 依赖
→ 直接翻译成 ArkTS
→ 可以用 ohosTest 写单元测试验证
```

### 阶段 2：数据层

```
Model.kt   → 定义 ArkTS 接口/类
Database.kt → relationalStore 建表 + CRUD
Settings.kt → preferences
```

### 阶段 3：界面骨架

```
底部导航 + 主页列表 + 添加页面
先用假数据把界面搭起来
```

### 阶段 4：完整界面

```
22 个 Compose 文件逐个转 ArkUI
```

### 阶段 5：系统能力

```
通知 / 后台任务 / 卡片
```

---

## 验证流程（每次改完代码）

### 方式 A：双击脚本（推荐）

```
1. 双击 C:\Users\1\Desktop\鸿蒙项目检查.bat
   → 自动编译 + 复制 HAP 到桌面
   → 编译失败会显示错误

2. 打开 HoKit → 签装 Subnook-debug.hap

3. 双击 C:\Users\1\Desktop\鸿蒙日志检查.bat
   → 自动查设备 + 启动 + 抓日志
   → 弹出记事本显示日志
   → 找 "Exception" / "JS CRASH" / "com.subnook"
```

### 方式 B：命令行

```cmd
cd /d C:\Users\1\Desktop\Myapp\SubnookHarmony
hvigorw --mode module -p product=default assembleHap --no-daemon
```

---

## 常见错误对照

| 错误 | 原因 | 解决 |
|---|---|---|
| `Invalid project path` | 路径含中文 | 移到纯英文路径 |
| `api version parameter is illegal` | compatibleSdkVersion 格式错 | 用 `"6.0.0(20)"` |
| `no signature file` | 未签名 | 用 HoKit 签名 |
| `设备系统版本过低` | apiReleaseType = Beta1 + 版本太高 | 用 `"6.0.0(20)"` |
| 编译通过但黑屏 | main_pages.json 指向错 | 改成 `pages/Index` |
| `The specified ability does not exist` | 应用没装上 | 重新签名安装 |

---

## ArkTS 语法要点（和 Kotlin 的差异）

```typescript
// ❌ Kotlin 写法
val name: String = "abc"
fun greet(name: String): String { return "hi $name" }
data class User(val id: Int, val name: String)
listOf(1,2,3).map { it * 2 }

// ✅ ArkTS 写法
let name: string = "abc";
function greet(name: string): string { return `hi ${name}`; }
interface User { id: number; name: string }
[1,2,3].map((it: number) => it * 2)

// 注意：
// · ArkTS 禁止 any / unknown
// · 对象字面量必须有明确类型
// · 不能用 structural typing 的某些模式
// · 不支持 Kotlin 的扩展函数、sealed class（用 enum + interface 替代）
```

---

## 已踩过的坑（避免重复）

1. **工程路径不能含中文** → 放 `C:\Users\1\Desktop\Myapp\SubnookHarmony`
2. **compatibleSdkVersion 格式** → 必须 `X.Y.Z(N)`，用 `"6.0.0(20)"`
3. **Beta SDK 的限制** → 当前 SDK 是 Beta1，编出的 HAP 带 `apiReleaseType: Beta1`
   - 能装到 Release 系统的手机上（实测通过）
   - 但如果遇到"版本过低"报错，需要下载 Release 版 SDK
4. **main_pages.json** → 指向 `pages/Index`，不是 `generated/Index`
5. **DevEco 的 CodeGenie 面板** → 和签名无关，忽略

---

## 文件位置速查

| 内容 | 路径 |
|---|---|
| 鸿蒙工程 | `C:\Users\1\Desktop\Myapp\SubnookHarmony` |
| 安卓原项目 | `C:\Users\1\Documents\deepseek-harness\default-workspace\Subnook` |
| 编译产物 | `...\entry\build\default\outputs\default\entry-default-unsigned.hap` |
| 桌面待签 HAP | `C:\Users\1\Desktop\Subnook-debug.hap` |
| HoKit | `E:\back\HoKit\HoKit.exe` |
| 项目检查脚本 | `C:\Users\1\Desktop\鸿蒙项目检查.bat` |
| 日志检查脚本 | `C:\Users\1\Desktop\鸿蒙日志检查.bat` |

---

## 给 AI 助手的提示

**当你开始新任务时：**

1. 先读这个文件（`C:\Users\1\Desktop\Myapp\SubnookHarmony\PROJECT.md`）
2. 看要改的文件在原项目（安卓）里的实现
3. 按「技术栈映射表」找对应的鸿蒙 API
4. 改完提醒用户：**双击 `鸿蒙项目检查.bat` 验证**
5. 如果编译失败，把错误贴给用户，让他找 DSH 分析

**不要做的事：**
- ❌ 不要改 `build-profile.json5` 里的 SDK 版本
- ❌ 不要把工程移到中文路径
- ❌ 不要用 npm 包（鸿蒙用 ohpm）
- ❌ 不要引入 Android 的库（androidx.*）

---

*最后更新：2026-11-22 23:57*

---

# 【2026-11-23 更新】阶段 1 已完成 —— 实测踩坑记录

## 阶段 1 交付成果

```
✅ LocalDateLite.ets        79 行  日期算法（Howard Hinnant，已验证 anchorDay 正确）
✅ DatabaseHelper.ets      99 行  RDB 单例 + 外键 + WAL + 事件派发
✅ SubscriptionDao.ets    149 行  订阅 CRUD
✅ AppStore.ets            84 行  @ObservedV2 全局状态
✅ pages/Index.ets        126 行  极简列表页
```

**真机验证通过（Mate 80 Pro / API 26）：**
```
✅ 数据库写入（点按钮 → 5 条记录）
✅ 数据库读取（name/amount/date 全部正确）
✅ 响应式刷新（不用手动刷新，列表自动更新）
✅ 派生计算（¥105 = 21 × 5）
✅ 日期算法（anchorDay=23 → 下次 2026-12-23 正确）
✅ 持久化（重启后数据还在）
```

---

## ⚠️⚠️⚠️ 阶段 1 实测踩到的 3 个坑（必须记住）

### 坑 1：鸿蒙深色模式导致「白底白字」看不见

**现象：**
```
Text(item.name)      → 空白（数据实际有值）
Text(item.amount)    → 空白
Text('标题')          → 空白
但 Text('日期').fontColor('#888888') → 正常显示
```

**原因：**
```
· ArkUI 的 Text 不设 fontColor 时，默认色跟随系统主题
· 手机是深色模式 → 默认文字色 = 白色
· 代码里背景硬编码 #F3F4F6（浅灰）→ 白字浅底 = 看不见
```

**解决方案（阶段 1-5 用 A，阶段 6 换 B）：**

**方案 A：强制浅色模式（最快）**
```typescript
// EntryAbility.onCreate()
this.context.getApplicationContext()
  .setColorMode(ConfigurationConstant.ColorMode.COLOR_MODE_LIGHT);
```

**方案 B：资源颜色（规范，支持双主题）**
```
resources/base/element/color.json   ← 浅色
resources/dark/element/color.json   ← 深色
代码用 $r('app.color.text_primary')
```

**最低要求：所有 Text 都显式设 fontColor**

---

### 坑 2：Row 里的 Text 撑开导致按钮被挤出屏幕

**现象：**
```
Row() {
  Column() { Text(name); Text(date) }   ← 无宽度约束
  Blank()
  Text(amount)
  Button('删除')                        ← 被挤出屏幕外，只露一半
}
```

**原因：**
```
· Column 里的 Text 默认按内容撑开宽度
· Column 占满后 Blank() 无空间，Button 被推出
```

**解决方案：**
```typescript
Column({ space: 4 }) {
  Text(name).maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
  Text(date).maxLines(1)
}
.layoutWeight(1)          // ← 关键：抢占剩余空间
.alignItems(HorizontalAlign.Start)

// 删除 Blank()

Text(amount).margin({ left: 8, right: 8 })   // 用 margin 代替 Blank 的间距
Button('删除')
```

**规则：ArkUI 的 Row 里，需要伸缩的区域用 `.layoutWeight(1)`，不要靠 Blank() 撑**

---

### 坑 3：长文案导致 Text 换行

**现象：**
```
下次扣款：2026-12-23 · 锚点 23
日                              ← 「日」跑到第二行
```

**解决方案：**
```typescript
// 1. 缩短文案（去掉不必要的内部字段）
Text(`下次扣款：${date}`)          // 不显示 anchorDay（内部字段）

// 2. 加 maxLines(1)
.maxLines(1)
```

---

## 阶段 1 的经验规则（给 Codex）

```
1. 所有 Text 必须显式设 fontColor
2. 深色模式：阶段 1-5 强制浅色（setColorMode COLOR_MODE_LIGHT）
3. Row 里的伸缩区域用 layoutWeight(1)，不用 Blank()
4. 单行文本加 maxLines(1)，必要时加 textOverflow Ellipsis
5. ResultSet 必须 try/finally close()
6. 写数据库后调 DatabaseHelper.notifyTableChanged()
7. 不要在 UI 里直接写 SQL，走 DAO
```

---

## 阶段 2 开工前的准备

**要建的目录：**
```
entry/src/main/ets/
├── data/models/        ← PaymentItem.ets, TopUpItem.ets
├── data/dao/           ← PaymentDao.ets, TopUpDao.ets
├── data/               ← SettingsManager.ets, RatesManager.ets
├── domain/             ← Billing.ets, Balance.ets, Installments.ets, RenewalProcessor.ets
└── entry/src/ohosTest/ets/test/  ← Domain.test.ets
```

**参考原项目：**
```
C:\Users\1\Documents\deepseek-harness\default-workspace\Subnook\Subnook\app\src\main\java\com\subnook\app\domain\
```

**阶段 2 注意：**
```
· domain 层是纯逻辑，不依赖 UI 和数据库 → 可以先写 + 单元测试
· 汇率请求用 @kit.NetworkKit，记得 httpRequest.destroy()
· preferences 改完必须 await flush()
· 批量写入用 beginTransaction / commit / rollBack
```
