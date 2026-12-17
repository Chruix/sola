import CommonCrypto
import CryptoKit
import Foundation

// MARK: - 1. 已知模型费用估算

enum PricingEstimator {
    private static let table: [(prefix: String, inputPerM: Double, outputPerM: Double)] = [
        ("deepseek-v4-pro", 0.56, 1.68),
        ("deepseek-reasoner", 0.55, 2.19),
        ("deepseek-flash", 0.14, 0.28),
        ("deepseek-chat", 0.27, 1.10),
        ("gpt-4o-mini", 0.15, 0.60),
        ("gpt-4o", 2.50, 10.0),
        ("gpt-4.1-mini", 0.40, 1.60),
        ("gpt-4.1", 2.0, 8.0),
        ("claude-3-5-haiku", 0.80, 4.0),
        ("claude-3-5-sonnet", 3.0, 15.0),
        ("claude-sonnet-4", 3.0, 15.0),
        ("gemini-2.5-flash", 0.15, 0.60),
        ("gemini-2.5-pro", 1.25, 10.0),
    ]

    static func formattedCost(model: String?, usage: TokenUsage?) -> String? {
        guard let model = model?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased(),
              !model.isEmpty,
              let usage else {
            return nil
        }
        guard let entry = table.first(where: { model == $0.prefix || model.hasPrefix("\($0.prefix)-") }) else {
            return nil
        }
        let usd = (Double(usage.inputTokens) * entry.inputPerM + Double(usage.outputTokens) * entry.outputPerM) / 1_000_000.0
        if usd < 0.0001 { return "<$0.0001" }
        if usd < 0.01 { return String(format: "~$%.4f", usd) }
        return String(format: "~$%.3f", usd)
    }
}

// MARK: - 2. 本机 Ollama / LM Studio 自动发现

enum LocalDiscoveryService {
    static func discoverProviders() async -> [ApiConfig] {
        async let ollama = probeOllama()
        async let lmStudio = probeLMStudio()
        return await [ollama, lmStudio].compactMap { $0 }
    }

    private static func probeOllama() async -> ApiConfig? {
        guard let url = URL(string: "http://127.0.0.1:11434/api/tags") else { return nil }
        var req = URLRequest(url: url, timeoutInterval: 2.5)
        req.httpMethod = "GET"
        guard let (data, resp) = try? await URLSession.shared.data(for: req),
              let http = resp as? HTTPURLResponse,
              (200..<300).contains(http.statusCode),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let arr = json["models"] as? [[String: Any]] else {
            return nil
        }
        let models = arr.compactMap { ($0["name"] as? String) ?? ($0["model"] as? String) }.filter { !$0.isEmpty }
        guard !models.isEmpty else { return nil }
        return ApiConfig(
            id: "local-ollama",
            name: "Ollama (本机)",
            protocolType: .openai,
            origin: "http://127.0.0.1:11434/v1",
            apiKey: "",
            models: models,
            model: models[0]
        )
    }

    private static func probeLMStudio() async -> ApiConfig? {
        guard let url = URL(string: "http://127.0.0.1:1234/v1/models") else { return nil }
        var req = URLRequest(url: url, timeoutInterval: 2.5)
        req.httpMethod = "GET"
        guard let (data, resp) = try? await URLSession.shared.data(for: req),
              let http = resp as? HTTPURLResponse,
              (200..<300).contains(http.statusCode),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let arr = json["data"] as? [[String: Any]] else {
            return nil
        }
        let models = arr.compactMap { $0["id"] as? String }.filter { !$0.isEmpty }
        guard !models.isEmpty else { return nil }
        return ApiConfig(
            id: "local-lmstudio",
            name: "LM Studio (本机)",
            protocolType: .openai,
            origin: "http://127.0.0.1:1234/v1",
            apiKey: "",
            models: models,
            model: models[0]
        )
    }
}

// MARK: - 3. 内置零配置搜索、自定义搜索端点与 URL 网页正文读取

enum WebSearchRouter {
    static func search(query: String, config: SearchServiceConfig) async throws -> [WebSearchResult] {
        switch config.provider {
        case .builtin:
            return try await BuiltInWebSearchService.search(query: query)
        case .custom:
            let trimmed = config.endpoint.trimmingCharacters(in: .whitespacesAndNewlines)
            if trimmed.isEmpty {
                return try await BuiltInWebSearchService.search(query: query)
            }
            return try await CustomSearchService.searchWeb(query: query, config: config)
        case .deepseek:
            return try await BuiltInWebSearchService.search(query: query)
        }
    }
}

enum BuiltInWebSearchService {
    static func search(query: String, limit: Int = 6) async throws -> [WebSearchResult] {
        let clean = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clean.isEmpty else { return [] }
        let encoded = clean.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? clean

        // 1. 首选 cn.bing.com RSS（中文直连稳定返回结构化标题/链接/摘要）
        if let results = try? await fetchBingRSS(urlString: "https://cn.bing.com/search?q=\(encoded)&format=rss", limit: limit),
           !results.isEmpty {
            return results
        }
        // 2. 备选 www.bing.com RSS
        if let results = try? await fetchBingRSS(urlString: "https://www.bing.com/search?q=\(encoded)&format=rss", limit: limit),
           !results.isEmpty {
            return results
        }
        // 3. 备选中文维基百科开放搜索 JSON API
        if let wikiResults = try? await fetchWikipedia(encodedQuery: encoded, limit: limit),
           !wikiResults.isEmpty {
            return wikiResults
        }
        throw APIClientError(message: "内置联网搜索未获取到可用结果，请检查网络连接。")
    }

    private static func fetchBingRSS(urlString: String, limit: Int) async throws -> [WebSearchResult] {
        guard let url = URL(string: urlString) else { return [] }
        var req = URLRequest(url: url, timeoutInterval: 10)
        req.httpMethod = "GET"
        req.setValue("Mozilla/5.0 (iPhone; CPU iPhone OS 18_0 like Mac OS X) AppleWebKit/605.1.15", forHTTPHeaderField: "User-Agent")
        let (data, resp) = try await URLSession.shared.data(for: req)
        guard let http = resp as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
            return []
        }
        return Array(RSSItemParser.parse(data: data).prefix(limit))
    }

    private static func fetchWikipedia(encodedQuery: String, limit: Int) async throws -> [WebSearchResult] {
        guard let url = URL(string: "https://zh.wikipedia.org/w/api.php?action=query&list=search&srsearch=\(encodedQuery)&format=json&srlimit=\(limit)") else {
            return []
        }
        var req = URLRequest(url: url, timeoutInterval: 8)
        req.httpMethod = "GET"
        let (data, resp) = try await URLSession.shared.data(for: req)
        guard let http = resp as? HTTPURLResponse, (200..<300).contains(http.statusCode),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let queryObj = json["query"] as? [String: Any],
              let list = queryObj["search"] as? [[String: Any]] else {
            return []
        }
        return list.compactMap { item in
            guard let title = item["title"] as? String, !title.isEmpty else { return nil }
            let snippetRaw = (item["snippet"] as? String) ?? ""
            let snippet = snippetRaw.replacingOccurrences(of: #"<[^>]+>"#, with: "", options: .regularExpression)
            let pageEncoded = title.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? title
            return WebSearchResult(
                title: title,
                url: "https://zh.wikipedia.org/wiki/\(pageEncoded)",
                snippet: snippet,
                siteName: "维基百科"
            )
        }
    }
}

private final class RSSItemParser: NSObject, XMLParserDelegate {
    private var results: [WebSearchResult] = []
    private var inItem = false
    private var currentTag = ""
    private var titleBuf = ""
    private var linkBuf = ""
    private var descBuf = ""

    static func parse(data: Data) -> [WebSearchResult] {
        let handler = RSSItemParser()
        let parser = XMLParser(data: data)
        parser.delegate = handler
        parser.parse()
        return handler.results
    }

    func parser(_ parser: XMLParser, didStartElement elementName: String, namespaceURI: String?, qualifiedName qName: String?, attributes attributeDict: [String: String] = [:]) {
        currentTag = elementName.lowercased()
        if currentTag == "item" {
            inItem = true
            titleBuf = ""
            linkBuf = ""
            descBuf = ""
        }
    }

    func parser(_ parser: XMLParser, foundCharacters string: String) {
        guard inItem else { return }
        switch currentTag {
        case "title": titleBuf += string
        case "link": linkBuf += string
        case "description": descBuf += string
        default: break
        }
    }

    func parser(_ parser: XMLParser, didEndElement elementName: String, namespaceURI: String?, qualifiedName qName: String?) {
        if elementName.lowercased() == "item" && inItem {
            inItem = false
            let title = titleBuf.trimmingCharacters(in: .whitespacesAndNewlines)
            let url = linkBuf.trimmingCharacters(in: .whitespacesAndNewlines)
            let desc = descBuf
                .replacingOccurrences(of: #"<[^>]+>"#, with: "", options: .regularExpression)
                .trimmingCharacters(in: .whitespacesAndNewlines)
            if !url.isEmpty && !title.isEmpty {
                let host = URL(string: url)?.host
                let cleanSite = host.map { $0.hasPrefix("www.") ? String($0.dropFirst(4)) : $0 }
                results.append(WebSearchResult(title: title, url: url, snippet: desc, siteName: cleanSite))
            }
        }
        currentTag = ""
    }
}

enum CustomSearchService {
    static func searchWeb(query: String, config: SearchServiceConfig) async throws -> [WebSearchResult] {
        guard config.provider == .custom,
              var components = URLComponents(string: config.endpoint.trimmingCharacters(in: .whitespacesAndNewlines)) else {
            throw APIClientError(message: "未配置有效的自定义搜索端点。")
        }
        var items = components.queryItems ?? []
        items.append(URLQueryItem(name: "q", value: query))
        components.queryItems = items
        guard let url = components.url else {
            throw APIClientError(message: "搜索 URL 格式无效。")
        }

        var req = URLRequest(url: url, timeoutInterval: 20)
        req.httpMethod = "GET"
        let key = config.apiKey.trimmingCharacters(in: .whitespacesAndNewlines)
        if !key.isEmpty {
            req.setValue("Bearer \(key)", forHTTPHeaderField: "Authorization")
        }
        let (data, resp) = try await URLSession.shared.data(for: req)
        guard let http = resp as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
            throw APIClientError(message: "搜索服务请求失败。")
        }
        guard let json = try? JSONSerialization.jsonObject(with: data) else {
            throw APIClientError(message: "搜索服务返回格式无效。")
        }
        let rawList: [[String: Any]]
        if let arr = json as? [[String: Any]] {
            rawList = arr
        } else if let dict = json as? [String: Any], let res = dict["results"] as? [[String: Any]] {
            rawList = res
        } else {
            throw APIClientError(message: "搜索结果格式无效。")
        }
        return rawList.compactMap { item in
            guard let urlStr = item["url"] as? String, !urlStr.isEmpty else { return nil }
            let title = (item["title"] as? String) ?? URL(string: urlStr)?.host ?? urlStr
            let snippet = (item["snippet"] as? String) ?? (item["description"] as? String) ?? ""
            let siteName = (item["site_name"] as? String) ?? (item["siteName"] as? String)
            let publishedAt = (item["published_at"] as? String) ?? (item["page_age"] as? String)
            return WebSearchResult(title: title, url: urlStr, snippet: snippet, siteName: siteName, publishedAt: publishedAt)
        }
    }

    static func formatSearchContext(_ results: [WebSearchResult]) -> String {
        guard !results.isEmpty else { return "" }
        let items = results.enumerated().map { idx, res in
            "[\(idx + 1)] \(res.title)\n\(res.url)\n\(res.snippet)"
        }
        return "\n\n[联网搜索结果：以下为搜索服务返回的原始结果，引用请标注编号与 URL]\n" + items.joined(separator: "\n\n")
    }

    static func readWebPage(urlString: String) async throws -> (title: String, text: String) {
        guard let url = URL(string: urlString) else {
            throw APIClientError(message: "链接地址无效。")
        }
        var req = URLRequest(url: url, timeoutInterval: 20)
        req.httpMethod = "GET"
        let (data, resp) = try await URLSession.shared.data(for: req)
        guard let http = resp as? HTTPURLResponse, (200..<300).contains(http.statusCode),
              let html = String(data: data, encoding: .utf8) ?? String(data: data, encoding: .ascii) else {
            throw APIClientError(message: "无法读取网页内容。")
        }
        var title = url.host ?? ""
        if let range = html.range(of: #"(?is)<title[^>]*>(.*?)</title>"#, options: .regularExpression) {
            title = String(html[range])
                .replacingOccurrences(of: #"(?is)<[^>]+>"#, with: "", options: .regularExpression)
                .trimmingCharacters(in: .whitespacesAndNewlines)
        }
        let cleaned = html
            .replacingOccurrences(of: #"(?is)<script[\s\S]*?</script>"#, with: " ", options: .regularExpression)
            .replacingOccurrences(of: #"(?is)<style[\s\S]*?</style>"#, with: " ", options: .regularExpression)
            .replacingOccurrences(of: #"<[^>]+>"#, with: " ", options: .regularExpression)
            .replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression)
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return (title, String(cleaned.prefix(3500)))
    }
}

// MARK: - 4. PBKDF2-SHA256 + AES-256-GCM ("SOL1") 加密与 WebDAV 同步

enum EncryptedSyncService {
    private static let magic: [UInt8] = [0x53, 0x4F, 0x4C, 0x31, 0x01] // "SOL1" v1
    private static let saltLen = 16
    private static let ivLen = 12
    private static let iterations: UInt32 = 120_000

    private static func deriveKey(passphrase: String, salt: Data) throws -> SymmetricKey {
        let passData = Data(passphrase.utf8)
        var derived = Data(count: 32)
        let status = derived.withUnsafeMutableBytes { derivedRaw in
            salt.withUnsafeBytes { saltRaw in
                passData.withUnsafeBytes { passRaw in
                    let pPtr = passRaw.bindMemory(to: Int8.self).baseAddress
                    let sPtr = saltRaw.bindMemory(to: UInt8.self).baseAddress
                    let dPtr = derivedRaw.bindMemory(to: UInt8.self).baseAddress
                    return CCKeyDerivationPBKDF(
                        CCPBKDFAlgorithm(kCCPBKDF2),
                        pPtr,
                        passData.count,
                        sPtr,
                        salt.count,
                        CCPseudoRandomAlgorithm(kCCPRFHmacAlgSHA256),
                        iterations,
                        dPtr,
                        32
                    )
                }
            }
        }
        guard status == kCCSuccess else {
            throw APIClientError(message: "密钥派生失败（\(status)）。")
        }
        return SymmetricKey(data: derived)
    }

    private static func randomBytes(count: Int) -> Data {
        var bytes = [UInt8](repeating: 0, count: count)
        _ = SecRandomCopyBytes(kSecRandomDefault, count, &bytes)
        return Data(bytes)
    }

    static func encrypt(plain: Data, passphrase: String) throws -> Data {
        guard !passphrase.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            throw APIClientError(message: "请先填写加密口令。")
        }
        let salt = randomBytes(count: saltLen)
        let iv = randomBytes(count: ivLen)
        let key = try deriveKey(passphrase: passphrase, salt: salt)
        let nonce = try AES.GCM.Nonce(data: iv)
        let sealed = try AES.GCM.seal(plain, using: key, nonce: nonce)

        var out = Data(magic)
        out.append(salt)
        out.append(iv)
        out.append(sealed.ciphertext)
        out.append(sealed.tag)
        return out
    }

    static func decrypt(encoded: Data, passphrase: String) throws -> Data {
        guard !passphrase.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            throw APIClientError(message: "请先填写解密口令。")
        }
        let headerLen = magic.count + saltLen + ivLen
        guard encoded.count > headerLen + 16 else {
            throw APIClientError(message: "加密快照格式无效。")
        }
        guard Array(encoded.prefix(magic.count)) == magic else {
            throw APIClientError(message: "无法识别的加密文件头。")
        }
        let salt = encoded.subdata(in: magic.count..<(magic.count + saltLen))
        let iv = encoded.subdata(in: (magic.count + saltLen)..<headerLen)
        let cipherStart = headerLen
        let tagStart = encoded.count - 16
        let ciphertext = encoded.subdata(in: cipherStart..<tagStart)
        let tag = encoded.subdata(in: tagStart..<encoded.count)

        let key = try deriveKey(passphrase: passphrase, salt: salt)
        let box = try AES.GCM.SealedBox(nonce: AES.GCM.Nonce(data: iv), ciphertext: ciphertext, tag: tag)
        do {
            return try AES.GCM.open(box, using: key)
        } catch {
            throw APIClientError(message: "解密失败，请确认加密口令是否正确。")
        }
    }

    private static func snapshotURL(config: WebDavSyncConfig) -> URL? {
        var base = config.endpoint.trimmingCharacters(in: .whitespacesAndNewlines)
        while base.hasSuffix("/") { base.removeLast() }
        var file = config.filename.trimmingCharacters(in: .whitespacesAndNewlines)
        while file.hasPrefix("/") { file.removeFirst() }
        if file.isEmpty { file = "sola-backup.enc" }
        return URL(string: "\(base)/\(file)")
    }

    private static func authHeader(config: WebDavSyncConfig) -> String? {
        guard !config.username.isEmpty || !config.password.isEmpty else { return nil }
        let raw = "\(config.username):\(config.password)"
        return "Basic \(Data(raw.utf8).base64EncodedString())"
    }

    static func testWebDav(config: WebDavSyncConfig) async throws {
        var base = config.endpoint.trimmingCharacters(in: .whitespacesAndNewlines)
        while base.hasSuffix("/") { base.removeLast() }
        guard let url = URL(string: base) else {
            throw APIClientError(message: "WebDAV 地址无效。")
        }
        var req = URLRequest(url: url, timeoutInterval: 15)
        req.httpMethod = "OPTIONS"
        if let auth = authHeader(config: config) { req.setValue(auth, forHTTPHeaderField: "Authorization") }
        let (_, resp) = try await URLSession.shared.data(for: req)
        guard let http = resp as? HTTPURLResponse,
              (200..<300).contains(http.statusCode) || http.statusCode == 405 else {
            throw APIClientError(message: "WebDAV 连接失败。")
        }
    }

    static func uploadWebDav(config: WebDavSyncConfig, payload: Data) async throws {
        guard let url = snapshotURL(config: config) else {
            throw APIClientError(message: "WebDAV 地址无效。")
        }
        var req = URLRequest(url: url, timeoutInterval: 30)
        req.httpMethod = "PUT"
        req.setValue("application/octet-stream", forHTTPHeaderField: "Content-Type")
        if let auth = authHeader(config: config) { req.setValue(auth, forHTTPHeaderField: "Authorization") }
        req.httpBody = payload
        let (_, resp) = try await URLSession.shared.data(for: req)
        guard let http = resp as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
            throw APIClientError(message: "WebDAV 上传失败。")
        }
    }

    static func downloadWebDav(config: WebDavSyncConfig) async throws -> Data {
        guard let url = snapshotURL(config: config) else {
            throw APIClientError(message: "WebDAV 地址无效。")
        }
        var req = URLRequest(url: url, timeoutInterval: 30)
        req.httpMethod = "GET"
        if let auth = authHeader(config: config) { req.setValue(auth, forHTTPHeaderField: "Authorization") }
        let (data, resp) = try await URLSession.shared.data(for: req)
        guard let http = resp as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
            throw APIClientError(message: "WebDAV 下载失败。")
        }
        return data
    }
}

// MARK: - 5. HTTP MCP JSON-RPC 2.0 远程工具客户端

struct McpToolInfo: Identifiable, Equatable {
    var id: String { name }
    let name: String
    let description: String?
}

enum McpClient {
    static func listTools(config: McpServiceConfig) async throws -> [McpToolInfo] {
        let result = try await callRpc(config: config, method: "tools/list", params: [:])
        guard let dict = result as? [String: Any], let tools = dict["tools"] as? [[String: Any]] else {
            return []
        }
        return tools.compactMap { item in
            guard let name = (item["name"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines),
                  !name.isEmpty else { return nil }
            return McpToolInfo(name: name, description: item["description"] as? String)
        }
    }

    static func callTool(config: McpServiceConfig, name: String, arguments: [String: Any]) async throws -> String {
        let result = try await callRpc(config: config, method: "tools/call", params: ["name": name, "arguments": arguments])
        if let str = result as? String { return str }
        if let dict = result as? [String: Any], let content = dict["content"] as? [[String: Any]] {
            let texts = content.compactMap { $0["text"] as? String }.filter { !$0.isEmpty }
            if !texts.isEmpty { return texts.joined(separator: "\n") }
        }
        if let obj = result, JSONSerialization.isValidJSONObject(obj),
           let data = try? JSONSerialization.data(withJSONObject: obj),
           let str = String(data: data, encoding: .utf8) {
            return str
        }
        return ""
    }

    private static func callRpc(config: McpServiceConfig, method: String, params: [String: Any]) async throws -> Any? {
        guard let url = URL(string: config.endpoint.trimmingCharacters(in: .whitespacesAndNewlines)) else {
            throw APIClientError(message: "MCP 接口地址无效。")
        }
        var req = URLRequest(url: url, timeoutInterval: 25)
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        let key = config.apiKey.trimmingCharacters(in: .whitespacesAndNewlines)
        if !key.isEmpty {
            req.setValue("Bearer \(key)", forHTTPHeaderField: "Authorization")
        }
        let body: [String: Any] = [
            "jsonrpc": "2.0",
            "id": Int.random(in: 1...999_999),
            "method": method,
            "params": params,
        ]
        req.httpBody = try JSONSerialization.data(withJSONObject: body)
        let (data, resp) = try await URLSession.shared.data(for: req)
        guard let http = resp as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
            throw APIClientError(message: "MCP 请求失败。")
        }
        guard let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw APIClientError(message: "MCP 返回格式无效。")
        }
        if let err = json["error"] as? [String: Any], let msg = err["message"] as? String {
            throw APIClientError(message: msg)
        }
        return json["result"]
    }
}
