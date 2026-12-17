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

struct ThinkingLevelOption: Identifiable, Codable, Equatable, Hashable {
    var id: String
    var label: String
    var budgetTokens: Int?

    var isOff: Bool {
        let lower = id.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return lower == "off" || lower == "none"
    }

    var resolvedBudgetTokens: Int {
        if isOff { return 0 }
        if let budgetTokens, budgetTokens > 0 { return budgetTokens }
        switch id.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() {
        case "minimal": return 1024
        case "low": return 2048
        case "medium": return 6144
        case "high": return 16384
        case "xhigh": return 24576
        case "max": return 32768
        default: return 8192
        }
    }

    static let offOption = ThinkingLevelOption(id: "off", label: "关闭", budgetTokens: 0)

    static let commonPresets: [ThinkingLevelOption] = [
        fromWireValue("minimal"),
        fromWireValue("low"),
        fromWireValue("medium"),
        fromWireValue("high"),
        fromWireValue("xhigh"),
        fromWireValue("max"),
    ]

    static func fromWireValue(_ raw: String) -> ThinkingLevelOption {
        let cleaned = raw.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        switch cleaned {
        case "", "off", "none", "disabled":
            return .offOption
        case "minimal":
            return ThinkingLevelOption(id: "minimal", label: "极低", budgetTokens: 1024)
        case "low":
            return ThinkingLevelOption(id: "low", label: "低", budgetTokens: 2048)
        case "medium":
            return ThinkingLevelOption(id: "medium", label: "中", budgetTokens: 6144)
        case "high":
            return ThinkingLevelOption(id: "high", label: "高", budgetTokens: 16384)
        case "xhigh":
            return ThinkingLevelOption(id: "xhigh", label: "超高", budgetTokens: 24576)
        case "max":
            return ThinkingLevelOption(id: "max", label: "极限", budgetTokens: 32768)
        default:
            return ThinkingLevelOption(id: cleaned, label: cleaned.uppercased(), budgetTokens: nil)
        }
    }
}

struct ModelMetadata: Codable, Equatable {
    var id: String
    var displayName: String?
    var supportsReasoning: Bool?
    var reasoningLevels: [String]?
    var supportsVision: Bool?
    var supportsTools: Bool?
    var contextLength: Int?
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
    case mist
    case sage
    case amber
    case terracotta
    case violet

    var id: String { rawValue }

    var label: String {
        switch self {
        case .monochrome: return "素墨"
        case .mist: return "暮靛"
        case .sage: return "青瓷"
        case .amber: return "琥珀"
        case .terracotta: return "绛陶"
        case .violet: return "暮紫"
        }
    }

    var subtitle: String {
        switch self {
        case .monochrome: return "经典极简黑白"
        case .mist: return "克制冷调深蓝"
        case .sage: return "温润松林玉绿"
        case .amber: return "沉静暖金檀木"
        case .terracotta: return "柔和玫瑰陶釉"
        case .violet: return "典雅紫藤烟灰"
        }
    }

    /// 主强调色（用于发送按钮、主要填充胶囊、激活态等高对比场景）
    func accentColor(for scheme: ColorScheme) -> Color {
        switch self {
        case .monochrome:
            return scheme == .dark ? Color(red: 0.949, green: 0.945, blue: 0.925) : Color(red: 0.078, green: 0.078, blue: 0.086)
        case .mist:
            return scheme == .dark ? Color(red: 0.431, green: 0.573, blue: 0.839) : Color(red: 0.200, green: 0.306, blue: 0.482)
        case .sage:
            return scheme == .dark ? Color(red: 0.282, green: 0.659, blue: 0.549) : Color(red: 0.118, green: 0.376, blue: 0.314)
        case .amber:
            return scheme == .dark ? Color(red: 0.847, green: 0.604, blue: 0.306) : Color(red: 0.604, green: 0.376, blue: 0.137)
        case .terracotta:
            return scheme == .dark ? Color(red: 0.863, green: 0.447, blue: 0.471) : Color(red: 0.651, green: 0.271, blue: 0.290)
        case .violet:
            return scheme == .dark ? Color(red: 0.608, green: 0.525, blue: 0.851) : Color(red: 0.357, green: 0.294, blue: 0.541)
        }
    }

    /// 强调色填充之上的文字/图标前景色
    func onAccentColor(for scheme: ColorScheme) -> Color {
        switch self {
        case .monochrome:
            return scheme == .dark ? Color(red: 0.067, green: 0.067, blue: 0.075) : .white
        case .mist:
            return scheme == .dark ? Color(red: 0.043, green: 0.067, blue: 0.110) : .white
        case .sage:
            return scheme == .dark ? Color(red: 0.031, green: 0.090, blue: 0.075) : .white
        case .amber:
            return scheme == .dark ? Color(red: 0.102, green: 0.067, blue: 0.027) : .white
        case .terracotta:
            return scheme == .dark ? Color(red: 0.106, green: 0.043, blue: 0.047) : .white
        case .violet:
            return scheme == .dark ? Color(red: 0.067, green: 0.051, blue: 0.114) : .white
        }
    }

    /// 专用于 Toggle / 开关 / 链接等控件激活态，深色模式下绝不返回近白色，避免白底白钮。
    func controlTint(for scheme: ColorScheme) -> Color {
        switch self {
        case .monochrome:
            return scheme == .dark ? Color(red: 0.188, green: 0.820, blue: 0.345) : Color(red: 0.204, green: 0.780, blue: 0.349)
        case .mist:
            return scheme == .dark ? Color(red: 0.369, green: 0.514, blue: 0.800) : Color(red: 0.231, green: 0.361, blue: 0.580)
        case .sage:
            return scheme == .dark ? Color(red: 0.235, green: 0.608, blue: 0.502) : Color(red: 0.141, green: 0.451, blue: 0.376)
        case .amber:
            return scheme == .dark ? Color(red: 0.788, green: 0.545, blue: 0.243) : Color(red: 0.678, green: 0.427, blue: 0.161)
        case .terracotta:
            return scheme == .dark ? Color(red: 0.800, green: 0.384, blue: 0.408) : Color(red: 0.710, green: 0.310, blue: 0.329)
        case .violet:
            return scheme == .dark ? Color(red: 0.533, green: 0.447, blue: 0.788) : Color(red: 0.412, green: 0.341, blue: 0.620)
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
    var modelMetadata: [String: ModelMetadata]
    var customThinkingLevels: [String: [ThinkingLevelOption]]

    init(
        id: String,
        name: String,
        protocolType: ApiProtocol,
        origin: String,
        apiKey: String,
        models: [String],
        model: String,
        modelMetadata: [String: ModelMetadata] = [:],
        customThinkingLevels: [String: [ThinkingLevelOption]] = [:]
    ) {
        self.id = id
        self.name = name
        self.protocolType = protocolType
        self.origin = origin
        self.apiKey = apiKey
        self.models = models
        self.model = model
        self.modelMetadata = modelMetadata
        self.customThinkingLevels = customThinkingLevels
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        name = try c.decode(String.self, forKey: .name)
        protocolType = try c.decode(ApiProtocol.self, forKey: .protocolType)
        origin = try c.decode(String.self, forKey: .origin)
        apiKey = try c.decodeIfPresent(String.self, forKey: .apiKey) ?? ""
        models = try c.decodeIfPresent([String].self, forKey: .models) ?? []
        model = try c.decodeIfPresent(String.self, forKey: .model) ?? ""
        modelMetadata = try c.decodeIfPresent([String: ModelMetadata].self, forKey: .modelMetadata) ?? [:]
        customThinkingLevels = try c.decodeIfPresent([String: [ThinkingLevelOption]].self, forKey: .customThinkingLevels) ?? [:]
    }

    func thinkingLevelSource(for modelId: String) -> String {
        if let custom = customThinkingLevels[modelId], !custom.isEmpty {
            return "自定义挡位"
        }
        if let meta = modelMetadata[modelId] {
            if let levels = meta.reasoningLevels, !levels.isEmpty {
                return "来自模型接口"
            }
            if meta.supportsReasoning == false {
                return "模型不支持深度思考"
            }
        }
        return "协议默认"
    }

    func resolvedThinkingLevels(for modelId: String) -> [ThinkingLevelOption] {
        func normalizedList(_ raw: [ThinkingLevelOption]) -> [ThinkingLevelOption] {
            var seen = Set<String>()
            var result: [ThinkingLevelOption] = []
            if !raw.contains(where: \.isOff) {
                seen.insert(ThinkingLevelOption.offOption.id)
                result.append(.offOption)
            }
            for item in raw {
                let key = item.isOff ? ThinkingLevelOption.offOption.id : item.id.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
                guard !key.isEmpty, !seen.contains(key) else { continue }
                seen.insert(key)
                if item.isOff {
                    result.insert(.offOption, at: 0)
                } else {
                    result.append(ThinkingLevelOption(id: key, label: item.label.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? key.uppercased() : item.label, budgetTokens: item.budgetTokens))
                }
            }
            return result
        }

        if let custom = customThinkingLevels[modelId], !custom.isEmpty {
            return normalizedList(custom)
        }
        if let meta = modelMetadata[modelId] {
            if let levels = meta.reasoningLevels, !levels.isEmpty {
                return normalizedList(levels.map(ThinkingLevelOption.fromWireValue))
            }
            if meta.supportsReasoning == false {
                return [.offOption]
            }
        }
        switch protocolType {
        case .deepseek:
            return [.offOption, ThinkingLevelOption.fromWireValue("high")]
        case .openai, .anthropic, .google:
            return [
                .offOption,
                ThinkingLevelOption.fromWireValue("low"),
                ThinkingLevelOption.fromWireValue("medium"),
                ThinkingLevelOption.fromWireValue("high"),
            ]
        }
    }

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
            model: "deepseek-flash",
            modelMetadata: [
                "deepseek-flash": ModelMetadata(
                    id: "deepseek-flash",
                    displayName: "DeepSeek Flash",
                    supportsReasoning: true,
                    reasoningLevels: ["low", "high", "max"]
                )
            ]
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
    var siteName: String?
    var siteIcon: String?
    var publishedAt: String?

    init(
        id: UUID = UUID(),
        title: String,
        url: String,
        snippet: String,
        siteName: String? = nil,
        siteIcon: String? = nil,
        publishedAt: String? = nil
    ) {
        self.id = id
        self.title = title
        self.url = url
        self.snippet = snippet
        self.siteName = siteName
        self.siteIcon = siteIcon
        self.publishedAt = publishedAt
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decodeIfPresent(UUID.self, forKey: .id) ?? UUID()
        title = try c.decodeIfPresent(String.self, forKey: .title) ?? ""
        url = try c.decodeIfPresent(String.self, forKey: .url) ?? ""
        snippet = try c.decodeIfPresent(String.self, forKey: .snippet) ?? ""
        siteName = try c.decodeIfPresent(String.self, forKey: .siteName)
        siteIcon = try c.decodeIfPresent(String.self, forKey: .siteIcon)
        publishedAt = try c.decodeIfPresent(String.self, forKey: .publishedAt)
    }

    var displaySiteName: String {
        if let name = siteName?.trimmingCharacters(in: .whitespacesAndNewlines), !name.isEmpty {
            return name
        }
        if let host = URL(string: url)?.host?.trimmingCharacters(in: .whitespacesAndNewlines), !host.isEmpty {
            return host.hasPrefix("www.") ? String(host.dropFirst(4)) : host
        }
        return "网页来源"
    }

    var domainInitial: String {
        let s = displaySiteName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let ch = s.first else { return "W" }
        return String(ch).uppercased()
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

struct UserLocation: Codable, Equatable, Hashable {
    var regionCode: String
    var province: String
    var city: String
    var customLabel: String

    init(regionCode: String = "CN", province: String = "", city: String = "", customLabel: String = "") {
        self.regionCode = regionCode
        self.province = province
        self.city = city
        self.customLabel = customLabel
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        regionCode = try c.decodeIfPresent(String.self, forKey: .regionCode) ?? "CN"
        province = try c.decodeIfPresent(String.self, forKey: .province) ?? ""
        city = try c.decodeIfPresent(String.self, forKey: .city) ?? ""
        customLabel = try c.decodeIfPresent(String.self, forKey: .customLabel) ?? ""
    }

    static let countryOptions: [(code: String, name: String)] = [
        ("AUTO", "未指定（仅跟随系统时区）"),
        ("CN", "中国大陆"),
        ("HK", "中国香港"),
        ("MO", "中国澳门"),
        ("TW", "中国台湾"),
        ("US", "美国"),
        ("JP", "日本"),
        ("SG", "新加坡"),
        ("GB", "英国"),
        ("DE", "德国"),
        ("FR", "法国"),
        ("AU", "澳大利亚"),
        ("CA", "加拿大"),
        ("KR", "韩国"),
        ("OTHER", "其他地区"),
    ]

    static let chinaProvinces: [(name: String, cities: [String])] = [
        ("不具体到省份", []),
        ("北京市", ["北京市"]),
        ("上海市", ["上海市"]),
        ("天津市", ["天津市"]),
        ("重庆市", ["重庆市"]),
        ("广东省", ["广州市", "深圳市", "珠海市", "佛山市", "东莞市", "中山市", "惠州市", "汕头市", "湛江市"]),
        ("浙江省", ["杭州市", "宁波市", "温州市", "嘉兴市", "湖州市", "绍兴市", "金华市", "台州市"]),
        ("江苏省", ["南京市", "苏州市", "无锡市", "常州市", "南通市", "徐州市", "扬州市", "镇江市"]),
        ("四川省", ["成都市", "绵阳市", "德阳市", "宜宾市", "南充市", "泸州市", "乐山市"]),
        ("湖北省", ["武汉市", "宜昌市", "襄阳市", "荆州市", "黄石市", "十堰市"]),
        ("湖南省", ["长沙市", "株洲市", "湘潭市", "衡阳市", "岳阳市", "常德市"]),
        ("福建省", ["福州市", "厦门市", "泉州市", "漳州市", "莆田市", "龙岩市"]),
        ("山东省", ["济南市", "青岛市", "烟台市", "潍坊市", "临沂市", "济宁市", "威海市"]),
        ("安徽省", ["合肥市", "芜湖市", "蚌埠市", "马鞍山市", "安庆市", "黄山市"]),
        ("河南省", ["郑州市", "洛阳市", "开封市", "南阳市", "新乡市", "安阳市"]),
        ("河北省", ["石家庄市", "唐山市", "保定市", "廊坊市", "秦皇岛市", "邯郸市", "雄安新区"]),
        ("陕西省", ["西安市", "咸阳市", "宝鸡市", "延安市", "榆林市", "汉中市"]),
        ("辽宁省", ["沈阳市", "大连市", "鞍山市", "抚顺市", "锦州市", "丹东市"]),
        ("吉林省", ["长春市", "吉林市", "延边州", "四平市", "通化市"]),
        ("黑龙江省", ["哈尔滨市", "齐齐哈尔市", "大庆市", "牡丹江市", "佳木斯市"]),
        ("江西省", ["南昌市", "九江市", "赣州市", "景德镇市", "上饶市"]),
        ("广西壮族自治区", ["南宁市", "桂林市", "柳州市", "北海市", "玉林市"]),
        ("云南省", ["昆明市", "大理州", "丽江市", "曲靖市", "西双版纳州"]),
        ("贵州省", ["贵阳市", "遵义市", "六盘水市", "安顺市"]),
        ("山西省", ["太原市", "大同市", "运城市", "长治市", "晋中市"]),
        ("海南省", ["海口市", "三亚市", "儋州市", "文昌市"]),
        ("甘肃省", ["兰州市", "天水市", "酒泉市", "敦煌市"]),
        ("内蒙古自治区", ["呼和浩特市", "包头市", "鄂尔多斯市", "呼伦贝尔市"]),
        ("新疆维吾尔自治区", ["乌鲁木齐市", "喀什地区", "伊犁州", "克拉玛依市"]),
        ("宁夏回族自治区", ["银川市", "吴忠市", "中卫市"]),
        ("青海省", ["西宁市", "海东市", "海西州"]),
        ("西藏自治区", ["拉萨市", "日喀则市", "林芝市"]),
    ]

    static func cities(forProvince provinceName: String) -> [String] {
        chinaProvinces.first(where: { $0.name == provinceName })?.cities ?? []
    }

    var countryName: String {
        Self.countryOptions.first(where: { $0.code == regionCode })?.name ?? regionCode
    }

    var displayLabel: String {
        if regionCode == "AUTO" {
            return "未指定（跟随系统时区）"
        }
        if regionCode == "CN" {
            let cleanProv = province.trimmingCharacters(in: .whitespacesAndNewlines)
            let cleanCity = city.trimmingCharacters(in: .whitespacesAndNewlines)
            if cleanProv.isEmpty || cleanProv == "不具体到省份" {
                return "中国大陆"
            }
            if cleanCity.isEmpty || cleanCity == cleanProv {
                return "中国大陆 · \(cleanProv)"
            }
            return "中国大陆 · \(cleanProv) · \(cleanCity)"
        }
        let custom = customLabel.trimmingCharacters(in: .whitespacesAndNewlines)
        if regionCode == "OTHER" {
            return custom.isEmpty ? "其他地区" : custom
        }
        return custom.isEmpty ? countryName : "\(countryName) · \(custom)"
    }

    var promptContextString: String? {
        regionCode == "AUTO" ? nil : displayLabel
    }

    static func currentTemporalContext(location: UserLocation, now: Date = Date()) -> String {
        let tz = TimeZone.current
        let dateFmt = DateFormatter()
        dateFmt.locale = Locale(identifier: "zh_CN")
        dateFmt.timeZone = tz
        dateFmt.dateFormat = "yyyy年M月d日 EEEE HH:mm:ss"
        let formatted = dateFmt.string(from: now)

        let offsetSec = tz.secondsFromGMT(for: now)
        let sign = offsetSec >= 0 ? "+" : "-"
        let absSec = abs(offsetSec)
        let hours = absSec / 3600
        let mins = (absSec % 3600) / 60
        let offsetStr = mins == 0 ? "UTC\(sign)\(hours)" : String(format: "UTC%@%d:%02d", sign, hours, mins)

        var lines = [
            "当前本地日期与时间：\(formatted)（时区：\(tz.identifier), \(offsetStr)）"
        ]
        if let loc = location.promptContextString {
            lines.append("用户所在地区：\(loc)")
        }
        return lines.joined(separator: "\n")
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

    static func resolveVariables(_ template: String, model: String, location: UserLocation = UserLocation()) -> String {
        let now = Date()
        let tz = TimeZone.current
        let dateFormatter = DateFormatter()
        dateFormatter.locale = Locale(identifier: "zh_CN")
        dateFormatter.timeZone = tz
        dateFormatter.dateFormat = "yyyy-MM-dd"

        let timeFormatter = DateFormatter()
        timeFormatter.locale = Locale(identifier: "zh_CN")
        timeFormatter.timeZone = tz
        timeFormatter.dateFormat = "HH:mm"

        let weekdayFormatter = DateFormatter()
        weekdayFormatter.locale = Locale(identifier: "zh_CN")
        weekdayFormatter.timeZone = tz
        weekdayFormatter.dateFormat = "EEEE"

        let dateStr = dateFormatter.string(from: now)
        let timeStr = timeFormatter.string(from: now)
        let weekdayStr = weekdayFormatter.string(from: now)

        return template
            .replacingOccurrences(of: "{{datetime}}", with: "\(dateStr) \(timeStr) \(weekdayStr)")
            .replacingOccurrences(of: "{{date}}", with: dateStr)
            .replacingOccurrences(of: "{{time}}", with: timeStr)
            .replacingOccurrences(of: "{{weekday}}", with: weekdayStr)
            .replacingOccurrences(of: "{{timezone}}", with: tz.identifier)
            .replacingOccurrences(of: "{{location}}", with: location.promptContextString ?? tz.identifier)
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
    case twilight

    var id: String { rawValue }

    var label: String {
        switch self {
        case .default: return "极简纯色"
        case .warm: return "晨曦暖沙"
        case .mist: return "暮蓝微雾"
        case .sage: return "松林浅雾"
        case .twilight: return "静谧暮紫"
        }
    }

    func tintColor(for scheme: ColorScheme) -> Color? {
        ambientGradientColors(for: scheme)?.first
    }

    /// 多段柔和氛围渐变色，贯穿全屏至顶部状态栏与灵动岛。
    func ambientGradientColors(for scheme: ColorScheme) -> [Color]? {
        switch self {
        case .default:
            return nil
        case .warm:
            return scheme == .dark
                ? [Color(red: 0.24, green: 0.14, blue: 0.08).opacity(0.62), Color(red: 0.12, green: 0.08, blue: 0.05).opacity(0.32), .clear]
                : [Color(red: 0.99, green: 0.89, blue: 0.77).opacity(0.55), Color(red: 0.99, green: 0.95, blue: 0.90).opacity(0.28), .clear]
        case .mist:
            return scheme == .dark
                ? [Color(red: 0.09, green: 0.16, blue: 0.28).opacity(0.65), Color(red: 0.06, green: 0.10, blue: 0.18).opacity(0.34), .clear]
                : [Color(red: 0.84, green: 0.90, blue: 0.98).opacity(0.56), Color(red: 0.92, green: 0.95, blue: 0.99).opacity(0.28), .clear]
        case .sage:
            return scheme == .dark
                ? [Color(red: 0.08, green: 0.20, blue: 0.16).opacity(0.62), Color(red: 0.05, green: 0.12, blue: 0.10).opacity(0.32), .clear]
                : [Color(red: 0.84, green: 0.94, blue: 0.90).opacity(0.54), Color(red: 0.92, green: 0.97, blue: 0.95).opacity(0.26), .clear]
        case .twilight:
            return scheme == .dark
                ? [Color(red: 0.16, green: 0.11, blue: 0.26).opacity(0.62), Color(red: 0.09, green: 0.07, blue: 0.15).opacity(0.32), .clear]
                : [Color(red: 0.90, green: 0.87, blue: 0.98).opacity(0.52), Color(red: 0.95, green: 0.94, blue: 0.99).opacity(0.26), .clear]
        }
    }

    func previewSwatchColors(for scheme: ColorScheme) -> [Color] {
        let base = SolaTheme.canvasBackground(for: scheme)
        if let stops = ambientGradientColors(for: scheme), let top = stops.first {
            return [top.opacity(0.95), base]
        }
        return [base, base]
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
        handsFreeVoice: true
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
    var selectedEffortId: String
    var modelEffortSelections: [String: String]
    var searchEnabled: Bool
    var autoRead: Bool
    var returnKeySends: Bool
    var voicePersonaId: String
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
    var userLocation: UserLocation

    static let `default` = PersistedSettings(
        apiConfigs: [.defaultDeepSeek()],
        activeApiId: ApiConfig.defaultDeepSeek().id,
        thinkingEnabled: false,
        reasoningEffort: .medium,
        selectedEffortId: "medium",
        modelEffortSelections: [:],
        searchEnabled: false,
        autoRead: false,
        returnKeySends: true,
        voicePersonaId: "natural",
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
        biometricLockEnabled: UserDefaults.standard.bool(forKey: "sola.biometricLock"),
        userLocation: UserLocation()
    )

    init(
        apiConfigs: [ApiConfig],
        activeApiId: String,
        thinkingEnabled: Bool,
        reasoningEffort: ReasoningEffort,
        selectedEffortId: String = "medium",
        modelEffortSelections: [String: String] = [:],
        searchEnabled: Bool,
        autoRead: Bool,
        returnKeySends: Bool = true,
        voicePersonaId: String = "natural",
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
        biometricLockEnabled: Bool,
        userLocation: UserLocation = UserLocation()
    ) {
        self.apiConfigs = apiConfigs
        self.activeApiId = activeApiId
        self.thinkingEnabled = thinkingEnabled
        self.reasoningEffort = reasoningEffort
        self.selectedEffortId = selectedEffortId
        self.modelEffortSelections = modelEffortSelections
        self.searchEnabled = searchEnabled
        self.autoRead = autoRead
        self.returnKeySends = returnKeySends
        self.voicePersonaId = voicePersonaId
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
        self.userLocation = userLocation
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        apiConfigs = try c.decodeIfPresent([ApiConfig].self, forKey: .apiConfigs) ?? [.defaultDeepSeek()]
        activeApiId = try c.decodeIfPresent(String.self, forKey: .activeApiId) ?? ApiConfig.defaultDeepSeek().id
        thinkingEnabled = try c.decodeIfPresent(Bool.self, forKey: .thinkingEnabled) ?? false
        let decodedEffort = try c.decodeIfPresent(ReasoningEffort.self, forKey: .reasoningEffort) ?? .medium
        reasoningEffort = decodedEffort
        selectedEffortId = try c.decodeIfPresent(String.self, forKey: .selectedEffortId) ?? decodedEffort.rawValue
        modelEffortSelections = try c.decodeIfPresent([String: String].self, forKey: .modelEffortSelections) ?? [:]
        searchEnabled = try c.decodeIfPresent(Bool.self, forKey: .searchEnabled) ?? false
        autoRead = try c.decodeIfPresent(Bool.self, forKey: .autoRead) ?? false
        returnKeySends = try c.decodeIfPresent(Bool.self, forKey: .returnKeySends) ?? true
        voicePersonaId = try c.decodeIfPresent(String.self, forKey: .voicePersonaId) ?? "natural"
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
        userLocation = try c.decodeIfPresent(UserLocation.self, forKey: .userLocation) ?? UserLocation()
    }
}
