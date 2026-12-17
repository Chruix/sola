import Foundation

enum StreamEvent {
    case thinkingDelta(String)
    case textDelta(String)
    case usage(TokenUsage)
    case title(String)
    case searchStatus(String?)
    case searchSources([WebSearchResult])
}

struct APIClientError: LocalizedError {
    let message: String

    var errorDescription: String? { message }
}

private struct PendingToolCall {
    var id: String
    var name: String
    var argumentsJSON: String
}

private struct APIClientHTTPError: Error {
    let statusCode: Int
    let formattedMessage: String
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
        try await fetchModelsWithMetadata(config: config).models
    }

    static func fetchModelsWithMetadata(config: ApiConfig) async throws -> (models: [String], metadata: [String: ModelMetadata]) {
        guard let url = config.protocolType.modelsURL(origin: config.origin) else {
            throw APIClientError(message: "API 地址格式无效，请检查地址。")
        }
        let key = config.apiKey.trimmingCharacters(in: .whitespacesAndNewlines)

        let (data, httpResponse) = try await performGET(
            url: url,
            headers: modelHeaders(apiKey: key, protocolType: config.protocolType, bearerFallback: false)
        )

        let finalData: Data
        let finalResponse: HTTPURLResponse
        if config.protocolType == .anthropic && (httpResponse.statusCode == 401 || httpResponse.statusCode == 403) && !key.isEmpty {
            let (retryData, retryResponse) = try await performGET(
                url: url,
                headers: modelHeaders(apiKey: key, protocolType: config.protocolType, bearerFallback: true)
            )
            finalData = retryData
            finalResponse = retryResponse
        } else {
            finalData = data
            finalResponse = httpResponse
        }

        if !(200..<300).contains(finalResponse.statusCode) {
            throw APIClientError(message: formatHTTPError(statusCode: finalResponse.statusCode, data: finalData))
        }

        let parsed = parseModelsAndMetadata(from: finalData, protocolType: config.protocolType)
        if parsed.models.isEmpty {
            throw APIClientError(message: "服务商未返回可用模型列表，可手动填写模型名。")
        }
        return parsed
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

    private static func parseModelsAndMetadata(from data: Data, protocolType: ApiProtocol) -> (models: [String], metadata: [String: ModelMetadata]) {
        guard let json = try? JSONSerialization.jsonObject(with: data) else {
            return ([], [:])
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
        var metadataMap: [String: ModelMetadata] = [:]

        for item in rawList {
            var candidate = ""
            var meta: ModelMetadata?
            if let str = item as? String {
                candidate = str
            } else if let dict = item as? [String: Any] {
                candidate = (dict["id"] as? String) ?? (dict["name"] as? String) ?? ""
                var trimmedId = candidate.trimmingCharacters(in: .whitespacesAndNewlines)
                if protocolType == .google && trimmedId.hasPrefix("models/") {
                    trimmedId = String(trimmedId.dropFirst("models/".count))
                }
                if !trimmedId.isEmpty {
                    let displayName = (dict["display_name"] as? String) ?? (dict["displayName"] as? String)
                    var levels: [String] = []
                    if let arr = (dict["reasoning_levels"] as? [String]) ?? (dict["thinking_levels"] as? [String]) {
                        levels = arr.map { $0.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() }.filter { !$0.isEmpty }
                    } else if let sup = dict["supported_reasoning_levels"] as? [[String: Any]] {
                        levels = sup.compactMap { ($0["effort"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() }.filter { !$0.isEmpty }
                    }
                    let supportedParams = (dict["supported_parameters"] as? [String]) ?? []
                    let rawReasoning = dict["reasoning"] as? Bool
                    let supportsReasoning: Bool? = rawReasoning ?? (!levels.isEmpty || supportedParams.contains("reasoning") ? true : nil)
                    let modalities = dict["modalities"] as? [String: Any]
                    let inputMods = modalities?["input"] as? [String]
                    let supportsVision: Bool? = inputMods?.contains("image")
                    let supportsTools: Bool? = (dict["tool_call"] as? Bool) ?? (supportedParams.contains("tools") ? true : nil)
                    let ctxLen = (dict["context_length"] as? Int) ?? (dict["context_window"] as? Int)
                    meta = ModelMetadata(
                        id: trimmedId,
                        displayName: displayName,
                        supportsReasoning: supportsReasoning,
                        reasoningLevels: levels.isEmpty ? nil : levels,
                        supportsVision: supportsVision,
                        supportsTools: supportsTools,
                        contextLength: ctxLen
                    )
                }
            }
            var trimmed = candidate.trimmingCharacters(in: .whitespacesAndNewlines)
            if protocolType == .google && trimmed.hasPrefix("models/") {
                trimmed = String(trimmed.dropFirst("models/".count))
            }
            if !trimmed.isEmpty {
                if let meta {
                    metadataMap[trimmed] = meta
                }
                if !seen.contains(trimmed) {
                    seen.insert(trimmed)
                    result.append(trimmed)
                }
            }
        }
        return (result, metadataMap)
    }

    // MARK: - Streaming Chat Across 4 Protocols (With Thinking & Client Tool-Search Loop)

    static func streamChat(
        config: ApiConfig,
        history: [ChatMessage],
        thinking: Bool,
        effortOption: ThinkingLevelOption,
        search: Bool,
        searchConfig: SearchServiceConfig = .default,
        params: ModelParameters,
        systemOverride: String? = nil
    ) -> AsyncThrowingStream<StreamEvent, Error> {
        AsyncThrowingStream { continuation in
            let task = Task {
                do {
                    guard let url = config.protocolType.chatURL(origin: config.origin, model: config.model) else {
                        throw APIClientError(message: "对话接口地址无效，请在「模型与 API」中核对。")
                    }

                    let useDeepSeekNativeSearch = search
                        && config.protocolType == .deepseek
                        && searchConfig.provider == .deepseek
                        && !config.model.lowercased().contains("deepseek-v4-pro")

                    var thinkingEnabled = thinking && !effortOption.isOff
                    var sendReasoningParam = true
                    var clientToolsEnabled = search && !useDeepSeekNativeSearch && (config.protocolType == .openai || config.protocolType == .anthropic)
                    var resolvedSystem = (systemOverride ?? params.systemPrompt).trimmingCharacters(in: .whitespacesAndNewlines)
                    var accumulatedSources: [WebSearchResult] = []
                    var preSearched = false

                    let lastUserQuery = history.last(where: { $0.role == .user })?.content
                        .trimmingCharacters(in: .whitespacesAndNewlines) ?? ""

                    func runPreSearchIfNeeded() async {
                        guard search && !useDeepSeekNativeSearch && !preSearched && !lastUserQuery.isEmpty else { return }
                        preSearched = true
                        continuation.yield(.searchStatus("正在联网搜索「\(String(lastUserQuery.prefix(24)))」…"))
                        if let results = try? await WebSearchRouter.search(query: lastUserQuery, config: searchConfig),
                           !results.isEmpty {
                            accumulatedSources = results
                            continuation.yield(.searchSources(results))
                            resolvedSystem += CustomSearchService.formatSearchContext(results)
                        }
                        continuation.yield(.searchStatus(nil))
                    }

                    // Gemini 或不走 DeepSeek 原生搜索工具的 DeepSeek 配置（含 v4-pro）走安全前置检索注入
                    if search && !useDeepSeekNativeSearch && !clientToolsEnabled {
                        await runPreSearchIfNeeded()
                    }

                    var extraMessages: [[String: Any]] = []
                    var bearerRetry = false
                    var round = 0
                    let maxRounds = clientToolsEnabled ? 3 : 1

                    while round < maxRounds {
                        try Task.checkCancellation()
                        var systemForRound = resolvedSystem
                        if clientToolsEnabled && !preSearched {
                            systemForRound += "\n\n[内置联网工具已启用] 当问题涉及时事、日期、天气、新闻、版本发布、实时数据或需要查证的公开事实时，请主动调用 web_search(query) 工具搜索并用 read_url(url) 深入阅读关键网页后再回答；若属于纯数学、编程逻辑或常识闲聊可直接回答。"
                        }

                        do {
                            let request = try buildChatRequest(
                                url: url,
                                config: config,
                                history: history,
                                extraMessages: extraMessages,
                                thinking: thinkingEnabled,
                                effortOption: effortOption,
                                sendReasoningParam: sendReasoningParam,
                                deepSeekNativeSearch: useDeepSeekNativeSearch,
                                includeClientTools: clientToolsEnabled,
                                params: params,
                                systemOverride: systemForRound,
                                anthropicBearerFallback: bearerRetry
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
                                let msg = formatHTTPError(statusCode: http.statusCode, data: errorBytes)
                                throw APIClientHTTPError(statusCode: http.statusCode, formattedMessage: msg)
                            }

                            let sseOutcome = try await consumeSSE(
                                bytes: bytes,
                                protocolType: config.protocolType,
                                continuation: continuation
                            )

                            if sseOutcome.toolCalls.isEmpty {
                                if !sseOutcome.emittedText && clientToolsEnabled && !preSearched {
                                    clientToolsEnabled = false
                                    extraMessages.removeAll()
                                    await runPreSearchIfNeeded()
                                    continue
                                }
                                break
                            }

                            // 执行模型请求的本地工具并追加回传轮次
                            let toolOutcome = await executeClientToolCalls(
                                protocolType: config.protocolType,
                                calls: sseOutcome.toolCalls,
                                isFinalToolRound: round >= maxRounds - 2,
                                searchConfig: searchConfig,
                                continuation: continuation
                            )
                            if !toolOutcome.sources.isEmpty {
                                let existingUrls = Set(accumulatedSources.map(\.url))
                                let fresh = toolOutcome.sources.filter { !existingUrls.contains($0.url) }
                                accumulatedSources.append(contentsOf: fresh)
                                continuation.yield(.searchSources(accumulatedSources))
                            }
                            extraMessages.append(contentsOf: toolOutcome.appendedMessages)
                            round += 1
                        } catch let httpErr as APIClientHTTPError {
                            if config.protocolType == .anthropic && (httpErr.statusCode == 401 || httpErr.statusCode == 403) && !bearerRetry {
                                bearerRetry = true
                                continue
                            }
                            if httpErr.statusCode == 400 && sendReasoningParam {
                                // 若具体模型不支持 reasoning_effort/thinking 参数（含显式关闭），自动剥离重试一次
                                sendReasoningParam = false
                                thinkingEnabled = false
                                continue
                            }
                            if httpErr.statusCode == 400 && clientToolsEnabled {
                                // 若上游网关不支持 function calling tools，自动降级为前置联网搜索注入
                                clientToolsEnabled = false
                                await runPreSearchIfNeeded()
                                continue
                            }
                            throw APIClientError(message: httpErr.formattedMessage)
                        }
                    }

                    continuation.yield(.searchStatus(nil))
                    continuation.finish()
                } catch is CancellationError {
                    continuation.yield(.searchStatus(nil))
                    continuation.finish()
                } catch let urlErr as URLError where urlErr.code == .cancelled {
                    continuation.yield(.searchStatus(nil))
                    continuation.finish()
                } catch let err as APIClientError {
                    continuation.yield(.searchStatus(nil))
                    continuation.finish(throwing: err)
                } catch {
                    continuation.yield(.searchStatus(nil))
                    continuation.finish(throwing: APIClientError(message: formatNetworkError(error)))
                }
            }
            continuation.onTermination = { _ in
                task.cancel()
            }
        }
    }

    private static func executeClientToolCalls(
        protocolType: ApiProtocol,
        calls: [PendingToolCall],
        isFinalToolRound: Bool,
        searchConfig: SearchServiceConfig,
        continuation: AsyncThrowingStream<StreamEvent, Error>.Continuation
    ) async -> (appendedMessages: [[String: Any]], sources: [WebSearchResult]) {
        var collectedSources: [WebSearchResult] = []
        var appended: [[String: Any]] = []

        if protocolType == .openai {
            let assistantToolCalls: [[String: Any]] = calls.map { call in
                [
                    "id": call.id,
                    "type": "function",
                    "function": [
                        "name": call.name,
                        "arguments": call.argumentsJSON.isEmpty ? "{}" : call.argumentsJSON,
                    ],
                ]
            }
            appended.append([
                "role": "assistant",
                "content": NSNull(),
                "tool_calls": assistantToolCalls,
            ])
        } else if protocolType == .anthropic {
            let blocks: [[String: Any]] = calls.map { call in
                let parsedInput = (try? JSONSerialization.jsonObject(with: Data(call.argumentsJSON.utf8)) as? [String: Any]) ?? [:]
                return [
                    "type": "tool_use",
                    "id": call.id,
                    "name": call.name,
                    "input": parsedInput,
                ]
            }
            appended.append(["role": "assistant", "content": blocks])
        }

        var anthropicResults: [[String: Any]] = []

        for call in calls {
            let argsDict = (try? JSONSerialization.jsonObject(with: Data(call.argumentsJSON.utf8)) as? [String: Any]) ?? [:]
            let resultText: String

            if call.name == "web_search" {
                let query = (argsDict["query"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
                continuation.yield(.searchStatus("正在联网搜索「\(String(query.prefix(24)))」…"))
                if let results = try? await WebSearchRouter.search(query: query, config: searchConfig), !results.isEmpty {
                    collectedSources.append(contentsOf: results)
                    resultText = results.enumerated().map { idx, item in
                        "[\(idx + 1)] \(item.title)\nURL: \(item.url)\n摘要: \(item.snippet)"
                    }.joined(separator: "\n\n")
                } else {
                    resultText = "未检索到与「\(query)」相关的网页结果。"
                }
            } else if call.name == "read_url" {
                let targetUrl = (argsDict["url"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
                continuation.yield(.searchStatus("正在读取网页内容…"))
                if let page = try? await CustomSearchService.readWebPage(urlString: targetUrl), !page.text.isEmpty {
                    let host = URL(string: targetUrl)?.host
                    let cleanSite = host.map { $0.hasPrefix("www.") ? String($0.dropFirst(4)) : $0 }
                    collectedSources.append(WebSearchResult(title: page.title.isEmpty ? targetUrl : page.title, url: targetUrl, snippet: String(page.text.prefix(120)), siteName: cleanSite))
                    resultText = "标题: \(page.title)\nURL: \(targetUrl)\n正文:\n\(page.text)"
                } else {
                    resultText = "无法读取网页 \(targetUrl) 的正文内容。"
                }
            } else {
                resultText = "未知工具 \(call.name)。"
            }

            let finalSuffix = isFinalToolRound ? "\n\n[检索已完成，请直接基于以上搜索结果用中文完整回答用户问题并附来源链接，不要再调用工具]" : ""
            if protocolType == .openai {
                appended.append([
                    "role": "tool",
                    "tool_call_id": call.id,
                    "content": resultText + finalSuffix,
                ])
            } else if protocolType == .anthropic {
                anthropicResults.append([
                    "type": "tool_result",
                    "tool_use_id": call.id,
                    "content": resultText + finalSuffix,
                ])
            }
        }

        if protocolType == .anthropic && !anthropicResults.isEmpty {
            appended.append(["role": "user", "content": anthropicResults])
        }

        continuation.yield(.searchStatus(nil))
        return (appended, collectedSources)
    }

    private static func buildChatRequest(
        url: URL,
        config: ApiConfig,
        history: [ChatMessage],
        extraMessages: [[String: Any]],
        thinking: Bool,
        effortOption: ThinkingLevelOption,
        sendReasoningParam: Bool,
        deepSeekNativeSearch: Bool,
        includeClientTools: Bool,
        params: ModelParameters,
        systemOverride: String?,
        anthropicBearerFallback: Bool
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
            if !config.model.lowercased().contains("deepseek-v4-pro") {
                var tools: [[String: String]] = [
                    ["type": "deepseek_read_url", "name": "deepseek_read_url"]
                ]
                if deepSeekNativeSearch {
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
            msgs.append(contentsOf: extraMessages)

            var body: [String: Any] = [
                "model": config.model,
                "messages": msgs,
                "stream": true,
                "stream_options": ["include_usage": true],
            ]
            if sendReasoningParam {
                body["reasoning_effort"] = (thinking && !effortOption.isOff) ? effortOption.id : "none"
            }
            if includeClientTools {
                body["tools"] = [
                    [
                        "type": "function",
                        "function": [
                            "name": "web_search",
                            "description": "Search the web for real-time facts, news, weather, prices, or documentation.",
                            "parameters": [
                                "type": "object",
                                "properties": [
                                    "query": ["type": "string", "description": "Concise search query keywords"]
                                ],
                                "required": ["query"],
                            ],
                        ],
                    ],
                    [
                        "type": "function",
                        "function": [
                            "name": "read_url",
                            "description": "Fetch and read readable text from a web page URL.",
                            "parameters": [
                                "type": "object",
                                "properties": [
                                    "url": ["type": "string", "description": "Full HTTP/HTTPS URL"]
                                ],
                                "required": ["url"],
                            ],
                        ],
                    ],
                ]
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
                if anthropicBearerFallback {
                    request.setValue("Bearer \(key)", forHTTPHeaderField: "Authorization")
                } else {
                    request.setValue(key, forHTTPHeaderField: "x-api-key")
                }
            }
            request.setValue("2023-06-01", forHTTPHeaderField: "anthropic-version")
            var msgs: [[String: Any]] = history.compactMap { msg in
                if msg.role == .user {
                    guard let c = anthropicUserContent(msg) else { return nil }
                    return ["role": "user", "content": c]
                }
                let text = msg.content.trimmingCharacters(in: .whitespacesAndNewlines)
                guard !text.isEmpty else { return nil }
                return ["role": "assistant", "content": msg.content]
            }
            msgs.append(contentsOf: extraMessages)

            let budget = effortOption.resolvedBudgetTokens
            let baseMax = params.maxTokens ?? 8192
            let maxTokens = (thinking && !effortOption.isOff) ? max(baseMax, budget + 2048) : baseMax
            var body: [String: Any] = [
                "model": config.model,
                "max_tokens": maxTokens,
                "messages": msgs,
                "stream": true,
            ]
            if !systemText.isEmpty {
                body["system"] = systemText
            }
            if sendReasoningParam {
                if thinking && !effortOption.isOff {
                    body["thinking"] = ["type": "enabled", "budget_tokens": budget]
                } else {
                    body["thinking"] = ["type": "disabled"]
                    if let temp = params.temperature {
                        body["temperature"] = temp
                    }
                }
            } else if let temp = params.temperature {
                body["temperature"] = temp
            }
            if includeClientTools {
                body["tools"] = [
                    [
                        "name": "web_search",
                        "description": "Search the web for real-time facts, news, weather, prices, or documentation.",
                        "input_schema": [
                            "type": "object",
                            "properties": [
                                "query": ["type": "string", "description": "Concise search query keywords"]
                            ],
                            "required": ["query"],
                        ],
                    ],
                    [
                        "name": "read_url",
                        "description": "Fetch and read readable text from a web page URL.",
                        "input_schema": [
                            "type": "object",
                            "properties": [
                                "url": ["type": "string", "description": "Full HTTP/HTTPS URL"]
                            ],
                            "required": ["url"],
                        ],
                    ],
                ]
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
            if sendReasoningParam {
                if thinking && !effortOption.isOff {
                    genConfig["thinkingConfig"] = [
                        "includeThoughts": true,
                        "thinkingBudget": effortOption.resolvedBudgetTokens,
                    ]
                } else {
                    genConfig["thinkingConfig"] = [
                        "thinkingBudget": 0,
                    ]
                }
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

    // MARK: - Incremental UTF-8 SSE Parser (Streaming Text + Thinking + Tool Calls)

    private static func consumeSSE(
        bytes: URLSession.AsyncBytes,
        protocolType: ApiProtocol,
        continuation: AsyncThrowingStream<StreamEvent, Error>.Continuation
    ) async throws -> (toolCalls: [PendingToolCall], emittedText: Bool) {
        var lineBuffer = Data()
        var currentEvent = ""
        var dataLines: [String] = []
        var openAIToolCalls: [Int: PendingToolCall] = [:]
        var anthropicToolBlocks: [Int: PendingToolCall] = [:]
        var serverToolBlocks: [Int: (name: String, argsJSON: String)] = [:]
        var nativeSearchSources: [WebSearchResult] = []
        var emittedText = false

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
                openAIToolCalls: &openAIToolCalls,
                anthropicToolBlocks: &anthropicToolBlocks,
                serverToolBlocks: &serverToolBlocks,
                nativeSearchSources: &nativeSearchSources,
                emittedText: &emittedText,
                continuation: continuation
            )
        }

        for try await byte in bytes {
            try Task.checkCancellation()
            if byte == 0x0A {
                if lineBuffer.last == 0x0D {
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

        switch protocolType {
        case .openai:
            return (openAIToolCalls.keys.sorted().compactMap { openAIToolCalls[$0] }.filter { !$0.name.isEmpty }, emittedText)
        case .anthropic:
            return (anthropicToolBlocks.keys.sorted().compactMap { anthropicToolBlocks[$0] }.filter { !$0.name.isEmpty }, emittedText)
        case .deepseek, .google:
            return ([], emittedText)
        }
    }

    private static func handleSSEPayload(
        eventName: String,
        dataString: String,
        protocolType: ApiProtocol,
        openAIToolCalls: inout [Int: PendingToolCall],
        anthropicToolBlocks: inout [Int: PendingToolCall],
        serverToolBlocks: inout [Int: (name: String, argsJSON: String)],
        nativeSearchSources: inout [WebSearchResult],
        emittedText: inout Bool,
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

        func appendUniqueSources(_ incoming: [WebSearchResult]) {
            guard !incoming.isEmpty else { return }
            var seen = Set(nativeSearchSources.map(\.url))
            var added = false
            for src in incoming where !src.url.isEmpty {
                if !seen.contains(src.url) {
                    seen.insert(src.url)
                    nativeSearchSources.append(src)
                    added = true
                } else if let idx = nativeSearchSources.firstIndex(where: { $0.url == src.url }) {
                    // 用更丰富的元数据（如 siteName / snippet / siteIcon）补全已有条目
                    if nativeSearchSources[idx].snippet.isEmpty && !src.snippet.isEmpty {
                        nativeSearchSources[idx].snippet = src.snippet
                        added = true
                    }
                    if (nativeSearchSources[idx].siteName ?? "").isEmpty, let sn = src.siteName, !sn.isEmpty {
                        nativeSearchSources[idx].siteName = sn
                        added = true
                    }
                    if (nativeSearchSources[idx].siteIcon ?? "").isEmpty, let si = src.siteIcon, !si.isEmpty {
                        nativeSearchSources[idx].siteIcon = si
                        added = true
                    }
                }
            }
            if added {
                continuation.yield(.searchSources(nativeSearchSources))
            }
        }

        func parseSearchItems(from raw: Any?) -> [WebSearchResult] {
            let dictList: [[String: Any]]
            if let arr = raw as? [[String: Any]] {
                dictList = arr
            } else if let single = raw as? [String: Any] {
                if let nested = single["results"] as? [[String: Any]] {
                    dictList = nested
                } else if let nestedContent = single["content"] as? [[String: Any]] {
                    dictList = nestedContent
                } else {
                    dictList = [single]
                }
            } else {
                return []
            }
            return dictList.compactMap { item in
                let urlStr = ((item["url"] as? String) ?? (item["link"] as? String) ?? "")
                    .trimmingCharacters(in: .whitespacesAndNewlines)
                guard !urlStr.isEmpty else { return nil }
                let title = ((item["title"] as? String) ?? (item["page_title"] as? String) ?? URL(string: urlStr)?.host ?? urlStr)
                    .trimmingCharacters(in: .whitespacesAndNewlines)
                let snippet = ((item["snippet"] as? String) ?? (item["summary"] as? String) ?? (item["content"] as? String) ?? (item["text"] as? String) ?? "")
                    .trimmingCharacters(in: .whitespacesAndNewlines)
                let siteName = ((item["site_name"] as? String) ?? (item["siteName"] as? String) ?? (item["source"] as? String))?
                    .trimmingCharacters(in: .whitespacesAndNewlines)
                let siteIcon = ((item["site_icon"] as? String) ?? (item["siteIcon"] as? String) ?? (item["favicon"] as? String))?
                    .trimmingCharacters(in: .whitespacesAndNewlines)
                let publishedAt = ((item["page_age"] as? String) ?? (item["published_at"] as? String) ?? (item["date"] as? String))?
                    .trimmingCharacters(in: .whitespacesAndNewlines)
                return WebSearchResult(
                    title: title.isEmpty ? urlStr : title,
                    url: urlStr,
                    snippet: String(snippet.prefix(240)),
                    siteName: (siteName?.isEmpty == false) ? siteName : nil,
                    siteIcon: (siteIcon?.isEmpty == false) ? siteIcon : nil,
                    publishedAt: (publishedAt?.isEmpty == false) ? publishedAt : nil
                )
            }
        }

        func extractQueryField(from partialJSON: String) -> String? {
            if let data = partialJSON.data(using: .utf8),
               let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
               let q = (obj["query"] as? String) ?? (obj["q"] as? String),
               !q.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                return q.trimmingCharacters(in: .whitespacesAndNewlines)
            }
            if let range = partialJSON.range(of: #""(?:query|q)"\s*:\s*"([^"\\]+)"#, options: .regularExpression) {
                let matched = String(partialJSON[range])
                if let valRange = matched.range(of: #":\s*"([^"]+)"#, options: .regularExpression) {
                    let rawVal = String(matched[valRange]).drop(while: { $0 != "\"" }).dropFirst().dropLast()
                    let trimmed = String(rawVal).trimmingCharacters(in: .whitespacesAndNewlines)
                    if !trimmed.isEmpty { return trimmed }
                }
            }
            return nil
        }

        switch protocolType {
        case .deepseek, .anthropic:
            let type = (json["type"] as? String) ?? eventName
            switch type {
            case "content_block_start":
                guard let index = json["index"] as? Int,
                      let block = json["content_block"] as? [String: Any],
                      let blockType = block["type"] as? String else { return }

                if blockType == "tool_use" {
                    let id = (block["id"] as? String) ?? "tool_\(index)"
                    let name = (block["name"] as? String) ?? ""
                    anthropicToolBlocks[index] = PendingToolCall(id: id, name: name, argumentsJSON: "")
                } else if blockType == "server_tool_use" {
                    let name = (block["name"] as? String) ?? ""
                    serverToolBlocks[index] = (name: name, argsJSON: "")
                    if let input = block["input"] as? [String: Any],
                       let q = (input["query"] as? String) ?? (input["q"] as? String),
                       !q.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                        continuation.yield(.searchStatus("正在联网搜索「\(String(q.trimmingCharacters(in: .whitespacesAndNewlines).prefix(22)))」…"))
                    } else if name.contains("read") || name.contains("fetch") {
                        continuation.yield(.searchStatus("正在阅读参考网页…"))
                    } else {
                        continuation.yield(.searchStatus("正在联网搜索…"))
                    }
                } else if blockType == "web_search_tool_result" {
                    let parsed = parseSearchItems(from: block["content"] ?? block["results"])
                    appendUniqueSources(parsed)
                    if !parsed.isEmpty {
                        continuation.yield(.searchStatus("已检索到 \(nativeSearchSources.count) 个相关来源…"))
                    }
                } else if blockType == "web_fetch_tool_result" {
                    let parsed = parseSearchItems(from: block["content"] ?? block["result"])
                    appendUniqueSources(parsed)
                }
            case "content_block_delta":
                guard let delta = json["delta"] as? [String: Any] else { return }
                let deltaType = delta["type"] as? String
                if deltaType == "thinking_delta", let text = delta["thinking"] as? String, !text.isEmpty {
                    continuation.yield(.thinkingDelta(text))
                } else if deltaType == "text_delta", let text = delta["text"] as? String, !text.isEmpty {
                    emittedText = true
                    continuation.yield(.textDelta(text))
                } else if deltaType == "input_json_delta",
                          let index = json["index"] as? Int,
                          let partial = delta["partial_json"] as? String {
                    if anthropicToolBlocks[index] != nil {
                        anthropicToolBlocks[index]?.argumentsJSON += partial
                    } else if var srv = serverToolBlocks[index] {
                        srv.argsJSON += partial
                        serverToolBlocks[index] = srv
                        if let q = extractQueryField(from: srv.argsJSON) {
                            continuation.yield(.searchStatus("正在联网搜索「\(String(q.prefix(22)))」…"))
                        }
                    }
                } else if deltaType == "citations_delta", let citation = delta["citation"] as? [String: Any] {
                    let parsed = parseSearchItems(from: citation)
                    appendUniqueSources(parsed)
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
                    emittedText = true
                    continuation.yield(.textDelta(content))
                }
                if let toolCalls = delta["tool_calls"] as? [[String: Any]] {
                    for tc in toolCalls {
                        let idx = (tc["index"] as? Int) ?? 0
                        var existing = openAIToolCalls[idx] ?? PendingToolCall(id: "call_\(idx)", name: "", argumentsJSON: "")
                        if let tcId = tc["id"] as? String, !tcId.isEmpty {
                            existing.id = tcId
                        }
                        if let fn = tc["function"] as? [String: Any] {
                            if let name = fn["name"] as? String, !name.isEmpty {
                                existing.name += name
                            }
                            if let args = fn["arguments"] as? String, !args.isEmpty {
                                existing.argumentsJSON += args
                            }
                        }
                        openAIToolCalls[idx] = existing
                    }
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
                        emittedText = true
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
            effortOption: .offOption,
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
