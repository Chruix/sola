import SwiftUI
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

    var body: some View {
        ZStack(alignment: .top) {
            WebView(model: bridge)
                .ignoresSafeArea()
            if bridge.nativeReady && bridge.topBarVisible {
                NativeTopBar(model: bridge)
                    .padding(.top, 2)
                    .transition(.opacity)
            }
        }
        .animation(.easeInOut(duration: 0.18), value: bridge.nativeReady && bridge.topBarVisible)
    }
}

/// Web 端通过 appBridge 上送的页面状态（autoRead / sidebarOpen / title）以及向 Web 下发动作的模型。
final class NativeBridgeModel: ObservableObject {
    @Published var nativeReady = false
    @Published var autoRead = false
    @Published var sidebarOpen = false
    @Published var title = ""
    @Published var topBarVisible = true

    weak var webView: WKWebView?

    private func call(_ name: String) {
        webView?.evaluateJavaScript("window.__chatDemoNativeBridge && window.__chatDemoNativeBridge.\(name)()", completionHandler: nil)
    }

    func toggleSidebar() { call("toggleSidebar") }
    func toggleAutoRead() { call("toggleAutoRead") }
    func newChat() { call("newChat") }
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

@available(iOS 26.0, *)
private struct LiquidGlassTopBar: View {
    @ObservedObject var model: NativeBridgeModel

    var body: some View {
        GlassEffectContainer(spacing: 10) {
            ZStack {
                Text(model.title.isEmpty ? "Chat Demo" : model.title)
                    .font(.subheadline.weight(.semibold))
                    .lineLimit(1)
                    .padding(.horizontal, 62)
                HStack(spacing: 10) {
                    GlassTopBarButton(
                        systemName: model.sidebarOpen ? "xmark" : "line.3.horizontal",
                        label: model.sidebarOpen ? "关闭边栏" : "打开边栏"
                    ) { model.toggleSidebar() }
                    Spacer(minLength: 0)
                    GlassTopBarButton(
                        systemName: model.autoRead ? "speaker.wave.2.fill" : "speaker.slash.fill",
                        label: model.autoRead ? "关闭自动朗读" : "开启自动朗读"
                    ) { model.toggleAutoRead() }
                    GlassTopBarButton(systemName: "square.and.pencil", label: "开启新对话") { model.newChat() }
                }
            }
            .padding(.horizontal, 14)
        }
    }
}

@available(iOS 26.0, *)
private struct GlassTopBarButton: View {
    let systemName: String
    let label: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: 18, weight: .semibold))
                .frame(width: 44, height: 44)
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .foregroundStyle(.primary)
        .glassEffect(.regular.interactive(), in: .circle)
        .accessibilityLabel(Text(label))
    }
}

/// iOS 15–25 的降级：系统 Material 圆形按钮，不冒充 Liquid Glass。
private struct LegacyTopBar: View {
    @ObservedObject var model: NativeBridgeModel

    var body: some View {
        ZStack {
            Text(model.title.isEmpty ? "Chat Demo" : model.title)
                .font(.subheadline.weight(.semibold))
                .lineLimit(1)
                .padding(.horizontal, 62)
            HStack(spacing: 8) {
                LegacyTopBarButton(
                    systemName: model.sidebarOpen ? "xmark" : "line.3.horizontal",
                    label: model.sidebarOpen ? "关闭边栏" : "打开边栏"
                ) { model.toggleSidebar() }
                Spacer(minLength: 0)
                LegacyTopBarButton(
                    systemName: model.autoRead ? "speaker.wave.2.fill" : "speaker.slash.fill",
                    label: model.autoRead ? "关闭自动朗读" : "开启自动朗读"
                ) { model.toggleAutoRead() }
                LegacyTopBarButton(systemName: "square.and.pencil", label: "开启新对话") { model.newChat() }
            }
            .padding(.horizontal, 14)
        }
    }
}

private struct LegacyTopBarButton: View {
    let systemName: String
    let label: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: 18, weight: .semibold))
                .frame(width: 44, height: 44)
                .contentShape(Circle())
                .background(.ultraThinMaterial, in: Circle())
                .overlay(Circle().strokeBorder(.secondary.opacity(0.25), lineWidth: 0.5))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(label))
    }
}