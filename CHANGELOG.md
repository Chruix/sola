# CHANGELOG

## 0.2.0 (`build 12`) — UI 统一对齐 `chatgpt-ios-ui`、全模型思考深度与内置联网搜索（2026-12-16）

### Added & Changed
- **全模型/全协议思考深度与免配置内置联网搜索**：
  - `ModelCapabilities.resolve` 与 `APIClient.swift` 为所有协议与模型开放思考强度调节：`effort == .off` 显式下发 OpenAI `reasoning_effort: "none"`、Anthropic `thinking: {"type": "disabled"}`、Gemini `thinkingBudget: 0`（并支持 HTTP 400 自动剥离重试）；`low / medium / high` 映射真实推理参数与预算。
  - 新增零配置 `BuiltInWebSearchService`（`cn.bing.com` / `www.bing.com` RSS + Wikipedia）与多轮客户端 `web_search` / `read_url` 工具循环（保持 `tools` 定义并附加终轮引导消除 `<｜DSML｜>` 标签泄漏，不支持 tools 时自动降级前置搜索上下文注入），并在消息卡片展示检索状态与来源引用标签。
- **`chatgpt-ios-ui` 视觉与交互深度统一**：
  - `GlassHelpers.swift` 与 `SettingsViews.swift` 采用统一 `SolaGroupCard`、`SolaSettingsRow`、`SolaRowDivider` 与分组间距（修复设置分组头 `-18` 负边距裁切及 `+` 菜单行折行），`StreamingPulseDot` 替代无思考转圈动画，左对齐工具栏启用 `ChatCopySymbol`、`VoiceBarsIcon` 并把模型/用量/费用元信息移入 `···` 菜单，新增自由选字（`SelectTextSheet`）、朗读浮条（`ReadAloudMiniBar`）、全屏编辑框（`ExpandedComposerSheet`）与原位 `Edit message` 编辑态；
  - `ChatStore.swift` 新增 40ms 流式节流合并、流式跳过正则高亮防抖、智能吸底与悬浮 `↓` 按钮；提示词预设支持设置页一键启用及 `+` 菜单快捷切换。

### Verification & Open Boundary
- 本地安全扫描 0 命中、`pnpm type` / `pnpm lint`（0/0，173 files）/ `pnpm test`（31/31）全通过；真实本地兼容网关验证 OpenAI/Anthropic 思考开关分档与两轮工具调用搜索生效。
- `Chruix/sola` `main` (`512c092`) 5/5 CI 全绿：`Build iOS IPA` (`#49808391439` → `build/ios-build12-ipa/Sola.ipa` `3,543,034` 字节)、`iOS Native UI Tests` (`#49808391443`)、`iOS Simulator Matrix` (`#49808391461`)、`Web E2E Tests` (`#49808391325`)、`Build Android APK` (`#49808391515`)，并已核对修复后的浅/深模拟器截图。
- 物理真机（iOS 侧载安装）实机体验待用户安装 `build 12` IPA 后复测。

## Unreleased — 路线 A · Sola `0.2.0 build 10` 纯原生 SwiftUI 重构与全功能对齐（2026-12-16，待编译验证）

### Added & Changed
- **纯原生 SwiftUI 架构切换（`ios/ChatDemo/`）**：移除主界面 `WKWebView` 与 `LocalSchemeHandler`，以 17 个原生 `.swift` 文件重构全部交互；iOS 26+ 使用 `GlassEffectContainer` + `.glassEffect(.regular.interactive())` 真液态玻璃，键盘弹出保留 10pt 呼吸间距，输入聚焦态无双边框割裂，开启联网搜索不改变输入胶囊形态；语音主球使用 Metal MSL 2.0 GPU 实时渲染。
- **富文本与全功能移植（对齐 Web 端 `src/`）**：
  - 富文本：`MathAndPreviewViews.swift` + `MarkdownView.swift` 支持块级/行内 LaTeX 数学排版、语法高亮与 >24 行折叠代码块、Mermaid 图表、GFM 表格/任务列表及按需沙盒 HTML/SVG 预览弹层。
  - 附件与协议：`AttachmentsService.swift` + `APIClient.swift` 支持多图压缩、PDFKit、纯 Swift DOCX 与代码文本提取，并接入 DeepSeek/OpenAI/Anthropic/Gemini `URLSession` 四协议流式与无 CORS 局域网直连。
  - 多模型协同与工具：`ChatStore.swift` + `SidebarView.swift` + `SheetsView.swift` + `SettingsViews.swift` + `AdvancedServices.swift` + `SpeechService.swift` 支持多版本 `< 1/N >`、换模型重答、双模型并发对比、消息分支、划词追问、收藏跳转、Token 费用估算、图片灯箱、3× 分享长图、`/` 斜杠指令与提示词库、Ollama/LM Studio 探测、自动历史浓缩、可配联网搜索、VAD 免提语音与 OpenAI TTS、`SOL1\x01` AES-256-GCM WebDAV 同步与 Documents 快照、HTTP MCP 工具与 Markdown/JSON 导入导出。

### Verification & Blocked
- 本地验证：`project.pbxproj` 17/17 `.swift` 注册无缺失且无残留 WebView 引用；`pnpm type`、`pnpm lint`（0/0，173 files）、`pnpm test`（31/31）、`pnpm build`（785 ms）均通过。
- CI 状态：`Chruix/chat-demo-ios` `baebfce4`（`#49775712037` 等）因 GitHub 账户账单/消费限额在 pre-job 阶段阻止运行；**SwiftUI 源码尚未经过 Xcode 编译、XCUITest、模拟器截图与真机验证**。

## Unreleased — build 9 对标 ChatGPT iOS 交互重构、高清 WebGL 动态球体与全屏跟手抽屉（2026-12-16）

### Changed & Fixed
- **高清动态 `VoiceOrb`**：`VoiceOrb.tsx` + `VoiceOrb.module.css` 升级为视网膜分辨率（`size * min(dpr, 3)`）60fps WebGL1 GLSL 液态丝绸/云场着色器（含 HD Canvas2D 回退与 `prefers-reduced-motion` 支持），去掉旧 `0.6px` 模糊滤镜，保持各强调色纯正视觉气质。
- **极简输入胶囊与仪表盘驱动思考深度**：`ThinkingGauge.tsx` 支持 `off / low / medium / high` 四档动态指针旋转与弧长展示；移动端删除 `.mobileModelPill` 与常驻地球按钮，点击仪表盘直接唤起 `ModelEffortSheet`，输入框统一为单行起手玻璃胶囊 `[ + | 发消息或按住说话 | 仪表盘 | 麦克风 | 语音/发送 ]`（多行/芯片/附件时平滑扩展，聚焦/失焦不再跳行），开启搜索后呈现可关闭 `智能搜索 ×` Chip；解除无 API Key 时对 `+` 面板的跳转拦截（仅上传/发送校验 Key）。
- **欢迎态顶栏去重与浮层协同**：`MobileHeader.tsx` 与 `App.swift` 欢迎态右上角仅保留单颗圆形无痕切换按钮；`nativeBridge.ts` 同步在 `modelSheetOpen`、`attachmentSheetOpen`、`sidebarOpen`、`drawerDragging` 时隐藏 `NativeTopBar`，并对齐 `ModelEffortSheet` 关闭按钮与 Background `aria-hidden` 隔离。
- **全屏 1:1 实时跟手滑动抽屉**：`App.tsx` + `Sider.module.css` + `mobileSiderState.ts` 移除窄左缘手势，支持主页面中段任意位置左右拖拽 1:1 实时推动画面（圆角 `0→54px` 与抽屉视差 `-22px→0px`，速度/阈值吸合，拉出即收起键盘，`Sola` + 搜索对齐状态栏顶线，右侧推开卡片顶角保留圆形 `=` 关闭按钮）。

### Verification
- `pnpm type` / `pnpm lint`（173 files, 0/0） / `pnpm test`（31/31） / `pnpm build` / `ios:sync` / `android:sync` 全通过。
- Edge E2E **96/96**、Edge UI Audit（`build9-audit`）**30/30**、WebKit E2E **54/54** 全通过。
- GitHub Actions `Chruix/chat-demo-ios` `7e32ab0` **5/5 核心工作流绿灯**：`Build iOS IPA` (`#49763646282` → `build/ios-build9-ipa/ChatDemo.ipa`，`4,855,402` 字节，SHA256 `8DD3C8E676BC59CDF6176248255A6832D47254778568E3E515D98C13C299E80C`)、`Build Android APK` (`#49763646503`)、`iOS Native UI Tests` (`#49763646410`)、`iOS Simulator Matrix` (`#49763646497`，已核对 `iPhone 17 Pro` 浅/深截图)、`Web E2E Tests` (`#49763646654`)。

### Not verified
- `build 9` 物理真机（iPhone 13）实机交互手感与真机渲染待用户通过 Sideloadly 安装后用 Pinky 复测；CI `Android Emulator Test` (`#49763646379`) 因模拟器启动超时未取得安卓运行时结果。

## Unreleased — build 8 真机交互打磨、弹簧物理动效、密钥可靠持久化与全站浮层防裁切（2026-12-16）

### Fixed
- **密钥持久化与启动体验**：`WebView.swift` 的 `SecureKeychain` 支持无 Keychain entitlement（侧载重签名 `-34018`）时自动降级到应用私有受保护 `sola-secure-keys.plist`，`settings.ts` 增加 `writeSecureApiKey` 回读验证并在失败时保留在 `localStorage` 避免静默丢失；移除启动自动弹出配置页与点击无 Key OpenAI 卡片的强弹编辑窗。
- **全站浮层与布局裁切**：重构 `anchored.ts` 统一 `maxHeight` 分支左右 `clampLeft`、非缩放宽高测量及上下翻转，修复对话「更多」菜单向左裁切及侧栏会话菜单/选择器边缘溢出；修复 `SessionItem` / `Sider` 与 `Modal` / `Settings` / `MobileSettingsSheet` 抽屉和弹窗左缘裁切及横向滚动条；修复 `AttachmentSheet` 未选中能力误显勾选 `✓`、`PersonalSettings`「新建提示词」按钮被挤压、`ArenaCompare` 移动端标签右侧溢出、`SearchPanel` 安全区与原生顶栏冲突、375px 输入栏间距及 `.mobileModelPill` 宽度平衡，并对齐 `MobileHeader` 会话顶栏按钮顺序、为背景主区域补充 `aria-hidden`。
- **iOS 键盘与原生桥**：软键盘弹出时 `--safe-bottom` 归零并通过 `disableWKWebViewInputAccessoryBar` 隐藏 `^ v ✓` 表单工具栏；`App.swift` & `WebView.swift` 增加冷启动 `pendingCalls` 桥接排队 `flushPendingCalls()`、无痕模式活跃圆底反馈，移除 `.voiceMicCircle` `aria-pressed` 以便系统识别为按钮。

### Changed
- **ChatGPT iOS 风格与弹簧动效体系**：全站引入 `--ui-spring` / `--ui-spring-bouncy` / `--ui-spring-sheet` 统一物理缓动；重做抽屉视差与左滑收起、设置 Push/Pop、悬浮菜单与输入框过渡；修复 `VoiceOrb` 音量变化导致云场动画重置的缺陷并支持语音模式 168px 缩放形变；新增 `ModelEffortSheet` 4 档思考强度滑块与悬浮玻璃模型选择器，映射到 OpenAI `reasoning_effort`、Anthropic `budget_tokens` 与 Gemini `thinkingBudget`（DeepSeek 原生剥离）。

### Verification
- `pnpm type` / `pnpm lint`（173 files, 0/0） / `pnpm test`（31/31） / `pnpm build` 全通过。
- Edge E2E（74/74 + UI Audit 10/10 + post-fix 10/10）与 WebKit E2E（52/52 + post-fix 20/20）全通过。
- GitHub Actions `Chruix/chat-demo-ios` `aa5423d` **5/5 核心工作流绿灯**：`Build iOS IPA` (`#49719213642` → `build/ios-build8-ipa/ChatDemo.ipa`，`4,854,762` 字节，SHA256 `D8565643AC61727692A8FF557EC653ACA376E0425F9FC684DE68B987927E47DE`)、`Build Android APK` (`#49719213776`)、`iOS Native UI Tests` (`#49719213633`)、`iOS Simulator Matrix` (`#49719213586`，已核对 `iPhone 17 Pro` 浅/深截图)、`Web E2E Tests` (`#49719213671`)。

### Not verified
- 物理真机（iPhone 13）实机行为待用户通过 Sideloadly 安装 `build 8` IPA 后用 Pinky 真机复测。

## Unreleased — Sola 品牌焕新与 S1–S5 全功能升级（2026-12-16）

### Added
- **S1–S2 品牌与极简动态**：独立品牌 **Sola（素语）**、浅色「素白瓷影 v2」与深色「曜石晨光 v2」无 Alpha 双适配图标；默认极简素墨 + 4 套克制强调色（`monochrome / amber / terracotta / sage / mist`）；`VoiceOrb` 呼吸云场与纯黑深色首屏；`usePresence` 同步退场动画与 `Aria-hidden` 隔离；统一 1.8px 线性图标集并移除 `lottie-web`（主包 `894 KB` → `570 KB`）。
- **S3 iOS 路线 B 原生壳**：`DrawerGlyphIcon`、欢迎态原生 Liquid Glass「对话 / 语音」分段胶囊、左缘向右拉开侧栏手势、Face ID / 密码锁与后台模糊遮罩、`SFSpeechRecognizer` 原生 ASR 与触觉反馈（CI `37b8092` 全部 5 项工作流通过并经模拟器视觉核对）。
- **S4 多模型协同与高频极简体验**：换模型重答、按需双模型并排/分页对比（`ArenaCompare`）、无痕临时对话、`/` 指令与预设面板、助手划词浮动追问/解释/翻译、消息节点分叉、辅助模型与超限智能浓缩（`compaction.ts`）、已知单价费用估算、HTML/SVG 严格沙盒 Live Preview（绝不混用 `allow-same-origin`）与长代码折叠、会话置顶/Markdown 导出/Canvas 2x 分享长图、搜索高亮与书签跳转、图片灯箱、URL 一键抓读、桌面快捷键。
- **S5 语音/同步/发现/工具与捷径**：免提连续语音（VAD 状态机、实时音量驱动 VoiceOrb、句子切分 TTS 与开口打断）、可选端到端 PBKDF2+AES-256-GCM WebDAV 同步与 iOS `saveSnapshot` 文档落地、局域网 Ollama / LM Studio 探测、可选 HTTP MCP JSON-RPC 工具（默认关闭隐藏）、iOS `SolaShortcuts.swift` App Intents 与 `sola://` URL Scheme（build 6）。

### Verification
- `pnpm type`、`pnpm lint`（172 files, 0/0）、`pnpm test`（29/29）、`pnpm build`（706ms）、`pnpm ios:sync`、`pnpm android:sync` 全通过。
- Edge E2E（3 视口全覆盖）**96/96** + UI Audit **10/10** + WebKit E2E **42/42** 全通过（148/148）。
- GitHub Actions `Chruix/chat-demo-ios` `b43b6f6` 最终 CI 验证通过：`Build iOS IPA` (`#49628010021`，`build/ios-s5-build6-ipa/ChatDemo.ipa` `4,862,308` 字节，SHA256 `9662019500BEC3CAC49832724215534DF689FB853737FAE47E622BB99C7DA883`)、`Build Android APK` (`#49628010031`)、`iOS Native UI Tests` (`#49628010210`，light 2/2 & dark 2/2)、`iOS Simulator Matrix` (`#49628010098`，iPhone 17 Pro 浅/深截图目视核对无回归)、`Web E2E Tests` (`#49628010111`，132/132 通过)。

### Not verified
- 物理 iPhone 真机侧载测试（真实 Face ID 传感器、Siri/捷径真机唤起、真实麦克风免提 VAD 与 `build 6` 真机导出分享面板）待实体机安装 IPA 后实测。
- `Android Emulator Test` (`#49628010007`) 因 CI 模拟器启动超时（`Timeout waiting for emulator to boot`）失败；`Deploy GitHub Pages` (`#49628010032`) 因仓库 Pages 权限设置受限。

## Unreleased — P10 系统提示词库与模型发现选择器（2026-12-15）

### Added
- 系统提示词库：`SystemPromptPreset` 多条命名提示词（新建/编辑/删除/启用），`{{date}}`/`{{time}}`/`{{model}}` 变量发送前解析；旧 `chat-demo:system-prompt` 首次加载自动迁移为「我的提示词」预设。界面在设置→个性化（`SystemPromptSettings.tsx`）。
- 模型发现：设置→模型与 API 的「获取模型」改为可搜索复选选择器（`ModelPickerModal.tsx`）：已配置预勾选，搜索过滤，全选/取消全选只作用于可见结果，「更新列表」才写回 models；未列出的已配置模型保留，空列表禁用，候选去重。纯函数 `mergeModelSelection`。
- 新增单测 `src/services/api/__tests__/promptModelSelection.test.ts`（3）与 E2E `tests/e2e/p10-prompt-model.spec.ts`（2×3=6）。

### Changed
- `ApiSettings.tsx` 的获取模型结果不再用内联 chips 直接改输入框；取消失败不改草稿。`store.ts` 的 system prompt 发送前做变量解析。

### Verification
- `pnpm type` 通过；`pnpm lint` 0/0（158 files）；`pnpm test` 19/19；`pnpm build` 通过。
- `p10-prompt-model.spec.ts` 6/6 passed；全量 Playwright 105 tests：103 passed + 2 个 Windows 截图落盘 UNKNOWN 单跑 4/4 通过。

## Unreleased — chatgpt-ios-ui UI 直接移植（2026-12-15）

### Added
- 新增 `VoiceOrb`（翻译参考 `VoiceCloudField` 分形云场）、`ThinkingGauge`、`composerUiState` 与参考风格线性 SVG 图标；空白态欢迎页改为 96px VoiceOrb + 玻璃 CTA「开始语音」，复用真实按住说话语音输入。
- 空白态顶栏改为 44px 圆形菜单 + 72×39 分段胶囊（真实「对话 / 语音」模式）+ 圆形自动朗读；会话态保留新对话 + 自动朗读操作胶囊。

### Changed
- 输入区/附件：会话空闲态 52px 玻璃胶囊（总水平内缩 34px），展开态 28px 表面/12px 内边距；主按钮按空闲语音/可发送上箭头/回复中停止切换；附件气泡改为 280px/48px 圆角、68px 行高、44px 圆形图标，含真实附件与能力开关。
- 抽屉改为下层直角抽屉 + 主界面右移裁切 54px 圆角 + 8% 白色遮罩点击关闭；移动设置改为全屏页面，根页右上关闭/子页左返回，72px 头像、26px 卡片、52px 行高、52px 缩进分隔线及线性图标。
- 消息等待指示改为单个 11px 圆点，助手操作区间距/底部留白对齐参考；Markdown/公式/代码/引用/流式渲染保留现有真实实现。
- 文档：新增 `docs/qa/UI_DIRECT_PORT_PLAN.md`，更新 `DESIGN_SYSTEM.md`、`docs/ARCHITECTURE.md`、`THIRD_PARTY_NOTICES.md`、`ROADMAP.md`、`docs/PROGRESS.md`、`TESTING.md`、`docs/qa/UI_REFACTOR_REPORT.md`。

### Verification
- `pnpm type`、`pnpm lint`（0 warnings / 0 errors）、`pnpm test`（16/16）、`pnpm build` 全部通过。
- `PW_CHANNEL=chrome pnpm test:e2e`：**84/84 通过**（约 4.0 分钟）。
- `UI_CAPTURE_STAGE=direct-port-1` UI 审计 10/10 场景通过，最终证据整理为 `docs/qa/screenshots/ui-refactor/direct-port-final/`（70 张），已人工检查移动浅/深色核心页面与桌面页面。
- GitHub Actions **Build iOS IPA #49509562006** success（40s，macos-26 / Xcode 26.6，源码 `Chruix/chat-demo-ios` `52a0182`）；未签名 IPA 下载至 `build/ios-direct-port/ChatDemo.ipa`，2,753,507 字节，SHA256 `CC918D082A21E22AE7C48EB9F1DD76B68D56ECD21AA92D8A1131E0FC68D1DDB0`，Info.plist 0.1.5 build 2 / iOS 16.0，包内 Web 资源含新 UI 标记。

### Not verified
- 本机无 Xcode / iOS Simulator / Android Emulator；当前 Swift 源码已通过 CI Release 编译，但新 IPA 未安装到模拟器/真机，未发布新 Release，不能表述为真机通过；iOS 原生顶栏仍不含空白态分段/圆形操作变体；E2E 仍使用本地 mock HTTP/SSE。

### Fixed — 2026-12-15 用户反馈（动画 / 交互）
- **动画消失根因**：`App.module.css` 的 `@media not all and (min-width:768px) and (prefers-reduced-motion:reduce)` 恒真，覆盖 `.main { transition:none }`；改为基础过渡 + 独立的 `@media (prefers-reduced-motion:reduce)`。抽屉 380ms 推入/回退与 54px 圆角恢复。
- **点击被吞**：`ChatInput` textarea 失焦立即把非空会话收起为 compact，导致点同区 +/麦克风/思考/搜索/主按钮时原位重排、首次点击丢失；改为 140ms 延迟检查 activeElement 的 blur 定时器。
- 补齐 Modal/Menu/settings overlay/settings page 入场动画（含 reduced-motion 关闭）；外观行移除错误的上/下 chevron；语音按钮可访问名区分（开始语音对话 / 开始语音 / 语音输入）；原生顶栏隐藏时 `--native-top-extra` 归零。
- 新增 `tests/e2e/interaction-regression.spec.ts` 5 用例×3 projects；最终 Playwright 99/99。iOS 构建号升至 build 3。

## Unreleased — UI/UX 专项重构（2026-12-15）

### Changed
- 以 MIT 许可的 `chatgpt-ios-ui`（commit `dc6e6a5`）为视觉参考重建 `DESIGN_SYSTEM.md`：钴蓝强调色 `#3863F2`、浅色纯白/深色纯黑画布、SF Pro / PingFang SC 系统字体栈、17/24 正文、17/25 Markdown、22px 用户气泡、28px 展开输入区、26px 设置卡片、52px 设置行高。
- WebView 核心页面统一：空白态、移动顶栏、输入区、附件面板、侧栏、设置首页与子页、模型/API 配置、菜单、删除确认、Toast、Markdown/代码/公式；新增「设置 → 当前模型」跨壳模型入口。
- 新增 `THIRD_PARTY_NOTICES.md` 记录参考项目与 MIT 许可；同步更新 `AGENTS.md`、`ROADMAP.md`、`docs/ARCHITECTURE.md`、`docs/PROGRESS.md`、`TESTING.md`、`docs/IOS_NATIVE.md` 与 `docs/qa/UI_REFACTOR_REPORT.md`。
- `ios/ChatDemo/App.swift` 顶栏源码调整为左侧圆形玻璃菜单 + 右侧操作胶囊（iOS 26 `GlassEffectContainer` / `.glassEffect`，旧系统 `.ultraThinMaterial`）。**当前环境无 Xcode，未编译/未模拟器验证。**

### Fixed
- 深色首屏旧灰背景：`src/index.html` theme-boot 从 `rgb(21,21,23)` 改为纯黑 `rgb(0,0,0)`；完整 E2E 由 63/69 恢复为 69/69。
- 移动输入区附件按钮位置与紧凑态文字 padding；语音设置选项组底部圆角丢失；设置头像青绿色；深色抽屉边界不可辨。
- 移动端同一 API 下多模型无法切换：设置页新增当前模型子页，复用 `selectModel()`，桌面保留快捷模型按钮。
- 物理真机（Pinky / iPhone 13）发现的原生壳顶部安全区、空闲态附件按钮不可点击、键盘遮挡附件面板、旧模型快照能力字段泄漏、设置滚动头部/键盘视口/滚动恢复、ASR system 占位选项、API 状态被 footer 遮挡、能力开关选中态透明等问题已修复；详见 `docs/qa/REAL_DEVICE_TEST_REPORT_2026-12-15.md`。
- `WebView.swift` 补充 WKWebView 主题 override，并以独立临时目录保留导出原始文件名（两项 Swift 修复未编译、未真机验证）。
- 使用帮助中英文“通用与外观”文案改为“应用”/“App”。

### Verification
- `pnpm type`、`pnpm lint`（0 warnings / 0 errors）、`pnpm test`（16/16）、`pnpm build` 全部通过。
- `PW_CHANNEL=chrome pnpm test:e2e`：84/84 通过（约 4.5 分钟）。
- `UI_CAPTURE_STAGE=after-12` UI 审计：10/10 场景通过，70 张最终截图；证据位于 `docs/qa/screenshots/ui-refactor/after-12/`，改造前位于 `before/`。
- Pinky 物理真机：iPhone 13 物理真机（iOS 27.2.1）对已安装 0.1.5 完成探索性回归，33 张截图位于 `docs/qa/screenshots/real-device-2026-12-15/`；发现 13 项，当前工作区 10 项 Web 修复已浏览器验证，2 项 Swift 修复待新 IPA 真机复测。

### Not verified
- 当前工作区无 Xcode / iOS Simulator / Android Emulator；当前 SwiftUI/`WebView.swift` 源码未编译，当前 Web 修复未装入新 IPA，不能表述为真机复测通过。此前 CI 成功记录不代表当前未提交源码。
- 真机使用局域网 mock HTTP/SSE，无真实第三方 API Key；导出/导入实际保存/选择、附件实际选择上传、DeepSeek ASR 成功识别、强杀冷启动与 Android 真机/模拟器仍未验证。

## 0.1.5 — 2026-12-15

### Fixed
- **iOS 原生顶栏修复（用户截图反馈）**：上一版 GitHub Release 仍为 v0.1.4-mobile.2 旧包（HTML 顶栏），导致安装后看起来没有原生 Liquid Glass；本次发布 v0.1.5 新 IPA。原生顶栏启动即渲染，固定标题基线并支持 Dynamic Type；加入 SF Symbol 替换动画、spring 交互与轻触感反馈；打开侧边栏时隐藏标题/右侧操作并下移抽屉，修复标题压住搜索框；从抽屉打开设置前关闭抽屉，关闭设置后原生顶栏正确恢复。
- **DeepSeek v4-pro 报错修复**：服务端提示 deepseek-v4-pro 不支持 deepseek_web_search、deepseek_read_url 与自动标题。getModelCapabilities 对 v4-pro 关闭 native search/autoTitle，请求不再发送 tools/title；未知模型若返回同类错误，未收到内容时自动去掉这些字段重试一次；自定义搜索开关在任意模型可用（provider=custom 时不发送 DeepSeek 原生工具）。
- title.ts 补 curly lint；Playwright 新增 v4-pro mock SSE 回归用例。
### Added
- XCUITest 目标 ChatDemoUITests + 共享 scheme + .github/workflows/ios-native-ui-tests.yml：真实点击原生按钮，验证 bridge 状态、设置弹层隐藏/恢复原生顶栏、标题与按钮不重叠；light/dark 两轮。
### Verification
- 本地：pnpm type、pnpm lint、pnpm test 14/14、pnpm build、Playwright 39/39。
- CI：Build iOS IPA #49456594862 success；iOS Native UI Tests #49456594740 success（light 35.145s，dark 26.497s）；Web E2E #49456594789 success；Build Android APK #49456594827 success；iOS Simulator Matrix #49456594737 success。
- 安装包：ChatDemo.ipa 2,756,348 bytes，SHA256 AB98E3A1B72826837E1EC862811314CE05C2130BB3EB245238DEB1D1476F9FD4；CFBundleDisplayName=Chat Demo，CFBundleShortVersionString=0.1.5，CFBundleVersion=2。

### 下一阶段 P4–P8（包含在本版本）
- P4 多模型协议：Google Gemini 原生协议适配器、vision 能力位、5 个新供应商模板、modelCapabilities 模型级能力推断、OpenAI reasoning_effort、Anthropic extended thinking。
- P5 多模态：OpenAI image_url / Gemini inlineData / Anthropic base64 inline 图片；pdfjs-dist + mammoth 本地 PDF/Word/TXT/MD 解析；Playwright 33→36 全通过。
- P6 语音：voiceService 设置（deepseek / openai-compatible / system），voice service 适配层，OpenAI 兼容 ASR/TTS，system TTS；系统 ASR 未实现。
- P7 搜索：searchService 设置 + searchWeb/readWebPage + formatSearchContext，custom search 注入 system context 并读首条网页；来源为文本编号。
- P8 对话：通用自动标题 fallback、modelParams(temperature,maxTokens)、contextBudgetTokens 截断、message.usage 显示。
- 文档体系：新增 ROADMAP.md、PRD.md、TESTING.md、CHANGELOG.md、docs/GAP_ANALYSIS.md；AGENTS.md 写入 9 条长期文档约束与文档地图；更新 ARCHITECTURE/DEVELOPMENT/PROGRESS。

## 2026-12-15

### Added
- iOS 26 SwiftUI 原生 Liquid Glass 顶栏（GlassEffectContainer/glassEffect/SF Symbols/accessibility）；iOS<26 ultraThinMaterial 降级；nativeBridge JS 双向桥；macos-26 + Xcode 26.6 + iOS26 Simulator 验证。
- QA 自动化：Playwright 24 tests 3 projects、web-e2e.yml、ios-simulator-matrix.yml、android-emulator-test.yml；QA_REPORT/DEVICE_MATRIX。
### Fixed
- 深色模式：mobile sider/ConversationSearch/AttachmentSheet 硬编码浅色改语义变量；theme-boot 防白闪；原生状态栏主题同步。
- 去品牌化：应用名 Chat Demo、替换 AppIcon、删官方链接/备案/退出登录、应用内服务协议/隐私/帮助/许可、设置 IA 重排、中性默认提示词。
### Changed
- 默认提示词改 Chat Demo 身份，备份文件名 chat-demo-history-日期.zip。
### Security
- API Key iOS Keychain / Android EncryptedSharedPreferences（前版） + 自动迁移。

## 0.1.4-mobile.2 — 2026-12-14
- 统一模型协议适配层（deepseek/openai/anthropic）、11 供应商模板、能力矩阵、系统提示词/聊天背景/字号、Android WebView 封装、iOS Keychain/Android EncryptedSharedPreferences、docs 系统。

## 0.1.4-mobile.1 — 2026-12-14
- 上述功能的上一版（v0.1.4-mobile.2 的前置发布）。

## 0.1.4 — 2026-11-24
- 上游 deepseek-ai/chat-demo v0.1.4 基线（MIT）。此前 commit：多 API 配置 / iOS 封装 / 官方 UI 对齐。
