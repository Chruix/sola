import Foundation
import SwiftUI
import UIKit

/// 独立的 60Hz 自适应流式显示缓冲器，隔离单条正在生成的消息重绘，避免整个消息列表每帧全量刷新。
@MainActor
final class ActiveStreamState: ObservableObject {
    @Published var messageId: UUID?
    @Published var displayedContent: String = ""
    @Published var displayedThinking: String = ""
    @Published var displayedSearchStatus: String?
    @Published var displayedSources: [WebSearchResult] = []
    @Published var thinkingDurationSec: Int?
    @Published var scrollTick: UInt64 = 0

    private var queuedThinking: String = ""
    private var queuedContent: String = ""
    private var firstThinkingAt: Date?
    private var durationLocked = false
    private var pacerTask: Task<Void, Never>?
    private var lastScrollTickAt: CFTimeInterval = 0

    func begin(messageId: UUID) {
        pacerTask?.cancel()
        self.messageId = messageId
        displayedContent = ""
        displayedThinking = ""
        displayedSearchStatus = nil
        displayedSources = []
        thinkingDurationSec = nil
        queuedThinking = ""
        queuedContent = ""
        firstThinkingAt = nil
        durationLocked = false
        lastScrollTickAt = CACurrentMediaTime()
        startPacer()
    }

    func enqueueThinking(_ delta: String) {
        guard !delta.isEmpty else { return }
        if firstThinkingAt == nil {
            firstThinkingAt = Date()
        }
        queuedThinking += delta
    }

    func enqueueText(_ delta: String) {
        guard !delta.isEmpty else { return }
        if !durationLocked, let tStart = firstThinkingAt {
            durationLocked = true
            thinkingDurationSec = max(1, Int(Date().timeIntervalSince(tStart).rounded()))
        }
        displayedSearchStatus = nil
        queuedContent += delta
    }

    func setSearchStatus(_ status: String?) {
        displayedSearchStatus = status
    }

    func setSearchSources(_ sources: [WebSearchResult]) {
        displayedSources = sources
    }

    func drainImmediately() {
        pacerTask?.cancel()
        pacerTask = nil
        if !queuedThinking.isEmpty {
            displayedThinking += queuedThinking
            queuedThinking = ""
        }
        if !queuedContent.isEmpty {
            if !durationLocked, let tStart = firstThinkingAt {
                durationLocked = true
                thinkingDurationSec = max(1, Int(Date().timeIntervalSince(tStart).rounded()))
            }
            displayedContent += queuedContent
            queuedContent = ""
            displayedSearchStatus = nil
        }
        scrollTick &+= 1
    }

    func reset() {
        pacerTask?.cancel()
        pacerTask = nil
        messageId = nil
        displayedContent = ""
        displayedThinking = ""
        displayedSearchStatus = nil
        displayedSources = []
        thinkingDurationSec = nil
        queuedThinking = ""
        queuedContent = ""
        firstThinkingAt = nil
        durationLocked = false
    }

    private func startPacer() {
        pacerTask = Task { @MainActor [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 16_000_000) // ~60fps 细腻揭示
                guard let self, !Task.isCancelled else { break }
                var emitted = false

                if !self.queuedThinking.isEmpty {
                    let step = Self.adaptiveStep(backlog: self.queuedThinking.count)
                    let cut = self.queuedThinking.index(self.queuedThinking.startIndex, offsetBy: min(step, self.queuedThinking.count))
                    self.displayedThinking += self.queuedThinking[..<cut]
                    self.queuedThinking.removeSubrange(..<cut)
                    emitted = true
                }

                if self.queuedThinking.isEmpty && !self.queuedContent.isEmpty {
                    let step = Self.adaptiveStep(backlog: self.queuedContent.count)
                    let cut = self.queuedContent.index(self.queuedContent.startIndex, offsetBy: min(step, self.queuedContent.count))
                    self.displayedContent += self.queuedContent[..<cut]
                    self.queuedContent.removeSubrange(..<cut)
                    emitted = true
                }

                if emitted {
                    let now = CACurrentMediaTime()
                    if now - self.lastScrollTickAt >= 0.09 {
                        self.lastScrollTickAt = now
                        self.scrollTick &+= 1
                    }
                }
            }
        }
    }

    private static func adaptiveStep(backlog: Int) -> Int {
        switch backlog {
        case 0...6: return 1
        case 7...22: return 2
        case 23...60: return max(3, backlog / 10)
        default: return max(6, backlog / 6)
        }
    }
}

@MainActor
final class SolaStore: ObservableObject {
    @Published var settings: PersistedSettings
    @Published var sessions: [ChatSession]
    @Published var activeSessionId: UUID?
    @Published var draftText = ""
    @Published var draftAttachments: [ChatAttachment] = []

    @Published var compareTarget: (apiId: String, model: String)?
    @Published var pendingPresetId: String?
    @Published var editingMessageId: UUID?
    private var draftBeforeEdit = ""

    @Published var ephemeralMode = false
    @Published var ephemeralMessages: [ChatMessage] = []

    @Published var voiceMode = false
    @Published var showVoiceSettingsInOverlay = false
    @Published var voiceReplyDidFinishTick: Int = 0
    @Published var sidebarOpen = false
    @Published var showSettings = false
    @Published var showConversationSearch = false
    @Published var showModelSheet = false
    @Published var showPlusSheet = false
    @Published var showApiConfigAlert = false
    @Published var streamingTask: Task<Void, Never>?
    @Published var compareStreamTask: Task<Void, Never>?
    @Published var toastMessage: String?
    @Published var isLocked = false
    @Published var pendingWidgetAction: SolaLaunchAction?
    @Published var isRefreshingMetadata = false

    let speech = SpeechService()
    let streamState = ActiveStreamState()
    private let isUITest: Bool
    private var refreshedMetadataApiIds = Set<String>()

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
        self.speech.activeVoicePersonaId = self.settings.voicePersonaId
    }

    // MARK: - Computed Properties

    var activeConfig: ApiConfig {
        settings.apiConfigs.first(where: { $0.id == settings.activeApiId }) ?? settings.apiConfigs[0]
    }

    var activeCapabilities: ModelCapabilities {
        ModelCapabilities.resolve(protocol: activeConfig.protocolType, model: activeConfig.model)
    }

    var canUseSearch: Bool {
        true
    }

    var activeThinkingLevels: [ThinkingLevelOption] {
        activeConfig.resolvedThinkingLevels(for: activeConfig.model)
    }

    var currentEffortOption: ThinkingLevelOption {
        let levels = activeThinkingLevels
        guard activeCapabilities.thinking, settings.thinkingEnabled else {
            return levels.first(where: \.isOff) ?? .offOption
        }
        let key = "\(activeConfig.id)::\(activeConfig.model)"
        let wantedId = settings.modelEffortSelections[key] ?? settings.selectedEffortId
        if let matched = levels.first(where: { $0.id.caseInsensitiveCompare(wantedId) == .orderedSame }), !matched.isOff {
            return matched
        }
        if let medium = levels.first(where: { $0.id == "medium" }) {
            return medium
        }
        if let firstNonOff = levels.first(where: { !$0.isOff }) {
            return firstNonOff
        }
        return levels.first ?? .offOption
    }

    var currentEffort: ReasoningEffort {
        let option = currentEffortOption
        if option.isOff { return .off }
        switch option.id.lowercased() {
        case "minimal", "low": return .low
        case "medium": return .medium
        default: return .high
        }
    }

    var currentEffortProgress: CGFloat {
        let levels = activeThinkingLevels
        let option = currentEffortOption
        if option.isOff { return 0 }
        let nonOff = levels.filter { !$0.isOff }
        guard !nonOff.isEmpty else { return 0 }
        guard let idx = nonOff.firstIndex(where: { $0.id == option.id }) else { return 0.5 }
        return CGFloat(idx + 1) / CGFloat(nonOff.count)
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

    var activePreset: SystemPromptPreset? {
        guard let pid = activeSession?.systemPromptPresetId ?? pendingPresetId ?? settings.activePromptPresetId else {
            return nil
        }
        return settings.promptPresets.first(where: { $0.id == pid })
    }

    var isStreaming: Bool {
        streamingTask != nil || compareStreamTask != nil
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

    func controlTint(for scheme: ColorScheme) -> Color {
        settings.accentPalette.controlTint(for: scheme)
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

    var compareOptions: [(api: ApiConfig, model: String)] {
        allModelOptions.filter { $0.api.id != activeConfig.id || $0.model != activeConfig.model }
    }

    var bookmarkedItems: [(session: ChatSession, message: ChatMessage)] {
        var items: [(session: ChatSession, message: ChatMessage)] = []
        for session in sessions {
            for message in session.messages where message.bookmarked {
                items.append((session: session, message: message))
            }
        }
        return items
    }

    var detectedDraftURL: String? {
        guard let range = draftText.range(of: #"https?://[^\s<>"')\]}]+"#, options: .regularExpression) else {
            return nil
        }
        return String(draftText[range])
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

    // MARK: - Model & Preset Actions

    func selectModel(apiId: String, model: String) {
        settings.activeApiId = apiId
        if let idx = settings.apiConfigs.firstIndex(where: { $0.id == apiId }) {
            settings.apiConfigs[idx].model = model
        }
        saveSettings()
        refreshActiveModelMetadataIfNeeded()
    }

    func selectThinkingLevel(_ option: ThinkingLevelOption) {
        let key = "\(activeConfig.id)::\(activeConfig.model)"
        if option.isOff {
            settings.thinkingEnabled = false
            settings.modelEffortSelections[key] = option.id
        } else {
            settings.thinkingEnabled = true
            settings.selectedEffortId = option.id
            settings.modelEffortSelections[key] = option.id
            switch option.id.lowercased() {
            case "minimal", "low": settings.reasoningEffort = .low
            case "medium": settings.reasoningEffort = .medium
            default: settings.reasoningEffort = .high
            }
        }
        saveSettings()
    }

    func applyEffort(_ effort: ReasoningEffort) {
        selectThinkingLevel(.fromWireValue(effort.rawValue))
    }

    func setCustomThinkingLevels(_ levels: [ThinkingLevelOption]?, forApiId apiId: String, model: String) {
        guard let idx = settings.apiConfigs.firstIndex(where: { $0.id == apiId }) else { return }
        if let levels, !levels.isEmpty {
            settings.apiConfigs[idx].customThinkingLevels[model] = levels
        } else {
            settings.apiConfigs[idx].customThinkingLevels.removeValue(forKey: model)
        }
        saveSettings()
    }

    func applyFetchedMetadata(_ metadata: [String: ModelMetadata], forApiId apiId: String) {
        guard !metadata.isEmpty,
              let idx = settings.apiConfigs.firstIndex(where: { $0.id == apiId }) else { return }
        for (modelId, meta) in metadata {
            settings.apiConfigs[idx].modelMetadata[modelId] = meta
        }
        saveSettings()
    }

    func refreshActiveModelMetadataIfNeeded(force: Bool = false) {
        let cfg = activeConfig
        guard !isUITest,
              !cfg.apiKey.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || cfg.protocolType == .openai else {
            return
        }
        if !force {
            if refreshedMetadataApiIds.contains(cfg.id) { return }
            if cfg.modelMetadata[cfg.model] != nil {
                refreshedMetadataApiIds.insert(cfg.id)
                return
            }
        }
        refreshedMetadataApiIds.insert(cfg.id)
        isRefreshingMetadata = true
        Task { @MainActor [weak self] in
            guard let self else { return }
            defer { self.isRefreshingMetadata = false }
            if let result = try? await APIClient.fetchModelsWithMetadata(config: cfg) {
                self.applyFetchedMetadata(result.metadata, forApiId: cfg.id)
            }
        }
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

    func addDiscoveredConfigs(_ discovered: [ApiConfig]) -> Int {
        var added = 0
        for item in discovered {
            if let idx = settings.apiConfigs.firstIndex(where: { $0.origin.lowercased() == item.origin.lowercased() }) {
                let merged = Array(Set(settings.apiConfigs[idx].models + item.models)).sorted()
                settings.apiConfigs[idx].models = merged
            } else {
                settings.apiConfigs.append(item)
                added += 1
            }
        }
        saveSettings()
        return added
    }

    func setPreset(_ presetId: String?) {
        if let sid = activeSessionId, let idx = sessions.firstIndex(where: { $0.id == sid }) {
            sessions[idx].systemPromptPresetId = presetId
            saveSessions()
        } else {
            pendingPresetId = presetId
            settings.activePromptPresetId = presetId
            saveSettings()
        }
    }

    func setDefaultPreset(_ presetId: String?) {
        settings.activePromptPresetId = presetId
        pendingPresetId = presetId
        saveSettings()
    }

    func beginEditingMessage(_ message: ChatMessage) {
        guard !isStreaming, message.role == .user else { return }
        speech.stopSpeaking()
        if editingMessageId == nil {
            draftBeforeEdit = draftText
        }
        editingMessageId = message.id
        draftText = message.content
    }

    func cancelEditingMessage() {
        guard editingMessageId != nil else { return }
        editingMessageId = nil
        draftText = draftBeforeEdit
        draftBeforeEdit = ""
        dismissKeyboard()
    }

    // MARK: - Session Management

    func newChat() {
        stopStreaming()
        ephemeralMode = false
        ephemeralMessages = []
        activeSessionId = nil
        draftText = ""
        draftAttachments = []
        pendingPresetId = nil
        editingMessageId = nil
        draftBeforeEdit = ""
        compareTarget = nil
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
        compareTarget = nil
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

    func importSessions(_ imported: [ChatSession]) {
        var byId = Dictionary(uniqueKeysWithValues: sessions.map { ($0.id, $0) })
        for s in imported {
            byId[s.id] = s
        }
        sessions = byId.values.sorted { $0.updatedAt > $1.updatedAt }
        saveSessions()
        showToast("已导入 \(imported.count) 条对话")
    }

    // MARK: - Attachments & URL Helper

    func addDraftAttachment(_ attachment: ChatAttachment) {
        if draftAttachments.count >= 6 {
            showToast("单条消息最多附加 6 个文件")
            return
        }
        draftAttachments.append(attachment)
    }

    func removeDraftAttachment(_ id: UUID) {
        draftAttachments.removeAll { $0.id == id }
    }

    func readDetectedUrlIntoDraft(_ urlString: String) {
        Task { @MainActor [weak self] in
            guard let self else { return }
            do {
                let page = try await CustomSearchService.readWebPage(urlString: urlString)
                guard !page.text.isEmpty else {
                    self.showToast("未能从该页面提取正文")
                    return
                }
                let title = page.title.isEmpty ? urlString : page.title
                self.draftText += "\n\n[\(title)](\(urlString))\n\(page.text)"
                self.showToast("已附加网页正文：\(title)")
            } catch {
                self.showToast("抓取链接失败：\(error.localizedDescription)")
            }
        }
    }

    // MARK: - Sending, Streaming, Compare, Branching, Compaction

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
        let attachments = draftAttachments
        guard (!text.isEmpty || !attachments.isEmpty), !isStreaming else { return }

        if let editId = editingMessageId {
            guard ensureApiKeyForSending() else { return }
            editingMessageId = nil
            draftBeforeEdit = ""
            draftText = ""
            draftAttachments = []
            dismissKeyboard()
            editUserMessage(id: editId, newText: text)
            return
        }

        // 内置指令处理
        if text == "/clear" {
            newChat()
            return
        }
        if text == "/ghost" {
            draftText = ""
            toggleEphemeral()
            return
        }
        if text == "/compact" {
            draftText = ""
            compactCurrentSession()
            return
        }

        guard ensureApiKeyForSending() else { return }

        speech.stopSpeaking()
        draftText = ""
        draftAttachments = []
        dismissKeyboard()

        let userMsg = ChatMessage(role: .user, content: text, attachments: attachments)
        let peerTarget = compareTarget
        let assistantMsg = ChatMessage(
            role: .assistant,
            content: "",
            model: activeConfig.model,
            isStreaming: true,
            comparePeer: peerTarget.map { AssistantVersion(content: "", model: $0.model) },
            comparePeerStreaming: peerTarget != nil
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
                let rawTitle = text.isEmpty ? (attachments.first?.filename ?? "新对话") : text
        let resolvedPresetId = pendingPresetId ?? settings.activePromptPresetId
        let created = ChatSession(
            title: String(rawTitle.prefix(24)),
            messages: [userMsg, assistantMsg],
            systemPromptPresetId: resolvedPresetId
        )
        pendingPresetId = nil
                sid = created.id
                sessions.insert(created, at: 0)
                activeSessionId = sid
            }
            targetSessionId = sid
            let current = sessions.first(where: { $0.id == sid })?.messages ?? []
            historySnapshot = slicedHistoryForSession(sid: sid, fullMessages: Array(current.dropLast()))
            saveSessions()
        }

        let resolvedConfig = activeConfig
        runStream(
            targetSessionId: targetSessionId,
            assistantId: assistantMsg.id,
            history: historySnapshot,
            config: resolvedConfig,
            appendAsNewVersion: false
        )

        if let peerTarget,
           let peerApi = settings.apiConfigs.first(where: { $0.id == peerTarget.apiId }) {
            var peerConfig = peerApi
            peerConfig.model = peerTarget.model
            runComparePeerStream(
                targetSessionId: targetSessionId,
                assistantId: assistantMsg.id,
                history: historySnapshot,
                peerConfig: peerConfig
            )
        }
    }

    func sendQuickFollowUp(_ promptText: String) {
        guard !isStreaming else { return }
        draftText = promptText
        sendCurrentDraft()
    }

    func editUserMessage(id: UUID, newText: String) {
        guard !isStreaming, ensureApiKeyForSending() else { return }
        speech.stopSpeaking()
        dismissKeyboard()
        if ephemeralMode {
            guard let idx = ephemeralMessages.firstIndex(where: { $0.id == id }) else { return }
            ephemeralMessages[idx].content = newText
            let prefix = Array(ephemeralMessages.prefix(idx + 1))
            let newAssistant = ChatMessage(role: .assistant, content: "", model: activeConfig.model, isStreaming: true)
            ephemeralMessages = prefix + [newAssistant]
            runStream(targetSessionId: nil, assistantId: newAssistant.id, history: prefix, config: activeConfig, appendAsNewVersion: false)
        } else if let sid = activeSessionId, let sIdx = sessions.firstIndex(where: { $0.id == sid }),
                  let mIdx = sessions[sIdx].messages.firstIndex(where: { $0.id == id }) {
            sessions[sIdx].messages[mIdx].content = newText
            sessions[sIdx].updatedAt = Date()
            let prefix = Array(sessions[sIdx].messages.prefix(mIdx + 1))
            let newAssistant = ChatMessage(role: .assistant, content: "", model: activeConfig.model, isStreaming: true)
            sessions[sIdx].messages = prefix + [newAssistant]
            saveSessions()
            let slice = slicedHistoryForSession(sid: sid, fullMessages: prefix)
            runStream(targetSessionId: sid, assistantId: newAssistant.id, history: slice, config: activeConfig, appendAsNewVersion: false)
        }
    }

    func regenerateLastAssistant() {
        guard !isStreaming, ensureApiKeyForSending(),
              let last = currentMessages.last, last.role == .assistant else { return }
        regenerateWithModel(messageId: last.id, apiId: activeConfig.id, model: activeConfig.model)
    }

    func regenerateWithModel(messageId: UUID, apiId: String, model: String) {
        guard !isStreaming,
              var targetApi = settings.apiConfigs.first(where: { $0.id == apiId }) else { return }
        targetApi.model = model
        speech.stopSpeaking()

        let sid = ephemeralMode ? nil : activeSessionId
        let messages = currentMessages
        guard let idx = messages.firstIndex(where: { $0.id == messageId }) else { return }

        updateMessage(sessionId: sid, messageId: messageId) { msg in
            msg.ensurePrimaryVersionSnapshot()
            let fresh = AssistantVersion(content: "", model: model)
            msg.versions.append(fresh)
            msg.activeVersionIndex = msg.versions.count - 1
            msg.syncActiveVersion()
            msg.comparePeer = nil
            msg.comparePeerStreaming = false
            msg.searchStatus = nil
            msg.isStreaming = true
        }

        let historyUpToUser = Array(messages.prefix(idx))
        let historySlice = sid.map { slicedHistoryForSession(sid: $0, fullMessages: historyUpToUser) } ?? historyUpToUser
        runStream(
            targetSessionId: sid,
            assistantId: messageId,
            history: historySlice,
            config: targetApi,
            appendAsNewVersion: true
        )
    }

    func switchVersion(messageId: UUID, delta: Int) {
        let sid = ephemeralMode ? nil : activeSessionId
        updateMessage(sessionId: sid, messageId: messageId) { msg in
            guard msg.versions.count > 1 else { return }
            msg.activeVersionIndex = max(0, min(msg.versions.count - 1, msg.activeVersionIndex + delta))
            msg.syncActiveVersion()
        }
        if sid != nil { saveSessions() }
    }

    func adoptCompareWinner(messageId: UUID, usePeer: Bool) {
        let sid = ephemeralMode ? nil : activeSessionId
        updateMessage(sessionId: sid, messageId: messageId) { msg in
            guard let peer = msg.comparePeer else { return }
            let primary = AssistantVersion(
                content: msg.content,
                thinking: msg.thinking,
                thinkingDurationSec: msg.thinkingDurationSec,
                model: msg.model,
                usage: msg.usage,
                errorMessage: msg.errorMessage,
                createdAt: msg.createdAt
            )
            msg.versions = [primary, peer]
            msg.activeVersionIndex = usePeer ? 1 : 0
            msg.syncActiveVersion()
            msg.comparePeer = nil
            msg.comparePeerStreaming = false
        }
        compareTarget = nil
        if sid != nil { saveSessions() }
    }

    func branchToNewSession(upToMessageId: UUID) {
        let sourceMessages = currentMessages
        guard let idx = sourceMessages.firstIndex(where: { $0.id == upToMessageId }) else { return }
        let sliced = Array(sourceMessages.prefix(idx + 1)).map { msg -> ChatMessage in
            var copy = msg
            copy.id = UUID()
            copy.isStreaming = false
            copy.comparePeer = nil
            copy.comparePeerStreaming = false
            return copy
        }
        let firstPrompt = sliced.first(where: { $0.role == .user })?.content ?? "分支对话"
        let created = ChatSession(
            title: "\(String(firstPrompt.prefix(18))) (分支)",
            messages: sliced,
            systemPromptPresetId: activeSession?.systemPromptPresetId
        )
        ephemeralMode = false
        ephemeralMessages = []
        sessions.insert(created, at: 0)
        activeSessionId = created.id
        saveSessions()
        showToast("已从该节点创建新分支对话")
    }

    func toggleBookmark(messageId: UUID) {
        let sid = ephemeralMode ? nil : activeSessionId
        updateMessage(sessionId: sid, messageId: messageId) { msg in
            msg.bookmarked.toggle()
        }
        if sid != nil { saveSessions() }
    }

    func compactCurrentSession() {
        guard let sid = activeSessionId,
              let sIdx = sessions.firstIndex(where: { $0.id == sid }),
              sessions[sIdx].messages.count >= 4 else {
            showToast("当前对话轮次较少，暂无需浓缩")
            return
        }
        var helperConfig = activeConfig
        if let helperApiId = settings.modelParams.helperApiId,
           let api = settings.apiConfigs.first(where: { $0.id == helperApiId }) {
            helperConfig = api
            if let helperModel = settings.modelParams.helperModel, !helperModel.isEmpty {
                helperConfig.model = helperModel
            }
        }
        let messages = sessions[sIdx].messages
        let cutCount = max(2, messages.count - 4)
        let toSummarize = Array(messages.prefix(cutCount))
        showToast("正在浓缩早期对话...")

        Task { @MainActor [weak self] in
            guard let self else { return }
            do {
                let summary = try await APIClient.summarizeHistory(config: helperConfig, messages: toSummarize)
                guard !summary.isEmpty, let idx = self.sessions.firstIndex(where: { $0.id == sid }) else { return }
                self.sessions[idx].compactedSummary = summary
                self.sessions[idx].compactedBeforeCount = cutCount
                self.saveSessions()
                self.showToast("已完成历史上下文浓缩")
            } catch {
                self.showToast("浓缩失败：\(error.localizedDescription)")
            }
        }
    }

    func stopStreaming() {
        streamingTask?.cancel()
        streamingTask = nil
        compareStreamTask?.cancel()
        compareStreamTask = nil
        if let activeMsgId = streamState.messageId {
            let sid: UUID? = ephemeralMode ? nil : activeSessionId
            streamState.drainImmediately()
            let contentSnapshot = streamState.displayedContent
            let thinkingSnapshot = streamState.displayedThinking
            let secSnapshot = streamState.thinkingDurationSec
            updateMessage(sessionId: sid, messageId: activeMsgId) { msg in
                if !msg.versions.isEmpty {
                    let i = msg.activeVersionIndex
                    if msg.versions[i].content.count < contentSnapshot.count { msg.versions[i].content = contentSnapshot }
                    if msg.versions[i].thinking.count < thinkingSnapshot.count { msg.versions[i].thinking = thinkingSnapshot }
                    if msg.versions[i].thinkingDurationSec == nil { msg.versions[i].thinkingDurationSec = secSnapshot }
                    msg.syncActiveVersion()
                } else {
                    if msg.content.count < contentSnapshot.count { msg.content = contentSnapshot }
                    if msg.thinking.count < thinkingSnapshot.count { msg.thinking = thinkingSnapshot }
                    if msg.thinkingDurationSec == nil { msg.thinkingDurationSec = secSnapshot }
                }
            }
        }
        streamState.reset()
        finalizeAnyStreamingMessage()
    }

    private func slicedHistoryForSession(sid: UUID, fullMessages: [ChatMessage]) -> [ChatMessage] {
        guard let session = sessions.first(where: { $0.id == sid }),
              session.compactedBeforeCount > 0,
              session.compactedBeforeCount < fullMessages.count else {
            return fullMessages
        }
        return Array(fullMessages.dropFirst(session.compactedBeforeCount))
    }

    private func buildSystemPromptForRun(sessionId: UUID?, userQuery: String, model: String) async -> String {
        let presetTemplate = activePreset?.content ?? settings.modelParams.systemPrompt
        var system = SystemPromptPreset.resolveVariables(presetTemplate, model: model, location: settings.userLocation)

        let temporalBlock = UserLocation.currentTemporalContext(location: settings.userLocation)
        system += "\n\n[当前实时上下文]\n\(temporalBlock)\n当用户询问今天、现在、当前时间、星期几、近期或本地相关问题时，请严格以上述实时时间与地区为准。"

        if voiceMode {
            system += "\n\n[实时语音对话模式] 你正在与用户进行实时语音交流，请用自然口语化的中文回复，控制在 2~4 句简洁表达，避免输出 Markdown 标题、表格、列表符号或冗长代码块（除非用户明确要求）。"
        }

        if let sessionId,
           let session = sessions.first(where: { $0.id == sessionId }),
           let summary = session.compactedSummary,
           !summary.isEmpty {
            system += "\n\n[早期对话摘要]\n\(summary)"
        }

        // HTTP MCP /tool 指令调用注入
        if settings.mcpConfig.enabled && userQuery.hasPrefix("/tool ") {
            let rest = String(userQuery.dropFirst(6)).trimmingCharacters(in: .whitespaces)
            let parts = rest.split(separator: " ", maxSplits: 1)
            if let toolName = parts.first.map(String.init), !toolName.isEmpty {
                var args: [String: Any] = [:]
                if parts.count > 1,
                   let jsonData = String(parts[1]).data(using: .utf8),
                   let parsed = try? JSONSerialization.jsonObject(with: jsonData) as? [String: Any] {
                    args = parsed
                }
                if let output = try? await McpClient.callTool(config: settings.mcpConfig, name: toolName, arguments: args),
                   !output.isEmpty {
                    system += "\n\n[MCP 工具 \(toolName) 返回结果]\n\(output)"
                }
            }
        }
        return system
    }

    private func runStream(
        targetSessionId: UUID?,
        assistantId: UUID,
        history: [ChatMessage],
        config: ApiConfig,
        appendAsNewVersion: Bool
    ) {
        let caps = ModelCapabilities.resolve(protocol: config.protocolType, model: config.model)
        let effortOption = currentEffortOption
        let thinking = settings.thinkingEnabled && caps.thinking && !effortOption.isOff
        let search = settings.searchEnabled && caps.search
        let searchConfig = settings.searchService
        let params = settings.modelParams
        let lastUserQuery = history.last(where: { $0.role == .user })?.content ?? ""
        let streamStart = Date()
        let inVoiceMode = voiceMode

        streamingTask = Task { @MainActor [weak self] in
            guard let self else { return }
            let resolvedSystem = await self.buildSystemPromptForRun(
                sessionId: targetSessionId,
                userQuery: lastUserQuery,
                model: config.model
            )

            var streamingSpeechStarted = false
            if inVoiceMode {
                streamingSpeechStarted = true
                self.speech.activeVoicePersonaId = self.settings.voicePersonaId
                self.speech.beginStreamingSpeech(
                    messageId: assistantId,
                    voiceConfig: self.settings.voiceService,
                    keepPlayAndRecord: true
                ) { [weak self] in
                    self?.voiceReplyDidFinishTick &+= 1
                }
            }

            var firstThinkingAt: Date?
            var fullThinking = ""
            var fullContent = ""
            var latestUsage: TokenUsage?
            var latestSources: [WebSearchResult] = []
            var lastCommitTime = CACurrentMediaTime()

            self.streamState.begin(messageId: assistantId)

            @MainActor func commitSnapshotToStore(force: Bool = false) {
                let now = CACurrentMediaTime()
                guard force || (now - lastCommitTime >= 1.2) else { return }
                lastCommitTime = now
                let secSnapshot = self.streamState.thinkingDurationSec
                self.updateMessage(sessionId: targetSessionId, messageId: assistantId) { msg in
                    if appendAsNewVersion, !msg.versions.isEmpty {
                        let i = msg.activeVersionIndex
                        msg.versions[i].thinking = fullThinking
                        msg.versions[i].content = fullContent
                        if let secSnapshot { msg.versions[i].thinkingDurationSec = secSnapshot }
                        if let latestUsage { msg.versions[i].usage = latestUsage }
                        if !latestSources.isEmpty { msg.versions[i].searchSources = latestSources }
                        msg.syncActiveVersion()
                    } else {
                        msg.thinking = fullThinking
                        msg.content = fullContent
                        if let secSnapshot { msg.thinkingDurationSec = secSnapshot }
                        if let latestUsage { msg.usage = latestUsage }
                        if !latestSources.isEmpty { msg.searchSources = latestSources }
                    }
                    msg.searchStatus = self.streamState.displayedSearchStatus
                }
            }

            do {
                let stream = APIClient.streamChat(
                    config: config,
                    history: history,
                    thinking: thinking,
                    effortOption: effortOption,
                    search: search,
                    searchConfig: searchConfig,
                    params: params,
                    systemOverride: resolvedSystem
                )
                for try await event in stream {
                    try Task.checkCancellation()
                    switch event {
                    case .thinkingDelta(let delta):
                        if firstThinkingAt == nil { firstThinkingAt = Date() }
                        fullThinking += delta
                        self.streamState.enqueueThinking(delta)
                        commitSnapshotToStore()
                    case .textDelta(let delta):
                        fullContent += delta
                        self.streamState.enqueueText(delta)
                        if streamingSpeechStarted {
                            self.speech.enqueueStreamingTextDelta(delta)
                        }
                        commitSnapshotToStore()
                    case .usage(let usage):
                        latestUsage = usage
                    case .title(let title):
                        if let sid = targetSessionId, let idx = self.sessions.firstIndex(where: { $0.id == sid }) {
                            self.sessions[idx].title = title
                        }
                    case .searchStatus(let status):
                        self.streamState.setSearchStatus(status)
                    case .searchSources(let sources):
                        latestSources = sources
                        self.streamState.setSearchSources(sources)
                    }
                }
                self.streamState.drainImmediately()
                commitSnapshotToStore(force: true)
                self.streamState.reset()
                self.finishMessage(sessionId: targetSessionId, messageId: assistantId, error: nil, fallbackStart: firstThinkingAt ?? streamStart, isVersion: appendAsNewVersion, streamingSpeechStarted: streamingSpeechStarted)
            } catch is CancellationError {
                self.streamState.drainImmediately()
                commitSnapshotToStore(force: true)
                self.streamState.reset()
                if streamingSpeechStarted { self.speech.stopSpeaking() }
                self.finishMessage(sessionId: targetSessionId, messageId: assistantId, error: nil, fallbackStart: firstThinkingAt ?? streamStart, isVersion: appendAsNewVersion, streamingSpeechStarted: false)
            } catch {
                self.streamState.drainImmediately()
                commitSnapshotToStore(force: true)
                self.streamState.reset()
                if streamingSpeechStarted { self.speech.stopSpeaking() }
                self.finishMessage(sessionId: targetSessionId, messageId: assistantId, error: error.localizedDescription, fallbackStart: firstThinkingAt ?? streamStart, isVersion: appendAsNewVersion, streamingSpeechStarted: false)
            }
            self.streamingTask = nil
        }
    }

    private func runComparePeerStream(
        targetSessionId: UUID?,
        assistantId: UUID,
        history: [ChatMessage],
        peerConfig: ApiConfig
    ) {
        let params = settings.modelParams
        let streamStart = Date()
        let lastUserQuery = history.last(where: { $0.role == .user })?.content ?? ""

        compareStreamTask = Task { @MainActor [weak self] in
            guard let self else { return }
            let resolvedSystem = await self.buildSystemPromptForRun(
                sessionId: targetSessionId,
                userQuery: lastUserQuery,
                model: peerConfig.model
            )
            var firstThinkingAt: Date?
            var durationSet = false
            do {
                let stream = APIClient.streamChat(
                    config: peerConfig,
                    history: history,
                    thinking: false,
                    effortOption: .offOption,
                    search: false,
                    params: params,
                    systemOverride: resolvedSystem
                )
                for try await event in stream {
                    try Task.checkCancellation()
                    self.updateMessage(sessionId: targetSessionId, messageId: assistantId) { msg in
                        guard msg.comparePeer != nil else { return }
                        switch event {
                        case .thinkingDelta(let d):
                            if firstThinkingAt == nil { firstThinkingAt = Date() }
                            msg.comparePeer?.thinking += d
                        case .textDelta(let d):
                            if let t = firstThinkingAt, !durationSet {
                                durationSet = true
                                msg.comparePeer?.thinkingDurationSec = max(1, Int(Date().timeIntervalSince(t).rounded()))
                            }
                            msg.comparePeer?.content += d
                        case .usage(let u):
                            msg.comparePeer?.usage = u
                        case .title, .searchStatus, .searchSources:
                            break
                        }
                    }
                }
            } catch is CancellationError {
                // ignore
            } catch {
                self.updateMessage(sessionId: targetSessionId, messageId: assistantId) { msg in
                    msg.comparePeer?.errorMessage = error.localizedDescription
                }
            }
            self.updateMessage(sessionId: targetSessionId, messageId: assistantId) { msg in
                if !(msg.comparePeer?.thinking.isEmpty ?? true) && msg.comparePeer?.thinkingDurationSec == nil {
                    msg.comparePeer?.thinkingDurationSec = max(1, Int(Date().timeIntervalSince(firstThinkingAt ?? streamStart).rounded()))
                }
                msg.comparePeerStreaming = false
            }
            if targetSessionId != nil { self.saveSessions() }
            self.compareStreamTask = nil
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

    private func finishMessage(sessionId: UUID?, messageId: UUID, error: String?, fallbackStart: Date, isVersion: Bool, streamingSpeechStarted: Bool = false) {
        var finalText = ""
        updateMessage(sessionId: sessionId, messageId: messageId) { msg in
            msg.isStreaming = false
            msg.searchStatus = nil
            if isVersion && !msg.versions.isEmpty {
                let i = msg.activeVersionIndex
                if !msg.versions[i].thinking.isEmpty && msg.versions[i].thinkingDurationSec == nil {
                    msg.versions[i].thinkingDurationSec = max(1, Int(Date().timeIntervalSince(fallbackStart).rounded()))
                }
                if let error, !error.isEmpty { msg.versions[i].errorMessage = error }
                msg.syncActiveVersion()
            } else {
                if !msg.thinking.isEmpty && msg.thinkingDurationSec == nil {
                    msg.thinkingDurationSec = max(1, Int(Date().timeIntervalSince(fallbackStart).rounded()))
                }
                if let error, !error.isEmpty { msg.errorMessage = error }
            }
            finalText = msg.content
        }
        if sessionId != nil {
            saveSessions()
            // 自动上下文浓缩检查
            if settings.modelParams.autoCompact, let sid = sessionId, let session = sessions.first(where: { $0.id == sid }) {
                let totalChars = session.messages.dropFirst(session.compactedBeforeCount).reduce(0) { $0 + $1.content.count }
                if totalChars / 3 > settings.modelParams.contextTokenBudget && session.messages.count >= 8 {
                    compactCurrentSession()
                }
            }
        }
        if streamingSpeechStarted {
            if error == nil && !finalText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                speech.finishStreamingSpeechInput()
            } else {
                speech.stopSpeaking()
                if voiceMode { voiceReplyDidFinishTick &+= 1 }
            }
            return
        }
        let shouldAutoSpeak = error == nil && (settings.autoRead || voiceMode) && !finalText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        if shouldAutoSpeak {
            let inVoiceMode = voiceMode
            speech.activeVoicePersonaId = settings.voicePersonaId
            speech.speak(
                finalText,
                messageId: messageId,
                voiceConfig: settings.voiceService,
                keepPlayAndRecord: inVoiceMode
            ) { [weak self] in
                self?.voiceReplyDidFinishTick &+= 1
            }
        } else if voiceMode {
            voiceReplyDidFinishTick &+= 1
        }
    }

    private func finalizeAnyStreamingMessage() {
        for sIdx in sessions.indices {
            for mIdx in sessions[sIdx].messages.indices {
                sessions[sIdx].messages[mIdx].isStreaming = false
                sessions[sIdx].messages[mIdx].comparePeerStreaming = false
                sessions[sIdx].messages[mIdx].searchStatus = nil
            }
        }
        for mIdx in ephemeralMessages.indices {
            ephemeralMessages[mIdx].isStreaming = false
            ephemeralMessages[mIdx].comparePeerStreaming = false
            ephemeralMessages[mIdx].searchStatus = nil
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
        case .camera:
            newChat()
            voiceMode = false
            pendingWidgetAction = .camera
        case .search:
            newChat()
            voiceMode = false
            settings.searchEnabled = true
            saveSettings()
            pendingWidgetAction = .search
        }
    }
}
