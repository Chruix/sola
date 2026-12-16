import AppIntents
import Foundation

enum SolaLaunchAction: Equatable {
    case prompt(String)
    case voice
    case camera
    case search
}

@MainActor
final class SolaLaunchInbox {
    static let shared = SolaLaunchInbox()
    static let notification = Notification.Name("SolaLaunchActionNotification")
    private(set) var pending: SolaLaunchAction?

    func enqueue(_ action: SolaLaunchAction) {
        pending = action
        NotificationCenter.default.post(name: Self.notification, object: nil)
    }

    func consume() -> SolaLaunchAction? {
        let current = pending
        pending = nil
        return current
    }
}

@available(iOS 16.0, *)
struct AskSolaIntent: AppIntent {
    static var title: LocalizedStringResource = "向 Sola 提问"
    static var description = IntentDescription("打开 Sola 并填入提问内容")
    static var openAppWhenRun: Bool = true

    @Parameter(title: "提问内容")
    var prompt: String?

    @MainActor
    func perform() async throws -> some IntentResult {
        let text = (prompt ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        SolaLaunchInbox.shared.enqueue(.prompt(text))
        return .result()
    }
}

@available(iOS 16.0, *)
struct StartVoiceSolaIntent: AppIntent {
    static var title: LocalizedStringResource = "Sola 语音对话"
    static var description = IntentDescription("直接以语音模式打开 Sola")
    static var openAppWhenRun: Bool = true

    @MainActor
    func perform() async throws -> some IntentResult {
        SolaLaunchInbox.shared.enqueue(.voice)
        return .result()
    }
}

@available(iOS 16.0, *)
struct SolaShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: AskSolaIntent(),
            phrases: [
                "用 \(.applicationName) 提问",
                "Ask \(.applicationName)",
            ]
        )
        AppShortcut(
            intent: StartVoiceSolaIntent(),
            phrases: [
                "打开 \(.applicationName) 语音",
                "Voice chat with \(.applicationName)",
            ]
        )
    }
}
