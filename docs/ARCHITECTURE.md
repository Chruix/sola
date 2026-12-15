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

`useSettings` 字段：`systemPrompt`（全局自定义系统提示词）、`chatBackground`（default|warm|mist|sage|image）、`chatBackgroundImage`（data URL）、`fontSize`（standard|large|xlarge）。

- 请求构造：`effectiveSystemPrompt()` 用自定义值优先；空时 deepseek 协议用原官方提示词「该助手为DeepSeek，由深度求索公司创造。」，其他协议不带系统消息。
- 背景：`App.tsx` 的 `chatBackgroundStyle()` 给 frame 加低透明度渐变或 cover 图片（图片只存 local storage，不离开本机）。
- 字号：`document.documentElement.dataset.chatFontSize` + `global.css` 覆盖 `--dsw-font-markdown-*` 字体变量，只放大消息正文不放大控件。
- UI 在 `components/settings/PersonalSettings.tsx`，桌面端 SettingsDialog 通用页、移动端 MobileSettingsSheet 的字体/个性化页都接入。旧移动端占位选项（只有「标准」「默认」）已替换为真实控件。

## 4. 聊天与存储（上游原有，未重写）

- `services/chat/store.ts`：`streamReply()` 负责造请求、消费流、重试、状态更新；`applyEvent()`（reply.ts）是唯一事件归并入口。
- `services/chat/branches.ts`：消息分支；`services/chat/drafts.ts`：草稿与附件上传任务；`services/chat/db.ts`：IndexedDB。
- `services/chat/history/`：ZIP 导入导出格式（见其 README）。
- `services/api/speech.ts`、`services/speech/`：语音（仍是 DeepSeek 接口）。
- `services/attachments.ts`：附件上传目前仅 DeepSeek Files API 路径；其他协议按能力矩阵隐藏上传入口并 toast 提示。

## 5. 移动端封装

- iOS：`ios/` 为 SwiftUI + WKWebView，`app://localhost` 自定义 scheme（稳定 origin），`scripts/sync-ios.mjs` 从 dist 同步 `www`。构建见 `.github/workflows/build-ios-ipa.yml`（macOS runner，未签名 IPA）。`ios-simulator-smoke.yml` 在模拟器做启动验证。
- Android：`android/` 为原生 WebView 封装（Kotlin + Gradle，WebViewAssetLoader 的 https origin、DOM storage、文件选择器、cleartext 本地模型）；`scripts/sync-android.mjs` 同步 dist；`.github/workflows/build-android-apk.yml` 用 ubuntu-latest + JDK17 + Gradle 8.11.1 构建 debug APK（ChatDemo-android-apk artifact）。

## 6. 测试

- `pnpm test`：`src/services/api/__tests__/adapters.test.ts` 6 个 node:test 单测（不依赖浏览器）：协议 URL 规则、能力矩阵、OpenAI 消息转换、usage 映射、OpenAI 流事件、Anthropic 请求清洗。
- 浏览器 E2E：用本地 `mock-openai-server.mjs`（build 临时文件，不入库）验证 OpenAI 协议配置 → 发送 → 思考块/正文/用量显示；见 `docs/PROGRESS.md` 记录。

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
