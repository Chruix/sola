# 设备适配矩阵（Device Matrix）

## 2026-12-15 物理真机（Pinky）

| 类别 | 设备/系统 | 应用版本 | 主题 | 结果 | 证据 |
| --- | --- | --- | --- | --- | --- |
| 物理 iPhone | YukiPhone（iPhone 13，iOS 27.2.1，1170×2532） | Chat Demo 0.1.5 已安装包 | 浅色/深色/跟随系统 | 探索性回归完成；发现 13 项，当前工作区 10 项 Web 修复已浏览器验证，2 项 Swift 修复待新 IPA 真机复测 | `docs/qa/screenshots/real-device-2026-12-15/`、`docs/qa/REAL_DEVICE_TEST_REPORT_2026-12-15.md` |

- 真机覆盖：设置、模型/API、搜索、语音、语言、外观、个性化、原生顶栏/抽屉、流式聊天、富文本、错误重试、停止/版本/继续、输入键盘/草稿、附件面板、会话管理、导出/导入系统面板、后台/前台恢复。
- 真机测试使用局域网 mock HTTP/SSE，无真实第三方 API Key；导出/导入只验证系统面板打开/取消，未验证实际保存/选择闭环。
- 已安装 0.1.5 旧包不能验证当前工作区未提交修复；需构建新 IPA 后复测。测试后配置已恢复，测试会话按用户要求保留。

## 2026-12-15 UI/UX 专项重构（当前工作区）

| 类别 | 设备/尺寸 | 主题 | 结果 | 证据 |
| --- | --- | --- | --- | --- |
| Web 移动 | 390×844 dpr3（iPhone 13 逻辑尺寸） | light | 通过（Chrome / Playwright） | `docs/qa/screenshots/ui-refactor/after-12/mobile-light-*` |
| Web 移动 | 390×844 dpr3 | dark | 通过（Chrome / Playwright） | `docs/qa/screenshots/ui-refactor/after-12/mobile-dark-*` |
| Web 桌面 | 1280×800 | light/dark | 通过（Chrome / Playwright） | `docs/qa/screenshots/ui-refactor/after-12/desktop-*` |
| Web 键盘代理 | 390×520 | light/dark | 通过（输入框保持在可视区） | `mobile-light-keyboard-proxy.png` / `mobile-dark-keyboard-proxy.png` |
| iOS Simulator | iPhone 13 / 当前 iPhone | light/dark | **未验证当前改动** | 本机无 Xcode；需 macOS 编译/补拍新 IPA 对应源码 |
| Android Emulator | Pixel 6 API 35 | light/dark | **未验证当前改动** | 本机无 Emulator；此前尝试未作为通过证据 |

说明：以上 Web 结果只证明 WebView 渲染与浏览器交互，不等于原生模拟器或物理真机结论。当前 `ios/ChatDemo/App.swift` 改动未编译，不能把此前 CI 记录当作本轮原生验收。

## 历史基线（之前版本）

| 类别 | 设备/尺寸 | 主题 | 结果 | 证据 |
| --- | --- | --- | --- | --- |
| Web 桌面 | Desktop Chrome 1280×800 | light | 通过（Playwright） | docs/qa/screenshots/welcome-light-desktop-light.png |
| Web 移动 | 390×844 dpr3（iPhone 13 同尺寸） | light | 通过（Playwright） | welcome-light-mobile-light.png |
| Web 移动 | 390×844 dpr3 | dark | 通过（Playwright） | welcome-dark-mobile-dark.png |
| iOS Simulator | iPhone 16 Pro（灵动岛） | light/dark | 通过 #49343121984 | build/ios-matrix + docs/qa/screenshots/ios-* |
| iOS Simulator | iPhone 16（灵动岛） | light/dark | 通过 #49343121984 | build/ios-matrix + docs/qa/screenshots/ios-* |
| iOS Simulator | iPhone SE 3rd（小屏） | light/dark | 通过 #49343121984 | build/ios-matrix + docs/qa/screenshots/ios-* |
| Android Emulator | Pixel 6 API 35 | light/dark | in_progress #49343121970 | artifacts/android |

说明：以上为历史模拟器/Web 基线；当时没有物理设备，不能替代 2026-12-15 Pinky 物理真机测试。
GitHub macOS-15 runner 的 Simulator 设备名以 xcrun simctl list devices available 为准；iPhone 13 若不在默认设备列表，可用同尺寸 390×844 的 Web 视口覆盖布局，不伪称已测 iPhone 13 模拟器。
| iOS Simulator | iPhone 17 Pro（iOS26，XCUITest） | light/dark | 通过 #49456594740（light 35.145s，dark 26.497s） | docs/qa/screenshots/ios26-uitest/ |
