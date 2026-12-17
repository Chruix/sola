import LocalAuthentication
import SwiftUI
import UIKit

@main
struct ChatDemoApp: App {
    var body: some Scene {
        WindowGroup {
            AppRootContainer()
        }
    }
}

private struct AppRootContainer: View {
    @StateObject private var store = SolaStore()
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.colorScheme) private var systemScheme
    @State private var didCheckInitialLock = false
    @State private var authenticating = false

    private var isUITest: Bool {
        ProcessInfo.processInfo.arguments.contains("--uitest-seed")
    }

    private var resolvedScheme: ColorScheme {
        switch store.settings.themePreference {
        case .light: return .light
        case .dark: return .dark
        case .system: return systemScheme
        }
    }

    var body: some View {
        ZStack {
            RootView(store: store)
                .preferredColorScheme(store.preferredColorScheme)
                .tint(store.controlTint(for: resolvedScheme))

            if store.isLocked {
                BiometricLockOverlay(authenticating: authenticating) {
                    authenticateIfNeeded()
                }
                .transition(.opacity)
                .zIndex(50)
            }
        }
        .animation(.easeInOut(duration: 0.2), value: store.isLocked)
        .onAppear {
            applyWindowStyle()
            guard !didCheckInitialLock else { return }
            didCheckInitialLock = true
            if store.settings.biometricLockEnabled && !isUITest {
                store.isLocked = true
                authenticateIfNeeded()
            }
            if let pending = SolaLaunchInbox.shared.consume() {
                store.handleLaunchAction(pending)
            }
        }
        .onChange(of: store.settings.themePreference) { _ in
            applyWindowStyle()
        }
        .onChange(of: scenePhase) { phase in
            guard !isUITest else { return }
            if phase == .background && store.settings.biometricLockEnabled {
                store.isLocked = true
            } else if phase == .active && store.isLocked && !authenticating {
                authenticateIfNeeded()
            }
        }
        .onOpenURL { url in
            handleIncomingURL(url)
        }
        .onReceive(NotificationCenter.default.publisher(for: SolaLaunchInbox.notification)) { _ in
            if let action = SolaLaunchInbox.shared.consume() {
                store.handleLaunchAction(action)
            }
        }
    }

    private func applyWindowStyle() {
        let style = store.settings.themePreference.uiUserInterfaceStyle
        for scene in UIApplication.shared.connectedScenes {
            if let windowScene = scene as? UIWindowScene {
                for window in windowScene.windows {
                    window.overrideUserInterfaceStyle = style
                }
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
        if host == "camera" {
            SolaLaunchInbox.shared.enqueue(.camera)
            return
        }
        if host == "search" {
            SolaLaunchInbox.shared.enqueue(.search)
            return
        }
        let components = URLComponents(url: url, resolvingAgainstBaseURL: false)
        let prompt =
            components?.queryItems?.first(where: { $0.name == "q" || $0.name == "prompt" })?.value ?? ""
        SolaLaunchInbox.shared.enqueue(.prompt(prompt))
    }

    private func authenticateIfNeeded() {
        guard store.isLocked && !authenticating else { return }
        let context = LAContext()
        var error: NSError?
        guard context.canEvaluatePolicy(.deviceOwnerAuthentication, error: &error) else {
            store.isLocked = false
            return
        }
        authenticating = true
        context.evaluatePolicy(.deviceOwnerAuthentication, localizedReason: "解锁 Sola") { success, _ in
            DispatchQueue.main.async {
                authenticating = false
                if success {
                    Haptics.success()
                    store.isLocked = false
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
