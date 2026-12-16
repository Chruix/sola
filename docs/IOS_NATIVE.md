# iOS 原生实现与路线 A 纯 SwiftUI 架构

## 2026-12-16 Sola `0.2.0 (build 12)` · 公开仓库 `Chruix/sola` 纯原生 SwiftUI 5/5 CI 绿灯

- **仓库与构建基准**：GitHub 仓库由 `Chruix/chat-demo-ios` 更名为公开仓库 `Chruix/sola`，版本号 `0.2.0 (CFBundleVersion = 12)`；`ios/ChatDemo/` 共 17 个纯原生 `.swift` 文件全部通过 Xcode 26.6 编译（零 `WKWebView` 主聊天壳依赖）。
- **`build 11` → `build 12` 关键原生升级**：
  - **统一 `chatgpt-ios-ui` 原生组件体系**：新增 `SolaGroupCard`、`SolaSettingsRow`、`SolaRowDivider`、`StreamingPulseDot`、`ChatCopySymbol`、`VoiceBarsIcon`、`ReadAloudMiniBar`、`ExpandedComposerSheet`、`SelectTextSheet` 与原位 `Edit message` 顶栏编辑态；统一 17pt Markdown 正文与 `SettingsRootSheet` / `AppearanceSettingsView` / `PersonalizationView` 视觉（修复设置分组头 `-18` 负边距裁切与 `+` 菜单换行，消除强调色误染，打开侧栏自动隐藏左上菜单钮，右上无痕按钮切换为虚线气泡图标，无思考流式等待改用 `11pt` 呼吸圆点，隐藏消息右下角元信息尾注并归入 `···` 菜单）。
  - **全模型/全协议真实能力**：开放全部四协议思考深度（OpenAI 显式下发 `none / low / medium / high`、Anthropic 显式下发 `disabled` / `budget_tokens`、Gemini 下发 `thinkingBudget`，HTTP 400 自动剥离兜底）；新增 `BuiltInWebSearchService`（`cn.bing.com` / `www.bing.com` RSS + Wikipedia）与多轮客户端 `web_search` / `read_url` 工具调用（全程保留 `tools` 与终轮引导防 DSML 泄漏，Gemini/部分网关自动前置检索注入）；40ms 流式节流合并与智能吸底/回底按钮；提示词预设全局/会话双层生效及 `+` 菜单一键切换。
  - **语音与连贯性（`build 11` 继承）**：完善单轮语音识别停顿防截断与免提连续语音会话状态机、蓝牙 HFP 自动降级与音频打断恢复。
- **CI 验证（`Chruix/sola` `main` `512c092a6f135c4fc4551044a1b254e3c2fb93b5`，本地 `bf8fbf6`）**：
  - `Build iOS IPA` (`#49808391439`) **success** → `build/ios-build12-ipa/Sola.ipa`（`3,543,034` 字节，SHA256 `32AFA4D6DD3F45A6A6EC9306EE66C8BDDDB531AA5964921BC0A90527F33EE34A`）；
  - `iOS Native UI Tests` (`#49808391443`) **success**（已下载 `build/build12-ci-final/ios-native-ui-tests/` 并目视核对浅/深色 `04-native-settings-root`、`02b-native-plus-popover` 等截图）；
  - `iOS Simulator Matrix` (`#49808391461`) **success**（已下载 `build/build12-ci-final/ios-simulator-matrix/` 并核对 `iPhone 17 Pro` 浅/深截图）；
  - `Web E2E Tests` (`#49808391325`) **success**；`Build Android APK` (`#49808391515`) **success**。
- **尚未在物理真机验证**：`build 12` 尚未通过 Sideloadly 安装至物理 iPhone，真机麦克风语音、Face ID 与流式手势实机体验待用户安装验证。

## 2026-12-16 路线 A · 纯原生 SwiftUI（0.2.0 build 10，未编译）

- **架构切换**：按路线 A 彻底移除 `WKWebView`、`WebView.swift`、`LocalSchemeHandler.swift` 与 `www/` 依赖，全量重写 `ios/ChatDemo/`（共 17 个原生 `.swift` 文件，已全部注册至 `ios/ChatDemo.xcodeproj/project.pbxproj`，缺失 0、旧 WebView 引用 0）。`Info.plist` 升至 `0.2.0 (CFBundleVersion = 10)` 并补齐 `NSLocalNetworkUsageDescription`。
- **模块清单（均未经过 Xcode 编译，待 CI 配额恢复或 Mac 编译验证）**：
  - `GlassHelpers.swift` & `MetalVoiceOrb.swift`：iOS 26+ 真 `GlassEffectContainer` + `.glassEffect(.regular.interactive())`（iOS 16–25 回退 `.ultraThinMaterial`）、`ThinkingGaugeView`、Metal MSL 2.0 丝绸球体与 `Canvas` 回退。
  - `Models.swift`、`Persistence.swift`、`ChatStore.swift`：会话/分支/多版本 `AssistantVersion`/双模型对比/收藏/草稿附件/`SystemPromptPreset`、Keychain + 受保护私有文件降级（`-34018`）、`.md`/JSON/Documents 导入导出、`/slash` 指令、上下文 Token 预算与自动浓缩。
  - `APIClient.swift`、`AttachmentsService.swift`、`AdvancedServices.swift`：四协议 `URLSession` SSE（DeepSeek / OpenAI / Anthropic / Gemini，支持多模态图片、PDFKit + ZIP/RAW-Deflate DOCX/文本提取、Anthropic `/v1/models` 401/403 Bearer 重试）、`PricingEstimator`、Ollama/LM Studio 探测、自定义搜索与网页抓取、兼容 Web 端 `SOL1\x01` 的 `PBKDF2-SHA256 + AES-256-GCM` WebDAV 同步、HTTP MCP JSON-RPC 2.0。
  - `MarkdownView.swift`、`MathAndPreviewViews.swift`：LaTeX 公式排版（块级+行内）、语法高亮与 >24 行折叠代码块、Mermaid 流程图/时序图、GFM 表格/任务列表、`html`/`svg` 按需沙盒预览弹层、图片捏合缩放灯箱、3× 分享图导出。
  - `RootView.swift`、`SidebarView.swift`、`SheetsView.swift`、`SettingsViews.swift`、`SpeechService.swift`、`SolaShortcuts.swift`、`App.swift`：全屏 1:1 跟手滑动抽屉、10pt 键盘底部呼吸留白、`ModelEffortSheet`、`ComposerPlusSheet`、VAD 免提连续语音 + OpenAI `/audio/speech` TTS、App Intents / `sola://` URL Scheme、`NavigationStack` 完整设置栈。
- **CI 验证与当前阻塞（`Chruix/chat-demo-ios` `baebfce43ccc8f56276036803b148f48fc3a7793`）**：
  - `Build iOS IPA` (`#49775712037`) 等 7 个工作流仍在启动前 2 秒退出（`steps: []`），GitHub 返回账单/消费限额注解：`"The job was not started because recent account payments have failed or your spending limit needs to be increased. Please check the 'Billing & plans' section in your settings"`。
  - 本机仅完成 `project.pbxproj` 校验（17/17 注册完成）与 Web 静态/单测（`pnpm type` / `pnpm lint` / `pnpm test` 31/31 / `pnpm build`），**Xcode 编译、XCUITest（已扩充 `+` 面板与搜索/提示词/数据设置页导航）、Simulator 截图与物理真机测试均未执行**。

---

# 历史：iOS 26 原生 Liquid Glass 顶栏（路线 B 阶段记录）

## 改动

| 文件 | 内容 |
| --- | --- |
| ios/ChatDemo/App.swift | ContentView ZStack: WebView + NativeTopBar；NativeBridgeModel(ObservableObject)：nativeReady/autoRead/sidebarOpen/title/topBarVisible；iOS26 LiquidGlassTopBar 用 GlassEffectContainer + .glassEffect(.regular.interactive(), in: .circle)，iOS<26 LegacyTopBar 用 .ultraThinMaterial 降级；SF Symbols: line.3.horizontal/xmark, speaker.wave.2.fill/speaker.slash.fill, square.and.pencil；全部 accessibilityLabel。 |
| ios/ChatDemo/WebView.swift | bridgeScript 在 documentStart 设 document.documentElement.dataset.nativeShell='ios'；Coordinator 收 appBridge 的 nativeState 消息并更新 NativeBridgeModel；WebView(model:)。--uitest-seed 启动参数仅注入测试用 localStorage 配置，让模拟器截图走主界面。 |
| src/services/nativeBridge.ts | useNativeBridge：window.__chatDemoNativeBridge.{toggleSidebar,toggleAutoRead,newChat,getState}；settings/sidebar/title/topBarVisible 变化 postMessage({type:'nativeState'})。 |
| src/components/session/MobileHeader.tsx | nativeShell 下 return null（原生顶栏替代 HTML 顶栏）。 |
| src/app/global.css | --safe-top 加 --native-top-extra:46px (html[data-native-shell='ios'])；抽屉打开时 [data-mobile-drawer] 下移 46px 避开原生按钮。 |

## 状态联动

- 菜单按钮: toggleSidebar -> openMobileSider/closeMobileSider；sidebarOpen 变 true 时按钮变 xmark（关闭按钮），同时隐藏原生标题与右侧按钮，抽屉整体下移避免遮挡搜索框。
- 从抽屉打开设置前先 closeMobileSider()；设置全屏弹层隐藏原生顶栏，关闭设置后恢复菜单/标题/自动朗读/新对话。
- 自动朗读: toggleAutoRead -> setAutoRead(!autoRead) -> settings store 更新 -> nativeState 回传 -> 图标 speaker.wave.2.fill / speaker.slash.fill 切换。
- 新对话: newChat() + closeMobileSider()。
- 字体/动画: 原生顶栏启动即渲染（不再等 nativeReady），标题用 @ScaledMetric(relativeTo:.headline) 的 17pt semibold 固定基线并随 Dynamic Type 缩放；图标用 SF Symbols 层级渲染 + symbolMorph()（iOS17+ contentTransition(.symbolEffect(.replace))）；按钮 spring 动画 + UIImpactFeedbackGenerator(light)；顶栏显隐与标题交叉淡入 0.2s。
- 设置/对话搜索全屏打开时 topBarVisible=false 隐藏原生顶栏，避免叠在弹层上。
- 原生顶栏只显示在 iOS 壳（dataset.nativeShell='ios'）；Web/Android 的 HTML MobileHeader 保留。

## CI 验证

- 改 workflow build-ios-ipa.yml / ios-simulator-matrix.yml / ios-simulator-smoke.yml 为 runs-on: macos-26，并在 build 前 sudo xcode-select -s /Applications/Xcode_26.6.app（macOS26 runner 的 Xcode 26.6 默认 + iOS 26 SDK）。
- iOS Simulator Matrix #49350208487 success（iPhone 17 Pro / iPhone 17 / iPhone 17e × light/dark 共 6 张截图+日志，见 build/ios26-final2 与 docs/qa/screenshots/ios26/）。
- Build iOS IPA #49350208343 success（先后 #49347056639/#49348815618 也 success）。
- 模拟器截图（iPhone17 Pro light/dark）确认 Circle Glass 按钮 + SF Symbols 顶栏、无 HTML 顶栏、无重复品牌行。
- 2026-12-15 v0.1.5 用户反馈旧安装包仍是 HTML 顶栏后修复：补发新 Release，并新增 XCUITest 触摸级测试（ios-native-ui-tests.yml）：iOS Native UI Tests #49456594740 success（light 35.145s、dark 26.497s）；Build iOS IPA #49456594862 success；截图见 docs/qa/screenshots/ios26-uitest/。测试覆盖：原生菜单/关闭按钮、自动朗读切换、原生新对话回到欢迎页、标题不重叠、设置弹层隐藏顶栏、关闭设置恢复顶栏。XCUITest 发现并修复了抽屉标题压住搜索框、打开设置后关闭未恢复顶栏两个真实交互缺陷。
- 限制：仍未在 iOS<26 模拟器实跑（仅同 deployment target iOS16 编译通过，fallback 走系统 material 源码）；无物理真机，Liquid Glass 仅在 iOS26 模拟器验证；真机仍需用户侧载确认。

## 2026-12-15 UI/UX 专项重构（当前工作区，未验证）

### 源码调整

- `ios/ChatDemo/App.swift` 的原生顶栏改为参考式布局：左侧 44pt 圆形玻璃菜单按钮，右侧 44pt 玻璃胶囊（自动朗读 + 新对话）；移除居中标题，避免与 WebView 标题/搜索框争抢层级。
- iOS 26+ 继续使用 `GlassEffectContainer` + `.glassEffect(.regular.interactive(), in: .circle / Capsule())` 与 SF Symbols（`line.3.horizontal` / `xmark`、`speaker.wave.2.fill` / `speaker.slash.fill`、`square.and.pencil`）；iOS < 26 使用 `.ultraThinMaterial` + 0.5pt 描边降级。
- 顶栏图标使用 `@ScaledMetric` 随 Dynamic Type 缩放，保留 `accessibilityLabel`、轻触感与 spring 状态动画；侧栏打开时隐藏右侧操作胶囊，由抽屉关闭按钮接管。
- 移动端模型选择统一放在 WebView「设置 → 当前模型」，不在原生顶栏重复实现模型菜单，避免原生壳与浏览器/Android 行为不一致。

### 验证状态

- **未编译、未运行**：当前环境为 Windows，没有 `xcrun` / Xcode / iOS Simulator；不能确认当前 SwiftUI 源码可编译或交互正常。
- 仓库之前的 CI 成功记录（iOS IPA、XCUITest、Simulator Matrix）属于 v0.1.5 之前版本，不代表当前未提交源码。
- 下一步（需 macOS）：编译当前工程 → iPhone 13 / 当前 iPhone 模拟器浅/深色截图 → 运行 XCUITest 点击级回归 → 检查安全区、Liquid Glass 与键盘状态；未通过前不将本轮原生顶栏标为完成。

## 2026-12-15 物理真机观察与待编译修复（Pinky）

- 已在 iPhone 13 物理真机（iOS 27.2.1）上对已安装 Chat Demo 0.1.5 完成原生顶栏、抽屉、搜索、自动朗读、新对话、系统 TTS、设置弹层显隐和后台/前台恢复的探索性测试；详见 `docs/qa/REAL_DEVICE_TEST_REPORT_2026-12-15.md`。
- 真机确认两项需原生层处理的问题：
  - 深色主题下主聊天键盘 accessory bar 仍为浅色：`WebView.swift` 的 theme 分支补充 `webView?.overrideUserInterfaceStyle = style`，让 WKWebView 自身跟随应用主题，而不只设置宿主窗口。
  - 导出分享面板显示 `UUID-文件名`：`WebView.swift` 新增 `temporaryDownloadURL(filename:)`，每次导出创建独立临时目录，但保留原始文件名，避免共享面板显示 UUID 前缀。
- 上述两项目前仅完成源码修改（已包含在后续 CI 构建的 `build 6` IPA 中），物理真机测试针对已安装 0.1.5，仍需新 IPA 真机复测；物理真机观察到的消息安全区、空闲附件按钮、键盘遮挡附件面板等 Web/WebView 修复已通过浏览器回归验证。

## 2026-12-16（build 8 · Keychain 回退保护、桥接排队、无键盘辅助条与 5/5 CI 绿灯）

- **原生侧改进（`ios/ChatDemo/App.swift`、`WebView.swift`、`Info.plist`、`project.pbxproj`）**：
  - 版本号升至 `build 8`。
  - `WebView.swift` 新增 `disableWKWebViewInputAccessoryBar` 隐藏表单上方冗余 `^ v ✓` 工具条；`SecureKeychain` 新增受保护应用私有回退文件 `Library/Application Support/sola-secure-keys.plist`（`.completeFileProtectionUntilFirstUserAuthentication` + `isExcludedFromBackup = true`）并向 JS 返回 `"ok"`/`"err"`，解决 Sideloadly 重签名无 Keychain entitlement 时无法持久化 API Key 问题。
  - `App.swift` 对齐 ChatGPT iOS 欢迎/语音/会话三态原生顶栏（无痕模式增加活跃圆形底highlight、`NativeBridgeModel` 统一以 React `nativeState` 为权威状态），新增冷启动 `pendingCalls` 队列并在首帧 `nativeState` 到来时 `flushPendingCalls()`，防止启动期点击顶栏丢失指令。
  - `ChatDemoUITests.swift` 更新欢迎态语音/无痕与沉浸语音回归用例；Web 侧同步去掉按住说话按钮 `aria-pressed` 以便 WebKit Accessibility 正确暴露为按钮。
- **CI 验证（`Chruix/chat-demo-ios` commit `aa5423d`）**：
  - `Build iOS IPA` (`#49719213642`) **success** → `build/ios-build8-ipa/ChatDemo.ipa`（`4,854,762` 字节，SHA256 `D8565643AC61727692A8FF557EC653ACA376E0425F9FC684DE68B987927E47DE`）；
  - `iOS Native UI Tests` (`#49719213633`) **success**；
  - `iOS Simulator Matrix` (`#49719213586`) **success**（已下载并目视核对 `build/build8-ci/ios-simulator-matrix/ios-iPhone_17_Pro-{light,dark}.png`）；
  - `Web E2E Tests` (`#49719213671`) **success**；`Build Android APK` (`#49719213776`) **success**。
- **未验证边界**：物理真机（iPhone 13）仍需用户通过 Sideloadly 安装 `build 8` IPA 后用 Pinky 复测 Keychain/回退存储、菜单/抽屉/表单防裁切、键盘安全区、弹簧动效与语音模式。

## 2026-12-16（S5 · SolaShortcuts App Intents / URL Scheme / Documents 快照桥，build 6）

- `ios/ChatDemo/SolaShortcuts.swift`：新增符合 iOS 16+ 签名规范的 `AskSolaIntent`（打开 Sola 并带入提问）、`StartVoiceSolaIntent`（直接进入语音对话）与 `SolaShortcuts: AppShortcutsProvider`；通过主线程 `@MainActor func consumePendingLaunchAction()` 与 `SolaLaunchInbox` 缓冲冷启动期间触发的动作。
- `ios/ChatDemo/App.swift` & `Info.plist`：注册 `sola://` URL Scheme（支持 `sola://ask?q=...` 与 `sola://voice`），`.onOpenURL` 与 `nativeReady` 监听就绪后派发给 `window.__chatDemoNativeBridge.openPrompt(...)` / `setVoiceMode(true)`；版本号升至 `build 6`。
- `ios/ChatDemo/WebView.swift`：新增 `saveSnapshot` 原生 bridge，将加密快照原子写入应用 Documents（兼容「文件」与 iCloud Drive）。
- 本地已验证 `pnpm ios:sync` 与 `nativeBridge.openPrompt` E2E（96/96 + 42/42 WebKit）。
- **CI 验证（`Chruix/chat-demo-ios` commit `b43b6f6`，对应本地 `d714b61`）**：
  - `Build iOS IPA` (`#49628010021`) **success**（`macos-26` / Xcode 26.6，Sola `0.1.5 build 6`，产物下载至 `build/ios-s5-build6-ipa/ChatDemo.ipa`，`4,862,308` 字节，SHA256 `9662019500BEC3CAC49832724215534DF689FB853737FAE47E622BB99C7DA883`）；
  - `iOS Native UI Tests` (`#49628010210`) **success**（浅色 2/2 54.6s、深色 2/2 49.6s）；
  - `iOS Simulator Matrix` (`#49628010098`) **success**（已下载并目视核对 `build/s5-ci/ios-simulator-matrix/ios-iPhone_17_Pro-{light,dark}.png`，浅/深双主题下 `VoiceOrb` 圆形边缘清晰锐利、Liquid Glass 顶栏与极简画布无回归）。
- **未验证边界**：真实 Face ID 传感器锁定、Siri 语音/捷径App 真机唤起、真实麦克风免提 VAD 与导出演示仍需物理 iPhone 侧载安装 IPA 后实测。

## 2026-12-16（build 9 · 全屏 1:1 滑动抽屉同步隐藏、单颗欢迎态无痕顶栏、XCUITest 同步与 5/5 CI 绿灯）

- **原生侧改动（`ios/ChatDemo/App.swift`、`WebView.swift`、`Info.plist`、`project.pbxproj`、`ChatDemoUITests.swift`）**：
  - 版本号升至 `build 9`。
  - **移除旧 18pt 极窄左缘 `DragGesture`**：抽屉右滑/左滑交由 WebView 全屏 1:1 跟手物理追踪，通过 `WebView.swift` 新增 `drawerDrag` bridge 消息同步 `NativeBridgeModel.drawerDragging`；抽屉打开、`drawerDragging`、或 `ModelEffortSheet` / `AttachmentSheet` 展开时隐藏 SwiftUI `NativeTopBar`，推开右侧卡片顶部由 Web `.drawerCloseCircle`（`关闭边栏`）精准接管。
  - **欢迎态顶栏精简**：`LiquidGlassTopBar` 与 `LegacyTopBar` 欢迎态右上角由双按钮胶囊收敛为单颗圆形无痕切换按钮（`eye.slash` / `eye.slash.fill` + 活跃态淡底反馈），避免与输入区右下角「开始语音」按钮重复。
  - **XCUITest 同步更新**：`ChatDemoUITests.swift` 改由欢迎页输入区右下角「开始语音」验证沉浸语音模式，由右侧卡片「关闭边栏」验证抽屉收合。
- **CI 验证（`Chruix/chat-demo-ios` commit `7e32ab0be560a2ad86ff4bbd5a4dc67f8bb92419`）**：
  - `Build iOS IPA` (`#49763646282`) **success** → `build/ios-build9-ipa/ChatDemo.ipa`（`4,855,402` 字节，SHA256 `8DD3C8E676BC59CDF6176248255A6832D47254778568E3E515D98C13C299E80C`）；
  - `iOS Native UI Tests` (`#49763646410`) **success**；
  - `iOS Simulator Matrix` (`#49763646497`) **success**（已核对 `build/build9-ci/ios-simulator-matrix/ios-iPhone_17_Pro-{light,dark}.png`）；
  - `Web E2E Tests` (`#49763646654`) **success**；`Build Android APK` (`#49763646503`) **success**。
- **未验证边界**：`build 9` 物理真机体验待用户通过 Sideloadly 安装后用 Pinky 在 iPhone 13 物理真机上实机确认。

## 2026-12-15 当前工作区 IPA 编译验证

- 已将当前提交树推送到 `Chruix/chat-demo-ios` `main`（`52a0182`），触发 **Build iOS IPA #49509562006**：success（40s，macos-26 / Xcode 26.6，Build web app、Sync web assets、Build unsigned app、Package IPA、Upload IPA 全通过）。
- 这说明当前 `App.swift` 与 `WebView.swift` 源码已通过 Xcode Release 编译；上一节“未编译”状态由本次 CI 结果更新为**已编译**。
- 产物下载到 `build/ios-direct-port/ChatDemo.ipa`（2,753,507 字节，SHA256 `CC918D08...DDB0`）；Info.plist 为 Chat Demo / com.chruix.chatdemo / 0.1.5 / build 2 / iOS 16.0，包内 Web 资源包含新 UI 标记。
- 仍未验证：当前包未安装到 iOS Simulator / 物理真机；原生顶栏仍为上一轮源码，不含空白态分段/圆形操作变体；未发布新 GitHub Release。

## 2026-12-16（S3 · 路线 B 原生壳升级：DrawerGlyph / 空白态原生分段 / 边缘手势 / Face ID / 原生语音识别）

- **原生壳升级**：
  - `ios/ChatDemo/App.swift`：左侧菜单按钮改为 `DrawerGlyphIcon`（两道错位圆角横杠，打开侧栏切换 `xmark`）；欢迎态右侧操作区切换为 Liquid Glass 分段「对话 / 语音」胶囊（iOS < 26 `.ultraThinMaterial` 降级），对话态保留「自动朗读 + 新对话」胶囊；新增左缘 `DragGesture` 右滑拉开侧栏、右滑关闭；新增 `BiometricLockOverlay`（Face ID / Optic ID / 密码锁定，应用进入后台模糊遮罩并锁屏）。
  - `ios/ChatDemo/WebView.swift`：新增 `haptic`、`biometricLock` bridge 与 `NativeSpeechManager`（`SFSpeechRecognizer` + `AVAudioEngine`），将系统语音转文字注入 `window.__chatDemoNativeSpeech`。
  - `ios/ChatDemo/Info.plist` / `project.pbxproj`：应用显示名更名为 `Sola`，构建号升至 `build 5`，补齐 `NSFaceIDUsageDescription` 与 `NSSpeechRecognitionUsageDescription`。
  - `src/services/voice/nativeSpeech.ts` + `src/services/nativeBridge.ts` + `VoiceServiceSettings.tsx` / `useVoiceInput.ts` / `PersonalSettings.tsx` / `MobileSettingsSheet.tsx`：对接原生长按语音、触觉反馈与 iOS 独占「面容 ID / 密码锁定」开关。
- **CI 验证与本轮修复（2026-12-16）**：
  - 推送 `Chruix/chat-demo-ios` `main` (`2b09aec`)：**Build iOS IPA** (`49616237779`) success、**iOS Native UI Tests** (`49616237925`) success、**iOS Simulator Matrix** (`49616237927`) success、**Build Android APK** (`49616237869`) success。
  - 人工核查 iOS 26 模拟器真机截图（`iPhone 17 Pro` light/dark）发现 `VoiceOrb` `.cloud` `filter: blur(0.6px)` 在 WebKit 下溢出 `.orb` 圆角呈现微弱方角；已在 `VoiceOrb.module.css` 为 `.orb` 补 `clip-path: circle(50%)`、为 `.cloud` 补 `border-radius: 50%`。
  - 修复 `Web E2E Tests` (`49616237898`) 唯一失败点：`usePresence.ts` 改为同步派生 `mounted` 与 `closing`，消除首帧竞态；修复 `tests/e2e/interaction-regression.spec.ts:106` 未 seed API 配置直接 `goto('/')` 触发首次引导弹层导致 `--native-top-extra` 为 `0px` 的用例竞态。
  - 本机复测：`pnpm test:e2e:webkit` **42/42 通过**；`PW_CHANNEL=msedge pnpm exec playwright test tests/e2e/ui-audit.spec.ts --project=mobile-light` **10/10 通过**。待本轮修复推送 `ios/main` 后复核全套 CI 绿灯及新 Simulator 截图。
