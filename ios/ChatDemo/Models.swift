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
            if lower.contains("deepseek-v4-pro") {
                return ModelCapabilities(thinking: true, search: false, files: true, autoTitle: false, vision: true)
            }
            return ModelCapabilities(thinking: true, search: true, files: true, autoTitle: true, vision: true)
        case .openai:
            let isReasoning = lower.range(of: #"(^|[/:])o[134]($|[-.:])|gpt-5|reasoning|thinking"#, options: .regularExpression) != nil
            let isVision = lower.range(of: #"gpt-4o|gpt-4\.1|gpt-5|vision|llava"#, options: .regularExpression) != nil
            return ModelCapabilities(thinking: isReasoning, search: false, files: false, autoTitle: false, vision: isVision)
        case .anthropic:
            let isReasoning = lower.range(of: #"claude-(3[-.]7|4)"#, options: .regularExpression) != nil
            return ModelCapabilities(thinking: isReasoning, search: false, files: false, autoTitle: false, vision: true)
        case .google:
            return ModelCapabilities(thinking: true, search: false, files: false, autoTitle: false, vision: true)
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
        isStreaming: Bool = false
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
    }
}

struct ChatSession: Identifiable, Codable, Equatable {
    var id: UUID
    var title: String
    var messages: [ChatMessage]
    var updatedAt: Date
    var pinned: Bool

    init(
        id: UUID = UUID(),
        title: String = "新对话",
        messages: [ChatMessage] = [],
        updatedAt: Date = Date(),
        pinned: Bool = false
    ) {
        self.id = id
        self.title = title
        self.messages = messages
        self.updatedAt = updatedAt
        self.pinned = pinned
    }
}

struct ModelParameters: Codable, Equatable {
    var temperature: Double?
    var maxTokens: Int?
    var systemPrompt: String

    static let defaultSystemPrompt = "你是 Sola，一个克制、清晰、乐于助人的 AI 助手。"

    static let `default` = ModelParameters(
        temperature: nil,
        maxTokens: nil,
        systemPrompt: defaultSystemPrompt
    )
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
        modelParams: .default,
        biometricLockEnabled: UserDefaults.standard.bool(forKey: "sola.biometricLock")
    )
}
