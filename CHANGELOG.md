# CHANGELOG

## Unreleased（下一阶段）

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