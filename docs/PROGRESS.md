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