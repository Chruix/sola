# 设备适配矩阵（Device Matrix）

| 类别 | 设备/尺寸 | 主题 | 结果 | 证据 |
| --- | --- | --- | --- | --- |
| Web 桌面 | Desktop Chrome 1280×800 | light | 通过（Playwright） | docs/qa/screenshots/welcome-light-desktop-light.png |
| Web 移动 | 390×844 dpr3（iPhone 13 同尺寸） | light | 通过（Playwright） | welcome-light-mobile-light.png |
| Web 移动 | 390×844 dpr3 | dark | 通过（Playwright） | welcome-dark-mobile-dark.png |
| iOS Simulator | iPhone 16 Pro（灵动岛） | light/dark | 通过 #49343121984 | build/ios-matrix + docs/qa/screenshots/ios-* |
| iOS Simulator | iPhone 16（灵动岛） | light/dark | 通过 #49343121984 | build/ios-matrix + docs/qa/screenshots/ios-* |
| iOS Simulator | iPhone SE 3rd（小屏） | light/dark | 通过 #49343121984 | build/ios-matrix + docs/qa/screenshots/ios-* |
| Android Emulator | Pixel 6 API 35 | light/dark | in_progress #49343121970 | artifacts/android |

说明：iOS Simulator / Android Emulator 是模拟器结果，不等于物理真机测试；本轮没有物理设备。
GitHub macOS-15 runner 的 Simulator 设备名以 xcrun simctl list devices available 为准；iPhone 13 若不在默认设备列表，可用同尺寸 390×844 的 Web 视口覆盖布局，不伪称已测 iPhone 13 模拟器。
| iOS Simulator | iPhone 17 Pro（iOS26，XCUITest） | light/dark | 通过 #49456594740（light 35.145s，dark 26.497s） | docs/qa/screenshots/ios26-uitest/ |
