# TESTING

> 最近更新：2026-12-15（v0.1.5）。详细原始记录见 docs/QA_REPORT.md、docs/DEVICE_MATRIX.md、docs/IOS_NATIVE.md。区分：真实 API 测试 / 模拟接口测试 / 浏览器测试 / 原生模拟器测试 / 物理真机测试。

## 分层与当前结果

| 层 | 工具/命令 | 内容 | 当前状态 |
| --- | --- | --- | --- |
| 类型 | pnpm type | tsc strict noEmit | 通过 |
| Lint | pnpm lint | oxlint（含 import/no-cycle/curly） | 0 error |
| 适配器单测 | pnpm test（node:test + tsx） | adapters.test.ts 14 用例：协议端点、OpenAI/Anthropic/Gemini 流、能力推断、图片内联、PDF/DOCX 文本解析、语音/搜索适配、自动标题 | 14/14 通过 |
| Web E2E | PW_CHANNEL=chrome pnpm test:e2e | Playwright 3 projects（desktop-light、mobile-light、mobile-dark）×13 =39：欢迎页/OpenAI/系统提示/错误/主题/移动端/本地文档/自定义搜索/DeepSeek v4-pro mock | 本地 39/39；CI #49456594789 success |
| Web 构建 | pnpm build | rspack production | 通过 |
| iOS Simulator Matrix | ios-simulator-matrix.yml | macos-26 + Xcode 26.6 + iOS26 SDK，iPhone17 Pro/17/17e × light/dark 6 截图+日志 | v0.1.5 #49456594737 success；早前 #49350208487 success |
| iOS 原生交互 | ios-native-ui-tests.yml（XCUITest） | ChatDemoUITests 1 用例 × light/dark：自动朗读切换、菜单/关闭、新对话、标题不重叠、设置弹层隐藏/恢复 | #49456594740 success（light 35.145s，dark 26.497s） |
| iOS IPA build | build-ios-ipa.yml | macos-26 + Xcode26.6 unsigned IPA | #49456594862 success（v0.1.5 build 2） |
| Android APK | build-android-apk.yml | gradle debug APK | #49456594827 success |
| Android emulator | android-emulator-test.yml | Pixel6 API35 | 之前尝试超时取消，未作为通过证据；仍无运行时成功证据 |

## 复现

- 本地：pnpm install; pnpm type && pnpm lint && pnpm test && pnpm build; pnpm exec playwright install chromium; pnpm test:e2e（Windows 可 PW_CHANNEL=chrome）。
- mock 服务器：tests/e2e/mock-server.mjs（/v1/models、/v1/chat/completions SSE、/anthropic/v1/messages SSE、/search、/page、/__last）。
- iOS：推 Chruix/chat-demo-ios main；或 Actions workflow_dispatch。XCUITest 需 macos-26 + Xcode 26.6，模拟器 iPhone 17 Pro，--uitest-seed 注入测试配置与 zh-CN locale。

## 真实性边界

- 没有真实 API key，所以没有真实第三方模型 API 测试；OpenAI/Gemini/Anthropic/DeepSeek v4-pro 测试均为本地 mock HTTP + SSE。DeepSeek v4-pro 的修复来自用户真机截图中的服务端报错文案，回归仅 mock。
- 没有物理真机；iOS 结论来自 GitHub Actions iOS 26 模拟器（XCUITest 点击级 + 截图）。真机安装/触感/动画帧率需用户侧载确认。
- iOS<26 的 legacy 顶栏仅编译，未旧系统模拟器实跑；Liquid Glass 只适用于 iOS26+。
- 截图是证据不是像素基线；未设严格像素阈值。Playwright 的 Web 测试不覆盖 SwiftUI 原生层，原生层由 XCUITest 覆盖。
- 新增测试/修复后同步更新本文件、docs/PROGRESS.md、CHANGELOG.md、docs/IOS_NATIVE.md。