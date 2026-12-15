# chatgpt-ios-ui UI 直接移植计划与验收标准

> 日期：2026-12-15
> 参考仓库：`https://github.com/bryanrg22/chatgpt-ios-ui`
> 参考提交：`dc6e6a52b14a67051f6534cc674cc32ddd9cb9d1`（克隆于 `build/chatgpt-ios-ui/`，`build/` 已被 `.gitignore` 忽略）
> 状态：**WebView 组件级直接移植已完成并经 Chrome/Playwright 验证（2026-12-15）**；原生 SwiftUI 壳顶栏未改动、未编译。

## 1. 背景与目标

上一轮 D1 只采用了参考仓库的设计 token 与通用组件模式；用户随后明确要求“把这个项目的 UI 直接移植到当前项目”。本轮按参考仓库的 SwiftUI 源码逐组件翻译到当前 React 18 + TypeScript + CSS Modules 的 WebView UI，保持现有全部业务功能、数据路径与跨平台能力。

## 2. 架构决策：为什么翻译到 React，而不是直接链接 SwiftUI 包

- 参考仓库是 `ChatGPTUI` Swift Package：要求 iOS 26+、Swift 6.2、Xcode 26.4，内部只包含 SwiftUI 视图与展示状态，不包含真实网络、存储、模型协议实现。
- 当前项目是 React + rspack 的静态 Web 应用，通过 WKWebView（iOS 16+）与 Android WebView 共用 UI；聊天、协议适配、设置、IndexedDB、导出导入等全部在 TypeScript 层。
- 若在 iOS 壳内直接链接 SwiftUI 包，只能覆盖 iOS 26，需要把全部业务状态重新桥接或重写，并放弃 Android/Web 一致性；且本机为 Windows，无 Xcode 可编译验证。
- 因此选择**组件级翻译移植**：布局、尺寸、颜色、圆角、字体、层级、动效和交互结构对齐参考 SwiftUI 源码；业务状态仍使用当前项目真实 store/service，不新增依赖。

## 3. 组件映射

| 参考 SwiftUI 源 | 当前项目落点 | 说明 |
| --- | --- | --- |
| `Design.swift` ChatDesign / GlassCircle / DrawerGlyph / VoiceBars / ThinkingGauge / GroupCard / SettingsRow / RowDivider | `src/app/theme.css`、`src/components/base/referenceIcons.tsx`、`src/components/base/VoiceOrb.tsx`、`ThinkingGauge.tsx` | 精确复用 44pt 玻璃圆、52px 行高、26px 卡片、钴蓝强调色与系统字体 |
| `VoiceCloudField.swift` / `VoiceOrb` | `src/components/base/VoiceOrb.tsx` | 逐函数翻译确定性分形云场，Canvas 绘制 96px 语音球，支持 reduced-motion |
| `ChatGPTView.swift` topBar | `src/components/session/MobileHeader.tsx` + `Welcome.tsx` | 空白态：左侧抽屉、中间分段胶囊、右侧圆形操作；会话态：左侧抽屉 + 右侧操作胶囊 |
| `ChatGPTView.swift` home / conversation | `Welcome.tsx`、`MessageList.tsx`、`UserMessage.tsx`、`AssistantMessage.tsx` | 空白态 VoiceOrb 主视觉；消息间距 28、用户气泡 22px、助手无气泡、操作图标统一线性风格 |
| `ChatGPTView.swift` composer / attachmentPopover | `ChatInput.tsx`、`AttachmentSheet.tsx`、`ChatInput.module.css` | 空闲会话玻璃胶囊（左右 34px 内缩）；展开态 28px 表面、12px 内边距、最小高 92；280px/48px 圆角附件气泡，68px 行高、44px 圆形图标底；思考仪表 |
| `ChatGPTView.swift` drawer | `Sider.tsx`、`App.tsx`、`App.module.css`、`Sider.module.css` | 抽屉在底层，主界面右移抽屉宽度并裁切 54px 左侧圆角，覆盖 8% 白色遮罩点击关闭；抽屉底部蓝色新对话胶囊 + 48px 齿轮圆按钮 |
| `SettingsViews.swift` | `MobileSettingsSheet.tsx`、`Settings.module.css`、`MobileSettingsSheet.module.css`、`SettingsDialog.tsx` | 根页关闭圆按钮在右、子页左侧返回 + 居中标题；72px 头像、17px 分组标题、26px 分组卡片、52px 行高、52px 缩进分隔线 |
| `ChatGPTMarkdownView.swift` | 现有 `Markdown` 渲染链 | 保留已实现的 GFM/代码高亮/KaTeX/Mermaid/引用/流式渲染，不替换成只读演示；只对齐排版与间距 |

## 4. 真实功能映射与不移植项

- 参考仓库中的 Chat/Work 工作区、临时对话、Memory、Plugins、账号/订阅、Health、Finances、Space、Codex、Images 等业务与当前产品范围不符，**不放置假入口**。
- 空白态中间分段胶囊映射为当前真实模式：`对话 / 语音`（语音进入现有按住说话输入模式）；右侧圆形按钮映射为现有真实“自动朗读”开关。
- 附件气泡保留当前真实拍照/相册/文件入口，并加入当前模型真实支持的“深度思考”“智能搜索”开关；不支持的协议仍由能力矩阵隐藏。
- 输入区主按钮沿用参考交互：空闲为语音波形、可发送时为上箭头、回复中为停止；模型选择仍按约定放在设置 → 当前模型。
- 所有设置项保留当前真实实现（模型/API/搜索/语音/个性化/数据管理/关于），仅替换为参考视觉与布局。

## 5. 验收标准

1. 390×844 移动端浅/深色：空白态、对话、富文本、附件气泡、聚焦输入、键盘代理、抽屉、设置根页与子页截图完成并逐张人工检查。
2. 关键尺寸/颜色与参考源码一致：44pt 圆形玻璃按钮、72×39 分段项、96px 语音球、22px 用户气泡、28px 输入区、54px 抽屉圆角、280px/48px 附件气泡、26px 设置卡片、52px 行高。
3. 不出现横向溢出；触控目标不小于 44px；深浅色 token 一致；reduced-motion 生效。
4. 现有业务回归不回退：DeepSeek/OpenAI 能力门控、流式回复、附件上传与本地解析、语音/搜索设置、主题持久化、移动端抽屉/设置滚动位置、原生安全区。
5. 实际命令全部通过：`pnpm type && pnpm lint && pnpm test && pnpm build`，Playwright 全量通过。
6. 更新 `docs/PROGRESS.md`、`DESIGN_SYSTEM.md`、`docs/ARCHITECTURE.md`、`THIRD_PARTY_NOTICES.md`、`docs/qa/UI_REFACTOR_REPORT.md`、`CHANGELOG.md` 并提交。

## 6. 已知边界

- 本机 Windows 无 Xcode / iOS Simulator / Android Emulator；本轮仅验证 WebView（Chrome/Playwright），iOS 原生壳当前未提交 Swift 改动仍为未编译验证状态。
- 参考项目的品牌、OpenAI 标识、虚构数据与未实现页面不进入本产品。

## 7. 实际交付与验证结果

- 新增/重写组件：`VoiceOrb`（逐函数翻译 `VoiceCloudField` 分形云场）、`ThinkingGauge`、`composerUiState`、参考风格线性 SVG 图标；`MobileHeader`、`Welcome`、`ChatInput`、`AttachmentSheet`、`Sider`/`SessionItem`、`App` 抽屉推入、`MobileSettingsSheet` 视觉与图标体系。
- 参考核心尺寸落地：44pt 圆形玻璃按钮、72×39 分段项（47px 胶囊轨道）、96px VoiceOrb、22px 用户气泡、28px 展开输入区、会话空闲态 52px 玻璃胶囊（水平总内缩 34px）、280px/48px 附件气泡（68px 行高/44px 圆形图标）、抽屉宽 `min(310px, 100vw - 72px)` + 主界面右移并裁切 54px 左圆角、设置全屏页面（72px 头像、26px 卡片、52px 行高、52px 缩进分隔线）。
- 交互适配：空白态顶栏中间分段为真实 `对话 / 语音` 模式（进入现有按住说话语音输入）；右侧圆形为真实自动朗读；附件气泡加入当前模型真实支持的深度思考/智能搜索开关；会话顶栏保留新对话与自动朗读。
- 实际验证命令与结果（2026-12-15）：`pnpm type` 通过；`pnpm lint` 0 warnings / 0 errors；`pnpm test` 16/16；`pnpm build` 通过；`PW_CHANNEL=chrome pnpm test:e2e` **84/84 通过**（约 4.0 分钟）。
- 视觉证据：`docs/qa/screenshots/ui-refactor/direct-port-final/`，共 **70 张**（移动浅/深色空白态、对话、富文本/公式/代码、输入能力、附件气泡、键盘代理、侧栏、会话菜单/删除确认/搜索、设置根页与全部子页、API 状态与编辑器；桌面浅/深色欢迎、设置、数据、关于、模型菜单、API 编辑器、富文本）。已人工检查空白态、附件气泡、设置、聊天、侧栏、键盘代理及深色对应页面。
- 测试维护：`tests/e2e/ui-audit.spec.ts` 将移动能力开关断言由“背景色非透明”改为真实 `aria-pressed`；关闭移动抽屉改为点击参考式主界面遮罩按钮（`关闭`）。
- 未验证边界：本机 Windows 无 Xcode / iOS Simulator / Android Emulator；iOS 原生顶栏（`ios/ChatDemo/App.swift`）仍为上一轮源码，尚未包含空白态分段/圆形操作变体。当前 WebView 改动已由 GitHub Actions **Build iOS IPA #49509562006**（macos-26 / Xcode 26.6，源码 `52a0182`）成功编译为未签名 IPA：`build/ios-direct-port/ChatDemo.ipa`，2,753,507 字节，SHA256 `CC918D082A21E22AE7C48EB9F1DD76B68D56ECD21AA92D8A1131E0FC68D1DDB0`，0.1.5 build 2，尚未安装到模拟器/真机，也未发布新 Release，不能表述为真机通过。

## 8. 2026-12-15 用户反馈后的动画/交互修复

- 用户反馈“页面过渡动画全部消失，交互逻辑非常混乱，bug 非常多”。根因：`App.module.css` 的 `not all and (min-width:768px)` 与 `prefers-reduced-motion` 写在同一媒体查询，前缀否定使它在所有移动宽度恒真并覆盖 `.main { transition:none }`；`ChatInput` textarea 失焦立即收起让空草稿展开态的首次点击被重排吞掉。
- 已修复两处根因、补齐 Modal/Menu/settings overlay/page 入场动画与 reduced-motion 关闭；修外观行错误 chevron、语音按钮可访问名重复、原生顶栏隐藏 46px 安全区残留。
- 新增 `tests/e2e/interaction-regression.spec.ts` 5×3；最终 Playwright 99/99。build number 升到 3，需重新构建 IPA。
