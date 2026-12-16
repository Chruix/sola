import Foundation

enum StreamEvent {
    case thinkingDelta(String)
    case textDelta(String)
    case usage(TokenUsage)
    case title(String)
}

struct APIClientError: LocalizedError {
    let message: String

    var errorDescription: String? { message }
}

enum APIClient {
    private static let session: URLSession = {
        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = 60
        config.timeoutIntervalForResource = 300
        config.waitsForConnectivity = false
        return URLSession(configuration: config)
    }()

    // MARK: - Fetch Models & Test Connection

    static func fetchModels(config: ApiConfig) async throws -> [String] {
        guard let url = config.protocolType.modelsURL(origin: config.origin) else {
            throw APIClientError(message: "API 地址格式无效，请检查地址。")
        }
        let key = config.apiKey.trimmingCharacters(in: .whitespacesAndNewlines)

        let (data, httpResponse) = try await performGET(url: url, headers: modelHeaders(apiKey: key, protocolType: config.protocolType, bearerFallback: false))

        // 不少局域网/中转 Anthropic 网关在 /v1/models 使用 Bearer 鉴权，遇到 401/403 时自动重试 Bearer
        let finalData: Data
        let finalResponse: HTTPURLResponse
        if config.protocolType == .anthropic && (httpResponse.statusCode == 401 || httpResponse.statusCode == 403) && !key.isEmpty {
            let (retryData, retryResponse) = try await performGET(url: url, headers: modelHeaders(apiKey: key, protocolType: config.protocolType, bearerFallback: true))
            finalData = retryData
            finalResponse = retryResponse
        } else {
            finalData = data
            finalResponse = httpResponse
        }

        if !(200..<300).contains(finalResponse.statusCode) {
            throw APIClientError(message: formatHTTPError(statusCode: finalResponse.statusCode, data: finalData))
        }

        let models = parseModelIds(from: finalData, protocolType: config.protocolType)
        if models.isEmpty {
            throw APIClientError(message: "服务商未返回可用模型列表，可手动填写模型名。")
        }
        return models
    }

    static func testConnection(config: ApiConfig) async throws -> Int {
        let models = try await fetchModels(config: config)
        return models.count
    }

    private static func performGET(url: URL, headers: [String: String]) async throws -> (Data, HTTPURLResponse) {
        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.cachePolicy = .reloadIgnoringLocalCacheData
        for (k, v) in headers {
            request.setValue(v, forHTTPHeaderField: k)
        }
        do {
            let (data, response) = try await session.data(for: request)
            guard let http = response as? HTTPURLResponse else {
                throw APIClientError(message: "服务端返回了无效响应。")
            }
            return (data, http)
        } catch let err as APIClientError {
            throw err
        } catch {
            throw APIClientError(message: formatNetworkError(error))
        }
    }

    private static func modelHeaders(apiKey: String, protocolType: ApiProtocol, bearerFallback: Bool) -> [String: String] {
        switch protocolType {
        case .anthropic:
            var headers = ["anthropic-version": "2023-06-01"]
            if !apiKey.isEmpty {
                if bearerFallback {
                    headers["Authorization"] = "Bearer \(apiKey)"
                } else {
                    headers["x-api-key"] = apiKey
                }
            }
            return headers
        case .google:
            return apiKey.isEmpty ? [:] : ["x-goog-api-key": apiKey]
        case .openai, .deepseek:
            return apiKey.isEmpty ? [:] : ["Authorization": "Bearer \(apiKey)"]
        }
    }

    private static func parseModelIds(from data: Data, protocolType: ApiProtocol) -> [String] {
        guard let json = try? JSONSerialization.jsonObject(with: data) else {
            return []
        }
        let rawList: [Any]
        if let arr = json as? [Any] {
            rawList = arr
        } else if let dict = json as? [String: Any], let dataArr = dict["data"] as? [Any] {
            rawList = dataArr
        } else if let dict = json as? [String: Any], let modelsArr = dict["models"] as? [Any] {
            rawList = modelsArr
        } else {
            rawList = []
        }

        var seen = Set<String>()
        var result: [String] = []
        for item in rawList {
            var candidate = ""
            if let str = item as? String {
                candidate = str
            } else if let dict = item as? [String: Any] {
                candidate = (dict["id"] as? String) ?? (dict["name"] as? String) ?? ""
            }
            var trimmed = candidate.trimmingCharacters(in: .whitespacesAndNewlines)
            if protocolType == .google && trimmed.hasPrefix("models/") {
                trimmed = String(trimmed.dropFirst("models/".count))
            }
            if !trimmed.isEmpty && !seen.contains(trimmed) {
                seen.insert(trimmed)
                result.append(trimmed)
            }
        }
        return result
    }

    // MARK: - Streaming Chat Across 4 Protocols

    static func streamChat(
        config: ApiConfig,
        history: [ChatMessage],
        thinking: Bool,
        effort: ReasoningEffort,
        search: Bool,
        params: ModelParameters,
        systemOverride: String? = nil
    ) -> AsyncThrowingStream<StreamEvent, Error> {
        AsyncThrowingStream { continuation in
            let task = Task {
                do {
                    guard let url = config.protocolType.chatURL(origin: config.origin, model: config.model) else {
                        throw APIClientError(message: "对话接口地址无效，请在「模型与 API」中核对。")
                    }
                    let capabilities = ModelCapabilities.resolve(protocol: config.protocolType, model: config.model)
                    let effectiveThinking = thinking && capabilities.thinking && effort != .off
                    let effectiveSearch = search && capabilities.search
                    let request = try buildChatRequest(
                        url: url,
                        config: config,
                        history: history,
                        thinking: effectiveThinking,
                        effort: effort,
                        search: effectiveSearch,
                        capabilities: capabilities,
                        params: params,
                        systemOverride: systemOverride
                    )

                    let (bytes, response) = try await session.bytes(for: request)
                    guard let http = response as? HTTPURLResponse else {
                        throw APIClientError(message: "未收到有效 HTTP 响应。")
                    }

                    if !(200..<300).contains(http.statusCode) {
                        var errorBytes = Data()
                        for try await b in bytes {
                            errorBytes.append(b)
                            if errorBytes.count >= 8192 { break }
                        }
                        throw APIClientError(message: formatHTTPError(statusCode: http.statusCode, data: errorBytes))
                    }

                    try await consumeSSE(
                        bytes: bytes,
                        protocolType: config.protocolType,
                        continuation: continuation
                    )
                    continuation.finish()
                } catch is CancellationError {
                    continuation.finish()
                } catch let urlErr as URLError where urlErr.code == .cancelled {
                    continuation.finish()
                } catch let err as APIClientError {
                    continuation.finish(throwing: err)
                } catch {
                    continuation.finish(throwing: APIClientError(message: formatNetworkError(error)))
                }
            }
            continuation.onTermination = { _ in
                task.cancel()
            }
        }
    }

    private static func buildChatRequest(
        url: URL,
        config: ApiConfig,
        history: [ChatMessage],
        thinking: Bool,
        effort: ReasoningEffort,
        search: Bool,
        capabilities: ModelCapabilities,
        params: ModelParameters,
        systemOverride: String?
    ) throws -> URLRequest {
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("text/event-stream", forHTTPHeaderField: "Accept")

        let key = config.apiKey.trimmingCharacters(in: .whitespacesAndNewlines)
        let systemText = (systemOverride ?? params.systemPrompt).trimmingCharacters(in: .whitespacesAndNewlines)
        let payload: [String: Any]

        func anthropicUserContent(_ msg: ChatMessage) -> Any? {
            let fullText = AttachmentsService.buildPromptWithDocuments(content: msg.content, attachments: msg.attachments)
                .trimmingCharacters(in: .whitespacesAndNewlines)
            let images = msg.attachments.filter { $0.kind == .image && !($0.base64Data ?? "").isEmpty }
            if images.isEmpty {
                return fullText.isEmpty ? nil : fullText
            }
            var parts: [[String: Any]] = images.compactMap { img in
                guard let b64 = img.base64Data else { return nil }
                return ["type": "image", "source": ["type": "base64", "media_type": img.mimeType, "data": b64]]
            }
            if !fullText.isEmpty {
                parts.append(["type": "text", "text": fullText])
            }
            return parts.isEmpty ? nil : parts
        }

        func openAIUserContent(_ msg: ChatMessage) -> Any? {
            let fullText = AttachmentsService.buildPromptWithDocuments(content: msg.content, attachments: msg.attachments)
                .trimmingCharacters(in: .whitespacesAndNewlines)
            let images = msg.attachments.filter { $0.kind == .image && !($0.base64Data ?? "").isEmpty }
            if images.isEmpty {
                return fullText.isEmpty ? nil : fullText
            }
            var parts: [[String: Any]] = []
            if !fullText.isEmpty {
                parts.append(["type": "text", "text": fullText])
            }
            for img in images {
                if let b64 = img.base64Data {
                    parts.append(["type": "image_url", "image_url": ["url": "data:\(img.mimeType);base64,\(b64)"]])
                }
            }
            return parts.isEmpty ? nil : parts
        }

        switch config.protocolType {
        case .deepseek:
            if !key.isEmpty {
                request.setValue(key, forHTTPHeaderField: "x-api-key")
            }
            let msgs: [[String: Any]] = history.compactMap { msg in
                if msg.role == .user {
                    guard let c = anthropicUserContent(msg) else { return nil }
                    return ["role": "user", "content": c]
                }
                let text = msg.content.trimmingCharacters(in: .whitespacesAndNewlines)
                guard !text.isEmpty else { return nil }
                return ["role": "assistant", "content": msg.content]
            }
            var body: [String: Any] = [
                "model": config.model,
                "messages": msgs,
                "stream": true,
                "thinking": ["type": thinking ? "enabled" : "disabled"],
            ]
            if !systemText.isEmpty {
                body["system"] = systemText
            }
            if let temp = params.temperature {
                body["temperature"] = temp
            }
            if let maxT = params.maxTokens {
                body["max_tokens"] = maxT
            }
            if capabilities.search {
                var tools: [[String: String]] = [
                    ["type": "deepseek_read_url", "name": "deepseek_read_url"]
                ]
                if search {
                    tools.append(["type": "deepseek_web_search", "name": "deepseek_web_search"])
                }
                body["tools"] = tools
            }
            payload = body

        case .openai:
            if !key.isEmpty {
                request.setValue("Bearer \(key)", forHTTPHeaderField: "Authorization")
            }
            var msgs: [[String: Any]] = []
            if !systemText.isEmpty {
                msgs.append(["role": "system", "content": systemText])
            }
            for msg in history {
                if msg.role == .user {
                    if let c = openAIUserContent(msg) {
                        msgs.append(["role": "user", "content": c])
                    }
                } else {
                    let text = msg.content.trimmingCharacters(in: .whitespacesAndNewlines)
                    if !text.isEmpty {
                        msgs.append(["role": "assistant", "content": msg.content])
                    }
                }
            }
            var body: [String: Any] = [
                "model": config.model,
                "messages": msgs,
                "stream": true,
                "stream_options": ["include_usage": true],
            ]
            if thinking {
                body["reasoning_effort"] = effort.rawValue
            }
            if let temp = params.temperature {
                body["temperature"] = temp
            }
            if let maxT = params.maxTokens {
                body["max_tokens"] = maxT
            }
            payload = body

        case .anthropic:
            if !key.isEmpty {
                request.setValue(key, forHTTPHeaderField: "x-api-key")
            }
            request.setValue("2023-06-01", forHTTPHeaderField: "anthropic-version")
            let msgs: [[String: Any]] = history.compactMap { msg in
                if msg.role == .user {
                    guard let c = anthropicUserContent(msg) else { return nil }
                    return ["role": "user", "content": c]
                }
                let text = msg.content.trimmingCharacters(in: .whitespacesAndNewlines)
                guard !text.isEmpty else { return nil }
                return ["role": "assistant", "content": msg.content]
            }
            let budget = effort.anthropicBudgetTokens
            let baseMax = params.maxTokens ?? 8192
            let maxTokens = thinking ? max(baseMax, budget + 2048) : baseMax
            var body: [String: Any] = [
                "model": config.model,
                "max_tokens": maxTokens,
                "messages": msgs,
                "stream": true,
            ]
            if !systemText.isEmpty {
                body["system"] = systemText
            }
            if thinking {
                body["thinking"] = ["type": "enabled", "budget_tokens": budget]
            } else if let temp = params.temperature {
                body["temperature"] = temp
            }
            payload = body

        case .google:
            if !key.isEmpty {
                request.setValue(key, forHTTPHeaderField: "x-goog-api-key")
            }
            var contents: [[String: Any]] = []
            for msg in history {
                var msgParts: [[String: Any]] = []
                if msg.role == .user {
                    let fullText = AttachmentsService.buildPromptWithDocuments(content: msg.content, attachments: msg.attachments)
                        .trimmingCharacters(in: .whitespacesAndNewlines)
                    if !fullText.isEmpty {
                        msgParts.append(["text": fullText])
                    }
                    for img in msg.attachments where img.kind == .image {
                        if let b64 = img.base64Data, !b64.isEmpty {
                            msgParts.append(["inlineData": ["mimeType": img.mimeType, "data": b64]])
                        }
                    }
                } else {
                    let text = msg.content.trimmingCharacters(in: .whitespacesAndNewlines)
                    if !text.isEmpty {
                        msgParts.append(["text": msg.content])
                    }
                }
                guard !msgParts.isEmpty else { continue }
                let role = msg.role == .assistant ? "model" : "user"
                if var last = contents.last, (last["role"] as? String) == role, var parts = last["parts"] as? [[String: Any]] {
                    parts.append(contentsOf: msgParts)
                    last["parts"] = parts
                    contents[contents.count - 1] = last
                } else {
                    contents.append(["role": role, "parts": msgParts])
                }
            }
            var genConfig: [String: Any] = [:]
            if thinking {
                genConfig["thinkingConfig"] = [
                    "includeThoughts": true,
                    "thinkingBudget": effort.geminiThinkingBudget,
                ]
            }
            if let temp = params.temperature {
                genConfig["temperature"] = temp
            }
            if let maxT = params.maxTokens {
                genConfig["maxOutputTokens"] = maxT
            }
            var body: [String: Any] = ["contents": contents]
            if !systemText.isEmpty {
                body["systemInstruction"] = ["parts": [["text": systemText]]]
            }
            if !genConfig.isEmpty {
                body["generationConfig"] = genConfig
            }
            payload = body
        }

        request.httpBody = try JSONSerialization.data(withJSONObject: payload)
        return request
    }

    // MARK: - Incremental UTF-8 SSE Parser

    private static func consumeSSE(
        bytes: URLSession.AsyncBytes,
        protocolType: ApiProtocol,
        continuation: AsyncThrowingStream<StreamEvent, Error>.Continuation
    ) async throws {
        var lineBuffer = Data()
        var currentEvent = ""
        var dataLines: [String] = []

        func dispatchEvent() throws {
            guard !dataLines.isEmpty else {
                currentEvent = ""
                return
            }
            let payloadStr = dataLines.joined(separator: "\n")
            let eventName = currentEvent
            currentEvent = ""
            dataLines.removeAll(keepingCapacity: true)

            if payloadStr == "[DONE]" {
                return
            }
            try handleSSEPayload(
                eventName: eventName,
                dataString: payloadStr,
                protocolType: protocolType,
                continuation: continuation
            )
        }

        for try await byte in bytes {
            try Task.checkCancellation()
            if byte == 0x0A { // \n
                if lineBuffer.last == 0x0D { // \r
                    lineBuffer.removeLast()
                }
                let line = String(data: lineBuffer, encoding: .utf8) ?? ""
                lineBuffer.removeAll(keepingCapacity: true)

                if line.isEmpty {
                    try dispatchEvent()
                } else if line.hasPrefix(":") {
                    continue
                } else if line.hasPrefix("event:") {
                    currentEvent = line.dropFirst(6).trimmingCharacters(in: .whitespaces)
                } else if line.hasPrefix("data:") {
                    var value = String(line.dropFirst(5))
                    if value.hasPrefix(" ") {
                        value.removeFirst()
                    }
                    dataLines.append(value)
                }
            } else {
                lineBuffer.append(byte)
            }
        }
        if !lineBuffer.isEmpty, let line = String(data: lineBuffer, encoding: .utf8), line.hasPrefix("data:") {
            var value = String(line.dropFirst(5))
            if value.hasPrefix(" ") { value.removeFirst() }
            dataLines.append(value)
        }
        try dispatchEvent()
    }

    private static func handleSSEPayload(
        eventName: String,
        dataString: String,
        protocolType: ApiProtocol,
        continuation: AsyncThrowingStream<StreamEvent, Error>.Continuation
    ) throws {
        guard let data = dataString.data(using: .utf8),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            if eventName == "error" {
                throw APIClientError(message: dataString)
            }
            return
        }

        if let err = json["error"] as? [String: Any] {
            let msg = (err["message"] as? String) ?? dataString
            throw APIClientError(message: msg)
        } else if let errStr = json["error"] as? String {
            throw APIClientError(message: errStr)
        }

        switch protocolType {
        case .deepseek, .anthropic:
            let type = (json["type"] as? String) ?? eventName
            switch type {
            case "content_block_delta":
                guard let delta = json["delta"] as? [String: Any] else { return }
                let deltaType = delta["type"] as? String
                if deltaType == "thinking_delta", let text = delta["thinking"] as? String, !text.isEmpty {
                    continuation.yield(.thinkingDelta(text))
                } else if deltaType == "text_delta", let text = delta["text"] as? String, !text.isEmpty {
                    continuation.yield(.textDelta(text))
                } else if deltaType == "title_delta", let title = delta["text"] as? String, !title.isEmpty {
                    continuation.yield(.title(title))
                }
            case "message_start":
                if let msg = json["message"] as? [String: Any], let usage = parseAnthropicUsage(msg["usage"]) {
                    continuation.yield(.usage(usage))
                }
            case "message_delta":
                if let usage = parseAnthropicUsage(json["usage"]) {
                    continuation.yield(.usage(usage))
                }
            case "title":
                if let title = json["title"] as? String, !title.isEmpty {
                    continuation.yield(.title(title))
                }
            default:
                break
            }

        case .openai:
            if let choices = json["choices"] as? [[String: Any]], let first = choices.first, let delta = first["delta"] as? [String: Any] {
                if let reasoning = (delta["reasoning_content"] as? String) ?? (delta["reasoning"] as? String), !reasoning.isEmpty {
                    continuation.yield(.thinkingDelta(reasoning))
                }
                if let content = delta["content"] as? String, !content.isEmpty {
                    continuation.yield(.textDelta(content))
                }
            }
            if let rawUsage = json["usage"] as? [String: Any] {
                let prompt = (rawUsage["prompt_tokens"] as? Int) ?? 0
                let completion = (rawUsage["completion_tokens"] as? Int) ?? 0
                if prompt > 0 || completion > 0 {
                    continuation.yield(.usage(TokenUsage(inputTokens: prompt, outputTokens: completion)))
                }
            }

        case .google:
            if let candidates = json["candidates"] as? [[String: Any]],
               let first = candidates.first,
               let content = first["content"] as? [String: Any],
               let parts = content["parts"] as? [[String: Any]] {
                for part in parts {
                    guard let text = part["text"] as? String, !text.isEmpty else { continue }
                    if (part["thought"] as? Bool) == true {
                        continuation.yield(.thinkingDelta(text))
                    } else {
                        continuation.yield(.textDelta(text))
                    }
                }
            }
            if let meta = json["usageMetadata"] as? [String: Any] {
                let prompt = (meta["promptTokenCount"] as? Int) ?? 0
                let candidatesT = (meta["candidatesTokenCount"] as? Int) ?? 0
                let thoughtsT = (meta["thoughtsTokenCount"] as? Int) ?? 0
                if prompt > 0 || candidatesT > 0 || thoughtsT > 0 {
                    continuation.yield(.usage(TokenUsage(inputTokens: prompt, outputTokens: candidatesT + thoughtsT)))
                }
            }
        }
    }

    private static func parseAnthropicUsage(_ raw: Any?) -> TokenUsage? {
        guard let dict = raw as? [String: Any] else { return nil }
        let input = (dict["input_tokens"] as? Int) ?? 0
        let output = (dict["output_tokens"] as? Int) ?? 0
        if input == 0 && output == 0 { return nil }
        return TokenUsage(inputTokens: input, outputTokens: output)
    }

    // MARK: - History Compaction & OpenAI Speech Helpers

    static func summarizeHistory(config: ApiConfig, messages: [ChatMessage]) async throws -> String {
        let transcript = messages.prefix(24).compactMap { msg -> String? in
            let t = msg.content.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !t.isEmpty else { return nil }
            let prefix = msg.role == .user ? "用户" : "助手"
            return "\(prefix): \(String(t.prefix(600)))"
        }.joined(separator: "\n")
        guard !transcript.isEmpty else { return "" }

        let promptMsg = ChatMessage(
            role: .user,
            content: "请将以下历史对话浓缩为简洁的中文要点摘要，保留关键事实、约束与未完成问题（不超过 350 字）：\n\n\(transcript)"
        )
        var summary = ""
        let params = ModelParameters(
            temperature: 0.2,
            maxTokens: 700,
            systemPrompt: "你是精炼准确的对话历史摘要助手。"
        )
        let stream = streamChat(
            config: config,
            history: [promptMsg],
            thinking: false,
            effort: .off,
            search: false,
            params: params
        )
        for try await event in stream {
            if case .textDelta(let delta) = event {
                summary += delta
            }
        }
        return summary.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    static func synthesizeSpeech(config: VoiceServiceConfig, text: String) async throws -> Data {
        var base = config.origin.trimmingCharacters(in: .whitespacesAndNewlines)
        while base.hasSuffix("/") { base.removeLast() }
        if !base.lowercased().hasSuffix("/v1") { base += "/v1" }
        guard let url = URL(string: "\(base)/audio/speech") else {
            throw APIClientError(message: "TTS 服务地址无效。")
        }
        var req = URLRequest(url: url, timeoutInterval: 30)
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        let key = config.apiKey.trimmingCharacters(in: .whitespacesAndNewlines)
        if !key.isEmpty {
            req.setValue("Bearer \(key)", forHTTPHeaderField: "Authorization")
        }
        let payload: [String: Any] = [
            "model": config.ttsModel.isEmpty ? "tts-1" : config.ttsModel,
            "input": text,
            "voice": config.ttsVoice.isEmpty ? "alloy" : config.ttsVoice,
        ]
        req.httpBody = try JSONSerialization.data(withJSONObject: payload)
        let (data, resp) = try await session.data(for: req)
        guard let http = resp as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
            throw APIClientError(message: "TTS 语音合成请求失败。")
        }
        return data
    }

    // MARK: - Friendly Error Formatting

    private static func formatHTTPError(statusCode: Int, data: Data) -> String {
        if let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
            if let err = json["error"] as? [String: Any], let msg = err["message"] as? String, !msg.isEmpty {
                return "HTTP \(statusCode)：\(msg)"
            }
            if let msg = json["message"] as? String, !msg.isEmpty {
                return "HTTP \(statusCode)：\(msg)"
            }
        }
        switch statusCode {
        case 401: return "鉴权失败（401），请检查 API Key 是否正确。"
        case 403: return "无访问权限（403），请确认 Key 或模型权限。"
        case 404: return "接口路径或模型不存在（404），请检查 API 地址。"
        case 429: return "请求过于频繁或额度不足（429），请稍后重试。"
        case 500...599: return "服务端繁忙（\(statusCode)），请稍后重试。"
        default: return "请求失败（HTTP \(statusCode)）。"
        }
    }

    private static func formatNetworkError(_ error: Error) -> String {
        if let urlErr = error as? URLError {
            switch urlErr.code {
            case .cannotConnectToHost, .cannotFindHost:
                return "无法连接到服务器，请检查 API 地址、局域网权限或代理设置。"
            case .timedOut:
                return "请求超时，请检查网络连接或服务状态。"
            case .notConnectedToInternet:
                return "当前无网络连接。"
            default:
                return urlErr.localizedDescription
            }
        }
        return error.localizedDescription
    }
}
