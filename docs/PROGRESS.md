# 开发进度记录

> 原则：只记录实际发生过的改动和实际跑过的验证。日期为本地日期（Asia/Hong_Kong）。

## 2026-12-16（Sola 0.2.0 `build 12` · UI 统一移植 `chatgpt-ios-ui`、全模型思考强度/内置联网搜索与 5/5 CI 绿灯）

- **架构与交互统一（直接采用 `chatgpt-ios-ui` 原生 SwiftUI 原语）**：
  - `GlassHelpers.swift`：直接移植并统一 `SolaGroupCard`（26pt 圆角卡片）、`SolaSettingsRow`（52pt 统一设置行）、`SolaRowDivider`（52pt 缩进分割线）、`StreamingPulseDot`（11pt 呼吸圆点，替代生硬转圈菊花）、`ChatCopySymbol`（水平镜像 `square.on.square`）、`VoiceBarsIcon`（4 根垂直波形柱）及 `SolaTheme.settingsCanvas`/`settingsCardSurface`；
  - `RootView.swift` & `MarkdownView.swift`：移植 `chatgpt-ios-ui` 原位 `Edit message` 顶栏 + 底部编辑发送栏（移除旧 `.alert` 弹窗）；移除助手消息右下角突兀的 `model ↑in ↓out ~$cost` 尾注并收入 `···` 菜单头部与「自由选字」（`SelectTextSheet`）；新增浮动「朗读控制条」（`ReadAloudMiniBar`：暂停/继续、倍速切换、停止）与「展开全屏编辑器」（`ExpandedComposerSheet`）；
  - **流式性能与滚动修复（`ChatStore.swift` + `MarkdownView.swift`）**：新增 40ms 流式增量节流合并（`flushBufferedDeltas`）减少高频重排，流式传输中跳过代码块正则高亮以消除抖动；增加 `isNearBottom` 智能自动吸底与底部悬浮 `↓` 回到底部按钮；
  - **提示词预设、视觉精修与 CI**：`PersistedSettings` 支持全局+会话级 `activePromptPresetId` 预设，`PersonalizationView` 支持点击即启用，并在 `+` 气泡中增加「提示词预设」快捷切换与输入框活跃预设胶囊；修复设置分组头残留 `-18` 底边距裁切与 `+` 菜单「切换模型」单行不折行。
- **全模型真实思考强度与内置免配置联网搜索（`Models.swift` + `APIClient.swift` + `AdvancedServices.swift`）**：
  - `ModelCapabilities.resolve` 开放全部四协议与模型思考深度/搜索/附件/多模态入口；
  - `APIClient.swift` 在 `effort == .off` 时按协议发送真实关闭信号（OpenAI `reasoning_effort: "none"`、Anthropic `thinking: {"type": "disabled"}`、Gemini `thinkingBudget: 0`；开启时分别映射 `low / medium / high` 与对应 `budget_tokens`），并在老模型返回 HTTP `400` 时自动剥离推理参数重试一次；
  - `BuiltInWebSearchService` & `WebSearchRouter` 实现零配置内置搜索（`cn.bing.com` / `www.bing.com` RSS + Wikipedia 回退，免 API Key），在 OpenAI/Anthropic 通过 `web_search` / `read_url` 客户端工具多轮调用（全程保留 `tools` 定义并附加终轮引导后缀避免模型泄漏 `<｜DSML｜>` 标记），在 Gemini / `deepseek-v4-pro` / 不支持 tools 网关走前置搜索上下文注入，并在消息卡片展示实时状态与可点击来源引用徽章。
- **本地、真实协议与 CI 验证（2026-12-16）**：
  - 公开仓库安全扫描（密钥/内网地址 0 命中）、`project.pbxproj` 17/17 Swift 文件注册完整、`pnpm type`（0 errors）、`pnpm lint`（0 warnings / 0 errors，173 files）、`pnpm test`（**31/31 通过**）；
  - **真实多模型网关 API 实测**：通过本地兼容网关实际请求验证：OpenAI `reasoning_effort` 实测 `none`（0 reasoning tokens）与 `low/medium/high` 分档真实推理输出；Anthropic `/v1/messages` 实测 `disabled`（9 tokens，无 thinking 块）与 `enabled`（`1024`/`10240` budget_tokens）；`cn.bing.com` UTF-8 中英文 RSS 检索 HTTP 200 直出；OpenAI/Anthropic 客户端 `web_search` Round 1 → Round 2 回传实测返回完整中文回答且零 `<｜DSML｜>` 泄漏；
  - **GitHub Actions CI（`Chruix/sola` `main` commit `512c092a6f135c4fc4551044a1b254e3c2fb93b5`，本地 `bf8fbf6`）5/5 全绿**：
    - `Build iOS IPA` (`#49808391439`) **success** → `build/ios-build12-ipa/Sola.ipa`（`3,543,034` 字节，SHA256 `32AFA4D6DD3F45A6A6EC9306EE66C8BDDDB531AA5964921BC0A90527F33EE34A`）；
    - `iOS Native UI Tests` (`#49808391443`) **success**（已下载并目视核对 `build/build12-ci-final/ios-native-ui-tests/` 浅/深色 `04-native-settings-root` 与 `02b-native-plus-popover` 截图，分组头无裁切、单行菜单清晰、无强调色误染）；
    - `iOS Simulator Matrix` (`#49808391461`) **success**（已下载并目视核对 `build/build12-ci-final/ios-simulator-matrix/ios-iPhone_17_Pro-{light,dark}.png`）；
    - `Web E2E Tests` (`#49808391325`) **success**；`Build Android APK` (`#49808391515`) **success**。
  - **未验证边界**：`0.2.0 (build 12)` 物理真机端到端体验（真实语音听写/免提连续对话、真机流畅度与全模型实机联网/思考效果）**待用户通过 Sideloadly 安装最新 `build/ios-build12-ipa/Sola.ipa` 后实机验证**。

## 2026-12-16（路线 A · 纯原生 SwiftUI 功能与富文本全量对齐源码完成，待 CI 配额恢复后编译）

- **全量功能与富文本对齐（`ios/ChatDemo/`，Sola `0.2.0 build 10`，本地提交 `b049baa`，推送 `Chruix/chat-demo-ios` `baebfce4`）**：
  - 在第一阶段纯原生 SwiftUI 骨架（`2bb2bc1`）基础上，完成与 Web 端 `src/` 的全量功能对齐，`project.pbxproj` 已注册全部 17 个原生 `.swift` 源文件（含新增 `AttachmentsService.swift`、`AdvancedServices.swift`、`MathAndPreviewViews.swift`）：
    - **富文本与互动预览（`MathAndPreviewViews.swift` + `MarkdownView.swift`）**：原生 SwiftUI 递归 LaTeX 数学排版（`$$...$$` / `\[...\]` 块级公式及行内 `$...$` / `\(...\)` 分数/根号/上下标/希腊字母，支持一键复制 LaTeX）、关键字/字符串/注释语法高亮与超 24 行自动折叠代码块、Mermaid 流程图/时序图解析卡片、GFM 表格/任务列表/引用块，以及针对 `html` / `svg` 代码块的按需沙盒预览弹层（仅在弹窗按需预览生成结果，主界面/聊天列表零 `WKWebView`）。
    - **多模态与文档附件（`AttachmentsService.swift` + `APIClient.swift` + `SheetsView.swift`）**：多图选择（`PhotosPicker`、最长边 1600px JPEG 压缩转 base64）、`PDFKit` 本地 PDF 提取、纯 Swift ZIP + `Compression` RAW Deflate 解析 `.docx`、纯文本/代码读取，并在 DeepSeek / OpenAI / Anthropic / Gemini 四协议适配器中按规范编码多模态图片块与文档正文。
    - **多模型协同与会话工作流（`Models.swift` + `ChatStore.swift` + `MarkdownView.swift` + `SidebarView.swift` + `RootView.swift`）**：助手回复多版本 `< 1 / N >` 切换、`换模型重答`、双模型并发对比分屏与 `采用此回答`、`从此分支新建`、划词/快捷追问、消息编辑重发、回复收藏与侧栏 `全部 | 已收藏` 跳转、已知模型单价 Token 费用估算（`PricingEstimator`）、图片灯箱捏合缩放（`ImageLightboxSheet`）、`@MainActor ImageRenderer` 3× 分享长图（`ShareCardSheet`）、`/` 斜杠指令面板（`/clear`、`/ghost`、`/compact`、`/tool` + 提示词预设）与网址一键抓读（`CustomSearchService`）。
    - **全量设置与高级服务（`SettingsViews.swift` + `AdvancedServices.swift` + `SpeechService.swift` + `Persistence.swift`）**：Ollama (`:11434`) / LM Studio (`:1234`) 局域网自动发现、系统提示词库 CRUD 与 `{{date}}/{{time}}/{{model}}` 变量替换、字号（标准/偏大/超大）与聊天背景渐变预设、上下文 Token 预算与轻量辅助模型自动浓缩历史、可配联网搜索服务、免提 VAD 连续语音（Barge-in 打断 + 1.15s 静音自动断句）与 OpenAI `/audio/speech` TTS、端到端 `PBKDF2-SHA256` 120k + `AES-256-GCM`（`SOL1\x01` 格式兼容 Web 端）WebDAV 同步与原生 Documents 快照落地、可选 HTTP MCP JSON-RPC 2.0 远程工具、Markdown (`.md`) 单会话导出与全量 JSON 导入导出（`NSFileCoordinator`/Files 支持）。
    - **XCUITest 扩展（`ios/ChatDemoUITests/ChatDemoUITests.swift`）**：新增 `+` 更多选项弹层以及设置栈内 `联网搜索服务`、`个性化与提示词库`、`数据管理` 子页面导航回归测试。
- **验证与阻塞状态（2026-12-16）**：
  - 本地检查：`ios/ChatDemo/` 全部 17 个 `.swift` 文件均已在 `project.pbxproj` 注册（缺失 `0`，旧 `WebView.swift`/`LocalSchemeHandler.swift` 引用 `0`）；Web 端 `pnpm type`（0 errors）、`pnpm lint`（0 warnings / 0 errors，173 files）、`pnpm test`（**31/31 通过**）、`pnpm build`（785 ms）全部通过。
  - **GitHub Actions CI 阻塞（`Chruix/chat-demo-ios` `baebfce43ccc8f56276036803b148f48fc3a7793`）**：`Build iOS IPA`（`#49775712037`）等 7 个工作流仍在启动前 2 秒失败（`steps: []`），注解确认为账单/额度限制：`"The job was not started because recent account payments have failed or your spending limit needs to be increased. Please check the 'Billing & plans' section in your settings"`。
  - **未验证/未编译**：Windows 本机无 Xcode，当前 `0.2.0 build 10`（含 17 个 Swift 源码与更新后的 `ChatDemoUITests.swift`）**尚未通过 Xcode 编译，尚未运行 XCUITest/模拟器截图，未产出 IPA**；待 GitHub Actions 账单/配额解除限制（或改用公开仓库 / 本地 Mac Xcode）后再触发编译与模拟器/真机实测。

## 2026-12-16（路线 A · 阶段一纯原生 SwiftUI 重构源码完成，待云端 macOS Runner 配额恢复后编译）

- **架构切换与源码完成情况（`ios/ChatDemo/`，Sola `0.2.0 build 10`，本地提交 `2bb2bc1`）**：
  - 按路线 A 彻底移除 `WKWebView`、`WebView.swift` 与 `LocalSchemeHandler.swift`（Web `src/` 与 `android/` 完整保留未改）；`Info.plist` 补齐 `NSLocalNetworkUsageDescription` 并升至 `0.2.0 (build 10)`，`project.pbxproj` 已清理旧 `www`/WebView 引用并接入 14 个原生 Swift 源文件。
  - **真原生核心能力（未经 Xcode 编译验证）**：
    - `GlassHelpers.swift`：iOS 26+ 真 `GlassEffectContainer` + `.glassEffect(.regular.interactive())`（iOS 16–25 回退 `.ultraThinMaterial`），完全移除 CSS 假玻璃；实现 `ThinkingGaugeView` 四档动态指针与 `DrawerGlyphIcon`。
    - `MetalVoiceOrb.swift`：GPU Metal MSL 2.0 液态丝绸球体（含 `TimelineView` + `Canvas` 自动回退），响应 `SpeechService.voiceEnergy` 与 `prefers-reduced-motion`。
    - `APIClient.swift`：纯 `URLSession` 四协议流式客户端（DeepSeek / OpenAI / Anthropic / Gemini，含 Anthropic `/v1/models` 401/403 Bearer 重试与无 CORS 局域网网关直连）。
    - `RootView.swift`、`SidebarView.swift`、`SheetsView.swift`、`SettingsViews.swift`、`MarkdownView.swift`、`ChatStore.swift`、`Persistence.swift`、`SpeechService.swift`、`App.swift`、`ChatDemoUITests.swift`：全屏 1:1 跟手抽屉、`.safeAreaInset(edge: .bottom)` 极简胶囊输入栏、`NavigationStack` 设置栈、Keychain/私有文件密钥持久化、原生 Speech/TTS 及 XCUITest 用例。
- **验证与阻塞状态（2026-12-16）**：
  - Web 侧：`pnpm type` / `pnpm lint`（173 files, 0/0） / `pnpm test`（**31/31 通过**）确认未被改动破坏；`project.pbxproj` 已校验 14 个 Swift 文件引用完整。
  - **GitHub Actions CI 阻塞（`cf61a948cc3b2c12badbf4c539ff536f54b3ad5e`）**：`Build iOS IPA`（`#49772941127`）等全部 7 个工作流在预检阶段即失败（2s 退出，`steps: []`），GitHub 返回注释：`"The job was not started because recent account payments have failed or your spending limit needs to be increased. Please check the 'Billing & plans' section in your settings"`（私有仓库 `Chruix/chat-demo-ios` Actions 额度/计费限制，尤其 macOS runner 按 10x 计费）。
  - **未验证/未编译**：Windows 本机无 Xcode，当前 `0.2.0 build 10` 原生 SwiftUI 代码**尚未通过 Xcode 编译，尚未运行 XCUITest/模拟器截图，未产出 IPA**。待恢复 GitHub Actions 配额（提高限额/处理账单，或由仓库所有者改为公开仓库 / 本地 Mac Xcode 构建）后立刻重跑 CI 5/5 编译与测试。

## 2026-12-16（build 9 · 真机对标 ChatGPT iOS 交互重构、高清 WebGL 球体、极简输入胶囊与全屏 1:1 滑动抽屉）

- **真机实测（iPhone 13 物理真机 `build 8` + 原版 ChatGPT iOS 实机对照）与反馈问题收敛**：
  - 在物理真机（iPhone 13，`com.chruix.chatdemo.<team-id>` + `com.openai.chat` 实机对照）通过 Pinky 实测确认：`build 8` 已解决启动弹窗、键盘底部留白/`^ v ✓` 工具条、抽屉与 `添加 API` 左侧裁切、会话/助手 `...` 菜单溢出、「新建提示词」挤压、Settings 顶栏让位与无障碍隔离；
  - 同时定位到 6 项核心交互/视觉差距并全部纳入 `build 9` 修复：
    1. **仪表盘控制思考强度**：`ThinkingGauge.tsx` 支持 `off / low / medium / high` 四档动态指针旋转与弧长反馈，点击移动端仪表盘图标直接打开 `ModelEffortSheet`（不再单独挂 `.mobileModelPill` 文本胶囊）；
    2. **移动端极简玻璃输入胶囊**：重构 `ChatInput.tsx` + `ChatInput.module.css`，移除冗杂 `.mobileModelPill` 与常驻地球按钮，改为统一单行起手玻璃胶囊 `[ + | 发消息或按住说话 | 仪表盘 | 麦克风 | 语音/发送 ]`（输入后平滑向上扩展，聚焦/失焦不再跳行），`+` 面板取消无 API Key 阻断（仅选择附件与发送时校验 Key），开启联网搜索后在输入框内显示可点击关闭的 `智能搜索 ×` Chip；
    3. **欢迎页顶栏去重**：`MobileHeader.tsx` 与 `ios/ChatDemo/App.swift` 欢迎态右上角仅保留单颗圆形无痕对话按钮（移除与底栏重复的右上语音图标）；
    4. **高清动态 `VoiceOrb`**：`VoiceOrb.tsx` + `VoiceOrb.module.css` 移除 `0.6px` 模糊滤镜与 64×64 低分绘制，改为视网膜 DPI（`size * min(dpr, 3)`，最高 `504×504`）60fps **WebGL1 GLSL 液态丝绸/云场着色器**（`preserveDrawingBuffer: true` 保证截图帧完整，含 HD Canvas2D 回退与 `prefers-reduced-motion` 静态高精度帧）；
    5. **全屏 1:1 跟手滑动抽屉与顶栏排版对齐**：`App.tsx` + `App.module.css` + `Sider.module.css` + `mobileSiderState.ts` 移除旧 `App.swift` 18pt 窄左缘手势，实现主区域全屏中段右滑/左滑 1:1 实时跟手拖拽（同步圆角 `0→54px` 与抽屉视差 `-22px→0px`、松手按位移/速度回弹或吸合、打开即 `blur()` 收起键盘、`=` 关闭按钮落在右侧推开卡片顶部），抽屉 `Sola` 与搜索按钮上移对齐状态栏基准线；
    6. **`ModelEffortSheet` 顶栏/无障碍修复**：`nativeBridge.ts` 将 `modelSheetOpen` / `attachmentSheetOpen` / `sidebarOpen` 纳入 `topBarVisible`（同步 `drawerDragging` 消息实时隐藏原生顶栏），`ModelEffortSheet.module.css` 将左上关闭钮固定至 `env(safe-area-inset-top) + 6px`，`App.tsx` 补齐两类浮层开启时的 `aria-hidden` 隔离。
- **实际验证（2026-12-16）**：
  - `pnpm type`（0 errors）/ `pnpm lint`（0 warnings / 0 errors，173 files）/ `pnpm test`（**31/31 通过**）/ `pnpm build` + `pnpm ios:sync` + `pnpm android:sync` 全通过；
  - Edge Chromium E2E（`$env:PW_CHANNEL='msedge'`）：`app` + `features` + `s4-features` + `interaction-regression` 共 **96/96 通过**；`ui-audit.spec.ts`（`UI_CAPTURE_STAGE=build9-audit`）**30/30 通过**并已目视核对 6 张核心截图；
  - WebKit E2E（`pnpm test:e2e:webkit`）：**54/54 通过**；
  - **build 9 CI 验证（`Chruix/chat-demo-ios` commit `7e32ab0be560a2ad86ff4bbd5a4dc67f8bb92419`）**：**5/5 核心工作流全绿**：
    - `Build iOS IPA` (`#49763646282`) **success**（Sola `0.1.5 build 9`，下载至 `build/ios-build9-ipa/ChatDemo.ipa`，`4,855,402` 字节，SHA256 `8DD3C8E676BC59CDF6176248255A6832D47254778568E3E515D98C13C299E80C`）；
    - `Build Android APK` (`#49763646503`) **success**；
    - `iOS Native UI Tests` (`#49763646410`) **success**；
    - `iOS Simulator Matrix` (`#49763646497`) **success**（已下载并目视核对 `build/build9-ci/ios-simulator-matrix/ios-iPhone_17_Pro-{light,dark}.png`，确认高清 WebGL 球体、单行输入胶囊与单颗无痕顶栏按钮）；
    - `Web E2E Tests` (`#49763646654`) **success**。
  - **未验证/受限边界**：`Android Emulator Test` (`#49763646379`) 因 CI Runner 启动超时（`Timeout waiting for emulator to boot`）失败；`build 9` **待用户通过 Sideloadly 安装后用 Pinky 在物理真机（iPhone 13）上实机复测**（全屏滑动抽屉手感、WebGL 球体帧率与单行输入胶囊实机键盘联动）。

## 2026-12-16（build 8 · 真机体验对齐、弹簧动效重做、密钥可靠持久化与全站浮层边界修复）

- **真机反馈与主动审计修复**：
  - **抽屉与添加/编辑 API 弹窗左侧裁切与横向滚动条**：修复 `SessionItem.module.css`（移除负外边距 `margin: 0 -8px` 与 `calc(100% + 16px)`）、`Sider.module.css`、`Modal.module.css`、`Settings.module.css` 与 `MobileSettingsSheet.module.css`，移动端抽屉列表与表单内边距对齐且 `overflow-x: hidden`；
  - **键盘弹起安全区留白与 WKWebView 表单工具条（`^ v ✓`）**：`viewport.ts` + `global.css` 在软键盘打开时设 `data-keyboard-open="true"` 将 `--safe-bottom` 归零；`ios/ChatDemo/WebView.swift` 新增 `disableWKWebViewInputAccessoryBar` 隐藏原生多余表单工具条；
  - **侧载包无法保存 API Key 与每次冷启动弹出配置**：`ios/ChatDemo/WebView.swift` 的 `SecureKeychain.set` 检查 `SecItemAdd` 返回码，在重签名无 Keychain entitlement（如 `-34018`）时自动降级到应用私有保护文件 `Library/Application Support/sola-secure-keys.plist`（`.completeFileProtectionUntilFirstUserAuthentication` + `isExcludedFromBackup = true`）并返回 `"ok"`/`"err"`；`src/services/settings.ts` 新增 `writeSecureApiKey` 回读校验，仅在原生安全存储确认落盘成功时脱敏 `localStorage`，失败则自动保留在 `localStorage` 中避免密钥静默丢失；移除 `App.tsx` 启动自动 `ensureApiKey()` 与 `ApiSettings.tsx` 自动打开空 Key 编辑器的行为（改为发送/语音/传文件时按需提示），切换本地 key-less OpenAI 服务（Ollama/LM Studio）不再强弹编辑窗；
  - **系统性浮层/菜单裁切修复**：重构 `src/components/base/anchored.ts`（`maxHeight` 分支改用统一 `alignLeft` 并对 `align: 'end'` 左右双侧 `clampLeft`，改用未缩放 `offsetWidth`/`offsetHeight` 测量并暴露 `resolvedSide`），彻底解决对话助手 `...` 菜单向左裁切、侧栏会话 `...` 菜单及 `<Select>` 溢出视口边缘问题；同步加固 `Menu`、`Select`、`HoverCard`、`SelectionToolbar` 边界约束；
  - **全站主动审查修复**：修复 `AttachmentSheet.tsx` 未选中能力行仍显示勾选 `✓` 的状态错误并补齐 `aria-pressed`；修复 `Button.module.css` + `PersonalSettings.module.css` 在长描述下挤压「新建提示词」按钮问题；修复 `ArenaCompare.module.css` `.mobileTabs` 右侧 8px 溢出；`SearchPanel.module.css` + `nativeBridge.ts` 补齐移动端安全区并在结果面板展开时隐藏原生顶栏；`ChatInput.module.css` 收紧 375px 窄屏 `.functionRow` 间距、`.mobileModelPill` 兼顾完整显示 `deepseek-flash` 与窄屏弹性收缩；`MobileHeader.tsx` 对齐 `App.swift` 会话顶栏图标顺序 `[ 自动朗读 | 新对话 ]`；`App.tsx` 为后台内容区增加 `aria-hidden` 隔离 VoiceOver；移除 `.voiceMicCircle` 上的 `aria-pressed` 改为 `data-recording`，确保 iOS WebKit 将「按住说话」暴露为标准按钮。
- **ChatGPT iOS 风格与弹簧物理动效升级**：
  - `src/app/theme.css` 定义 `--ui-spring` / `--ui-spring-bouncy` / `--ui-spring-sheet` 统一物理曲线，重构抽屉推入与左滑关闭、设置 Push/Pop（`26%`/`-18%`）、悬浮面板、气泡、折叠思考区及按键缩放回弹；`VoiceOrb.tsx` 改用 `energyRef` 平滑插值避免音量帧重建动画；
  - 新增 `ModelEffortSheet.tsx`（4 档思考强度滑动选择器 `关闭/低/中/高` + 悬浮玻璃模型菜单，真实映射到 OpenAI `reasoning_effort`、Anthropic `budget_tokens`、Gemini `thinkingBudget`，DeepSeek 原生剥离）；
  - 欢迎态与沉浸语音对齐极简视觉：`Welcome.tsx`（168px 云球）、`ChatInput.tsx`（单行语音 Dock `[ + | 有问题，随便问 ]` + 麦克风圆钮 + `X`）、`ios/ChatDemo/App.swift` & `WebView.swift`（新增冷启动 `pendingCalls` 桥接队列 `flushPendingCalls()`、无痕模式活跃圆底反馈，移除旧分页与冗余 CTA）。
- **实际验证（2026-12-16）**：
  - `pnpm type`：0 errors；`pnpm lint`：0 warnings / 0 errors（173 files）；`pnpm build`：通过并同步 iOS/Android `www`。
  - `pnpm test`：**31/31 通过**（含 `s5Features.test.ts` Keychain 成功脱敏 & 失败回退 `localStorage` 单测）。
  - Edge Chromium 回归 E2E（`$env:PW_CHANNEL='msedge'`）：完整 5 套件 **74/74 通过** + UI 审计 **10/10 通过**（已目视核对 `mobile-light-attachments.png` / `mobile-dark-attachments.png` / `mobile-light-session-menu.png` / `mobile-light-settings-personalization.png` / `mobile-light-rich-chat-bottom.png`）。
  - WebKit E2E（`pnpm test:e2e:webkit`）：全套 **52/52 通过**，终版微调后 `interaction-regression` **20/20 通过**。
  - **build 8 CI 验证（`Chruix/chat-demo-ios` commit `aa5423daa288fe6ce8135d1fdde08ca5dcfe022e`，本地 `f03f964`）**：**5/5 核心工作流全绿**：
    - `Build iOS IPA` (`#49719213642`) **success**（`macos-26` / Xcode 26.6，Sola `0.1.5 build 8`，已下载至 `build/ios-build8-ipa/ChatDemo.ipa`，`4,854,762` 字节，SHA256 `D8565643AC61727692A8FF557EC653ACA376E0425F9FC684DE68B987927E47DE`）；
    - `Build Android APK` (`#49719213776`) **success**；
    - `iOS Native UI Tests` (`#49719213633`) **success**；
    - `iOS Simulator Matrix` (`#49719213586`) **success**（已下载并目视核对 `build/build8-ci/ios-simulator-matrix/ios-iPhone_17_Pro-{light,dark}.png`）；
    - `Web E2E Tests` (`#49719213671`) **success**。
  - **未验证/待真机确认**：本机 Sideloadly 需要交互式 Apple ID 签名，无法无人值守安装，物理真机（iPhone 13）实机表现**待通过 Sideloadly 安装 `build 8` IPA 后再用 Pinky 真机复测**；`Android Emulator Test` 仍在 CI 运行中/未纳入本次 iOS 阻塞项。

## 2026-12-16（S5 · 沉浸连续语音、AES-GCM 加密同步、本机模型探测、可选 MCP 与 iOS 捷径）

- **S5.1 免提连续语音**：新增 `src/services/voice/vadVoice.ts`（`computeRmsEnergy` + `VadTracker` 状态机），`ChatInput.tsx` 语音模式新增可选「免提连续对话」开关，实时采样 `AnalyserNode` 驱动 `Welcome.tsx` `VoiceOrb` 音量响应（`energy`），支持静音自动断句发送与 AI 朗读期开口打断（Barge-in）；`readAloud.ts` 新增 `splitTtsSentences()` 实现系统 TTS 按句排队首句即播。
- **S5.2 端到端加密 WebDAV / 原生文档同步**：新增 `src/services/sync/encryptedSync.ts`（Web Crypto `PBKDF2-SHA256` 120k 次 + `AES-256-GCM`、`SOL1` 包头加密/解密与 WebDAV `OPTIONS`/`PUT`/`GET`）；新增 `SyncSettings.tsx`（默认关闭），在桌面数据页与移动数据页提供加密备份上传与解密恢复；iOS `WebView.swift` 新增 `saveSnapshot` 原生 bridge 原子写入 Documents（暴露给系统「文件」与 iCloud Drive）。
- **S5.3 本机 Ollama / LM Studio 自动发现**：新增 `src/services/api/localDiscovery.ts`（`discoverLocalProviders()` 并发探测 `127.0.0.1:11434/api/tags` 与 `127.0.0.1:1234/v1/models`）；`ApiSettings.tsx` 新增「探测本机模型」按钮，发现后一键添加或合并本地模型列表。
- **S5.4 可选 HTTP MCP 远程工具**：新增 `src/services/tools/mcpClient.ts`（JSON-RPC 2.0 `tools/list` / `tools/call`）与 `McpSettings.tsx`（默认关闭，开启前对聊天界面完全透明）；开启后支持在设置读取真实工具列表，并在会话内通过 `/tool 名称 JSON` 真实执行远程工具并注入请求上下文。
- **S5.5 iOS App Intents 与 URL Scheme**：新增 `ios/ChatDemo/SolaShortcuts.swift`（兼容 iOS 16+ `AppShortcutsProvider`：`AskSolaIntent`、`StartVoiceSolaIntent`、`SolaLaunchInbox`），`Info.plist` 注册 `sola://`（`sola://ask?q=...`、`sola://voice`）并升至 `build 6`；`App.swift` 接入 `.onOpenURL` 与捷径队列转发至 `nativeBridge.ts` `openPrompt` / `setVoiceMode`。
- **实际验证（2026-12-16）**：
  - `pnpm type`：0 errors；`pnpm lint`：0 warnings / 0 errors（172 files）；`pnpm build`：通过（706 ms）；`pnpm ios:sync` & `pnpm android:sync`：通过。
  - `pnpm test`：**29/29 通过**（新增 `s5Features.test.ts` 5 项单测：AES-256-GCM 往返/错口令拒绝、RMS/VAD 状态机、TTS 断句、Ollama/LM Studio 解析、MCP JSON-RPC 往返）。
  - Edge Chromium E2E（`$env:PW_CHANNEL='msedge'`）：`app` + `interaction-regression` + `p10-prompt-model` + `s4-features` + `s5-features` 共 **96/96 通过**（2.0m）；`ui-audit.spec.ts --project=mobile-light` **10/10 通过**（1.2m）。
  - WebKit E2E（`pnpm test:e2e:webkit`）：**42/42 通过**（55.6s）。
  - **S5 最终 CI 复核（`Chruix/chat-demo-ios` commit `b43b6f6`，对应本地 `d714b61`）**：
    - `Build iOS IPA` (`#49628010021`) **success**（`macos-26` / Xcode 26.6，Sola `0.1.5 build 6`，产物下载至 `build/ios-s5-build6-ipa/ChatDemo.ipa`，`4,862,308` 字节，SHA256 `96620195...DA883`）；
    - `Build Android APK` (`#49628010031`) **success**；
    - `iOS Native UI Tests` (`#49628010210`) **success**（浅色 2/2 54.6s、深色 2/2 49.6s）；
    - `iOS Simulator Matrix` (`#49628010098`) **success**（已下载并目视核对 `build/s5-ci/ios-simulator-matrix/ios-iPhone_17_Pro-{light,dark}.png`，浅/深双主题下纯白/纯黑画布、`VoiceOrb` 圆形边缘与 Liquid Glass 顶栏均无回归）；
    - `Web E2E Tests` (`#49628010111`) **success**（`type/lint/29 单测` + Playwright **132/132 passed**，6.8m）。
  - **未验证/受限边界**：`Android Emulator Test` (`#49628010007`) 因 CI 模拟器启动超时（`Timeout waiting for emulator to boot`）失败，Android 运行时仍待真机或本地模拟器验证；`Deploy GitHub Pages` (`#49628010032`) 受仓库 Pages 权限限制未启用；物理 iPhone 侧载验证（真实 Face ID 传感器、Siri 捷径真机唤起、真实麦克风免提 VAD）仍需实体机安装 `build 6` IPA 后实测。
  - **S5 阶段关闭。**

## 2026-12-16（S4 · 多模型协同、无痕对话、阅读/预览与极简高频能力）

- **S4.1 多模型协同与无痕对话**：
  - `src/services/settings.ts` & `src/services/api/client.ts`：支持按回复指定的 `apiConfigId` + `model` 跨配置流式请求（`configOverride`），新增 `listConfiguredModelOptions()`；`AssistantMessage` 增微标展示模型名与可选预估费用（仅在已知模型单价时计算）。
  - `src/services/chat/store.ts` & `AssistantMessage.tsx`：更多菜单支持「换模型重答」（复用分支树）、对话节点「从此分支新建」、消息收藏、高分分享长图（`src/services/chat/exportSingle.ts` + `ShareCardModal.tsx`）。
  - `ArenaCompare.tsx` + `MessageList.tsx` + `ChatInput.tsx` + `AttachmentSheet.tsx`：按需「双模型对比」并发流式双路输出（桌面分栏、移动分段），选定「采用此回答」后自动收敛到主分支并保留另一版本。
  - `Welcome.tsx` / `MobileHeader.tsx` / `SessionView.tsx`：支持「无痕对话」（`ephemeral: true` 仅存内存，跳过 IndexedDB 落盘，离开或重置自动清除）。
- **S4.2 `/` 快捷指令、划词追问、智能浓缩与辅助模型**：
  - `SlashMenu.tsx` + `ChatInput.tsx`：输入 `/` 呼出预设与 `/ghost` `/compare` `/compact` `/clear` 面板，绑定会话级提示词预设芯片。
  - `SelectionToolbar.tsx`：在助手正文划词后浮动极简胶囊（追问 / 解释 / 翻译）。
  - `src/services/chat/compaction.ts` + `reply.ts` + `ModelParamsSettings.tsx`：支持「轻量辅助模型」与上下文超限前智能摘要早先轮次（并支持 `/compact` 手动触发）；新增 `pricing.ts` 费用估算。
- **S4.3 沙盒预览、置顶收藏、检索跳转、图片灯箱、URL 抓取与快捷键**：
  - `CodeBlock.tsx`：HTML/SVG 支持代码/预览切换（HTML 仅 `sandbox="allow-scripts"`、SVG `sandbox=""`，绝不混用 `allow-same-origin`）与全屏预览；>24 行非流式代码块自动折叠。
  - `SessionItem.tsx` + `sessionGroups.ts` + `db.ts`：会话置顶（「置顶」顶部分组）与单会话 Markdown `.md` 导出。
  - `ConversationSearch.tsx` + `MessageList.tsx`：全部/已收藏筛选、关键词 `<mark>` 高亮、点击平滑滚动定位消息节点并闪烁高亮。
  - `ImageLightbox.tsx` + `MessageFile.tsx`：图片点击放大/1.65x 缩放/下载；`ChatInput.tsx`：识别草稿 URL 展示一键抓取正文胶囊；`App.tsx` + `AboutSettings.tsx`：桌面快捷键（`Cmd/Ctrl+K`、`Cmd/Ctrl+N`、`Cmd/Ctrl+Shift+G`、`Esc`）。
- **实际验证（2026-12-16）**：
  - `pnpm type` / `pnpm lint`（165 files, 0 warnings/errors）/ `pnpm build`（763 ms）/ `pnpm ios:sync` / `pnpm android:sync` 全通过。
  - `pnpm test`：**24/24 通过**（新增 `s4Features.test.ts` 5 项单测）。
  - Edge E2E（`$env:PW_CHANNEL='msedge'` 覆盖 `desktop-light` / `mobile-light` / `mobile-dark`）：`app` + `interaction-regression` + `p10-prompt-model` + `s4-features` 共 **84/84 通过**（1.7m）。
  - WebKit E2E（`pnpm test:e2e:webkit`）：**42/42 通过**（58.8s）。

## 2026-12-16（S3 · 路线 B 原生壳升级、系统 ASR 桥、Face ID 锁与 WebKit/CI 修复）

- **iOS 原生壳升级**：`ios/ChatDemo/App.swift` 接入 `DrawerGlyphIcon`、欢迎态「对话 / 语音」分段 Liquid Glass 胶囊、左缘拖动拉开抽屉手势与 `BiometricLockOverlay`（Face ID / 密码解锁 + 后台隐私模糊）；`ios/ChatDemo/WebView.swift` 接入原生触觉反馈 bridge、`biometricLock` 状态同步与 `NativeSpeechManager`（`SFSpeechRecognizer` + `AVAudioEngine` 系统原生语音识别）。`Info.plist` 补齐权限描述并更名 `Sola`（build 5）。
- **Web 侧适配与回归修复**：新增 `src/services/voice/nativeSpeech.ts`，在 `VoiceServiceSettings.tsx` / `useVoiceInput.ts` 仅当系统原生 ASR 桥就绪时开放系统语音识别；`MobileSettingsSheet.tsx` 与 `PersonalSettings.tsx` 在 iOS 壳中展示「面容 ID / 密码锁定」开关；`usePresence.ts` 修复 `closing` 仅在 `useEffect` 更新造成的首帧 `aria-hidden` 竞态；`VoiceOrb.module.css` 补充 `clip-path: circle(50%)` 与 `.cloud { border-radius: 50% }` 修复 WebKit `filter: blur(0.6px)` 溢出微方角问题。
- **实际验证（2026-12-16）**：
  - `Chruix/chat-demo-ios` commit `2b09aec`：**Build iOS IPA** (`49616237779`) success、**iOS Native UI Tests** (`49616237925`) success、**iOS Simulator Matrix** (`49616237927`) success、**Build Android APK** (`49616237869`) success。
  - 修复 `usePresence.ts`、`VoiceOrb.module.css` 与 `tests/e2e/interaction-regression.spec.ts:106` seed 后：
    - `pnpm type` / `pnpm lint`（156 files, 0 errors/warnings）/ `pnpm test`（19/19）/ `pnpm build`（768ms）/ `pnpm ios:sync` / `pnpm android:sync` 全通过。
    - `pnpm test:e2e:webkit`：**42/42 通过**（1.0m）。
    - `PW_CHANNEL=msedge pnpm exec playwright test tests/e2e/ui-audit.spec.ts --project=mobile-light`：**10/10 通过**（1.3m）。
  - 待推送本轮修复至 `ios/main` 并复核 `Web E2E Tests` 与 `iOS Simulator Matrix` 最新截图后关闭 S3。
  - **S3 最终复核（commit `37b8092`）**：`Build iOS IPA` (`49620083515`) success、`Build Android APK` (`49620083519`) success、`iOS Native UI Tests` (`49620088047`) success、`iOS Simulator Matrix` (`49620083725`) success、`Web E2E Tests` (`49620083584`) **success（105/105）**。已下载并目视核对 `build/s3-ci-v2/ios-simulator-matrix/ios-iPhone_17_Pro-light.png` 与 `-dark.png`：双主题下 `VoiceOrb` 圆形边缘清晰锐利、无方角模糊溢出，Liquid Glass 顶栏、分段控制与极简素墨界面完整。**S3 阶段关闭。**

## 2026-12-16（S1–S2 · Sola 品牌焕新、去蓝化极简体系、动效闭环与包体瘦身）

- **S1 品牌与双适配图标**：全端用户可见品牌由 `Chat Demo` 焕新为 **Sola**（保留 `chat-demo:*` 存储键、IndexedDB 名称与原生桥名，零数据迁移损耗）；生成无 Alpha 通道双外观图标：浅色「素白瓷影 v2」（`ios/ChatDemo/Assets.xcassets/AppIcon.appiconset/AppIcon-1024.png`、`android/app/src/main/res/mipmap-xxxhdpi/ic_launcher.png`、`src/assets/icon-light.png`）与深色「曜石晨光 v2」（`AppIcon-1024-Dark.png`、`src/assets/icon-dark.png`），同步更新 `AccentColor.colorset`、`Info.plist`、`project.pbxproj`、`strings.xml` 与 `rspack.config.ts`。
- **S1 去蓝化与首帧纯黑修复**：`src/app/theme.css` 与 `src/services/settings.ts` 新增 5 套强调色（默认极简素墨 `monochrome`：浅色 `#141416` / 深色 `#F4F3EF`，可选 `amber / terracotta / sage / mist`），`PersonalSettings.tsx` 新增 `AccentColorSetting` 并在桌面通用设置与移动外观子页接入；`src/index.html` 修复深色 `theme-boot` `rgb(21,21,23)` 残留为 `rgb(0,0,0)` 并预加载强调色；`VoiceOrb.tsx` 跟随强调色呈现 64×64 低功耗 ~24fps 呼吸云场（支持 `energy` 驱动与 `prefers-reduced-motion`）。
- **S2 动效闭环与交互精修**：新增 `src/components/base/usePresence.ts`，为 `Modal`、`Menu`、`AttachmentSheet`、`ConversationSearch`、`MobileSettingsSheet`、`Toast` 补齐退场动画与 `aria-hidden` 穿透隔离；`MobileSettingsSheet` 区分 Push/Pop 方向并补齐左缘右滑返回、模型参数入口、`IconKey`、删除二次确认弹窗与 `0.1.5` 兜底版本号；`MobileHeader` 与 `SettingsDialog` 分段控件改滑动胶囊 thumb；`DesktopSider` 平滑宽度收展；`ChatInput` 桌面端常驻发送按钮、修复 `.isFocused` 轮廓与紧凑/展开过渡；`ReplyArea` 改 CSS Grid `0fr→1fr` 平滑折叠；`MessageList` 增悬浮玻璃「滚动到底部」按钮与移动端滚动边缘渐隐遮罩；`AssistantMessage` 操作区齐平正文左缘并将用量移至右侧；`SessionItem` 增后台流式脉冲点、侧栏增空列表提示；玻璃按钮与主操作补微按压缩放。
- **S2 图标统一与瘦身**：所有图标统一收敛至 `src/components/base/referenceIcons.tsx`（增 `IconKeyboard / IconSpeakerMuted / IconArrowDown / IconKey`）与 `ThinkingGauge.tsx`，删除 `officialNativeIcons.tsx`、`officialWebIcons.tsx`、`officialLotties.ts`、`OfficialLottie.tsx` 并移除 `lottie-web` 依赖；生产主包 `dist/static/js/main.*.js` 由 `894 KB` 降至 **`570 KB`**（-324 KB / -36.2%）。
- **实际验证（2026-12-16）**：
  - `pnpm type`：通过；`pnpm lint`：0 warnings / 0 errors（155 files）；`pnpm test`：**19/19 通过**；`pnpm build`：通过（743 ms）。
  - Chromium E2E（`$env:PW_CHANNEL='chrome'; $env:UI_CAPTURE_STAGE='sola-s1-s2'; pnpm test:e2e`）：**105/105 通过**（5.1m）；人工核查 `docs/qa/screenshots/ui-refactor/sola-s1-s2/` 核心深/浅色移动与桌面截图。
  - WebKit E2E（`pnpm test:e2e:webkit`）：**42/42 通过**（54.4s）。
  - 边界：本轮 iOS 双外观图标与 `Info.plist` 改名已写入工程资产，但本机无 Xcode，待 S3 升级 `App.swift` 后一并经 GitHub Actions `macos-26` 编译与模拟器验证。

## 2026-12-16（无 Xcode UI 复测：WebKit IndexedDB 修复 + iOS Simulator 重跑）

- 用户反馈「还是有很多问题，没有Xcode你也要想办法去测试…最终验收派独立队友审计」。新增无 Xcode 测试矩阵：GitHub Actions iOS Simulator Matrix/Smoke/XCUITest（macos-26 + Xcode 26.6）+ Playwright WebKit 27.2（`playwright.webkit.config.ts`，`pnpm test:e2e:webkit`）。
- **WebKit 真 bug**：WebKit IndexedDB 存 Blob 报 UnknownError: Error preparing Blob/File data to be stored in object store → 本地 txt/pdf/docx 上传 3 条（每主题）失败、页面「对话或附件尚未保存到本机…」。修 `src/services/chat/db.ts`：StoredFile 存 bytes:ArrayBuffer+type，loadFile 还原 Blob，pendingWrites 等待写入；WebKit 双主题 app+interaction 42/42，Chromium 105/105。参考开源修复 Stirling-PDF#7314、OpenMAIC#910/#923。
- **iOS Native UI Tests #49596176460 失败**：唯一失败是旧断言 `原生标题 Chat Demo 应可见`（chatgpt-ios-ui 顶栏没有居中标题）。更新为左右操作不重叠断言；新增 `testDirectPortWelcomeVoiceAndComposer`。
- iOS Simulator Matrix #49596169326 success 但 iPhone17Pro-light 截图停在「正在加载对话...」：sleep6 早于 React 首屏（主文档 load 17:00:20.03 / 截图 17:00:20.3）→ `sleep 12`。
- 详细见 `docs/qa/NO_XCODE_IOS_RETEST_REPORT.md`。
- **build4 最终结果**：Build iOS IPA #49602355438 success → build/ios-build4-ipa/ChatDemo.ipa（2,756,582B，SHA256 CE4F9218...DBC7，0.1.5 build 4）；iOS Native UI Tests #49602355347 success、iOS Simulator Matrix #49602355482 success、Web E2E #49602355366 success。
- 独立队友审计：fresh-context subagent `independent-auditor` 结论 **PASS**（无阻塞项），独立核验了 db.ts、42/42 WebKit、105/105 Chromium、build4 IPA、4 个 workflow、6 张截图 hash；low 建议已修 2 项、余下为覆盖建议。详见报告 §5。

## 2026-12-15（P10 · 系统提示词库与模型发现选择器）

### 计划（开发前）

- 目标（用户原话）：「参考开源项目 deepseek harness，实现自定义系统提示词，一键拉取模型，然后可以让用户勾选添加等功能。但注意，我们不是做harness」。
- 范围：系统提示词库（多条命名提示词、启用/新建/编辑/删除、变量、旧 systemPrompt 迁移）；模型发现（获取模型→可搜索复选选择器→更新列表）。非目标：不引入 DSH 的 agent loop/工具/插件/preset 等 harness 能力。计划与验收见 `docs/qa/P10_SYSTEM_PROMPT_MODELS_PLAN.md`。
- 验收：`pnpm type/lint/test/build` 通过；新增单测与 Playwright P10 用例通过；全量 Playwright 无回归；文档同步。

### 已完成（2026-12-15）

- 系统提示词库：新增 `src/services/systemPrompt.ts`（`SystemPromptPreset`、`resolveSystemPrompt` 的 `{{date}}`/`{{time}}`/`{{model}}` 变量、`normalizeSystemPromptPresets`）；`src/services/settings.ts` 增 `systemPromptPresets`/`activeSystemPromptId`、旧 `chat-demo:system-prompt` 首次迁移为「我的提示词」预设、`create/update/delete/activateSystemPromptPreset` 动作；`src/components/settings/SystemPromptSettings.tsx` 新建/编辑/删除/启用（默认提示词 + 使用中徽标 + 变量提示 + 必填校验 + 删除确认）；`src/services/chat/store.ts` 的 `effectiveSystemPrompt()` 发送前解析变量。
- 模型发现：新增 `src/services/modelSelection.ts` 的 `mergeModelSelection(configured, candidates, checked)`（已配置预勾选、勾选追加、取消勾选移除、回复未列出的已配置模型保留、重复去重）；新增 `src/components/settings/ModelPickerModal.tsx`（搜索框、复选框、等宽原始 id、已选/总数、全选/取消全选只作用于可见结果、「更新列表」、至少保留一个）；`ApiSettings.tsx` 的 `fetchModels` 成功只打开选择器，点「更新列表」才回填 models，取消不改草稿。
- 测试：`src/services/api/__tests__/promptModelSelection.test.ts` 3 个单测；`tests/e2e/p10-prompt-model.spec.ts` 2 用例×3 projects=6 条（系统提示词库新建→变量→发送→刷新→删除；模型选择器拉取→搜索→勾选→更新→再取→取消勾选→保存）；`tests/e2e/ui-audit.spec.ts` 的获取模型截图改为新选择器弹窗。

### 实际验证

- `pnpm type`：通过。`pnpm lint`：0 warnings / 0 errors（158 files）。`pnpm test`：**19/19 通过**（原 16 + 新 3）。`pnpm build`：rspack production 通过。
- 新增 P10 E2E：`$env:PW_CHANNEL='chrome'; pnpm exec playwright test tests/e2e/p10-prompt-model.spec.ts` → **6/6 passed**（21.5s，3 projects）。
- 全量：`$env:PW_CHANNEL='chrome'; $env:UI_CAPTURE_STAGE='direct-port-final'; pnpm test:e2e` → **105 条**（99 既有 + 6 新）：第一次 103 passed、2 failed 均为 Windows 截图落盘 `UNKNOWN: unknown error, open ...png`（非断言失败）→ 单跑 `ui-audit.spec.ts -g 'desktop core pages' --project=mobile-light --project=mobile-dark` **4/4 passed**。全量 suite 现为 105 tests in 5 files。
- 未验证边界：本机无 Xcode / iOS Simulator / Android Emulator；本轮无原生代码改动，浏览器证据为 Chrome/Playwright（390×844 dpr3、1280×800），非真机。

## 2026-12-15（UI/UX 专项重构 · 阶段 1–4：落地与 WebView 验收）

### 设计与参考落地

- 重写 `DESIGN_SYSTEM.md`：以 MIT 许可的 `chatgpt-ios-ui`（commit `dc6e6a5`）为视觉参考，采用 `#3863F2` 钴蓝、浅色纯白/深色纯黑画布、SF Pro / PingFang SC 系统字体栈、17/24 正文与 17/25 Markdown、22px 用户气泡、28px 展开输入区、26px 设置卡片、52px 设置行高、44pt 触控与 32px 移动底部 Sheet 圆角。
- 新增 `THIRD_PARTY_NOTICES.md`，记录参考项目、commit、MIT 全文与独立品牌边界；`AGENTS.md` 增加参考来源、固定强调色、移动模型入口与许可文档约束。
- 明确分层：WebView 负责聊天、Markdown/公式/代码、输入、附件、侧栏、设置与模型/API 配置；SwiftUI 负责原生壳、顶栏、系统玻璃、SF Symbols、触觉与安全存储。WebView 半透明材质是跨平台降级，不冒充原生 Liquid Glass。

### 页面与组件重构

- 主题：`src/app/theme.css` 全面切换到新语义 token，保留 `--dsw-*` 映射；`src/app/global.css` 统一字体渲染、17px 基础字号与 768px 内容宽度。
- 主聊天：用户气泡、助手正文、消息操作、Markdown 表格/代码块/KaTeX 公式、思考块与错误提示统一；移动输入区改为空闲玻璃胶囊 / 展开 28px 表面，附件按钮移到左下，语音与发送保持 32px 钴蓝圆按钮。
- 顶栏与模型：WebView 顶栏改为左侧 44px 圆形玻璃菜单 + 右侧玻璃操作胶囊；移动端模型选择放到「设置 → 当前模型」，读取 `apiConfigs` 并复用 `selectModel()`，保证 iOS 原生壳/Android/浏览器一致；桌面保留输入区 `ModelSwitcher`。
- 侧栏：抽屉宽 `min(310px, 100vw - 72px)`、右侧 40px 圆角，移除重复整行搜索入口，搜索/关闭为玻璃圆按钮，补深色 0.5px 右边界；会话菜单、删除确认与搜索页统一。
- 设置：移动设置 Sheet 顶部 32px 圆角，分组 26px 卡片/52px 行/17px 文字，钴蓝选中；头像由青绿色改为钴蓝柔和底 + 钴蓝描边/图标；修复语音选项组底部圆角丢失；桌面设置/数据/关于卡片化。
- API：列表卡片、使用中 badge、添加 API 行、统一 Select、编辑器字段、固定底部操作栏、获取模型 chips、连接成功/失败语义色；错误 Toast 改为 22px 多行卡片。
- 原生源码：`ios/ChatDemo/App.swift` 顶栏调整为参考式左侧圆形玻璃菜单 + 右侧自动朗读/新对话胶囊；iOS 26 使用 `GlassEffectContainer` / `.glassEffect`，旧系统使用 `.ultraThinMaterial`。**本机无 Xcode，未编译、未运行，不计为已验证。**

### 多轮视觉审查与修复

- 完成 `after-1` 至 `after-12` 多轮截图检查，修复移动附件按钮位置、输入区紧凑态文字 padding、语音选项圆角、头像青绿色、深色抽屉边界、模型入口位置与深色首屏背景。
- 深色首屏根因：`src/index.html` theme-boot 把深色 `body` 写成 `rgb(21,21,23)`；改为 `rgb(0,0,0)` 后，完整 E2E 从 63/69 恢复为 69/69。
- 最终证据：`docs/qa/screenshots/ui-refactor/before/`（20 张）与 `docs/qa/screenshots/ui-refactor/after-12/`（70 张）；详细问题/修复记录见 `docs/qa/UI_REFACTOR_REPORT.md`。

### 实际验证

- `pnpm type`：通过。
- `pnpm lint`：0 warnings / 0 errors。
- `pnpm test`：14/14 通过。
- `pnpm build`：rspack production 通过。
- `PW_CHANNEL=chrome pnpm test:e2e`：69/69 通过（desktop-light / mobile-light / mobile-dark）。
- `UI_CAPTURE_STAGE=after-12` + `ui-audit.spec.ts --project=desktop-light`：10/10 场景通过，生成 70 张截图并完成人工复查。

### 未验证 / 遗留

- 当前环境为 Windows，无 Xcode / iOS Simulator / Android Emulator；当前 `App.swift` 改动未编译，iOS/Android 原生与模拟器验收未完成。
- 仓库此前 CI 成功记录属于之前版本，不能作为当前未提交源码的原生验证证据。
- 无真实第三方 API Key，E2E 仅使用本地 mock HTTP/SSE；真实设备键盘动画、触感、Liquid Glass 性能与物理真机仍需后续验证。
- D1 状态保持「进行中（WebView 核心已完成；原生待 macOS 验证）」，不把未运行平台标为完成。

## 2026-12-15（UI/UX 专项重构 · 阶段 0：审查与设计系统）

### 计划与范围

- 目标：暂停新增业务功能，以移动端优先的统一设计系统重构空白态、聊天、顶栏、输入/附件、侧栏、设置、模型与 API 配置、菜单/弹窗/反馈；保持业务数据与请求路径不变。
- 先审查再改样式：建立 `DESIGN_SYSTEM.md`、语义 token、原生/WebView 边界和视觉验收矩阵，再按页面实施与逐轮截图检查。
- 原生化决策：保留聊天 WebView 与现有 SwiftUI 顶栏；设置导航、附件动作菜单列为后续候选。本机为 Windows，无 `xcrun` / Xcode，新增 SwiftUI 改动无法本地编译验证，因此本轮不把未经模拟器验证的原生迁移标为完成。

### 已完成：改造前基线

- 新增 `tests/e2e/ui-audit.spec.ts`，真实启动构建产物与 mock 服务，保存空白页、附件面板、侧栏、设置、API 设置、聊天、模型菜单和 API 编辑器；证据位于 `docs/qa/screenshots/ui-refactor/before/`（浅/深色共 20 张）。
- 静态基线：`pnpm type`、`pnpm lint`、`pnpm test`（14/14）、`pnpm build` 均通过。
- 审查发现：① 原生顶栏、Web 顶栏、设置分组和输入区分别使用不同圆角/描边/底色；② 移动设置大量硬编码 `#fff/#f7f7f7/#0f0f0f`，深色与系统语义脱节；③ 附件面板展示伪造示例缩略图，不符合真实状态原则；④ 输入区、侧栏抽屉与设置 Sheet 过度圆角且层级靠描边堆叠；⑤ API 配置依赖蓝色粗边框强调当前项；⑥ 缺少 reduced-motion 与统一 44pt 触控规范；⑦ 空白页只有一行问候，信息层级偏弱。
- 验收标准：核心页面浅/深色截图人工检查通过；无横向溢出；键盘/安全区/触控尺寸不退化；业务 E2E 与视觉审查回归通过；文档同步并区分已验证与未验证平台。

## 2026-12-14（本轮继续）

### 已完成：统一模型适配层（OpenAI Compatible / Anthropic 原生）

- `src/services/api/protocols.ts`：`ApiProtocol`、能力矩阵、URL 规则。
- `src/services/api/http.ts`：把 `ApiError/request/readErrorResponse` 从 client.ts 抽成公共层，避免 import/no-cycle。
- `src/services/api/openai.ts`：Chat Completions 流式适配（text / reasoning_content / reasoning / usage / finish_reason → 内部 MessageStreamEvent）。
- `src/services/api/anthropic.ts`：Anthropic Messages API 适配（`x-api-key`、`anthropic-version: 2023-06-01`、`max_tokens: 8192`、`anthropic-dangerous-direct-browser-access`）。
- `client.ts`：`verifyApiKey/fetchApiModels` 增加 protocol 参数；新增 `streamChatMessage` 统一入口，store 改用它。
- `settings.ts`：`ApiConfig.protocol` 新增并向后兼容（旧数据缺省 deepseek）。`ensureApiKey` 对 openai 协议允许空 Key（本地 Ollama/LM Studio）。
- `ApiSettings.tsx`：编辑器加「接口协议」下拉、11 个「快速填充模板」chips（深/OpenAI/Anthropic/OpenRouter/硅基流动/Kimi/智谱/通义/Groq/Ollama/LM Studio）、协议提示、本地 Key 提示；测试连接与获取模型按协议走 `apiModelsUrl`。
- `ChatInput.tsx`：能力矩阵门控 —— 非 DeepSeek 协议隐藏深度思考/智能搜索开关和上传入口，`acceptFiles` 兜底 toast。
- `providers.ts`：供应商预设。

### 已完成：简单个性化

- `settings.ts`：`systemPrompt`、`chatBackground`（default/warm/mist/sage/image）、`chatBackgroundImage`、`fontSize`（standard/large/xlarge）及 setter/存储键。
- `store.ts`：`effectiveSystemPrompt()`（自定义优先；空时 deepseek 用官方提示词，其他协议不带）。
- `App.tsx` + `global.css`：背景渐变/图片应用；`data-chat-font-size` 覆盖 Markdown 字体变量（只放大正文）。
- `components/settings/PersonalSettings.tsx`：系统提示词 textarea、背景选择+图片上传（≤4MB dataURL）、字号 Select；桌面 SettingsDialog 通用页、移动端字体页/个性化页都接真实控件（替换原占位「标准」「默认」）。

### 验证（实际执行）

- `pnpm type`：exit 0。
- `pnpm lint`：0 errors 0 warnings（oxlint 138 files）。
- `pnpm test`：6/6 pass（protocol endpoints、toOpenAIMessages、mapOpenAIUsage、streamOpenAIMessage 文本/思考/usage、stop_reason/错误帧、streamAnthropicMessage）。
- `pnpm build`：rspack compiled successfully（`scripts/build.mjs` 跨平台）。
- 浏览器 E2E（Chrome，http://127.0.0.1:8090 的 dist，mock OpenAI server http://127.0.0.1:18080）：
  - 把 localStorage api-configs 加 `protocol:'openai', origin:'http://127.0.0.1:18080/v1', models:['mock-gpt']` → reload → 深度思考/智能搜索按钮消失、上传按钮消失；发送「你好 mock」后显示「已思考（用时 1 秒） 我先想一想。」正文「这是 OpenAI 兼容模拟回答：你好 mock」。
  - mock server 收到请求仅 `{model,messages,stream:true,stream_options:{include_usage:true}}`，无 thinking/safety_check/tools 字段。
  - API 编辑器显示协议下拉与 11 个模板 chips；点「测试连接」显示连接成功；点「获取模型」显示 mock-gpt、mock-reasoner 2 个模型。
  - 测试后已把浏览器 localStorage 的 mock 配置清掉并切回 default。
  - 个性化：设 system-prompt「你是测试助手。」后发请求，mock server 收到 messages[0]={role:system,content:'你是测试助手。'}；设 font-size=large 后 .ds-markdown 计算字号 15→17px（思考区 14→15px）；设 chat-background=warm 后 frame 的 inline background-image 为 radial-gradient。测试后已清理。
- GitHub Actions（Chruix/chat-demo-ios main 9210b4e）：Build iOS IPA #49307806498 success；Build Android APK #49307806653 success。
- 产物：build/ios-round4/ChatDemo.ipa（2,153,980 字节，SHA256 81A0...E38E）；build/android-apk/app-debug.apk（3,431,182 字节，SHA256 8D69...3354）。Release [v0.1.4-mobile.1](https://github.com/Chruix/chat-demo-ios/releases/tag/v0.1.4-mobile.1) 已发布。
- Build Android APK 使用 Gradle 8.11.1 + JDK 17；APK zip 内 198 entries，包含 assets/www/index.html 与 classes.dex。

### 已完成：Android WebView 封装与 APK workflow

- `android/`：Kotlin + Gradle 原生工程，MainActivity 用 WebViewAssetLoader 提供 https 稳定 origin、DOM storage、文件选择器、cleartext（本地模型），`android/README.md`。
- `scripts/sync-android.mjs` + `pnpm android:sync`；`.github/workflows/build-android-apk.yml`（ubuntu-latest、JDK17、Gradle 8.11.1，上传 ChatDemo-android-apk）。

### 已完成：API Key 原生安全存储

- `settings.ts` 增加 `__chatDemoSecureStorage` / `chatDemoSecure` 桥探测：有桥时 localStorage 只写脱敏（apiKey 空），Key 走系统安全存储；首次启动自动从旧 localStorage 迁入并抹掉明文；无桥（普通 Web）保持原行为。
- iOS `WebView.swift`：WKUIDelegate prompt 桥 + Keychain（ThisDeviceOnly）；Android `MainActivity.kt`：@JavascriptInterface + EncryptedSharedPreferences（需 androidx.security:security-crypto:1.1.0-alpha06）。

### 已知限制 / 待办

- Android 封装为 WebView 方案（与 iOS 同思路）。
- 中文输入法/语音等第三方输入仍依赖 DeepSeek 接口。
- OpenAI/Anthropic 协议暂不支持附件（能力矩阵 files=false，UI 已隐藏）、联网搜索（search=false）、自动标题（autoTitle=false）；推理模型的 reasoning_content 能展示但无「深度思考」开关。
- 语音 ASR/TTS 仍是 DeepSeek 接口。
- 设置里的 systemPrompt 空串时 deepseek 仍用原提示词（保留原功能）。

## 2026-12-13 → 12-14 早前（历史，来自本仓库提交）

- `d7b7a18` 多套 API 配置 + 输入框模型切换；`e0c1e75` 编辑配置时获取可用模型；v0.1.4 基线为 `cdf9617`。
- `7120682` iOS SwiftUI+WKWebView 封装与 IPA workflow；`3ce8502` iOS blob 下载修复；`e888e50` 模拟器 smoke workflow。Release v0.1.4-ios.1。
- `38c5435` 移动端官方体验对齐（附件面板、语音、搜索、设置页）；`d5ba83a` 修复设置分组；`8f4f680` 官方 App 名/图标；`fb5ab1b` 官方 native 图标 159 个 + Lottie 5 个 + 像素校准（v0.1.4-ios.3，SHA256 7D26...C090，源码 fb5ab1b）。
- 上游 deepseek-ai/chat-demo 至 2026-12-14 停在 v0.1.4 cdf9617，无更新。

## 2026-12-14 22:35（安全存储补齐）

- iOS Keychain + Android EncryptedSharedPreferences 桥（见 ARCHITECTURE §7）。
- Build iOS IPA #49309114046 success；Build Android APK #49309113808 success（源码 ff0f7f99）。
- Release v0.1.4-mobile.2：build/ios-round5/ChatDemo.ipa 2,154,315 B SHA256 1139...2905；build/android-apk-round2/app-debug.apk 4,332,638 B SHA256 AE4E...211E。
- 仍限制：Web 端 Key 仍 localStorage（浏览器无法用系统安全存储）；Android 封装为 WebView 方案。
- iOS Simulator Smoke Test #49309985880：success（最新 main，启动/截图）。

## 2026-12-15 凌晨（工程质量审查与移动端测试）

- 深色模式修复：移动端 Sider/ConversationSearch/AttachmentSheet 硬编码浅色→语义变量；index.html theme-boot 首屏防白闪；theme.ts 原生主题桥（Android WindowCompat / iOS overrideUserInterfaceStyle）。
- 去品牌化：appName Chat Demo，title/description，删 WhaleLogo/DeepSeekWordmark，换 AppIcon + Android 图标，改 iOS/Android 显示名，删 ICP/官方链接/退出登录，新增应用内服务协议/隐私说明/使用帮助/开源许可，重排设置 IA（模型与 API 优先），默认提示词改中性 Chat Demo。
- 测试：新增 Playwright 3 projects × 8 tests = 24/24 pass；docs/qa/screenshots；docs/QA_REPORT.md、docs/DEVICE_MATRIX.md；新增 workflows web-e2e.yml / ios-simulator-matrix.yml / android-emulator-test.yml。

## 2026-12-15 01:20（iOS 26 原生 Liquid Glass 顶栏）

- App.swift: SwiftUI NativeTopBar + NativeBridgeModel + LiquidGlassTopBar（iOS26 GlassEffectContainer/glassEffect/buttonStyle 原生） + LegacyTopBar(ultraThinMaterial)；SF Symbols 图标；accessibilityLabel。
- Web 端：nativeBridge.ts（双向 JS bridge、nativeState 上送）；MobileHeader 在 nativeShell 下隐藏；--safe-top 加 native-top-extra 52px；WebView.swift bridgeScript 打 nativeShell 标记并接 nativeState。
- Workflows: build-ios-ipa.yml / ios-simulator-matrix.yml 改 macos-26 + iPhone17 系列。

- iOS 26 Liquid Glass 验证：Build iOS IPA #49350208343 success；iOS Simulator Matrix #49350208487 success（iPhone17 Pro/17/17e × light/dark，6截图+日志）；详见 docs/IOS_NATIVE.md。

## 2026-12-15 02:00（下一阶段启动：文档与路线）

- 检查当前状态：多模型适配层/个性化/QA/iOS26 原生均已完成，进入多模型能力完善阶段。
- 新建 ROADMAP.md、PRD.md、TESTING.md、CHANGELOG.md；AGENTS.md 增加 9 条长期文档约束与文档地图；docs/ARCHITECTURE.md 增加文档索引。
- 下一步（待办）：P4 多模型协议完善（最高优先）→ P5 多模态文件处理 → P6 语音解耦 → P7 搜索 → P8 对话能力。
- P4 起步（2026-12-15）：ApiProtocolCapabilities 增 vision（协议层）；API_PROVIDER_PRESETS +4：Google Gemini（OpenAI 兼容）、xAI Grok、Mistral、Cerebras。多模态功能仍待开始（vision 只是能力声明，UI/请求路径未接）。
- P4 继续（2026-12-15）：新增 Google Gemini 原生协议适配器 src/services/api/gemini.ts（streamGenerateContent?alt=sse、thought parts→thinking、usageMetadata、finishReason、x-goog-api-key）；ApiProtocol 增 google、能力矩阵 google thinking/vision、provider 预设 gemini-native；ApiSettings 协议下拉与 i18n；新增 Gemini 单测（7 tests 全过）。
- P4 模型级能力（2026-12-15）：新增 modelCapabilities.ts getModelCapabilities（OpenAI o1/o3/o4/gpt-5/reasoning→thinking、gpt-4o/4.1/5/vision→vision；Anthropic claude-3-7/4→thinking）；ChatInput 改用模型级能力；OpenAI adapter thinking→reasoning_effort:medium，Anthropic adapter thinking→extended thinking(budget1024)；8 tests pass。
- P5 起步（2026-12-15）：多模态图片输入——新增服务层 src/services/files/inlineImages.ts（从 IndexedDB 原件读取→resize→base64）；reply.ts 增 InlineImageBlockParam 与 toRequestMessages inlineImages 参数；openai.ts 映射 image_url(data URL)；gemini.ts 映射 inlineData；store.streamReply 对 vision && !files 协议走本地内联不走 Files API；drafts.ts 为 vision-only 图片写 inline 任务；ChatInput 按 vision 允许图片附件并拦截非图片。单测9/9；type/lint/build通过。其余 P5：PDF/Word/TXT/MD 本地解析、拍照、文件大小限制等未做。
- P5 本地文档解析（2026-12-15）：新增 src/services/files/localDocumentText.ts（txt/md/json/csv 等 text；docx→mammoth.extractRawText；pdf→pdfjs-dist getTextContent），loadLocalFileTexts；reply 增 LocalTextMap，toUserParam 追加 [文件:name] 文本块并进入上下文；store 在 vision-only 下同时加载；drafts 允许 vision-only 本地解析文档走 inline task；ChatInput 门控更新。依赖 pdfjs-dist 6.5.438、mammoth 1.13.1；单测10/10，type/lint/build 通过。
- P5 Anthropic 图片补充：toAnthropicMessages 支持 inline base64 image block；测试11/11。
- P5 解析修正：pdfjs-dist 改用 legacy/build/pdf.mjs（Node 提示推荐），docx 在 Node 测试环境用 buffer 分支；真实 PDF/Word 解析仍在浏览器待验证（临时 fixture 测试未通过，未提交，不算证据）。
- P5 浏览器 E2E（2026-12-15）：Playwright 新增 local document upload case（gpt-4o-mini + sample.txt）：上传→本地解析→[文件：sample.txt] 文本块进入 OpenAI 请求→mock 回答，27/27 pass。rspack Copy 配置复制 pdf.worker.min.mjs，workerSrc 用 document.baseURI。PDF 浏览器真实解析仍待验证。
- P5 完成验证（2026-12-15）：Playwright 新增 sample.pdf / sample.docx 浏览器解析 E2E 均通过（33/33）；修 serve-dist.mjs 的 .mjs MIME（text/javascript）后 pdfjs worker 正常加载。P5 标完成；P6 语音解耦待开始。
- P6 起步（2026-12-15）：settings 增 voiceService（asr/tts: deepseek|openai-compatible|system, origin, apiKey, asrModel, ttsModel, ttsVoice）及 setVoiceService；api/speech.ts 增 transcribeOpenAICompatible / synthesizeOpenAICompatible；新增 src/services/voice/service.ts（transcribeAudio/synthesizeAudio/systemSpeechAvailable）；useVoiceInput 改 transcribeAudio；readAloud 接 synthesizeAudio（audio buffer decode）+ speechSynthesis 系统 TTS 分支。type/lint/test/build 通过。设置 UI 选择界面待做。
- P6 设置 UI（2026-12-15）：新增 VoiceServiceSettings（ASR 可选 deepseek/OpenAI兼容，TTS 可选 deepseek/OpenAI兼容/系统语音；OpenAI 兼容时显示地址/Key/模型/音色输入）；桌面 SettingsDialog 通用页和移动端语音页接入；i18n。type/lint/test/build 通过。
- P6 收尾（2026-12-15）：voice service adapter 单测（openai-compatible ASR / TTS URL 与返回）通过，tests 12/12；P6 标完成（限制：系统 ASR 未实现且 UI 已排除，系统 TTS 可用）。
- P7 起步（2026-12-15）：settings.searchService（provider deepseek|custom, endpoint, apiKey）与 setSearchService；新增 src/services/search/service.ts：searchWeb（custom GET endpoint?q=，严格结果解析不伪造）、readWebPage（HTML 文本提取）；单测 13/13。搜索 UI、DeepSeek 原生搜索之外的一体化接入与引用待做。
- P7 设置 UI（2026-12-15）：新增 SearchServiceSettings（provider deepseek/custom、endpoint、apiKey），桌面通用页与移动端设置新增搜索页；i18n。type/lint/test13/build 通过。
- P7 搜索接入（2026-12-15）：store.streamReply 对 initial.search 且协议不原生支持搜索时，若 searchService.provider=custom 调 searchWeb 并 formatSearchContext 注入 system；mock /search E2E 36/36 通过。仍限：readWebPage 未接、来源仅为文本编号非原生 citation UI。
- P7 收尾（2026-12-15）：search 注入后对首条结果调 readWebPage 加 [网页内容] 摘要(<=2000字)，Playwright 36/36 通过。P7 标完成（引用为编号文本非结构化 UI）。
- P8 起步（2026-12-15）：通用本地自动标题 deriveTitleFromQuestion（首条提问去符号取前24字），store 在非DeepSeek未返回 title 时成功回复后补标题；单测14/14。其余 P8（上下文管理/参数/长文本等）待做。
- P8 基础模型参数（2026-12-15）：settings.modelParams（temperature,maxTokens null默认）＋ setModelParams；store 请求带 temperature/max_tokens；OpenAI/Anthropic/Gemini 适配器映射相应字段；新增 ModelParamsSettings UI（桌面通用页）、i18n。type/lint/test14/build 通过。
- P8 上下文/用量（2026-12-15）：modelParams.contextBudgetTokens（按 JSON 字符/4 估 token，从最早轮次截断，toRequestMessages 新参）；AssistantMessage 底部显示 message.usage ↑input/↓output；ModelParamsSettings 加 context budget 输入 + i18n。type/lint/test14/build 通过。
- 下一阶段收尾（2026-12-15）：P4–P8 完成（含限制备注）；最终验证 pnpm type/lint、pnpm test 14/14、pnpm build、Playwright 36/36 全通过。
- **2026-12-15 v0.1.5 用户反馈修复（iOS 原生顶栏 / 字体漂移 / 动画 / v4-pro 报错）**：用户真机截图显示仍是旧 HTML 顶栏且 deepseek-v4-pro 报 server-side tool calls 与 title generation unavailable。根因：① 最新 GitHub Release 仍是 v0.1.4-mobile.2 旧包，之前只上传 CI artifact 未发新 Release；② 原生顶栏仅在 nativeReady 后才显示，无过渡；③ 抽屉打开时原生标题压住搜索框；④ 从抽屉打开设置未关闭抽屉，关闭设置后顶栏未按预期恢复；⑤ store 对所有 DeepSeek 模型发送 tools/title。修复：本地提交 8472789/0d247ec/5e18281/ddbf219/75db2c3；App.swift 启动即显示原生顶栏、TopBarTitle 固定基线+Dynamic Type、symbolMorph/SF Symbol 替换动画、spring+轻触感、sidebarOpen 时隐藏标题/右侧按钮并下移抽屉；Sider 打开设置前 closeMobileSider；modelCapabilities 对 deepseek-v4-pro 关闭 native search/autoTitle，store 不发 tools/title 且对同类错误自动降级重试；自定义搜索 UI 任意模型可用。新增 XCUITest target/scheme/workflow（ios-native-ui-tests.yml），修复管道吞失败问题（set -o pipefail）。验证：本地 pnpm type/lint、pnpm test 14/14、pnpm build、Playwright 39/39；CI Build iOS IPA #49456594862 success、iOS Native UI Tests #49456594740 success（light 35.145s、dark 26.497s，真实点击原生按钮/自动朗读/菜单关闭/新对话/设置隐藏恢复）、Web E2E #49456594789 success、Android APK #49456594827 success、iOS Simulator Matrix #49456594737 success。新 IPA v0.1.5 build 2 已打包（2,756,348B，SHA256 AB98E3...9FD4）。证据截图 docs/qa/screenshots/ios26-uitest/。限制：无物理真机、无真实第三方 API key（v4-pro 仅 mock SSE 回归）、iOS<26 未运行验证；Liquid Glass 仅 iOS26+ 原生 API。

## 2026-12-15 物理真机全面测试（Pinky / iPhone 13 物理真机）

- 设备与应用：iPhone 13 物理真机（iOS 27.2.1，1170×2532，竖屏），已安装 Chat Demo 0.1.5；本机 Windows 无 Xcode，未构建/重装当前工作区源码。
- 测试方式：Pinky 真机操作与屏幕/无障碍树观察；模型、搜索与错误场景使用局域网 mock HTTP/SSE，无真实第三方 API Key。完整报告见 `docs/qa/REAL_DEVICE_TEST_REPORT_2026-12-15.md`，33 张截图归档于 `docs/qa/screenshots/real-device-2026-12-15/`。
- 已实测：设置根页与子页、当前模型、API 校验/模板/获取模型/测试连接/保存激活、v4-pro/flash 能力门控、中英文与浅深色/跟随系统、个性化背景、原生顶栏菜单/抽屉/搜索/自动朗读/新对话、流式 reasoning/content/usage、Markdown/表格/代码/KaTeX、500 错误与重试、停止/版本切换/继续生成、自定义搜索与网页内容注入、输入键盘/草稿、附件面板、会话重命名/删除确认（取消）/导出分享面板/导入文件选择器（取消）、后台/前台恢复、系统 TTS 路径与系统 ASR 占位失败。
- 真机发现 13 项问题：消息内容越过原生顶栏安全区；空闲附件按钮不可点击；键盘遮挡附件面板；OpenAI `mock-gpt` 仍发送 `reasoning_effort`；设置滚动头部透明/裁切；设置/API 编辑器键盘弹出后头部滚出视口；ASR 暴露 system 占位；API 状态被 footer 遮挡；能力开关选中态透明；设置子页返回滚动位置重置；深色键盘 accessory bar 为白色；导出分享文件名带 UUID 前缀；使用帮助“通用与外观”文案不一致。
- 当前工作区修复：前 10 项 Web/WebView 问题已修复并在 Chrome/Playwright 回归；帮助文案已修正；`WebView.swift` 已补 `webView?.overrideUserInterfaceStyle` 和保留原始文件名的独立临时导出目录，但这两项 Swift 修改**未编译、未真机验证**。逐项根因与证据见真机报告。
- 自动化验证（实际执行）：`pnpm type` 通过；`pnpm lint` 0 warnings/0 errors；`pnpm test` 16/16；`pnpm build` 通过；`PW_CHANNEL=chrome pnpm test:e2e` 84/84（约 4.5 分钟）。
- 真机测试后已恢复：当前配置切回 DeepSeek、模型 `deepseek-v4-pro`；删除临时 Mock Device；搜索恢复 DeepSeek 原生；ASR/TTS 恢复 DeepSeek；外观恢复跟随系统。按用户要求保留「真机测试会话」。
- 待办/边界：需构建包含当前工作区改动的新 IPA，在真机复测 10 项 Web 修复与 2 项 Swift 修复；真实第三方 API、完整导出/导入与附件选择闭环、DeepSeek ASR 实际识别、强杀冷启动、Android 真机/模拟器仍未验证。未验证项不得标记为真机通过。
+
## 2026-12-15 chatgpt-ios-ui UI 直接移植（D1.2）

- 参考仓库已克隆到 `build/chatgpt-ios-ui`（提交 `dc6e6a52b14a67051f6534cc674cc32ddd9cb9d1`，`build/` 已忽略）；确认参考是 iOS 26+ SwiftUI `ChatGPTUI` 库，只含视图与展示状态。当前项目是 React 18 + TypeScript + CSS Modules WebView，覆盖 iOS 16+/Android/Web；因此采用**组件级翻译移植**而非直接链接 SwiftUI 包，完整原因与映射见 `docs/qa/UI_DIRECT_PORT_PLAN.md`。
- 新增 `VoiceOrb`（逐函数翻译 `VoiceCloudField.swift` 的确定性分形云场，Canvas 110×110 渲染）、`ThinkingGauge`、`composerUiState`（欢迎页/顶栏分段/输入区共享真实 `voiceMode`）、参考风格线性 SVG 图标集。
- 顶栏/欢迎页：空白态为 44px 圆形菜单 + 47px 高玻璃分段胶囊（72×39 项，真实「对话 / 语音」模式）+ 右侧圆形自动朗读；会话态为圆形菜单 + 新对话/自动朗读玻璃胶囊。空白态加入 96px VoiceOrb 主视觉与 44px 玻璃 CTA「开始语音」，标题保留真实欢迎语。
- 输入区/附件：会话空闲态收缩为 52px 高玻璃胶囊（总水平内缩 34px）；展开态 28px 表面、12px 内边距、最小高 92px；移动端主按钮按空闲语音波形/可发送上箭头/回复中停止切换，保留独立麦克风按钮；附件气泡重写为 280px/48px 圆角、68px 行高、44px 圆形图标、底部对齐，含真实拍照/相册/文件及当前模型支持的深度思考/智能搜索开关。
- 抽屉/设置：移动抽屉改为位于主界面下层、直角、宽 `min(310px, 100vw - 72px)`；打开时主界面右移同宽、裁切左侧 54px 圆角并覆盖 8% 白色点击关闭遮罩（关闭时延迟 380ms 隐藏）。设置改为全屏分组页面：根页右上关闭、子页左返回+居中标题；72px 头像、26px 卡片、52px 行高、52px 缩进分隔线、参考风格线性图标；子页卡片与选择行同步。
- 测试维护：`ui-audit.spec.ts` 移动能力开关改断言 `aria-pressed`，关闭抽屉改点击主界面遮罩按钮（`关闭`）；业务回归与能力门控断言未放宽。
- 实际验证（2026-12-15）：`pnpm type` 通过；`pnpm lint` 0 warnings/0 errors；`pnpm test` 16/16；`pnpm build` 通过；`PW_CHANNEL=chrome pnpm test:e2e` **84/84 通过**（约 4.0 分钟）。
- 视觉证据：`docs/qa/screenshots/ui-refactor/direct-port-final/` 共 70 张（移动浅/深色核心页与全部设置子页/API 状态/富文本/键盘代理/附件/抽屉/菜单；桌面浅/深色欢迎/设置/数据/关于/模型菜单/API 编辑器/富文本），已人工检查空白态、附件气泡、设置、聊天、侧栏、键盘代理及深色对应页面。
- 未验证边界：本机 Windows 无 Xcode / iOS Simulator / Android Emulator；`ios/ChatDemo/App.swift` 原生顶栏仍为上一轮未编译源码，未包含空白态分段/圆形操作变体；当前 WebView 改动未装入新 IPA，不能表述为真机通过。真实第三方 API 仍未验证（E2E 使用本地 mock HTTP/SSE）。
+
## 2026-12-15 构建 iOS 未签名 IPA（UI 直接移植）

- 本地预检：`pnpm build`、`pnpm ios:sync` 通过；将当前提交树以快进方式推送到 `Chruix/chat-demo-ios` `main`：`52a0182f13595819d938648ff13057ea6aa10345`（父 `828cf9d`，工作树与本地 `72ba8c3` 一致）。
- CI：GitHub Actions **Build iOS IPA #49509562006** success（40s，`macos-26` + Xcode 26.6；Build web app → Sync web assets → Build unsigned app → Package IPA → Upload IPA 全部成功）。这验证了上一轮未编译的 `ios/ChatDemo/App.swift` 与 `WebView.swift` 改动可以通过 Release 编译。
- 产物：`build/ios-direct-port/ChatDemo.ipa`，**2,753,507 字节**，SHA256 `CC918D082A21E22AE7C48EB9F1DD76B68D56ECD21AA92D8A1131E0FC68D1DDB0`（`build/` 已忽略，不提交）。
- 产物核验：zip 校验通过（172 entries），二进制 `ChatDemo` 396,160 字节；`Info.plist`：CFBundleDisplayName=`Chat Demo`、CFBundleIdentifier=`com.chruix.chatdemo`、CFBundleShortVersionString=`0.1.5`、CFBundleVersion=`2`、MinimumOSVersion=`16.0`；`Payload/ChatDemo.app/www/static/js/main.1884ee07.js` 包含新 UI 标记（开始语音、`composerModeVoice`、欢迎语）。
- 未做/边界：未安装到 iOS Simulator 或物理真机复测，未创建新 GitHub Release（最新 Release v0.1.5 仍指向旧包，不能把本地产物表述为已发布版本）；iOS 原生顶栏仍为上一轮源码，不含空白态分段/圆形操作变体。
+
## 2026-12-15 UI 直接移植反馈修复（动画消失 / 交互混乱）

- 用户反馈：“页面过渡动画全部消失，交互逻辑非常混乱，bug非常多”。定位并修复两条主因：
  1. `src/app/App.module.css` 的 `@media not all and (min-width: 768px) and (prefers-reduced-motion: reduce)` 是非法优先级组合：`not` 否定整组查询，`min-width` 为 false 使组合在任意移动宽度恒为 true，`.main { transition: none }` 覆盖抽屉 380ms 推入过渡。改为基础 `.main` 过渡 + 独立 `@media (prefers-reduced-motion: reduce)` 才关闭；恢复抽屉推入/回退、主界面 54px 圆角过渡。
  2. `src/components/chatInput/ChatInput.tsx` 的 textarea `onBlur` 立即 `setComposerFocused(false)`：会话空草稿的展开态里，点同输入区的 + / 麦克风 / 思考仪表 / 搜索 / 主按钮会先触发失焦→`compact` 重排，按钮在原位消失导致首次点击被吞。改为 140ms 延迟收起并检查 activeElement 是否仍在 wrapper 内；焦点回输入区则取消。
- 补齐动画：`Modal` overlay/content 入场、`Menu` 菜单入场、移动设置 overlay 淡入 + 每个设置页面的 `settings-page-in`（220ms 右移淡入）；全部新增动画都仅放在 `@media (prefers-reduced-motion: reduce)` 外并有对应关闭。
- 其他交互修正：外观行不再用“上下选择”图标却跳转页面（改回普通 chevron）；移动端主语音按钮使用独立可访问名“开始语音”，与“语音输入”麦克风、“开始语音对话”CTA 区分；原生顶栏隐藏时 `data-native-top-visible=false` 将 `--native-top-extra` 归零（设置/对话搜索全屏页不再多出 46px 顶部空白）。
- 新增 `tests/e2e/interaction-regression.spec.ts` 5 个用例（3 projects）：抽屉过渡中途采样、设置页/菜单/模态入场动画、失焦前点击不丢失、语音 tab/CTA 往返回归、原生顶栏隐藏安全区释放。
- 验证：`pnpm type` 通过；`pnpm lint` 0/0；`pnpm test` 16/16；`pnpm build` 通过；Playwright 全量 84→**99 用例**（含新增 5×3）回归通过（首次全量有 4 个 Windows 截图写入 UNKNOWN 临时错误，单独重跑 8 用例全过，随后以全新 stage 再跑确认）。
- 重新构建：iOS build number 由 2 升到 **3**（MARKETING_VERSION 仍 0.1.5），提交树推送 Chruix/chat-demo-ios main，等待新 Build iOS IPA。
