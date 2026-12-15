# UI/UX 专项重构验收报告

> 日期：2026-12-15
> 范围：暂停新增业务功能，重构 WebView 核心页面与设置体系，并评估/调整 iOS 原生顶栏源码。
> 结论：**WebView 视觉重构已完成并经 Chrome/Playwright 验证；Pinky 物理真机测试已完成，针对已安装 0.1.5 发现的问题与当前工作区修复见 `REAL_DEVICE_TEST_REPORT_2026-12-15.md`。iOS 原生 SwiftUI 源码已调整但本机无法编译，当前改动未在 iOS Simulator / Android Emulator 或新 IPA 真机验证，不能标为原生验收通过。**

## 1. 设计依据

- 参考项目：`chatgpt-ios-ui`（MIT，commit `dc6e6a5`，https://github.com/bryanrg22/chatgpt-ios-ui ）。
- 只复用通用设计原则、颜色/字体/尺寸 token、玻璃控件结构和组件模式；保留 Chat Demo 自己的名称、图标、数据模型、业务逻辑与页面布局。
- 规范落点：`DESIGN_SYSTEM.md`；第三方许可：`THIRD_PARTY_NOTICES.md`。
- 核心视觉值：强调色 `#3863F2`；浅色画布 `#FFFFFF`、深色画布 `#000000`；系统字体栈 SF Pro / PingFang SC；正文 17/24，Markdown 17/25；用户气泡 22px；展开输入区 28px；设置卡片 26px / 行高 52px。

## 2. 改造前后截图

完整证据：

- 改造前：`docs/qa/screenshots/ui-refactor/before/`（20 张）。
- 最终：`docs/qa/screenshots/ui-refactor/after-12/`（70 张）。
- 中间轮次 `after-1` 至 `after-11` 在本地保留用于追溯发现与修复过程（已加入 `.gitignore`，不纳入提交）；正式提交证据为 `before/`、`after-12/` 与 `direct-port-final/`。

### 2.1 移动端空白对话

改造前：

![改造前移动端浅色空白对话](screenshots/ui-refactor/before/mobile-light-welcome.png)

改造后：

![改造后移动端浅色空白对话](screenshots/ui-refactor/after-12/mobile-light-welcome.png)

### 2.2 移动端深色对话

改造前：

![改造前移动端深色对话](screenshots/ui-refactor/before/mobile-dark-chat.png)

改造后：

![改造后移动端深色对话](screenshots/ui-refactor/after-12/mobile-dark-chat.png)

### 2.3 设置首页

改造前：

![改造前移动端设置](screenshots/ui-refactor/before/mobile-light-settings.png)

改造后：

![改造后移动端设置](screenshots/ui-refactor/after-12/mobile-light-settings.png)

### 2.4 桌面端

改造前：

![改造前桌面端设置](screenshots/ui-refactor/before/desktop-light-settings.png)

改造后：

![改造后桌面端设置](screenshots/ui-refactor/after-12/desktop-light-settings.png)

## 3. 问题审查与修复记录

| 编号 | 发现 | 根因 | 修复 | 验证 |
| --- | --- | --- | --- | --- |
| UI-01 | 字体与字号不统一，网页感强 | 组件混用不同字体/字号，旧正文偏小 | 统一系统字体栈；正文 17/24、Markdown 17/25、设置 17/22；保留字号偏好只作用于聊天正文 | 截图检查 + `after-12` 全量 |
| UI-02 | 强调色是旧系统蓝，与参考项目不一致 | 旧 token 为 `#007AFF` / `#0A84FF` | 全量切换为钴蓝 `#3863F2`，并统一 hover、soft、border、用户气泡与选中态 | 截图检查；无旧系统蓝残留 |
| UI-03 | 深浅色画布不一致，深色首屏出现旧灰色 | `src/index.html` theme-boot 写死 `rgb(21,21,23)` | 改为深色纯黑 `rgb(0,0,0)`；画布、设置、卡片、玻璃、分隔线全部语义化 | 完整 E2E 由 63/69 恢复为 69/69 |
| UI-04 | 主聊天像网页组件拼接 | 用户气泡、助手正文、操作区、Markdown 各自风格 | 用户气泡 22px + 钴蓝语义；助手正文无气泡；操作图标线性统一；代码块/表格/公式统一表面 | 移动浅/深色、桌面浅/深色富文本截图 |
| UI-05 | 顶栏与参考项目气质不符 | 旧顶栏标题/按钮布局混合 | WebView 顶栏改为左侧 44px 玻璃圆菜单 + 右侧 44px 玻璃操作胶囊；原生 `App.swift` 同步为同类结构（未编译） | WebView 截图；原生仅源码审查 |
| UI-06 | 输入区圆角/按钮位置不协调 | 附件按钮与发送/语音按钮混在右侧 | 空闲态玻璃胶囊；展开态 28px 浅灰表面；左下附件，右下语音/发送；32px 钴蓝圆按钮 | `mobile-*-welcome/chat/keyboard-proxy` |
| UI-07 | 移动端无法切换同一 API 下的多个模型 | 输入区模型按钮在移动端被隐藏，设置无模型入口 | 新增「设置 → 当前模型」子页，复用 `selectModel()`；桌面保留输入区快捷切换；跨原生/WebView 一致 | `mobile-light-settings-model`、`mobile-dark-settings-model`；实际切换到 `deepseek-v4-pro` 并切回 `deepseek-flash`，设置根页值同步更新 |
| UI-08 | 侧栏空白态无层级，深色抽屉边界不清 | 移动抽屉纯黑与黑色遮罩缺少边界；重复搜索入口 | 抽屉宽 `min(310px, 100vw - 72px)`、右侧 40px 圆角；移除重复搜索行；补 0.5px 右边界 | `mobile-*-sider-history` 浅/深色 |
| UI-09 | 设置卡片风格混杂，头像青绿色突兀 | 多套硬编码底色与圆角；头像 `#12aeb3` | 设置统一 26px 卡片/52px 行/17px 文字/钴蓝选中；头像改为钴蓝柔和底 + 钴蓝描边/图标 | `mobile-*-settings` 浅/深色 |
| UI-10 | 语音设置第一组选项底部圆角丢失 | `ChoiceRow` 依赖 `:last-child`，后面还有语音服务块 | 用 `choiceGroup` 包裹选项组并统一裁切圆角 | `mobile-light-settings-voice`、`mobile-dark-settings-voice` |
| UI-11 | API 配置像表单拼接，状态反馈不统一 | 原生 select、硬编码按钮和边框 | 统一 `Select`、26px 列表卡片、编辑器字段、固定底部操作栏、成功/失败语义色；API 列表增加“使用中”badge | `mobile-*-api-*`、`desktop-*-api-editor` |
| UI-12 | 菜单、删除弹窗、Toast 层级不统一 | 旧圆角/背景/尺寸各自实现 | 菜单 20px、用户气泡 22px、移动底部 Sheet 32px、错误 Toast 22px 多行卡片；危险操作二次确认 | `mobile-*-session-menu/delete-session-modal/toast-error` |
| UI-13 | 深色设置/数据/关于页与浅色不一致 | 旧画布和卡片颜色残留 | 设置画布、卡片、分段控件、分隔线、按钮全部语义化；桌面数据/关于改为分组卡片 | `desktop-light/dark-settings/data/about` |

## 4. 实际验证

### 4.1 静态与单元测试

| 命令 | 结果 |
| --- | --- |
| `pnpm type` | 通过（tsc strict noEmit） |
| `pnpm lint` | 通过，0 warnings / 0 errors |
| `pnpm test` | 16/16 通过 |
| `pnpm build` | 通过（rspack production） |

### 4.2 浏览器 E2E

```powershell
$env:PW_CHANNEL='chrome'; pnpm test:e2e
```

- 84/84 通过（desktop-light / mobile-light / mobile-dark，约 4.5 分钟）。
- 覆盖业务回归与 UI 审计；深色首屏旧色问题修复后由 63/69 恢复，并在物理真机问题修复后扩展到 84/84。

### 4.3 视觉证据生成

```powershell
$env:UI_CAPTURE_STAGE='after-12'
$env:PW_CHANNEL='chrome'
pnpm exec playwright test tests/e2e/ui-audit.spec.ts --project=desktop-light
```

- 10/10 场景通过，生成 70 张最终截图。
- 人工检查覆盖：移动浅/深色空白页、对话、富文本/公式/代码、输入能力、附件面板、键盘代理、侧栏历史、会话菜单、删除确认、搜索、设置根页与子页（模型/外观/字体/个性化/语音/搜索/数据）、API 列表/编辑/获取模型/成功/失败、Toast；桌面浅/深色欢迎、设置、数据、关于、API 编辑器、模型菜单、富文本。
- 多轮实际修复：移动附件按钮位置、输入区紧凑态 padding、语音选项圆角、头像青绿色、深色抽屉边界、深色首屏背景、模型入口位置。

## 5. 原生与未验证边界

- 本机环境为 Windows，没有 `xcrun` / Xcode / iOS Simulator / Android Emulator。
- `ios/ChatDemo/App.swift` 已按参考式布局调整源码（左侧圆形玻璃菜单 + 右侧自动朗读/新对话胶囊；iOS 26 使用 `GlassEffectContainer` / `.glassEffect`，旧系统使用 `.ultraThinMaterial`），但**当前工作区源码未编译、未运行**。
- 仓库此前的 GitHub Actions 成功记录属于之前版本，不能作为当前未提交 SwiftUI 改动的验证结果。
- 当前 WebView 截图只能证明浏览器渲染；不能替代 iPhone 13 / 当前 iPhone 模拟器的键盘、安全区、Liquid Glass、触觉与系统手势验收。
- 无真实第三方 API Key；E2E 使用本地 mock HTTP/SSE，不代表真实供应商服务端行为。
- Pinky 物理真机已完成对已安装 0.1.5 的探索性回归；当前工作区未提交修复尚未装入新 IPA，仍需重新构建并真机复测，详见 `REAL_DEVICE_TEST_REPORT_2026-12-15.md`。

## 6. 后续验收清单（需 macOS / 模拟器环境）

1. 在 Xcode 编译当前 `ios/ChatDemo/App.swift`，确认 iOS 16–26 deployment target 均可构建。
2. 在 iPhone 13（或 390×844 同尺寸模拟器）和当前 iPhone 模拟器上检查浅/深色顶栏、状态栏、抽屉、设置 Sheet 与键盘安全区。
3. 运行 XCUITest 点击级回归，补拍原生顶栏、侧栏、设置隐藏/恢复、自动朗读与新对话截图。
4. 在 Android Emulator 运行当前 WebView 产物，检查 390×844 等效布局、主题桥、文件选择器与键盘。
5. 根据模拟器结果再评估设置导航、附件菜单是否继续迁移到原生；未验证前保持 WebView 实现，不回退已验证的跨壳一致性。

## 7. D1.2：chatgpt-ios-ui 直接移植（2026-12-15）

> 本节记录用户要求“把 chatgpt-ios-ui 的 UI 直接移植到当前项目”后的实现与验收，覆盖/取代上文仅采用设计 token 的第一轮描述。计划与组件映射见 `UI_DIRECT_PORT_PLAN.md`。

### 7.1 结果

- 参考仓库克隆于 `build/chatgpt-ios-ui`，提交 `dc6e6a52b14a67051f6534cc674cc32ddd9cb9d1`；确认其为 iOS 26+ SwiftUI 库后，按组件逐项翻译到 React WebView，保留真实业务 store/service 与跨平台能力。
- 落地：VoiceOrb（确定性云场算法翻译）、ThinkingGauge、悬浮顶栏/分段胶囊、VoiceOrb 欢迎页 + 玻璃 CTA、会话空闲 52px 玻璃胶囊、展开 28px 输入区、280px/48px 附件气泡（含真实能力开关）、抽屉下层 + 主界面右移 54px 圆角、设置全屏分组（72px 头像/26px 卡片/52px 行高/52px 缩进分隔线）与线性图标。
- 真实功能适配：参考 Chat/Work 工作区、临时对话、账号/订阅、Memory/Plugins 等不进入本产品；空白态分段改为真实「对话 / 语音」模式，右侧圆形改为自动朗读，会话胶囊保留新对话/自动朗读，不放置假入口。

### 7.2 最终证据（70 张）

目录：`docs/qa/screenshots/ui-refactor/direct-port-final/`。关键截图：

- 移动浅色空白态：`mobile-light-welcome.png`（VoiceOrb、分段胶囊、玻璃 CTA、28px 输入区与思考仪表）。
- 移动深色空白态：`mobile-dark-welcome.png`（纯黑画布、深色玻璃与 28px 深色表面）。
- 附件气泡：`mobile-light-attachments.png`、`mobile-dark-attachments.png`（280px/48px 圆角、68px 行高、44px 图标圆、真实能力勾选）。
- 对话与紧凑输入：`mobile-light-chat.png`、`mobile-dark-chat.png`（22px 用户气泡、单圆点等待、52px 玻璃胶囊）。
- 抽屉：`mobile-light-sider-history.png`、`mobile-dark-sider-history.png`（主界面右移裁切 54px 圆角）。
- 设置：`mobile-light-settings.png`、`mobile-dark-settings.png` 及各子页/API 状态截图。
- 桌面回归：`desktop-light-*` / `desktop-dark-*` 欢迎、设置、数据、关于、API 编辑器、模型菜单与富文本。

### 7.3 实际验证

| 命令 | 结果 |
| --- | --- |
| `pnpm type` | 通过 |
| `pnpm lint` | 0 warnings / 0 errors |
| `pnpm test` | 16/16 通过 |
| `pnpm build` | 通过 |
| `$env:PW_CHANNEL='chrome'; $env:UI_CAPTURE_STAGE='direct-port-1'; pnpm test:e2e` | **84/84 通过**（约 4.0 分钟） |
| UI 审计 10 场景 | 10/10 通过，70 张最终截图 |

### 7.4 未验证与遗留

- 本机 Windows 无 Xcode / iOS Simulator / Android Emulator；`ios/ChatDemo/App.swift` 原生顶栏仍为上一轮未编译源码，未加入空白态分段/圆形操作变体；当前 WebView 改动未装入新 IPA。
- 截图仅验证 Chrome/WebView，不替代真机/模拟器；E2E 使用本地 mock HTTP/SSE，无真实第三方 API Key。
