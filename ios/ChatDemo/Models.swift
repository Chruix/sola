import Foundation
import SwiftUI

enum ApiProtocol: String, Codable, CaseIterable, Identifiable {
    case deepseek
    case openai
    case anthropic
    case google

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .deepseek: return "DeepSeek 原生"
        case .openai: return "OpenAI 兼容"
        case .anthropic: return "Anthropic 原生"
        case .google: return "Google Gemini"
        }
    }

    var shortLabel: String {
        switch self {
        case .deepseek: return "DeepSeek"
        case .openai: return "OpenAI"
        case .anthropic: return "Anthropic"
        case .google: return "Gemini"
        }
    }

    var defaultOrigin: String {
        switch self {
        case .deepseek: return "https://api.deepseek.com"
        case .openai: return "https://api.openai.com/v1"
        case .anthropic: return "https://api.anthropic.com"
        case .google: return "https://generativelanguage.googleapis.com"
        }
    }

    var defaultModels: [String] {
        switch self {
        case .deepseek: return ["deepseek-flash", "deepseek-v4-pro"]
        case .openai: return ["gpt-4o-mini", "o3-mini"]
        case .anthropic: return ["claude-3-7-sonnet-latest", "claude-sonnet-4-20250514"]
        case .google: return ["gemini-2.5-flash", "gemini-2.5-pro"]
        }
    }

    var protocolHint: String {
        switch self {
        case .deepseek: return "DeepSeek 协议，支持深度思考、联网搜索等完整能力。"
        case .openai: return "支持 OpenAI、OpenRouter、Ollama、LM Studio 等 /v1 接口。"
        case .anthropic: return "Anthropic 官方 Messages API（x-api-key + anthropic-version）。"
        case .google: return "Google Gemini Generative Language API v1beta。"
        }
    }

    func trimmedOrigin(_ origin: String) -> String {
        var value = origin.trimmingCharacters(in: .whitespacesAndNewlines)
        while value.hasSuffix("/") {
            value.removeLast()
        }
        return value.isEmpty ? defaultOrigin : value
    }

    func versionedBase(_ origin: String, suffix: String) -> String {
        let base = trimmedOrigin(origin)
        if base.lowercased().hasSuffix(suffix.lowercased()) {
            return base
        }
        return base + suffix
    }

    func modelsURL(origin: String) -> URL? {
        switch self {
        case .openai:
            return URL(string: "\(versionedBase(origin, suffix: "/v1"))/models")
        case .anthropic:
            return URL(string: "\(versionedBase(origin, suffix: "/v1"))/models")
        case .google:
            let base = trimmedOrigin(origin)
            let versioned = (base.lowercased().hasSuffix("/v1") || base.lowercased().hasSuffix("/v1beta"))
                ? base
                : "\(base)/v1beta"
            return URL(string: "\(versioned)/models")
        case .deepseek:
            return URL(string: "\(trimmedOrigin(origin))/models")
        }
    }

    func chatURL(origin: String, model: String) -> URL? {
        switch self {
        case .deepseek:
            return URL(string: "\(trimmedOrigin(origin))/anthropic/v1/messages")
        case .openai:
            return URL(string: "\(versionedBase(origin, suffix: "/v1"))/chat/completions")
        case .anthropic:
            return URL(string: "\(versionedBase(origin, suffix: "/v1"))/messages")
        case .google:
            let cleanModel = model.replacingOccurrences(of: #"^models/"#, with: "", options: .regularExpression)
            let encoded = cleanModel.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? cleanModel
            let base = trimmedOrigin(origin)
            let versioned = (base.lowercased().hasSuffix("/v1") || base.lowercased().hasSuffix("/v1beta"))
                ? base
                : "\(base)/v1beta"
            return URL(string: "\(versioned)/models/\(encoded):streamGenerateContent?alt=sse")
        }
    }
}

struct ModelCapabilities: Equatable {
    let thinking: Bool
    let search: Bool
    let files: Bool
    let autoTitle: Bool
    let vision: Bool

    static func resolve(protocol protocolType: ApiProtocol, model: String) -> ModelCapabilities {
        let lower = model.lowercased()
        switch protocolType {
        case .deepseek:
            let autoTitle = !lower.contains("deepseek-v4-pro")
            return ModelCapabilities(thinking: true, search: true, files: true, autoTitle: autoTitle, vision: true)
        case .openai, .anthropic, .google:
            return ModelCapabilities(thinking: true, search: true, files: true, autoTitle: false, vision: true)
        }
    }
}

enum ReasoningEffort: String, Codable, CaseIterable, Identifiable {
    case off
    case low
    case medium
    case high

    var id: String { rawValue }

    var label: String {
        switch self {
        case .off: return "关闭"
        case .low: return "低"
        case .medium: return "中"
        case .high: return "高"
        }
    }

    var stepIndex: Int {
        switch self {
        case .off: return 0
        case .low: return 1
        case .medium: return 2
        case .high: return 3
        }
    }

    static func fromIndex(_ index: Int) -> ReasoningEffort {
        switch index {
        case ...0: return .off
        case 1: return .low
        case 2: return .medium
        default: return .high
        }
    }

    var anthropicBudgetTokens: Int {
        switch self {
        case .off: return 0
        case .low: return 1024
        case .medium: return 4096
        case .high: return 10240
        }
    }

    var geminiThinkingBudget: Int {
        switch self {
        case .off: return 0
        case .low: return 1024
        case .medium: return 4096
        case .high: return 8192
        }
    }
}

enum ThemePreference: String, Codable, CaseIterable, Identifiable {
    case system
    case light
    case dark

    var id: String { rawValue }

    var label: String {
        switch self {
        case .system: return "跟随系统"
        case .light: return "浅色"
        case .dark: return "深色"
        }
    }

    var colorScheme: ColorScheme? {
        switch self {
        case .system: return nil
        case .light: return .light
        case .dark: return .dark
        }
    }

    var uiUserInterfaceStyle: UIUserInterfaceStyle {
        switch self {
        case .system: return .unspecified
        case .light: return .light
        case .dark: return .dark
        }
    }
}

enum AccentPalette: String, Codable, CaseIterable, Identifiable {
    case monochrome
    case amber
    case terracotta
    case sage
    case mist

    var id: String { rawValue }

    var label: String {
        switch self {
        case .monochrome: return "极简素墨"
        case .amber: return "暖琥珀"
        case .terracotta: return "陶土橘"
        case .sage: return "鼠尾草"
        case .mist: return "雾霭蓝"
        }
    }

    func accentColor(for scheme: ColorScheme) -> Color {
        switch self {
        case .monochrome:
            return scheme == .dark ? Color(red: 0.957, green: 0.953, blue: 0.937) : Color(red: 0.078, green: 0.078, blue: 0.086)
        case .amber:
            return scheme == .dark ? Color(red: 0.906, green: 0.616, blue: 0.271) : Color(red: 0.722, green: 0.392, blue: 0.086)
        case .terracotta:
            return scheme == .dark ? Color(red: 0.914, green: 0.467, blue: 0.290) : Color(red: 0.741, green: 0.294, blue: 0.133)
        case .sage:
            return scheme == .dark ? Color(red: 0.333, green: 0.678, blue: 0.576) : Color(red: 0.157, green: 0.388, blue: 0.322)
        case .mist:
            return scheme == .dark ? Color(red: 0.494, green: 0.635, blue: 0.796) : Color(red: 0.231, green: 0.322, blue: 0.431)
        }
    }

    func onAccentColor(for scheme: ColorScheme) -> Color {
        switch self {
        case .monochrome:
            return scheme == .dark ? Color(red: 0.067, green: 0.067, blue: 0.075) : .white
        default:
            return .white
        }
    }
}

struct ApiConfig: Identifiable, Codable, Equatable {
    var id: String
    var name: String
    var protocolType: ApiProtocol
    var origin: String
    var apiKey: String
    var models: [String]
    var model: String

    static func defaultDeepSeek() -> ApiConfig {
        ApiConfig(
            id: "default-deepseek",
            name: "DeepSeek",
            protocolType: .deepseek,
            origin: ApiProtocol.deepseek.defaultOrigin,
            apiKey: "",
            models: ApiProtocol.deepseek.defaultModels,
            model: "deepseek-flash"
        )
    }

    static func uiTestSeed() -> ApiConfig {
        ApiConfig(
            id: "uitest",
            name: "DeepSeek",
            protocolType: .deepseek,
            origin: ApiProtocol.deepseek.defaultOrigin,
            apiKey: "sk-uitest",
            models: ApiProtocol.deepseek.defaultModels,
            model: "deepseek-flash"
        )
    }
}

struct TokenUsage: Codable, Equatable {
    var inputTokens: Int
    var outputTokens: Int
}

enum ChatRole: String, Codable, Equatable {
    case user
    case assistant
}

enum AttachmentKind: String, Codable, Equatable {
    case image
    case document
}

struct ChatAttachment: Identifiable, Codable, Equatable {
    var id: UUID
    var kind: AttachmentKind
    var filename: String
    var mimeType: String
    var base64Data: String?
    var extractedText: String?
    var byteSize: Int

    init(
        id: UUID = UUID(),
        kind: AttachmentKind,
        filename: String,
        mimeType: String,
        base64Data: String? = nil,
        extractedText: String? = nil,
        byteSize: Int = 0
    ) {
        self.id = id
        self.kind = kind
        self.filename = filename
        self.mimeType = mimeType
        self.base64Data = base64Data
        self.extractedText = extractedText
        self.byteSize = byteSize
    }
}

struct WebSearchResult: Identifiable, Codable, Equatable {
    var id: UUID
    var title: String
    var url: String
    var snippet: String

    init(id: UUID = UUID(), title: String, url: String, snippet: String) {
        self.id = id
        self.title = title
        self.url = url
        self.snippet = snippet
    }
}

struct AssistantVersion: Identifiable, Codable, Equatable {
    var id: UUID
    var content: String
    var thinking: String
    var thinkingDurationSec: Int?
    var model: String?
    var usage: TokenUsage?
    var errorMessage: String?
    var searchSources: [WebSearchResult]
    var createdAt: Date

    init(
        id: UUID = UUID(),
        content: String,
        thinking: String = "",
        thinkingDurationSec: Int? = nil,
        model: String? = nil,
        usage: TokenUsage? = nil,
        errorMessage: String? = nil,
        searchSources: [WebSearchResult] = [],
        createdAt: Date = Date()
    ) {
        self.id = id
        self.content = content
        self.thinking = thinking
        self.thinkingDurationSec = thinkingDurationSec
        self.model = model
        self.usage = usage
        self.errorMessage = errorMessage
        self.searchSources = searchSources
        self.createdAt = createdAt
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decodeIfPresent(UUID.self, forKey: .id) ?? UUID()
        content = try c.decodeIfPresent(String.self, forKey: .content) ?? ""
        thinking = try c.decodeIfPresent(String.self, forKey: .thinking) ?? ""
        thinkingDurationSec = try c.decodeIfPresent(Int.self, forKey: .thinkingDurationSec)
        model = try c.decodeIfPresent(String.self, forKey: .model)
        usage = try c.decodeIfPresent(TokenUsage.self, forKey: .usage)
        errorMessage = try c.decodeIfPresent(String.self, forKey: .errorMessage)
        searchSources = try c.decodeIfPresent([WebSearchResult].self, forKey: .searchSources) ?? []
        createdAt = try c.decodeIfPresent(Date.self, forKey: .createdAt) ?? Date()
    }
}

struct ChatMessage: Identifiable, Codable, Equatable {
    var id: UUID
    var role: ChatRole
    var content: String
    var thinking: String
    var thinkingDurationSec: Int?
    var model: String?
    var usage: TokenUsage?
    var errorMessage: String?
    var createdAt: Date
    var isStreaming: Bool
    var attachments: [ChatAttachment]
    var bookmarked: Bool
    var versions: [AssistantVersion]
    var activeVersionIndex: Int
    var comparePeer: AssistantVersion?
    var comparePeerStreaming: Bool
    var searchSources: [WebSearchResult]
    var searchStatus: String?

    init(
        id: UUID = UUID(),
        role: ChatRole,
        content: String,
        thinking: String = "",
        thinkingDurationSec: Int? = nil,
        model: String? = nil,
        usage: TokenUsage? = nil,
        errorMessage: String? = nil,
        createdAt: Date = Date(),
        isStreaming: Bool = false,
        attachments: [ChatAttachment] = [],
        bookmarked: Bool = false,
        versions: [AssistantVersion] = [],
        activeVersionIndex: Int = 0,
        comparePeer: AssistantVersion? = nil,
        comparePeerStreaming: Bool = false,
        searchSources: [WebSearchResult] = [],
        searchStatus: String? = nil
    ) {
        self.id = id
        self.role = role
        self.content = content
        self.thinking = thinking
        self.thinkingDurationSec = thinkingDurationSec
        self.model = model
        self.usage = usage
        self.errorMessage = errorMessage
        self.createdAt = createdAt
        self.isStreaming = isStreaming
        self.attachments = attachments
        self.bookmarked = bookmarked
        self.versions = versions
        self.activeVersionIndex = activeVersionIndex
        self.comparePeer = comparePeer
        self.comparePeerStreaming = comparePeerStreaming
        self.searchSources = searchSources
        self.searchStatus = searchStatus
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decodeIfPresent(UUID.self, forKey: .id) ?? UUID()
        role = try c.decode(ChatRole.self, forKey: .role)
        content = try c.decodeIfPresent(String.self, forKey: .content) ?? ""
        thinking = try c.decodeIfPresent(String.self, forKey: .thinking) ?? ""
        thinkingDurationSec = try c.decodeIfPresent(Int.self, forKey: .thinkingDurationSec)
        model = try c.decodeIfPresent(String.self, forKey: .model)
        usage = try c.decodeIfPresent(TokenUsage.self, forKey: .usage)
        errorMessage = try c.decodeIfPresent(String.self, forKey: .errorMessage)
        createdAt = try c.decodeIfPresent(Date.self, forKey: .createdAt) ?? Date()
        isStreaming = try c.decodeIfPresent(Bool.self, forKey: .isStreaming) ?? false
        attachments = try c.decodeIfPresent([ChatAttachment].self, forKey: .attachments) ?? []
        bookmarked = try c.decodeIfPresent(Bool.self, forKey: .bookmarked) ?? false
        versions = try c.decodeIfPresent([AssistantVersion].self, forKey: .versions) ?? []
        activeVersionIndex = try c.decodeIfPresent(Int.self, forKey: .activeVersionIndex) ?? 0
        comparePeer = try c.decodeIfPresent(AssistantVersion.self, forKey: .comparePeer)
        comparePeerStreaming = false
        searchSources = try c.decodeIfPresent([WebSearchResult].self, forKey: .searchSources) ?? []
        searchStatus = nil
    }

    /// 如果消息有多个历史版本，同步当前激活版本字段到主显示属性。
    mutating func syncActiveVersion() {
        guard !versions.isEmpty else { return }
        let safeIdx = max(0, min(activeVersionIndex, versions.count - 1))
        activeVersionIndex = safeIdx
        let v = versions[safeIdx]
        content = v.content
        thinking = v.thinking
        thinkingDurationSec = v.thinkingDurationSec
        model = v.model
        usage = v.usage
        errorMessage = v.errorMessage
        searchSources = v.searchSources
    }

    /// 把当前主字段快照为一个 AssistantVersion（当首次创建多分支时保留原版本）。
    mutating func ensurePrimaryVersionSnapshot() {
        if versions.isEmpty {
            versions = [
                AssistantVersion(
                    content: content,
                    thinking: thinking,
                    thinkingDurationSec: thinkingDurationSec,
                    model: model,
                    usage: usage,
                    errorMessage: errorMessage,
                    searchSources: searchSources,
                    createdAt: createdAt
                )
            ]
            activeVersionIndex = 0
        }
    }
}

struct ChatSession: Identifiable, Codable, Equatable {
    var id: UUID
    var title: String
    var messages: [ChatMessage]
    var updatedAt: Date
    var pinned: Bool
    var systemPromptPresetId: String?
    var compactedSummary: String?
    var compactedBeforeCount: Int

    init(
        id: UUID = UUID(),
        title: String = "新对话",
        messages: [ChatMessage] = [],
        updatedAt: Date = Date(),
        pinned: Bool = false,
        systemPromptPresetId: String? = nil,
        compactedSummary: String? = nil,
        compactedBeforeCount: Int = 0
    ) {
        self.id = id
        self.title = title
        self.messages = messages
        self.updatedAt = updatedAt
        self.pinned = pinned
        self.systemPromptPresetId = systemPromptPresetId
        self.compactedSummary = compactedSummary
        self.compactedBeforeCount = compactedBeforeCount
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decodeIfPresent(UUID.self, forKey: .id) ?? UUID()
        title = try c.decodeIfPresent(String.self, forKey: .title) ?? "新对话"
        messages = try c.decodeIfPresent([ChatMessage].self, forKey: .messages) ?? []
        updatedAt = try c.decodeIfPresent(Date.self, forKey: .updatedAt) ?? Date()
        pinned = try c.decodeIfPresent(Bool.self, forKey: .pinned) ?? false
        systemPromptPresetId = try c.decodeIfPresent(String.self, forKey: .systemPromptPresetId)
        compactedSummary = try c.decodeIfPresent(String.self, forKey: .compactedSummary)
        compactedBeforeCount = try c.decodeIfPresent(Int.self, forKey: .compactedBeforeCount) ?? 0
    }
}

struct SystemPromptPreset: Identifiable, Codable, Equatable {
    var id: String
    var name: String
    var content: String
    var updatedAt: Date

    init(id: String = UUID().uuidString, name: String, content: String, updatedAt: Date = Date()) {
        self.id = id
        self.name = name
        self.content = content
        self.updatedAt = updatedAt
    }

    static func resolveVariables(_ template: String, model: String) -> String {
        let now = Date()
        let dateFormatter = DateFormatter()
        dateFormatter.locale = Locale(identifier: "zh_CN")
        dateFormatter.dateFormat = "yyyy-MM-dd"
        let timeFormatter = DateFormatter()
        timeFormatter.locale = Locale(identifier: "zh_CN")
        timeFormatter.dateFormat = "HH:mm"
        return template
            .replacingOccurrences(of: "{{date}}", with: dateFormatter.string(from: now))
            .replacingOccurrences(of: "{{time}}", with: timeFormatter.string(from: now))
            .replacingOccurrences(of: "{{model}}", with: model)
    }
}

enum FontSizePreference: String, Codable, CaseIterable, Identifiable {
    case standard
    case large
    case xlarge

    var id: String { rawValue }

    var label: String {
        switch self {
        case .standard: return "标准"
        case .large: return "大号"
        case .xlarge: return "特大"
        }
    }

    var scaleFactor: CGFloat {
        switch self {
        case .standard: return 1.0
        case .large: return 1.12
        case .xlarge: return 1.24
        }
    }
}

enum ChatBackgroundPreset: String, Codable, CaseIterable, Identifiable {
    case `default`
    case warm
    case mist
    case sage

    var id: String { rawValue }

    var label: String {
        switch self {
        case .default: return "极简纯色"
        case .warm: return "暖光晕"
        case .mist: return "雾霭蓝"
        case .sage: return "鼠尾草"
        }
    }

    func tintColor(for scheme: ColorScheme) -> Color? {
        switch self {
        case .default: return nil
        case .warm: return Color(red: 1.0, green: 0.75, blue: 0.47).opacity(scheme == .dark ? 0.16 : 0.20)
        case .mist: return Color(red: 0.40, green: 0.62, blue: 1.0).opacity(scheme == .dark ? 0.14 : 0.16)
        case .sage: return Color(red: 0.44, green: 0.75, blue: 0.53).opacity(scheme == .dark ? 0.14 : 0.17)
        }
    }
}

enum SearchProvider: String, Codable, CaseIterable, Identifiable {
    case builtin
    case deepseek
    case custom

    var id: String { rawValue }

    var label: String {
        switch self {
        case .builtin: return "内置联网搜索（全模型免配置）"
        case .deepseek: return "DeepSeek 原生工具"
        case .custom: return "自定义搜索端点"
        }
    }
}

struct SearchServiceConfig: Codable, Equatable {
    var provider: SearchProvider
    var endpoint: String
    var apiKey: String

    static let `default` = SearchServiceConfig(provider: .builtin, endpoint: "", apiKey: "")
}

enum VoiceProvider: String, Codable, CaseIterable, Identifiable {
    case system
    case openai

    var id: String { rawValue }

    var label: String {
        switch self {
        case .system: return "系统语音引擎"
        case .openai: return "OpenAI 兼容接口"
        }
    }
}

struct VoiceServiceConfig: Codable, Equatable {
    var asrProvider: VoiceProvider
    var ttsProvider: VoiceProvider
    var origin: String
    var apiKey: String
    var asrModel: String
    var ttsModel: String
    var ttsVoice: String
    var handsFreeVoice: Bool

    static let `default` = VoiceServiceConfig(
        asrProvider: .system,
        ttsProvider: .system,
        origin: "https://api.openai.com/v1",
        apiKey: "",
        asrModel: "whisper-1",
        ttsModel: "tts-1",
        ttsVoice: "alloy",
        handsFreeVoice: false
    )
}

struct WebDavSyncConfig: Codable, Equatable {
    var enabled: Bool
    var endpoint: String
    var username: String
    var password: String
    var filename: String
    var passphrase: String

    static let `default` = WebDavSyncConfig(
        enabled: false,
        endpoint: "",
        username: "",
        password: "",
        filename: "sola-backup.enc",
        passphrase: ""
    )
}

struct McpServiceConfig: Codable, Equatable {
    var enabled: Bool
    var endpoint: String
    var apiKey: String

    static let `default` = McpServiceConfig(enabled: false, endpoint: "", apiKey: "")
}

struct ModelParameters: Codable, Equatable {
    var temperature: Double?
    var maxTokens: Int?
    var systemPrompt: String
    var contextTokenBudget: Int
    var autoCompact: Bool
    var helperApiId: String?
    var helperModel: String?

    static let defaultSystemPrompt = "你是 Sola，一个克制、清晰、乐于助人的 AI 助手。"

    static let `default` = ModelParameters(
        temperature: nil,
        maxTokens: nil,
        systemPrompt: defaultSystemPrompt,
        contextTokenBudget: 24000,
        autoCompact: true,
        helperApiId: nil,
        helperModel: nil
    )

    init(
        temperature: Double?,
        maxTokens: Int?,
        systemPrompt: String,
        contextTokenBudget: Int = 24000,
        autoCompact: Bool = true,
        helperApiId: String? = nil,
        helperModel: String? = nil
    ) {
        self.temperature = temperature
        self.maxTokens = maxTokens
        self.systemPrompt = systemPrompt
        self.contextTokenBudget = contextTokenBudget
        self.autoCompact = autoCompact
        self.helperApiId = helperApiId
        self.helperModel = helperModel
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        temperature = try c.decodeIfPresent(Double.self, forKey: .temperature)
        maxTokens = try c.decodeIfPresent(Int.self, forKey: .maxTokens)
        systemPrompt = try c.decodeIfPresent(String.self, forKey: .systemPrompt) ?? Self.defaultSystemPrompt
        contextTokenBudget = try c.decodeIfPresent(Int.self, forKey: .contextTokenBudget) ?? 24000
        autoCompact = try c.decodeIfPresent(Bool.self, forKey: .autoCompact) ?? true
        helperApiId = try c.decodeIfPresent(String.self, forKey: .helperApiId)
        helperModel = try c.decodeIfPresent(String.self, forKey: .helperModel)
    }
}

struct PersistedSettings: Codable, Equatable {
    var apiConfigs: [ApiConfig]
    var activeApiId: String
    var thinkingEnabled: Bool
    var reasoningEffort: ReasoningEffort
    var searchEnabled: Bool
    var autoRead: Bool
    var themePreference: ThemePreference
    var accentPalette: AccentPalette
    var fontSize: FontSizePreference
    var chatBackground: ChatBackgroundPreset
    var promptPresets: [SystemPromptPreset]
    var activePromptPresetId: String?
    var searchService: SearchServiceConfig
    var voiceService: VoiceServiceConfig
    var syncConfig: WebDavSyncConfig
    var mcpConfig: McpServiceConfig
    var modelParams: ModelParameters
    var biometricLockEnabled: Bool

    static let `default` = PersistedSettings(
        apiConfigs: [.defaultDeepSeek()],
        activeApiId: ApiConfig.defaultDeepSeek().id,
        thinkingEnabled: false,
        reasoningEffort: .medium,
        searchEnabled: false,
        autoRead: false,
        themePreference: .system,
        accentPalette: .monochrome,
        fontSize: .standard,
        chatBackground: .default,
        promptPresets: [],
        activePromptPresetId: nil,
        searchService: .default,
        voiceService: .default,
        syncConfig: .default,
        mcpConfig: .default,
        modelParams: .default,
        biometricLockEnabled: UserDefaults.standard.bool(forKey: "sola.biometricLock")
    )

    init(
        apiConfigs: [ApiConfig],
        activeApiId: String,
        thinkingEnabled: Bool,
        reasoningEffort: ReasoningEffort,
        searchEnabled: Bool,
        autoRead: Bool,
        themePreference: ThemePreference,
        accentPalette: AccentPalette,
        fontSize: FontSizePreference,
        chatBackground: ChatBackgroundPreset,
        promptPresets: [SystemPromptPreset],
        activePromptPresetId: String? = nil,
        searchService: SearchServiceConfig,
        voiceService: VoiceServiceConfig,
        syncConfig: WebDavSyncConfig,
        mcpConfig: McpServiceConfig,
        modelParams: ModelParameters,
        biometricLockEnabled: Bool
    ) {
        self.apiConfigs = apiConfigs
        self.activeApiId = activeApiId
        self.thinkingEnabled = thinkingEnabled
        self.reasoningEffort = reasoningEffort
        self.searchEnabled = searchEnabled
        self.autoRead = autoRead
        self.themePreference = themePreference
        self.accentPalette = accentPalette
        self.fontSize = fontSize
        self.chatBackground = chatBackground
        self.promptPresets = promptPresets
        self.activePromptPresetId = activePromptPresetId
        self.searchService = searchService
        self.voiceService = voiceService
        self.syncConfig = syncConfig
        self.mcpConfig = mcpConfig
        self.modelParams = modelParams
        self.biometricLockEnabled = biometricLockEnabled
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        apiConfigs = try c.decodeIfPresent([ApiConfig].self, forKey: .apiConfigs) ?? [.defaultDeepSeek()]
        activeApiId = try c.decodeIfPresent(String.self, forKey: .activeApiId) ?? ApiConfig.defaultDeepSeek().id
        thinkingEnabled = try c.decodeIfPresent(Bool.self, forKey: .thinkingEnabled) ?? false
        reasoningEffort = try c.decodeIfPresent(ReasoningEffort.self, forKey: .reasoningEffort) ?? .medium
        searchEnabled = try c.decodeIfPresent(Bool.self, forKey: .searchEnabled) ?? false
        autoRead = try c.decodeIfPresent(Bool.self, forKey: .autoRead) ?? false
        themePreference = try c.decodeIfPresent(ThemePreference.self, forKey: .themePreference) ?? .system
        accentPalette = try c.decodeIfPresent(AccentPalette.self, forKey: .accentPalette) ?? .monochrome
        fontSize = try c.decodeIfPresent(FontSizePreference.self, forKey: .fontSize) ?? .standard
        chatBackground = try c.decodeIfPresent(ChatBackgroundPreset.self, forKey: .chatBackground) ?? .default
        promptPresets = try c.decodeIfPresent([SystemPromptPreset].self, forKey: .promptPresets) ?? []
        activePromptPresetId = try c.decodeIfPresent(String.self, forKey: .activePromptPresetId)
        searchService = try c.decodeIfPresent(SearchServiceConfig.self, forKey: .searchService) ?? .default
        voiceService = try c.decodeIfPresent(VoiceServiceConfig.self, forKey: .voiceService) ?? .default
        syncConfig = try c.decodeIfPresent(WebDavSyncConfig.self, forKey: .syncConfig) ?? .default
        mcpConfig = try c.decodeIfPresent(McpServiceConfig.self, forKey: .mcpConfig) ?? .default
        modelParams = try c.decodeIfPresent(ModelParameters.self, forKey: .modelParams) ?? .default
        biometricLockEnabled = try c.decodeIfPresent(Bool.self, forKey: .biometricLockEnabled) ?? false
    }
}
