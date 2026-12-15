# TESTING — 测试策略与实测记录

> 最近更新：2026-12-15。详细原始记录见 docs/QA_REPORT.md、docs/DEVICE_MATRIX.md、docs/IOS_NATIVE.md。区分：真实 API 测试 / 模拟接口测试 / 浏览器测试 / 原生模拟器测试 / 物理真机测试。

## 分层

| 层 | 工具/命令 | 内容 | 当前状态 |
| --- | --- | --- | --- |
| 类型 | pnpm type | tsc strict noEmit | 通过 |
| Lint | pnpm lint | oxlint（含 import/no-cycle） | 0 error |
| 适配器单测 | pnpm test (node:test + tsx) | 6 用例：端点、能力矩阵、openai 转义/usage/流、anthropic | 6/6 通过 |
| Web E2E | PW_CHANNEL=chrome pnpm test:e2e / CI web-e2e.yml | Playwright 3 projects（desktop-light 1280×800、mobile-light 390×844 dpr3、mobile-dark）×8 =24 | 24/24 通过；CI #49343122118 |
| Web 构建 | pnpm build | rspack production | 通过 |
| iOS Simulator | ios-simulator-matrix.yml | macos-26 + Xcode 26.6 + iOS26 SDK，iPhone17 Pro/17/17e × light/dark 6 截图+日志 | #49350208487 success |
| iOS IPA build | build-ios-ipa.yml | macos-26 + Xcode26.6 unsigned IPA | #49350208343 success |
| iOS 旧 simulator smoke | ios-simulator-smoke.yml | macos-26 启动截图 | 见 Actions |
| Android emulator | android-emulator-test.yml | Pixel6 API35 尝试 | 之前 #49343121970 in_progress 超时后取消，未通过；不当作成功证据 |
| Android APK | build-android-apk.yml | gradle debug APK | #49350208526 success |

## 复现

- 本地：pnpm install; pnpm type && pnpm lint && pnpm test && pnpm build; pnpm exec playwright install chromium; pnpm test:e2e（Windows 可 PW_CHANNEL=chrome）。
- mock 服务器：tests/e2e/mock-server.mjs（/v1/models, /v1/chat/completions SSE, /__last）。
- iOS: 推 Chruix/chat-demo-ios main；或 Actions workflow_dispatch。

## 真实性边界

- 没有真实 API key，所以**没有真实 API 测试**；OpenAI 协议测试是本地 mock HTTP + SSE。
- 没有物理真机；iOS/Android 结论仅来自官方 GitHub Actions 模拟器（或未完成）。
- iOS<26 的 legacy 顶栏仅编译，未旧系统模拟器实跑；未写触摸级 XCUITest（用 simctl 启动/外观切换/重启 + 截图日志）。
- 视觉截图对比：Playwright 保存截图证据，未设严格像素基线阈值（不存在「视觉全部通过」的虚假声明）。
- 新增后需更新本文件与 docs/PROGRESS.md、CHANGELOG.md。
