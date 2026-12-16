# 架构说明

## 1. 总览

`chat-demo` 是纯静态的 React 18 + TypeScript + rspack 单页应用：没有应用后端，浏览器直接请求用户配置的模型 API。数据默认只存在本机：

- **localStorage**：API 配置（地址、Key、模型、协议）、界面偏好、系统提示词、聊天背景、字号。
- **IndexedDB（`chat-demo`）**：会话、分支全部消息、附件原件。
- **内存 / 文件**：历史导出 ZIP 由 `fflate` 生成并下载。

主要数据流：

```
ChatInput → sendMessage() → store.streamReply()
  → prepareFiles()（仅 deepseek 协议）
  → toRequestMessages()（内部 MessageParam[]）
  → streamChatMessage()  ── 按 ApiConfig.protocol 分派 ──▶  deepseek(client.streamMessage)
                                                        ├─▶  openai(streamOpenAIMessage)
                                                        └─▶  anthropic(streamAnthropicMessage)
  → AsyncGenerator<MessageStreamEvent>（统一事件）
  → applyEvent() 合并到 AssistantMessage.blocks
  → 渲染 / IndexedDB 持久化
```

**统一事件模型**：所有适配器都产出 `src/services/api/types.ts` 的 `MessageStreamEvent`（`message_start / content_block_start / content_block_delta / content_block_stop / message_delta / message_stop`）。回复归并、思考块、用量、分支、续写全部复用，不需要为每种协议复制一份状态机。

## 2. 统一模型适配层（`src/services/api/`）

| 文件 | 职责 |
| --- | --- |
| `protocols.ts` | `ApiProtocol = 'deepseek' | 'openai' | 'anthropic'`；能力矩阵 `API_PROTOCOL_CAPABILITIES`；端点 URL 规则 |
| `http.ts` | `ApiError`、`request`、`readErrorResponse`（共享，不依赖上层；避免循环依赖） |
| `client.ts` | DeepSeek 原生 Anthropic 兼容流（原有）、`verifyApiKey`、`fetchApiModels`、统一入口 `streamChatMessage` |
| `openai.ts` | OpenAI Chat Completions 兼容流式适配 |
| `anthropic.ts` | Anthropic 官方 Messages API 流式适配（`x-api-key` + `anthropic-version: 2023-06-01`） |
| `protocols.ts → API_PROTOCOL_CAPABILITIES` | `thinking / search / files / autoTitle` 四个能力位 |

### 2.1 协议能力矩阵（当前事实）

| 协议 | 深度思考开关 | 智能搜索 | 附件 | 自动标题 | 说明 |
| --- | --- | --- | --- | --- | --- |
| deepseek | ✅ | ✅ | ✅ Files API | ✅ | 原样保留上游全部能力 |
| openai | 隐藏（仍解析 reasoning_content） | 隐藏 | 隐藏 | 无 | OpenAI Chat Completions 兼容；兼容 OpenAI、OpenRouter、硅基流动、Ollama、LM Studio 等 |
| anthropic | 隐藏 | 隐藏 | 隐藏 | 无 | Anthropic 官方 Messages API |

> “隐藏”不是假功能：`ChatInput.tsx` 只渲染能力位为 true 的开关，绝不能向不支持的协议发送 `thinking / safety_check / tools / title` 等 DeepSeek 扩展字段。OpenAI 兼容服务如果自行输出 `reasoning_content` / `reasoning`，适配器仍会转成思考块展示。

### 2.2 OpenAI Chat Completions 适配细节

- URL：如果 `origin` 已以 `/v1` 结尾就原样用，否则补 `/v1`，再拼 `/chat/completions`；`/models` 同规则。
- 请求：`{ model, messages, stream: true, stream_options: { include_usage: true } }`。`latest_reminder` 内部角色会被跳过；`thinking` 等扩展字段不会发送。
- 响应：`choices[0].delta.content` → text_delta；`delta.reasoning_content` 或 `delta.reasoning` → thinking_delta；`finish_reason`：stop→end_turn、length→max_tokens、content_filter→refusal；`usage` 的 prompt/completion → input/output，`prompt_tokens_details.cached_tokens` → cache_read_input_tokens。
- 错误：HTTP 非 2xx 沿用 `ApiError('http'|'network')`；流内 `{"error":{"message"}}` → `ApiError('stream')`；非 SSE 响应 → `ApiError('protocol')`。

### 2.3 配置与迁移

`ApiConfig = { id, name, protocol, origin, apiKey, models[], model }`。`protocol` 为新增必填字段：

- 旧 localStorage 里没有 `protocol` 的配置在 `normalizeApiConfig()` 里回退 `'deepseek'`（向后兼容，不丢数据）。
- `createDefaultApiConfig()` 给默认配置写 `'deepseek'`。
- `apiModelsUrl(protocol, origin)`：deepseek `/models`；openai `/v1/models`；anthropic `/v1/models`。
- 供应商模板在 `providers.ts`（API_PROVIDER_PRESETS）：DeepSeek、OpenAI、Anthropic、OpenRouter、硅基流动、Kimi/Moonshot、智谱、通义千问、Groq、Ollama、LM Studio。模板只填协议、地址、示例模型，不带 Key。
- openai 协议允许空 API Key（Ollama / LM Studio 本地服务），校验在 `ensureApiKey` 与 `ApiSettings.validate` 中放宽；其他协议仍要求 Key。

## 3. 个性化设置（本次新增）

`useSettings` 字段：`systemPrompt`（当前自定义系统提示词文本）、`systemPromptPresets` / `activeSystemPromptId`（系统提示词库）、`chatBackground`（default|warm|mist|sage|image）、`chatBackgroundImage`（data URL）、`fontSize`（standard|large|xlarge）。

- 请求构造：`effectiveSystemPrompt()` 用自定义值优先（先经 `resolveSystemPrompt` 解析 `{{date}}` / `{{time}}` / `{{model}}`）；空时使用内置默认提示词「你是 Chat Demo，一个乐于助人的 AI 助手。」。
- 背景：`App.tsx` 的 `chatBackgroundStyle()` 给 frame 加低透明度渐变或 cover 图片（图片只存 local storage，不离开本机）。
- 字号：`document.documentElement.dataset.chatFontSize` + `global.css` 覆盖 `--dsw-font-markdown-*` 字体变量，只放大消息正文不放大控件。
- UI 在 `components/settings/PersonalSettings.tsx`，桌面端 SettingsDialog 通用页、移动端 MobileSettingsSheet 的字体/个性化页都接入。旧移动端占位选项（只有「标准」「默认」）已替换为真实控件。

### 3.1 系统提示词库与模型发现（P10，2026-12-15）

- `services/systemPrompt.ts`：`SystemPromptPreset { id, name, content, updatedAt }`、`resolveSystemPrompt(template, { now, model })` 解析 `{{date}}`（YYYY-MM-DD）、`{{time}}`（HH:mm）、`{{model}}`（当前模型 id），未知变量/缺 model 原样保留；`normalizeSystemPromptPresets` 清理坏条目。
- `services/settings.ts`：新增 localStorage 键 `chat-demo:system-prompt-presets` / `chat-demo:active-system-prompt-id`；旧 `chat-demo:system-prompt` 非空时首次加载迁移为名为「我的提示词」的预设并启用（不丢旧数据）。动作：`createSystemPromptPreset` / `updateSystemPromptPreset` / `deleteSystemPromptPreset` / `activateSystemPromptPreset`（删使用中的预设回到默认）。
- UI：`components/settings/SystemPromptSettings.tsx` 在个性化设置里显示「默认提示词 + 自定义提示词列表」，可新建/编辑/删除/点击启用（使用中徽标、内容预览、必填校验、删除确认）；弹窗与 setting 均复用 Modal/Button 语义样式。
- 模型发现：`services/modelSelection.ts` 的纯函数 `mergeModelSelection(configured, candidates, checked)` 实现「已配置预勾选、勾选追加、取消勾选移除、回复中未列出的已配置模型保留、重复候选去重」；`components/settings/ModelPickerModal.tsx` 是结果选择器（搜索框、复选框、等宽原始 id、已选数、全选当前可见结果、至少保留一个的禁用门）；`ApiSettings.tsx` 的 `fetchModels` 成功只打开选择器，点「更新列表」才写回 models 输入框，取消不改草稿。

## 4. 聊天与存储

- `services/chat/store.ts`：`streamReply()` 负责造请求、消费流、重试、状态更新；支持跨配置 `configOverride` 重答（`regenerateReply`）、并发双模型对比（`streamArena` / `chooseArenaReply`）、无痕会话（`ephemeral: true` 跳过 IndexedDB 持久化）以及节点分叉（`forkSessionFromMessage`）；`applyEvent()`（reply.ts）是唯一事件归并入口。
- `services/chat/compaction.ts` & `pricing.ts`：上下文超出 `contextBudgetTokens` 时可调用辅助模型（或手动 `/compact`）摘要早先轮次写入 `compactedSummary`，`toRequestMessages()` 自动跳过已浓缩轮次；`estimateUsageCost()` 按已知/自定义单价计算可选 Token 估算费用。
- `services/chat/exportSingle.ts`：单会话 Markdown `.md` 导出与基于 Offscreen Canvas 的 2x 分享卡片导出；历史全量 ZIP 仍由 `services/chat/history/` 负责。
- `services/chat/branches.ts`：消息分支；`services/chat/drafts.ts`：草稿与附件上传任务；`services/chat/db.ts`：IndexedDB（含置顶持久化 `pinSession`）。
- `components/markdown/CodeBlock.tsx`：HTML/SVG 实时预览采用严格沙盒 `<iframe>`（HTML 仅 `sandbox="allow-scripts"`、SVG `sandbox=""`，绝不授予 `allow-same-origin`）。
- `services/voice/vadVoice.ts` & `services/speech/readAloud.ts`：RMS 音量与 VAD 状态机（静音断句 / Barge-in 打断）+ 系统 TTS 按句切分排队（`splitTtsSentences`）。
- `services/sync/encryptedSync.ts`：浏览器端 Web Crypto `PBKDF2-SHA256` + `AES-256-GCM` 对历史 ZIP 快照加密后通过 WebDAV 同步（默认关闭，口令不落盘）。
- `services/api/localDiscovery.ts` & `services/tools/mcpClient.ts`：Ollama / LM Studio 局域网主动探测与可选 HTTP MCP JSON-RPC 工具集成（关闭时完全隐藏）。
- `services/api/speech.ts`、`services/speech/`：语音（仍是 DeepSeek 接口）。
- `services/attachments.ts`：附件上传目前仅 DeepSeek Files API 路径；其他协议按能力矩阵隐藏上传入口并 toast 提示。

## 5. 移动端封装

- iOS：`ios/` 已切换为 **路线 A 纯原生 SwiftUI**（Sola `0.2.0 build 10`，17 个 `.swift` 源文件，已移除 `WKWebView`/`LocalSchemeHandler` 主壳，仅保留按需在模态页预览 AI 生成 HTML/SVG 代码块的沙盒 `WKWebView`）。覆盖 `URLSession` 四协议流式（DeepSeek/OpenAI/Anthropic/Gemini）、Metal GPU 语音球体、iOS 26+ `GlassEffectContainer`、原生 Markdown/LaTeX/Mermaid/代码高亮与折叠、PDFKit/DOCX/图片附件、多模型对比与分支、`PBKDF2+AES-256-GCM` WebDAV (`SOL1\x01`)、Ollama/LM Studio 发现、HTTP MCP 及 VAD 免提语音。构建见 `.github/workflows/build-ios-ipa.yml`（当前因私有仓 GitHub Actions 账单限额阻塞，尚未由 Xcode 编译产出 IPA）。
- Android：`android/` 仍保留原生 WebView 封装（Kotlin + Gradle，WebViewAssetLoader 的 https origin、DOM storage、文件选择器、cleartext 本地模型）；`scripts/sync-android.mjs` 同步 dist；`.github/workflows/build-android-apk.yml` 构建 debug APK。

## 6. 测试

- `pnpm test`：19 个 node:test 单测（不依赖浏览器）：`adapters.test.ts` 16 个（协议 URL 规则、能力矩阵、OpenAI/Anthropic/Gemini 流、图片内联、PDF/DOCX 本地解析、语音/搜索适配、语音配置归一与自动标题）+ `promptModelSelection.test.ts` 3 个（P10：变量解析/提示词库规范化/mergeModelSelection）。
- 浏览器 E2E：Playwright 3 个 project（`desktop-light`、`mobile-light`、`mobile-dark`）共 105 个用例；覆盖欢迎页、协议能力门控、流式回复、附件/本地文档、个性化、主题持久化、移动无横向溢出、v4-pro mock 回归与完整 UI 审计、P10 系统提示词库与模型选择器。
- UI 审计：`tests/e2e/ui-audit.spec.ts` 在 390×844（dpr3）与 1280×800 下生成浅/深色核心页面、设置子页、当前模型、API 状态、富文本、键盘代理、侧栏、菜单/弹窗/Toast 截图；`UI_CAPTURE_STAGE` 控制证据目录。

## 7. API Key 的安全存储

- Web（无原生桥）：仍按原项目方案存 localStorage，并提示按站点 origin 隔离（同一用户的本地数据）；这是上游行为，未改变。
- iOS WKWebView：`WebView.swift` 的 bridgeScript 注入 `window.__chatDemoSecureStorage`（经 `window.prompt` 同步调用，Coordinator 的 WKUIDelegate `runJavaScriptTextInputPanelWithPrompt` 拦截 `chatdemo.secure.get/set:`），底层用 iOS Keychain（`kSecClassGenericPassword`，`kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly`，不进 iCloud）。
- Android WebView：`MainActivity` addJavascriptInterface `chatDemoSecure`（`@JavascriptInterface get/set`），底层 EncryptedSharedPreferences（Android Keystore AES256-GCM + AES256-SIV）。
- `settings.ts`：`getSecureStorageBridge()` 探测两个桥；存在时 `persistApiConfigs` 只把脱敏配置（apiKey 为空）写 localStorage，真实 Key 走桥；首次启动把旧 localStorage 明文 Key 迁入安全存储并覆盖为脱敏。无桥环境完全回退原 localStorage 行为。
- 未加密备份注意事项：iOS 已设置 ThisDeviceOnly；Android allowBackup=true 但 EncryptedSharedPreferences 的 key 不出 Keystore。

## 8. iOS 26 原生顶栏（Liquid Glass）

- App.swift: ContentView 用 ZStack 在 WKWebView 上方叠 NativeTopBar；NativeBridgeModel (ObservableObject) 保存 autoRead/sidebarOpen/title/nativeReady 并调用 webView.evaluateJavaScript 的 window.__chatDemoNativeBridge。
- iOS 26+: LiquidGlassTopBar 使用 GlassEffectContainer + .glassEffect(.regular.interactive(), in: .circle) 的 SwiftUI 原生玻璃按钮，SF Symbols（line.3.horizontal/xmark, speaker.wave.2.fill/speaker.slash.fill, square.and.pencil）；无 CSS 模糊/渐变/透明度冒充。
- iOS < 26: LegacyTopBar 降级系统 .ultraThinMaterial + 0.5pt 描边（非 Liquid Glass）；所有系统辅助功能标签 accessibilityLabel 均有。
- JS bridge: src/services/nativeBridge.ts 在 document.documentElement.dataset.nativeShell == 'ios' 时注册 window.__chatDemoNativeBridge.{toggleSidebar,toggleAutoRead,newChat,getState} 并向 webkit.messageHandlers.appBridge 发 nativeState；App.tsx 调 useNativeBridge；MobileHeader.tsx 在 nativeShell 下 return null；global.css 给 --safe-top 加 --native-top-extra:52px。
- WebView.swift bridgeScript 在 documentStart 设 dataset.nativeShell='ios'；Coordinator 处理 nativeState 更新 model；WebView UIViewRepresentable 接 NativeBridgeModel。
- 工作流：build-ios-ipa.yml / ios-simulator-matrix.yml 用 macos-26（Xcode 26.6 默认，iOS 26 SDK）与 iPhone 17 Pro / iPhone 17 / iPhone 17e Simulator；旧的 iOS<26 fallback 仍由同一工程部署目标 iOS16 编译。

## 9. 文档体系

见 AGENTS.md「文档地图」；路线 ROADMAP.md、需求 PRD.md、测试 TESTING.md、版本 CHANGELOG.md，证据 QA_REPORT.md / DEVICE_MATRIX.md / IOS_NATIVE.md。

## 10. UI 设计系统与混合壳边界

- **统一语义层**：`DESIGN_SYSTEM.md` 定义颜色、字体、间距、圆角、组件、动画与无障碍规则；WebView 在 `src/app/theme.css` 用 `--ui-*` 变量实现，并把旧 `--dsw-*` 变量映射到同一语义，避免上游样式继续产生第二套色板。
- **参考来源与直接移植**：MIT 许可的 `chatgpt-ios-ui`（commit `dc6e6a5`）是 iOS 26+ SwiftUI 库；当前项目为 React WebView + iOS 16+/Android/Web，故采用**组件级翻译移植**而不是链接 SwiftUI 包（原因与映射见 `docs/qa/UI_DIRECT_PORT_PLAN.md`）。已落地 `VoiceOrb`（翻译 `VoiceCloudField` 分形云场）、`ThinkingGauge`、参考式顶栏/欢迎页/输入区/附件气泡/抽屉推入/设置页面；强调色 `#3863F2`、浅色 `#FFFFFF`、深色 `#000000`。不复用其品牌、Logo、业务数据或未实现页面；许可见 `THIRD_PARTY_NOTICES.md`。
- **直接移植的共享状态**：`src/components/chatInput/composerUiState.ts` 用 zustand 共享移动端 `voiceMode`，使欢迎页 CTA、空白态顶栏分段与输入区按住说话进入同一真实语音输入路径；`AttachmentSheet` 复用当前真实附件选择与能力矩阵开关，不增加假功能。
- **原生/WebView 分工**：SwiftUI 负责窗口、主题、顶栏、系统玻璃、SF Symbols、触觉、文件选择与安全存储；WKWebView 负责聊天、Markdown、公式、代码、输入、附件、侧栏、设置与模型/API 配置。WebView 的半透明材质是跨平台降级，不宣称是 iOS 26 Liquid Glass。
- **模型选择位置**：移动端统一放在「设置 → 当前模型」，由 WebView 设置页读取 `apiConfigs` 并调用 `selectModel()`；这样 iOS 原生壳、Android 与浏览器行为一致。桌面输入区保留快捷 `ModelSwitcher`。原生顶栏不重复实现模型菜单。
- **渐进原生化**：先统一 WebView 视觉并保留现有桥，再评估设置导航和附件动作菜单迁移。任何 SwiftUI 迁移必须经过 macOS/Xcode 编译与模拟器交互验证，不以未经运行的代码作为完成证据。本轮 `App.swift` 顶栏源码已调整为左侧圆形菜单 + 右侧操作胶囊，但本机无 Xcode，状态为未验证。
- **跨层安全区**：`--native-top-extra` 与 `--safe-top` 是原生顶栏到 WebView 的唯一布局契约；原生顶栏隐藏时由页面状态桥更新，不通过魔法选择器互相猜高度。
- **视觉回归**：`tests/e2e/ui-audit.spec.ts` 在 iPhone 13 逻辑尺寸与桌面尺寸下生成深浅色核心页面截图；第一轮改造前证据在 `docs/qa/screenshots/ui-refactor/before/`、`after-12/`，直接移植最终证据在 `direct-port-final/`（70 张）。浏览器截图只验证 WebView，iOS 证据仍由模拟器工作流提供。
- **当前验证边界**：直接移植后 WebView 已通过 84/84 Playwright 与静态回归；当前 SwiftUI 源码未在本机编译（原生顶栏仍为上一轮源码，不含空白态分段/圆形操作变体），iOS Simulator / Android Emulator 未验证当前改动，详见 `docs/PROGRESS.md` 与 `docs/IOS_NATIVE.md`。
