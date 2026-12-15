# iOS 26 原生 Liquid Glass 顶栏

## 改动

| 文件 | 内容 |
| --- | --- |
| ios/ChatDemo/App.swift | ContentView ZStack: WebView + NativeTopBar；NativeBridgeModel(ObservableObject)：nativeReady/autoRead/sidebarOpen/title/topBarVisible；iOS26 LiquidGlassTopBar 用 GlassEffectContainer + .glassEffect(.regular.interactive(), in: .circle)，iOS<26 LegacyTopBar 用 .ultraThinMaterial 降级；SF Symbols: line.3.horizontal/xmark, speaker.wave.2.fill/speaker.slash.fill, square.and.pencil；全部 accessibilityLabel。 |
| ios/ChatDemo/WebView.swift | bridgeScript 在 documentStart 设 document.documentElement.dataset.nativeShell='ios'；Coordinator 收 appBridge 的 nativeState 消息并更新 NativeBridgeModel；WebView(model:)。--uitest-seed 启动参数仅注入测试用 localStorage 配置，让模拟器截图走主界面。 |
| src/services/nativeBridge.ts | useNativeBridge：window.__chatDemoNativeBridge.{toggleSidebar,toggleAutoRead,newChat,getState}；settings/sidebar/title/topBarVisible 变化 postMessage({type:'nativeState'})。 |
| src/components/session/MobileHeader.tsx | nativeShell 下 return null（原生顶栏替代 HTML 顶栏）。 |
| src/app/global.css | --safe-top 加 --native-top-extra:46px (html[data-native-shell='ios'])；抽屉打开时 [data-mobile-drawer] 下移 46px 避开原生按钮。 |

## 状态联动

- 菜单按钮: toggleSidebar -> openMobileSider/closeMobileSider；sidebarOpen 变 true 时按钮变 xmark（关闭按钮），同时隐藏原生标题与右侧按钮，抽屉整体下移避免遮挡搜索框。
- 从抽屉打开设置前先 closeMobileSider()；设置全屏弹层隐藏原生顶栏，关闭设置后恢复菜单/标题/自动朗读/新对话。
- 自动朗读: toggleAutoRead -> setAutoRead(!autoRead) -> settings store 更新 -> nativeState 回传 -> 图标 speaker.wave.2.fill / speaker.slash.fill 切换。
- 新对话: newChat() + closeMobileSider()。
- 字体/动画: 原生顶栏启动即渲染（不再等 nativeReady），标题用 @ScaledMetric(relativeTo:.headline) 的 17pt semibold 固定基线并随 Dynamic Type 缩放；图标用 SF Symbols 层级渲染 + symbolMorph()（iOS17+ contentTransition(.symbolEffect(.replace))）；按钮 spring 动画 + UIImpactFeedbackGenerator(light)；顶栏显隐与标题交叉淡入 0.2s。
- 设置/对话搜索全屏打开时 topBarVisible=false 隐藏原生顶栏，避免叠在弹层上。
- 原生顶栏只显示在 iOS 壳（dataset.nativeShell='ios'）；Web/Android 的 HTML MobileHeader 保留。

## CI 验证

- 改 workflow build-ios-ipa.yml / ios-simulator-matrix.yml / ios-simulator-smoke.yml 为 runs-on: macos-26，并在 build 前 sudo xcode-select -s /Applications/Xcode_26.6.app（macOS26 runner 的 Xcode 26.6 默认 + iOS 26 SDK）。
- iOS Simulator Matrix #49350208487 success（iPhone 17 Pro / iPhone 17 / iPhone 17e × light/dark 共 6 张截图+日志，见 build/ios26-final2 与 docs/qa/screenshots/ios26/）。
- Build iOS IPA #49350208343 success（先后 #49347056639/#49348815618 也 success）。
- 模拟器截图（iPhone17 Pro light/dark）确认 Circle Glass 按钮 + SF Symbols 顶栏、无 HTML 顶栏、无重复品牌行。
- 2026-12-15 v0.1.5 用户反馈旧安装包仍是 HTML 顶栏后修复：补发新 Release，并新增 XCUITest 触摸级测试（ios-native-ui-tests.yml）：iOS Native UI Tests #49456594740 success（light 35.145s、dark 26.497s）；Build iOS IPA #49456594862 success；截图见 docs/qa/screenshots/ios26-uitest/。测试覆盖：原生菜单/关闭按钮、自动朗读切换、原生新对话回到欢迎页、标题不重叠、设置弹层隐藏顶栏、关闭设置恢复顶栏。XCUITest 发现并修复了抽屉标题压住搜索框、打开设置后关闭未恢复顶栏两个真实交互缺陷。
- 限制：仍未在 iOS<26 模拟器实跑（仅同 deployment target iOS16 编译通过，fallback 走系统 material 源码）；无物理真机，Liquid Glass 仅在 iOS26 模拟器验证；真机仍需用户侧载确认。