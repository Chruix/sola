# 开发进度记录

> 原则：只记录实际发生过的改动和实际跑过的验证。日期为本地日期（Asia/Hong_Kong）。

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
