# CHANGELOG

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