# iOS 26 原生 Liquid Glass 顶栏

## 改动

| 文件 | 内容 |
| --- | --- |
| ios/ChatDemo/App.swift | ContentView ZStack: WebView + NativeTopBar；NativeBridgeModel(ObservableObject)：nativeReady/autoRead/sidebarOpen/title/topBarVisible；iOS26 LiquidGlassTopBar 用 GlassEffectContainer + .glassEffect(.regular.interactive(), in: .circle)，iOS<26 LegacyTopBar 用 .ultraThinMaterial 降级；SF Symbols: line.3.horizontal/xmark, speaker.wave.2.fill/speaker.slash.fill, square.and.pencil；全部 accessibilityLabel。 |
| ios/ChatDemo/WebView.swift | bridgeScript 在 documentStart 设 document.documentElement.dataset.nativeShell='ios'；Coordinator 收 appBridge 的 nativeState 消息并更新 NativeBridgeModel；WebView(model:)。--uitest-seed 启动参数仅注入测试用 localStorage 配置，让模拟器截图走主界面。 |
| src/services/nativeBridge.ts | useNativeBridge：window.__chatDemoNativeBridge.{toggleSidebar,toggleAutoRead,newChat,getState}；settings/sidebar/title/topBarVisible 变化 postMessage({type:'nativeState'})。 |
| src/components/session/MobileHeader.tsx | nativeShell 下 return null（原生顶栏替代 HTML 顶栏）。 |
| src/app/global.css | --safe-top 加 --native-top-extra:52px (html[data-native-shell='ios'])。 |

## 状态联动

- 菜单按钮: toggleSidebar -> openMobileSider/closeMobileSider；sidebarOpen 变 true 时按钮变 xmark（关闭按钮）。
- 自动朗读: toggleAutoRead -> setAutoRead(!autoRead) -> settings store 更新 -> nativeState 回传 -> 图标 speaker.wave.2.fill / speaker.slash.fill 切换。
- 新对话: newChat() + closeMobileSider()。
- 设置/对话搜索全屏打开时 topBarVisible=false 隐藏原生顶栏，避免叠在弹层上。
- 原生顶栏只显示在 iOS 壳（dataset.nativeShell='ios'）；Web/Android 的 HTML MobileHeader 保留。

## CI 验证

- 改 workflow build-ios-ipa.yml / ios-simulator-matrix.yml / ios-simulator-smoke.yml 为 runs-on: macos-26，并在 build 前 sudo xcode-select -s /Applications/Xcode_26.6.app（macOS26 runner 的 Xcode 26.6 默认 + iOS 26 SDK）。
- iOS Simulator Matrix #49350208487 success（iPhone 17 Pro / iPhone 17 / iPhone 17e × light/dark 共 6 张截图+日志，见 build/ios26-final2 与 docs/qa/screenshots/ios26/）。
- Build iOS IPA #49350208343 success（先后 #49347056639/#49348815618 也 success）。
- 模拟器截图（iPhone17 Pro light/dark）确认 Circle Glass 按钮 + SF Symbols 顶栏、无 HTML 顶栏、无重复品牌行。
- 限制：未在 iOS<26 模拟器实跑（仅同 deployment target iOS16 编译通过，fallback 走系统 material 源码）；未写 XCUITest 触摸级点击自动化（用 simctl launch/外观切换/重启 + 截图日志验证）。无物理设备。
