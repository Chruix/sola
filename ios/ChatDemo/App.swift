import LocalAuthentication
import SwiftUI
import UIKit
import WebKit

@main
struct ChatDemoApp: App {
    var body: some Scene {
        WindowGroup {
            ContentView()
        }
    }
}

struct ContentView: View {
    @StateObject private var bridge = NativeBridgeModel()
    @Environment(\.scenePhase) private var scenePhase
    @State private var didCheckInitialLock = false
    @State private var authenticating = false

    private var isUITest: Bool {
        ProcessInfo.processInfo.arguments.contains("--uitest-seed")
    }

    var body: some View {
        ZStack(alignment: .top) {
            Color(uiColor: .systemBackground)
                .ignoresSafeArea()
            WebView(model: bridge)
                .ignoresSafeArea()

            // 左缘右滑打开抽屉手势区（仅在主界面且抽屉关闭、未锁定时启用）
            if !bridge.sidebarOpen && bridge.topBarVisible && !bridge.isLocked {
                HStack(spacing: 0) {
                    Color.clear
                        .frame(width: 18)
                        .frame(maxHeight: .infinity)
                        .contentShape(Rectangle())
                        .gesture(
                            DragGesture(minimumDistance: 20, coordinateSpace: .local)
                                .onEnded { value in
                                    if value.translation.width > 48 && abs(value.translation.height) < 60 {
                                        UIImpactFeedbackGenerator(style: .light).impactOccurred()
                                        bridge.openSidebar()
                                    }
                                }
                        )
                    Spacer(minLength: 0)
                }
                .ignoresSafeArea()
            }

            // 原生顶栏从启动即存在，不等 React 首帧上报，避免布局跳变。
            if bridge.topBarVisible && !bridge.isLocked {
                NativeTopBar(model: bridge)
                    .padding(.top, 2)
                    .transition(.opacity)
            }

            if bridge.isLocked {
                BiometricLockOverlay(authenticating: authenticating) {
                    authenticateIfNeeded()
                }
                .transition(.opacity)
                .zIndex(50)
            }
        }
        .animation(.easeInOut(duration: 0.2), value: bridge.topBarVisible)
        .animation(.easeInOut(duration: 0.2), value: bridge.isLocked)
        .onAppear {
            guard !didCheckInitialLock else { return }
            didCheckInitialLock = true
            if bridge.biometricLockEnabled && !isUITest {
                bridge.isLocked = true
                authenticateIfNeeded()
            }
        }
        .onChange(of: scenePhase) { phase in
            guard !isUITest else { return }
            if phase == .background && bridge.biometricLockEnabled {
                bridge.isLocked = true
            } else if phase == .active && bridge.isLocked && !authenticating {
                authenticateIfNeeded()
            }
        }
        .onOpenURL { url in
            handleIncomingURL(url)
        }
        .onReceive(NotificationCenter.default.publisher(for: SolaLaunchInbox.notification)) { _ in
            bridge.consumePendingLaunchAction()
        }
        .onChange(of: bridge.nativeReady) { ready in
            if ready {
                bridge.consumePendingLaunchAction()
            }
        }
    }

    private func handleIncomingURL(_ url: URL) {
        guard url.scheme?.lowercased() == "sola" else { return }
        let host = url.host?.lowercased() ?? ""
        if host == "voice" {
            SolaLaunchInbox.shared.enqueue(.voice)
            return
        }
        let components = URLComponents(url: url, resolvingAgainstBaseURL: false)
        let prompt =
            components?.queryItems?.first(where: { $0.name == "q" || $0.name == "prompt" })?.value ?? ""
        SolaLaunchInbox.shared.enqueue(.prompt(prompt))
    }

    private func authenticateIfNeeded() {
        guard bridge.isLocked && !authenticating else { return }
        let context = LAContext()
        var error: NSError?
        guard context.canEvaluatePolicy(.deviceOwnerAuthentication, error: &error) else {
            bridge.isLocked = false
            return
        }
        authenticating = true
        context.evaluatePolicy(.deviceOwnerAuthentication, localizedReason: "解锁 Sola") { success, _ in
            DispatchQueue.main.async {
                authenticating = false
                if success {
                    UINotificationFeedbackGenerator().notificationOccurred(.success)
                    bridge.isLocked = false
                }
            }
        }
    }
}

private struct BiometricLockOverlay: View {
    let authenticating: Bool
    let onUnlock: () -> Void

    var body: some View {
        ZStack {
            Rectangle()
                .fill(.ultraThinMaterial)
                .ignoresSafeArea()
            VStack(spacing: 18) {
                Image(systemName: "lock.fill")
                    .font(.system(size: 30, weight: .semibold))
                    .foregroundStyle(.primary)
                    .frame(width: 64, height: 64)
                    .background(Color.primary.opacity(0.08), in: Circle())
                Text("Sola 已锁定")
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundStyle(.primary)
                Button(action: onUnlock) {
                    Text(authenticating ? "正在验证..." : "解锁")
                        .font(.system(size: 16, weight: .semibold))
                        .padding(.horizontal, 26)
                        .frame(height: 44)
                        .background(Color.primary, in: Capsule())
                        .foregroundStyle(Color(uiColor: .systemBackground))
                }
                .buttonStyle(.plain)
                .disabled(authenticating)
            }
            .padding(24)
        }
    }
}

/// Web 端通过 appBridge 上送的页面状态及向 Web 下发动作的模型。
final class NativeBridgeModel: ObservableObject {
    @Published var nativeReady = false
    @Published var autoRead = false
    @Published var sidebarOpen = false
    @Published var title = ""
    @Published var topBarVisible = true
    @Published var isEmpty = true
    @Published var voiceMode = false
    @Published var biometricLockEnabled = UserDefaults.standard.bool(forKey: "sola.biometricLock")
    @Published var isLocked = false

    weak var webView: WKWebView?

    private func call(_ js: String) {
        webView?.evaluateJavaScript("window.__chatDemoNativeBridge && \(js)", completionHandler: nil)
    }

    func toggleSidebar() { call("window.__chatDemoNativeBridge.toggleSidebar()") }
    func openSidebar() { call("window.__chatDemoNativeBridge.openSidebar()") }
    func closeSidebar() { call("window.__chatDemoNativeBridge.closeSidebar()") }
    func toggleAutoRead() { call("window.__chatDemoNativeBridge.toggleAutoRead()") }
    func newChat() { call("window.__chatDemoNativeBridge.newChat()") }
    func setVoiceMode(_ enabled: Bool) {
        voiceMode = enabled
        call("window.__chatDemoNativeBridge.setVoiceMode(\(enabled ? "true" : "false"))")
    }
    func openPrompt(_ text: String) {
        guard let data = try? JSONSerialization.data(withJSONObject: [text]),
              let encoded = String(data: data, encoding: .utf8) else {
            return
        }
        let literal = String(encoded.dropFirst().dropLast())
        call("window.__chatDemoNativeBridge.openPrompt(\(literal))")
    }
    @MainActor
    func consumePendingLaunchAction() {
        guard nativeReady, let action = SolaLaunchInbox.shared.consume() else {
            return
        }
        switch action {
        case .voice:
            newChat()
            setVoiceMode(true)
        case .prompt(let text):
            openPrompt(text)
        }
    }
}

/// iOS 26 的 Liquid Glass 顶栏；iOS < 26 走独立实现的系统材质降级顶栏。
struct NativeTopBar: View {
    @ObservedObject var model: NativeBridgeModel

    var body: some View {
        if #available(iOS 26.0, *) {
            LiquidGlassTopBar(model: model)
        } else {
            LegacyTopBar(model: model)
        }
    }
}

/// 对齐 chatgpt-ios-ui 的非对称双线抽屉图标（展开后切换为 xmark）。
private struct DrawerGlyphIcon: View {
    let sidebarOpen: Bool
    @ScaledMetric(relativeTo: .body) private var iconSize: CGFloat = 19

    var body: some View {
        if sidebarOpen {
            Image(systemName: "xmark")
                .font(.system(size: iconSize, weight: .semibold))
                .symbolRenderingMode(.hierarchical)
                .symbolMorph()
        } else {
            VStack(alignment: .leading, spacing: 6) {
                Capsule().frame(width: 20, height: 2)
                Capsule().frame(width: 13, height: 2)
            }
        }
    }
}

@available(iOS 26.0, *)
private struct LiquidGlassTopBar: View {
    @ObservedObject var model: NativeBridgeModel
    @Namespace private var tabNamespace
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        GlassEffectContainer(spacing: 10) {
            HStack(spacing: 10) {
                GlassDrawerButton(sidebarOpen: model.sidebarOpen) {
                    model.toggleSidebar()
                }
                if model.sidebarOpen {
                    Spacer(minLength: 0)
                } else if model.isEmpty {
                    Spacer(minLength: 0)
                    HStack(spacing: 0) {
                        segmentButton(title: "对话", selected: !model.voiceMode) {
                            guard model.voiceMode else { return }
                            UISelectionFeedbackGenerator().selectionChanged()
                            withAnimation(reduceMotion ? nil : .spring(response: 0.28, dampingFraction: 0.84)) {
                                model.setVoiceMode(false)
                            }
                        }
                        segmentButton(title: "语音", selected: model.voiceMode) {
                            guard !model.voiceMode else { return }
                            UISelectionFeedbackGenerator().selectionChanged()
                            withAnimation(reduceMotion ? nil : .spring(response: 0.28, dampingFraction: 0.84)) {
                                model.setVoiceMode(true)
                            }
                        }
                    }
                    .padding(4)
                    .frame(height: 47)
                    .glassEffect(.regular, in: Capsule())
                    Spacer(minLength: 0)
                    GlassTopBarButton(
                        systemName: model.autoRead ? "speaker.wave.2.fill" : "speaker.slash.fill",
                        label: model.autoRead ? "关闭自动朗读" : "开启自动朗读"
                    ) { model.toggleAutoRead() }
                } else {
                    Spacer(minLength: 0)
                    HStack(spacing: 0) {
                        GlassTopBarIcon(
                            systemName: model.autoRead ? "speaker.wave.2.fill" : "speaker.slash.fill",
                            label: model.autoRead ? "关闭自动朗读" : "开启自动朗读"
                        ) { model.toggleAutoRead() }
                        GlassTopBarIcon(systemName: "square.and.pencil", label: "开启新对话") {
                            model.newChat()
                        }
                    }
                    .padding(.horizontal, 6)
                    .frame(height: 44)
                    .glassEffect(.regular.interactive(), in: Capsule())
                }
            }
            .padding(.horizontal, 16)
            .animation(reduceMotion ? nil : .spring(response: 0.32, dampingFraction: 0.82), value: model.sidebarOpen)
            .animation(reduceMotion ? nil : .spring(response: 0.28, dampingFraction: 0.84), value: model.isEmpty)
        }
    }

    private func segmentButton(title: String, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(selected ? .primary : .secondary)
                .frame(width: 72, height: 39)
                .background {
                    if selected {
                        Capsule()
                            .fill(colorScheme == .dark ? Color.white.opacity(0.14) : Color.black.opacity(0.06))
                            .matchedGeometryEffect(id: "selectedTab", in: tabNamespace)
                    }
                }
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

@available(iOS 26.0, *)
private struct GlassDrawerButton: View {
    let sidebarOpen: Bool
    let action: () -> Void

    var body: some View {
        Button {
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
            action()
        } label: {
            DrawerGlyphIcon(sidebarOpen: sidebarOpen)
                .frame(width: 44, height: 44)
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .foregroundStyle(.primary)
        .glassEffect(.regular.interactive(), in: .circle)
        .animation(.spring(response: 0.32, dampingFraction: 0.78), value: sidebarOpen)
        .accessibilityLabel(Text(sidebarOpen ? "关闭边栏" : "打开边栏"))
    }
}

@available(iOS 26.0, *)
private struct GlassTopBarButton: View {
    let systemName: String
    let label: String
    let action: () -> Void
    @ScaledMetric(relativeTo: .body) private var iconSize: CGFloat = 19

    var body: some View {
        Button {
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
            action()
        } label: {
            Image(systemName: systemName)
                .font(.system(size: iconSize, weight: .semibold))
                .symbolRenderingMode(.hierarchical)
                .symbolMorph()
                .frame(width: 44, height: 44)
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .foregroundStyle(.primary)
        .glassEffect(.regular.interactive(), in: .circle)
        .animation(.spring(response: 0.32, dampingFraction: 0.78), value: systemName)
        .accessibilityLabel(Text(label))
    }
}

@available(iOS 26.0, *)
private struct GlassTopBarIcon: View {
    let systemName: String
    let label: String
    let action: () -> Void
    @ScaledMetric(relativeTo: .body) private var iconSize: CGFloat = 19

    var body: some View {
        Button {
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
            action()
        } label: {
            Image(systemName: systemName)
                .font(.system(size: iconSize, weight: .semibold))
                .symbolRenderingMode(.hierarchical)
                .symbolMorph()
                .frame(width: 32, height: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .foregroundStyle(.primary)
        .animation(.spring(response: 0.32, dampingFraction: 0.78), value: systemName)
        .accessibilityLabel(Text(label))
    }
}

/// iOS 16–25 的降级：系统 Material 圆形与胶囊按钮，不冒充 Liquid Glass。
private struct LegacyTopBar: View {
    @ObservedObject var model: NativeBridgeModel
    @Namespace private var tabNamespace
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        HStack(spacing: 10) {
            LegacyDrawerButton(sidebarOpen: model.sidebarOpen) {
                model.toggleSidebar()
            }
            if model.sidebarOpen {
                Spacer(minLength: 0)
            } else if model.isEmpty {
                Spacer(minLength: 0)
                HStack(spacing: 0) {
                    segmentButton(title: "对话", selected: !model.voiceMode) {
                        guard model.voiceMode else { return }
                        UISelectionFeedbackGenerator().selectionChanged()
                        withAnimation(reduceMotion ? nil : .spring(response: 0.28, dampingFraction: 0.84)) {
                            model.setVoiceMode(false)
                        }
                    }
                    segmentButton(title: "语音", selected: model.voiceMode) {
                        guard !model.voiceMode else { return }
                        UISelectionFeedbackGenerator().selectionChanged()
                        withAnimation(reduceMotion ? nil : .spring(response: 0.28, dampingFraction: 0.84)) {
                            model.setVoiceMode(true)
                        }
                    }
                }
                .padding(4)
                .frame(height: 47)
                .background(.ultraThinMaterial, in: Capsule())
                .overlay(Capsule().strokeBorder(.secondary.opacity(0.25), lineWidth: 0.5))
                Spacer(minLength: 0)
                LegacyTopBarButton(
                    systemName: model.autoRead ? "speaker.wave.2.fill" : "speaker.slash.fill",
                    label: model.autoRead ? "关闭自动朗读" : "开启自动朗读"
                ) { model.toggleAutoRead() }
            } else {
                Spacer(minLength: 0)
                HStack(spacing: 0) {
                    LegacyTopBarIcon(
                        systemName: model.autoRead ? "speaker.wave.2.fill" : "speaker.slash.fill",
                        label: model.autoRead ? "关闭自动朗读" : "开启自动朗读"
                    ) { model.toggleAutoRead() }
                    LegacyTopBarIcon(systemName: "square.and.pencil", label: "开启新对话") {
                        model.newChat()
                    }
                }
                .padding(.horizontal, 6)
                .frame(height: 44)
                .background(.ultraThinMaterial, in: Capsule())
                .overlay(Capsule().strokeBorder(.secondary.opacity(0.25), lineWidth: 0.5))
            }
        }
        .padding(.horizontal, 16)
        .animation(reduceMotion ? nil : .spring(response: 0.32, dampingFraction: 0.82), value: model.sidebarOpen)
        .animation(reduceMotion ? nil : .spring(response: 0.28, dampingFraction: 0.84), value: model.isEmpty)
    }

    private func segmentButton(title: String, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(selected ? .primary : .secondary)
                .frame(width: 72, height: 39)
                .background {
                    if selected {
                        Capsule()
                            .fill(colorScheme == .dark ? Color.white.opacity(0.14) : Color.black.opacity(0.06))
                            .matchedGeometryEffect(id: "selectedTab", in: tabNamespace)
                    }
                }
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

private struct LegacyDrawerButton: View {
    let sidebarOpen: Bool
    let action: () -> Void

    var body: some View {
        Button {
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
            action()
        } label: {
            DrawerGlyphIcon(sidebarOpen: sidebarOpen)
                .frame(width: 44, height: 44)
                .contentShape(Circle())
                .background(.ultraThinMaterial, in: Circle())
                .overlay(Circle().strokeBorder(.secondary.opacity(0.25), lineWidth: 0.5))
        }
        .buttonStyle(.plain)
        .foregroundStyle(.primary)
        .animation(.spring(response: 0.32, dampingFraction: 0.78), value: sidebarOpen)
        .accessibilityLabel(Text(sidebarOpen ? "关闭边栏" : "打开边栏"))
    }
}

private struct LegacyTopBarButton: View {
    let systemName: String
    let label: String
    let action: () -> Void
    @ScaledMetric(relativeTo: .body) private var iconSize: CGFloat = 19

    var body: some View {
        Button {
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
            action()
        } label: {
            Image(systemName: systemName)
                .font(.system(size: iconSize, weight: .semibold))
                .symbolRenderingMode(.hierarchical)
                .symbolMorph()
                .frame(width: 44, height: 44)
                .contentShape(Circle())
                .background(.ultraThinMaterial, in: Circle())
                .overlay(Circle().strokeBorder(.secondary.opacity(0.25), lineWidth: 0.5))
        }
        .buttonStyle(.plain)
        .foregroundStyle(.primary)
        .animation(.spring(response: 0.32, dampingFraction: 0.78), value: systemName)
        .accessibilityLabel(Text(label))
    }
}

private struct LegacyTopBarIcon: View {
    let systemName: String
    let label: String
    let action: () -> Void
    @ScaledMetric(relativeTo: .body) private var iconSize: CGFloat = 19

    var body: some View {
        Button {
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
            action()
        } label: {
            Image(systemName: systemName)
                .font(.system(size: iconSize, weight: .semibold))
                .symbolRenderingMode(.hierarchical)
                .symbolMorph()
                .frame(width: 32, height: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .foregroundStyle(.primary)
        .animation(.spring(response: 0.32, dampingFraction: 0.78), value: systemName)
        .accessibilityLabel(Text(label))
    }
}

private extension View {
    /// iOS 17+ 使用 SF Symbols 替换过渡；旧系统保持普通交叉更新。
    @ViewBuilder
    func symbolMorph() -> some View {
        if #available(iOS 17.0, *) {
            self.contentTransition(.symbolEffect(.replace))
        } else {
            self
        }
    }
}
