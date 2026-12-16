import Foundation
import SwiftUI
import UIKit

@MainActor
final class SolaStore: ObservableObject {
    @Published var settings: PersistedSettings
    @Published var sessions: [ChatSession]
    @Published var activeSessionId: UUID?
    @Published var draftText = ""

    @Published var ephemeralMode = false
    @Published var ephemeralMessages: [ChatMessage] = []

    @Published var voiceMode = false
    @Published var sidebarOpen = false
    @Published var showSettings = false
    @Published var showConversationSearch = false
    @Published var showModelSheet = false
    @Published var showPlusSheet = false
    @Published var showApiConfigAlert = false
    @Published var streamingTask: Task<Void, Never>?
    @Published var toastMessage: String?
    @Published var isLocked = false

    let speech = SpeechService()

    private let isUITest: Bool

    init() {
        let uitest = ProcessInfo.processInfo.arguments.contains("--uitest-seed")
        self.isUITest = uitest
        if uitest {
            var seeded = PersistedSettings.default
            seeded.apiConfigs = [.uiTestSeed()]
            seeded.activeApiId = ApiConfig.uiTestSeed().id
            seeded.biometricLockEnabled = false
            self.settings = seeded
            self.sessions = []
            self.isLocked = false
        } else {
            let loaded = SolaPersistence.loadSettings()
            self.settings = loaded
            self.sessions = SolaPersistence.loadSessions()
            self.isLocked = loaded.biometricLockEnabled
        }
    }

    // MARK: - Computed Properties

    var activeConfig: ApiConfig {
        settings.apiConfigs.first(where: { $0.id == settings.activeApiId }) ?? settings.apiConfigs[0]
    }

    var activeCapabilities: ModelCapabilities {
        ModelCapabilities.resolve(protocol: activeConfig.protocolType, model: activeConfig.model)
    }

    var currentEffort: ReasoningEffort {
        guard activeCapabilities.thinking, settings.thinkingEnabled else {
            return .off
        }
        return settings.reasoningEffort
    }

    var activeSession: ChatSession? {
        guard !ephemeralMode, let id = activeSessionId else { return nil }
        return sessions.first(where: { $0.id == id })
    }

    var currentMessages: [ChatMessage] {
        if ephemeralMode {
            return ephemeralMessages
        }
        return activeSession?.messages ?? []
    }

    var isStreaming: Bool {
        streamingTask != nil
    }

    var isWelcome: Bool {
        currentMessages.isEmpty
    }

    var preferredColorScheme: ColorScheme? {
        settings.themePreference.colorScheme
    }

    func accentColor(for scheme: ColorScheme) -> Color {
        settings.accentPalette.accentColor(for: scheme)
    }

    func onAccentColor(for scheme: ColorScheme) -> Color {
        settings.accentPalette.onAccentColor(for: scheme)
    }

    var allModelOptions: [(api: ApiConfig, model: String)] {
        var out: [(api: ApiConfig, model: String)] = []
        for api in settings.apiConfigs {
            let list = api.models.isEmpty ? [api.model] : api.models
            for m in list where !m.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                out.append((api: api, model: m))
            }
        }
        return out
    }

    // MARK: - Persistence Helpers

    func saveSettings() {
        guard !isUITest else { return }
        SolaPersistence.saveSettings(settings)
    }

    func saveSessions() {
        guard !isUITest else { return }
        SolaPersistence.saveSessions(sessions)
    }

    func showToast(_ message: String) {
        toastMessage = message
        Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: 2_600_000_000)
            if self?.toastMessage == message {
                self?.toastMessage = nil
            }
        }
    }

    func dismissKeyboard() {
        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
    }

    // MARK: - Model & Capability Actions

    func selectModel(apiId: String, model: String) {
        settings.activeApiId = apiId
        if let idx = settings.apiConfigs.firstIndex(where: { $0.id == apiId }) {
            settings.apiConfigs[idx].model = model
        }
        saveSettings()
    }

    func applyEffort(_ effort: ReasoningEffort) {
        if effort == .off {
            settings.thinkingEnabled = false
        } else {
            settings.thinkingEnabled = true
            settings.reasoningEffort = effort
        }
        saveSettings()
    }

    func saveApiConfig(_ config: ApiConfig) {
        var updated = config
        if updated.models.isEmpty && !updated.model.isEmpty {
            updated.models = [updated.model]
        } else if updated.model.isEmpty, let first = updated.models.first {
            updated.model = first
        }
        if let idx = settings.apiConfigs.firstIndex(where: { $0.id == updated.id }) {
            settings.apiConfigs[idx] = updated
        } else {
            settings.apiConfigs.append(updated)
        }
        settings.activeApiId = updated.id
        saveSettings()
    }

    func deleteApiConfig(id: String) {
        guard settings.apiConfigs.count > 1 else {
            showToast("至少保留一个模型服务配置")
            return
        }
        _ = SecureKeyStore.set("api:\(id)", "")
        settings.apiConfigs.removeAll { $0.id == id }
        if !settings.apiConfigs.contains(where: { $0.id == settings.activeApiId }) {
            settings.activeApiId = settings.apiConfigs[0].id
        }
        saveSettings()
    }

    // MARK: - Session Management

    func newChat() {
        stopStreaming()
        ephemeralMode = false
        ephemeralMessages = []
        activeSessionId = nil
        draftText = ""
        sidebarOpen = false
    }

    func toggleEphemeral() {
        stopStreaming()
        ephemeralMode.toggle()
        if ephemeralMode {
            activeSessionId = nil
            ephemeralMessages = []
        } else {
            ephemeralMessages = []
        }
    }

    func selectSession(_ id: UUID) {
        stopStreaming()
        ephemeralMode = false
        ephemeralMessages = []
        activeSessionId = id
        sidebarOpen = false
    }

    func togglePin(_ id: UUID) {
        guard let idx = sessions.firstIndex(where: { $0.id == id }) else { return }
        sessions[idx].pinned.toggle()
        saveSessions()
    }

    func renameSession(_ id: UUID, title: String) {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, let idx = sessions.firstIndex(where: { $0.id == id }) else { return }
        sessions[idx].title = trimmed
        saveSessions()
    }

    func deleteSession(_ id: UUID) {
        sessions.removeAll { $0.id == id }
        if activeSessionId == id {
            activeSessionId = nil
        }
        saveSessions()
    }

    func clearAllSessions() {
        stopStreaming()
        sessions = []
        activeSessionId = nil
        ephemeralMessages = []
        saveSessions()
        showToast("已清空所有历史对话")
    }

    // MARK: - Chat Sending & Streaming

    func ensureApiKeyForSending() -> Bool {
        let key = activeConfig.apiKey.trimmingCharacters(in: .whitespacesAndNewlines)
        let origin = activeConfig.origin.lowercased()
        let isLocalKeyless = (origin.contains("127.0.0.1") || origin.contains("localhost") || origin.contains("::1"))
            && activeConfig.protocolType == .openai
        if key.isEmpty && !isLocalKeyless {
            showApiConfigAlert = true
            return false
        }
        return true
    }

    func sendCurrentDraft() {
        let text = draftText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty, !isStreaming else { return }
        guard ensureApiKeyForSending() else { return }

        speech.stopSpeaking()
        draftText = ""
        dismissKeyboard()

        let userMsg = ChatMessage(role: .user, content: text)
        let assistantMsg = ChatMessage(
            role: .assistant,
            content: "",
            model: activeConfig.model,
            isStreaming: true
        )

        let targetSessionId: UUID?
        let historySnapshot: [ChatMessage]

        if ephemeralMode {
            targetSessionId = nil
            historySnapshot = ephemeralMessages + [userMsg]
            ephemeralMessages.append(userMsg)
            ephemeralMessages.append(assistantMsg)
        } else {
            let sid: UUID
            if let existingId = activeSessionId, let idx = sessions.firstIndex(where: { $0.id == existingId }) {
                sid = existingId
                sessions[idx].messages.append(userMsg)
                sessions[idx].messages.append(assistantMsg)
                sessions[idx].updatedAt = Date()
            } else {
                let title = String(text.prefix(24))
                let created = ChatSession(title: title, messages: [userMsg, assistantMsg])
                sid = created.id
                sessions.insert(created, at: 0)
                activeSessionId = sid
            }
            targetSessionId = sid
            let current = sessions.first(where: { $0.id == sid })?.messages ?? []
            historySnapshot = Array(current.dropLast()) // 不包含正在流式填充的占位助手消息
            saveSessions()
        }

        runStream(
            targetSessionId: targetSessionId,
            assistantId: assistantMsg.id,
            history: historySnapshot
        )
    }

    func regenerateLastAssistant() {
        guard !isStreaming, ensureApiKeyForSending() else { return }
        speech.stopSpeaking()

        if ephemeralMode {
            guard let last = ephemeralMessages.last, last.role == .assistant else { return }
            ephemeralMessages.removeLast()
            let assistantMsg = ChatMessage(role: .assistant, content: "", model: activeConfig.model, isStreaming: true)
            let historySnapshot = ephemeralMessages
            ephemeralMessages.append(assistantMsg)
            runStream(targetSessionId: nil, assistantId: assistantMsg.id, history: historySnapshot)
        } else if let sid = activeSessionId, let sIdx = sessions.firstIndex(where: { $0.id == sid }) {
            guard let last = sessions[sIdx].messages.last, last.role == .assistant else { return }
            sessions[sIdx].messages.removeLast()
            let assistantMsg = ChatMessage(role: .assistant, content: "", model: activeConfig.model, isStreaming: true)
            let historySnapshot = sessions[sIdx].messages
            sessions[sIdx].messages.append(assistantMsg)
            saveSessions()
            runStream(targetSessionId: sid, assistantId: assistantMsg.id, history: historySnapshot)
        }
    }

    func stopStreaming() {
        streamingTask?.cancel()
        streamingTask = nil
        finalizeAnyStreamingMessage()
    }

    private func runStream(targetSessionId: UUID?, assistantId: UUID, history: [ChatMessage]) {
        let config = activeConfig
        let thinking = settings.thinkingEnabled && activeCapabilities.thinking && settings.reasoningEffort != .off
        let effort = settings.reasoningEffort
        let search = settings.searchEnabled && activeCapabilities.search
        let params = settings.modelParams
        let streamStart = Date()

        streamingTask = Task { @MainActor [weak self] in
            guard let self else { return }
            var firstThinkingAt: Date?
            var thinkingDurationSet = false

            do {
                let stream = APIClient.streamChat(
                    config: config,
                    history: history,
                    thinking: thinking,
                    effort: effort,
                    search: search,
                    params: params
                )
                for try await event in stream {
                    try Task.checkCancellation()
                    switch event {
                    case .thinkingDelta(let delta):
                        if firstThinkingAt == nil {
                            firstThinkingAt = Date()
                        }
                        self.updateMessage(sessionId: targetSessionId, messageId: assistantId) { msg in
                            msg.thinking += delta
                        }
                    case .textDelta(let delta):
                        var computedSec: Int?
                        if let tStart = firstThinkingAt, !thinkingDurationSet {
                            thinkingDurationSet = true
                            computedSec = max(1, Int(Date().timeIntervalSince(tStart).rounded()))
                        }
                        self.updateMessage(sessionId: targetSessionId, messageId: assistantId) { msg in
                            if let computedSec {
                                msg.thinkingDurationSec = computedSec
                            }
                            msg.content += delta
                        }
                    case .usage(let usage):
                        self.updateMessage(sessionId: targetSessionId, messageId: assistantId) { msg in
                            msg.usage = usage
                        }
                    case .title(let title):
                        if let sid = targetSessionId, let idx = self.sessions.firstIndex(where: { $0.id == sid }) {
                            self.sessions[idx].title = title
                        }
                    }
                }
                self.finishMessage(sessionId: targetSessionId, messageId: assistantId, error: nil, fallbackStart: firstThinkingAt ?? streamStart)
            } catch is CancellationError {
                self.finishMessage(sessionId: targetSessionId, messageId: assistantId, error: nil, fallbackStart: firstThinkingAt ?? streamStart)
            } catch {
                self.finishMessage(sessionId: targetSessionId, messageId: assistantId, error: error.localizedDescription, fallbackStart: firstThinkingAt ?? streamStart)
            }
            self.streamingTask = nil
        }
    }

    private func updateMessage(sessionId: UUID?, messageId: UUID, mutate: (inout ChatMessage) -> Void) {
        if let sid = sessionId {
            guard let sIdx = sessions.firstIndex(where: { $0.id == sid }),
                  let mIdx = sessions[sIdx].messages.firstIndex(where: { $0.id == messageId }) else { return }
            mutate(&sessions[sIdx].messages[mIdx])
        } else if let mIdx = ephemeralMessages.firstIndex(where: { $0.id == messageId }) {
            mutate(&ephemeralMessages[mIdx])
        }
    }

    private func finishMessage(sessionId: UUID?, messageId: UUID, error: String?, fallbackStart: Date) {
        var finalText = ""
        updateMessage(sessionId: sessionId, messageId: messageId) { msg in
            msg.isStreaming = false
            if !msg.thinking.isEmpty && msg.thinkingDurationSec == nil {
                msg.thinkingDurationSec = max(1, Int(Date().timeIntervalSince(fallbackStart).rounded()))
            }
            if let error, !error.isEmpty {
                msg.errorMessage = error
            }
            finalText = msg.content
        }
        if sessionId != nil {
            saveSessions()
        }
        if error == nil && settings.autoRead && !finalText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            speech.speak(finalText, messageId: messageId)
        }
    }

    private func finalizeAnyStreamingMessage() {
        for sIdx in sessions.indices {
            for mIdx in sessions[sIdx].messages.indices where sessions[sIdx].messages[mIdx].isStreaming {
                sessions[sIdx].messages[mIdx].isStreaming = false
            }
        }
        for mIdx in ephemeralMessages.indices where ephemeralMessages[mIdx].isStreaming {
            ephemeralMessages[mIdx].isStreaming = false
        }
        saveSessions()
    }

    // MARK: - Shortcuts / URL Scheme Launch

    func handleLaunchAction(_ action: SolaLaunchAction) {
        switch action {
        case .voice:
            newChat()
            if ensureApiKeyForSending() {
                voiceMode = true
            }
        case .prompt(let text):
            newChat()
            voiceMode = false
            if !text.isEmpty {
                draftText = text
            }
        }
    }
}
