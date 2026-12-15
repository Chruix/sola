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

    var body: some View {
        ZStack(alignment: .top) {
            Color(uiColor: .systemBackground)
                .ignoresSafeArea()
            WebView(model: bridge)
                .ignoresSafeArea()
            // 原生顶栏从启动即存在，不等 React 首帧上报，避免 HTML 顶栏→原生顶栏的布局/字体跳变。
            if bridge.topBarVisible {
                NativeTopBar(model: bridge)
                    .padding(.top, 2)
                    .transition(.opacity)
            }
        }
        .animation(.easeInOut(duration: 0.2), value: bridge.topBarVisible)
    }
}

/// Web 端通过 appBridge 上送的页面状态（autoRead / sidebarOpen / title / topBarVisible）以及向 Web 下发动作的模型。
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

/// 顶栏标题：固定语义字号随 Dynamic Type 缩放，切换会话时交叉淡入，不因标题长短改变基线。
private struct TopBarTitle: View {
    let text: String
    @ScaledMetric(relativeTo: .headline) private var titleSize: CGFloat = 17

    var body: some View {
        Text(text)
            .font(.system(size: titleSize, weight: .semibold))
            .lineLimit(1)
            .minimumScaleFactor(0.8)
            .truncationMode(.tail)
            .contentTransition(.opacity)
            .animation(.easeInOut(duration: 0.2), value: text)
            .frame(maxWidth: .infinity)
            .padding(.horizontal, 62)
            .accessibilityAddTraits(.isHeader)
    }
}

@available(iOS 26.0, *)
private struct LiquidGlassTopBar: View {
    @ObservedObject var model: NativeBridgeModel

    var body: some View {
        GlassEffectContainer(spacing: 10) {
            ZStack {
                if !model.sidebarOpen {
                    TopBarTitle(text: model.title.isEmpty ? "Chat Demo" : model.title)
                        .transition(.opacity)
                }
                HStack(spacing: 10) {
                    GlassTopBarButton(
                        systemName: model.sidebarOpen ? "xmark" : "line.3.horizontal",
                        label: model.sidebarOpen ? "关闭边栏" : "打开边栏"
                    ) { model.toggleSidebar() }
                    Spacer(minLength: 0)
                    if !model.sidebarOpen {
                        GlassTopBarButton(
                            systemName: model.autoRead ? "speaker.wave.2.fill" : "speaker.slash.fill",
                            label: model.autoRead ? "关闭自动朗读" : "开启自动朗读"
                        ) { model.toggleAutoRead() }
                        GlassTopBarButton(systemName: "square.and.pencil", label: "开启新对话") { model.newChat() }
                    }
                }
            }
            .padding(.horizontal, 14)
            .animation(.spring(response: 0.32, dampingFraction: 0.82), value: model.sidebarOpen)
        }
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

/// iOS 15–25 的降级：系统 Material 圆形按钮，不冒充 Liquid Glass。
private struct LegacyTopBar: View {
    @ObservedObject var model: NativeBridgeModel

    var body: some View {
        ZStack {
            if !model.sidebarOpen {
                TopBarTitle(text: model.title.isEmpty ? "Chat Demo" : model.title)
                    .transition(.opacity)
            }
            HStack(spacing: 8) {
                LegacyTopBarButton(
                    systemName: model.sidebarOpen ? "xmark" : "line.3.horizontal",
                    label: model.sidebarOpen ? "关闭边栏" : "打开边栏"
                ) { model.toggleSidebar() }
                Spacer(minLength: 0)
                if !model.sidebarOpen {
                    LegacyTopBarButton(
                        systemName: model.autoRead ? "speaker.wave.2.fill" : "speaker.slash.fill",
                        label: model.autoRead ? "关闭自动朗读" : "开启自动朗读"
                    ) { model.toggleAutoRead() }
                    LegacyTopBarButton(systemName: "square.and.pencil", label: "开启新对话") { model.newChat() }
                }
            }
            .padding(.horizontal, 14)
            .animation(.spring(response: 0.32, dampingFraction: 0.82), value: model.sidebarOpen)
        }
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