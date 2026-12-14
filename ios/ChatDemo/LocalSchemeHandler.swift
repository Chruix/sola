import Foundation
import UniformTypeIdentifiers
import WebKit

/// 为 WKWebView 提供 `app://localhost/...` 的本地资源访问。
///
/// 相比 `file://`，自定义 scheme 有稳定的 origin，localStorage / IndexedDB
/// 和 fetch 的行为都更接近普通网页，也方便通过 CORS 访问用户配置的 API 服务。
final class LocalSchemeHandler: NSObject, WKURLSchemeHandler {
    static let scheme = "app"
    static let indexURL = URL(string: "\(scheme)://localhost/index.html")!

    private let root: URL

    override init() {
        let resourceRoot = Bundle.main.resourceURL ?? Bundle.main.bundleURL
        root = resourceRoot.appendingPathComponent("www", isDirectory: true)
        super.init()
    }

    func webView(_ webView: WKWebView, start urlSchemeTask: WKURLSchemeTask) {
        guard let url = urlSchemeTask.request.url else {
            urlSchemeTask.didFailWithError(Self.notFoundError)
            return
        }

        var path = url.path
        if path.isEmpty || path == "/" {
            path = "/index.html"
        }

        guard let decodedPath = path.removingPercentEncoding else {
            urlSchemeTask.didFailWithError(Self.notFoundError)
            return
        }

        let relativePath = String(decodedPath.drop(while: { $0 == "/" }))
        let fileURL = root.appendingPathComponent(relativePath).standardizedFileURL
        let rootPath = root.standardizedFileURL.path

        guard fileURL.path == rootPath || fileURL.path.hasPrefix(rootPath + "/"),
              let data = try? Data(contentsOf: fileURL) else {
            urlSchemeTask.didFailWithError(Self.notFoundError)
            return
        }

        let response = HTTPURLResponse(
            url: url,
            statusCode: 200,
            httpVersion: "HTTP/1.1",
            headerFields: [
                "Content-Type": Self.mimeType(for: fileURL.pathExtension),
                "Content-Length": String(data.count),
                "Cache-Control": "no-cache",
                "Access-Control-Allow-Origin": "*",
            ]
        )!

        urlSchemeTask.didReceive(response)
        urlSchemeTask.didReceive(data)
        urlSchemeTask.didFinish()
    }

    func webView(_ webView: WKWebView, stop urlSchemeTask: WKURLSchemeTask) {}

    private static let notFoundError = NSError(
        domain: "ChatDemo.LocalSchemeHandler",
        code: 404,
        userInfo: [NSLocalizedDescriptionKey: "File not found"]
    )

    private static func mimeType(for pathExtension: String) -> String {
        switch pathExtension.lowercased() {
        case "html", "htm":
            return "text/html; charset=utf-8"
        case "js", "mjs":
            return "text/javascript; charset=utf-8"
        case "css":
            return "text/css; charset=utf-8"
        case "json", "map":
            return "application/json; charset=utf-8"
        case "svg":
            return "image/svg+xml"
        case "png":
            return "image/png"
        case "jpg", "jpeg":
            return "image/jpeg"
        case "gif":
            return "image/gif"
        case "webp":
            return "image/webp"
        case "ico":
            return "image/x-icon"
        case "woff":
            return "font/woff"
        case "woff2":
            return "font/woff2"
        case "ttf":
            return "font/ttf"
        case "otf":
            return "font/otf"
        case "wasm":
            return "application/wasm"
        case "txt":
            return "text/plain; charset=utf-8"
        default:
            return UTType(filenameExtension: pathExtension)?.preferredMIMEType
                ?? "application/octet-stream"
        }
    }
}
