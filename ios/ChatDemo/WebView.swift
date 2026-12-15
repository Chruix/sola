import Foundation
import PhotosUI
import Security
import SwiftUI
import UniformTypeIdentifiers
import WebKit

struct WebView: UIViewRepresentable {
    let model: NativeBridgeModel

    func makeCoordinator() -> Coordinator {
        let coordinator = Coordinator()
        coordinator.model = model
        return coordinator
    }

    func makeUIView(context: Context) -> WKWebView {
        let configuration = WKWebViewConfiguration()
        configuration.defaultWebpagePreferences.allowsContentJavaScript = true
        configuration.allowsInlineMediaPlayback = true
        configuration.mediaTypesRequiringUserActionForPlayback = []

        let schemeHandler = LocalSchemeHandler()
        configuration.setURLSchemeHandler(schemeHandler, forURLScheme: LocalSchemeHandler.scheme)

        let contentController = WKUserContentController()
        contentController.addUserScript(
            WKUserScript(
                source: Self.bridgeScript,
                injectionTime: .atDocumentStart,
                forMainFrameOnly: true
            )
        )
        contentController.add(context.coordinator, name: "appBridge")
        if ProcessInfo.processInfo.arguments.contains("--uitest-seed") {
            let seed = "try{var c=[{id:'uitest',name:'DeepSeek',protocol:'deepseek',origin:'https://api.deepseek.com',apiKey:'sk-uitest',models:['deepseek-flash'],model:'deepseek-flash'}];localStorage.setItem('chat-demo:api-configs',JSON.stringify(c));localStorage.setItem('chat-demo:active-api-id','uitest');localStorage.setItem('chat-demo:locale','zh-CN')}catch(e){}"
            contentController.addUserScript(WKUserScript(source: seed, injectionTime: .atDocumentStart, forMainFrameOnly: true))
        }
        configuration.userContentController = contentController

        let webView = WKWebView(frame: .zero, configuration: configuration)
        webView.navigationDelegate = context.coordinator
        webView.uiDelegate = context.coordinator
        webView.scrollView.contentInsetAdjustmentBehavior = .never
        webView.scrollView.keyboardDismissMode = .interactive
        webView.allowsBackForwardNavigationGestures = false
        webView.isOpaque = false
        webView.backgroundColor = .clear
        webView.scrollView.backgroundColor = .clear
        if #available(iOS 16.4, *) {
            webView.isInspectable = true
        }

        context.coordinator.webView = webView
        context.coordinator.model?.webView = webView
        context.coordinator.schemeHandler = schemeHandler
        webView.load(URLRequest(url: LocalSchemeHandler.indexURL))
        return webView
    }

    func updateUIView(_ uiView: WKWebView, context: Context) {
        context.coordinator.model = model
        model.webView = uiView
    }

    /// 拦截网页里 `<a download>` 指向的 blob 下载，交给原生分享面板保存。
    private static let bridgeScript = """
    (function () {
      try { document.documentElement.dataset.nativeShell = 'ios'; window.__chatDemoNativeShell = true } catch (e) {}
      // 原生安全存储：window.prompt 由 Coordinator 的 WKUIDelegate 拦截，读写 iOS Keychain。
      window.__chatDemoSecureStorage = {
        get: function (key) { try { var v = window.prompt('chatdemo.secure.get:' + key); return v === null ? '' : v; } catch (e) { return ''; } },
        set: function (key, value) { try { window.prompt('chatdemo.secure.set:' + key, value); } catch (e) {} }
      };
      function blobToBase64(blob) {
        return new Promise(function (resolve, reject) {
          var reader = new FileReader();
          reader.onload = function () {
            var result = String(reader.result || '');
            var comma = result.indexOf(',');
            resolve(comma >= 0 ? result.slice(comma + 1) : '');
          };
          reader.onerror = reject;
          reader.readAsDataURL(blob);
        });
      }

      function handleBlobDownload(href, filename) {
        fetch(href)
          .then(function (response) { return response.blob(); })
          .then(function (blob) {
            return blobToBase64(blob).then(function (base64) {
              window.webkit.messageHandlers.appBridge.postMessage({
                type: 'download',
                filename: filename || 'download',
                base64: base64
              });
            });
          })
          .catch(function () {});
      }

      // 聊天记录导出用的是未挂载到 DOM 的 <a download>，事件不会冒泡到 document，
      // 因此同时拦截 HTMLAnchorElement.prototype.click。
      var nativeClick = HTMLAnchorElement.prototype.click;
      HTMLAnchorElement.prototype.click = function () {
        var href = this.href || '';
        if (this.download && href.indexOf('blob:') === 0) {
          handleBlobDownload(href, this.download);
          return;
        }
        return nativeClick.apply(this, arguments);
      };

      document.addEventListener('click', function (event) {
        var target = event.target;
        if (!(target instanceof Element)) return;
        var anchor = target.closest('a[download]');
        if (!anchor) return;
        var href = anchor.href || '';
        if (href.indexOf('blob:') !== 0) return;
        event.preventDefault();
        event.stopPropagation();
        handleBlobDownload(href, anchor.download);
      }, true);
    })();
    """
}

final class Coordinator: NSObject,
    WKNavigationDelegate,
    WKUIDelegate,
    WKScriptMessageHandler,
    WKDownloadDelegate,
    PHPickerViewControllerDelegate,
    UIDocumentPickerDelegate {
    weak var webView: WKWebView?
    weak var model: NativeBridgeModel?
    var schemeHandler: LocalSchemeHandler?

    private var openPanelCompletion: (([URL]?) -> Void)?
    private var allowsMultipleSelection = false
    private var downloadDestination: URL?

    // MARK: - WKNavigationDelegate

    func webView(
        _ webView: WKWebView,
        decidePolicyFor navigationAction: WKNavigationAction,
        decisionHandler: @escaping (WKNavigationActionPolicy) -> Void
    ) {
        guard let url = navigationAction.request.url else {
            decisionHandler(.cancel)
            return
        }

        if url.scheme == LocalSchemeHandler.scheme {
            decisionHandler(.allow)
            return
        }

        if ["mailto", "tel", "sms"].contains(url.scheme ?? "") {
            UIApplication.shared.open(url)
            decisionHandler(.cancel)
            return
        }

        if url.scheme == "http" || url.scheme == "https" {
            if navigationAction.targetFrame == nil || navigationAction.navigationType == .linkActivated {
                UIApplication.shared.open(url)
                decisionHandler(.cancel)
                return
            }
            if navigationAction.shouldPerformDownload {
                decisionHandler(.download)
                return
            }
            decisionHandler(.allow)
            return
        }

        if url.scheme == "blob" || url.scheme == "data" {
            decisionHandler(.allow)
            return
        }

        decisionHandler(.cancel)
    }

    func webView(
        _ webView: WKWebView,
        decidePolicyFor navigationResponse: WKNavigationResponse,
        decisionHandler: @escaping (WKNavigationResponsePolicy) -> Void
    ) {
        if navigationResponse.canShowMIMEType {
            decisionHandler(.allow)
        } else {
            decisionHandler(.download)
        }
    }

    func webView(
        _ webView: WKWebView,
        navigationAction: WKNavigationAction,
        didBecome download: WKDownload
    ) {
        download.delegate = self
    }

    func webView(
        _ webView: WKWebView,
        navigationResponse: WKNavigationResponse,
        didBecome download: WKDownload
    ) {
        download.delegate = self
    }

    // MARK: - WKDownloadDelegate

    func download(
        _ download: WKDownload,
        decideDestinationUsing response: URLResponse,
        suggestedFilename: String,
        completionHandler: @escaping (URL?) -> Void
    ) {
        let name = suggestedFilename.isEmpty ? "download" : suggestedFilename
        guard let destination = temporaryDownloadURL(filename: name) else {
            completionHandler(nil)
            return
        }
        downloadDestination = destination
        completionHandler(destination)
    }

    func downloadDidFinish(_ download: WKDownload) {
        if let destination = downloadDestination {
            presentShareSheet(for: [destination])
        }
        downloadDestination = nil
    }

    func download(_ download: WKDownload, didFailWithError error: Error, resumeData: Data?) {
        downloadDestination = nil
    }

    // MARK: - WKUIDelegate

    @available(iOS 18.4, *)
    func webView(
        _ webView: WKWebView,
        runOpenPanelWith parameters: WKOpenPanelParameters,
        initiatedByFrame frame: WKFrameInfo,
        completionHandler: @escaping ([URL]?) -> Void
    ) {
        openPanelCompletion = completionHandler
        allowsMultipleSelection = parameters.allowsMultipleSelection

        guard let presenter = topViewController() else {
            finishOpenPanel(nil)
            return
        }

        let sheet = UIAlertController(title: "添加附件", message: nil, preferredStyle: .actionSheet)
        sheet.addAction(UIAlertAction(title: "照片或视频", style: .default) { [weak self, weak presenter] _ in
            guard let self = self, let presenter = presenter else { return }
            self.presentPhotoPicker(from: presenter)
        })
        sheet.addAction(UIAlertAction(title: "选择文件", style: .default) { [weak self, weak presenter] _ in
            guard let self = self, let presenter = presenter else { return }
            self.presentDocumentPicker(from: presenter)
        })
        sheet.addAction(UIAlertAction(title: "取消", style: .cancel) { [weak self] _ in
            self?.finishOpenPanel(nil)
        })

        if let popover = sheet.popoverPresentationController {
            popover.sourceView = presenter.view
            popover.sourceRect = CGRect(
                x: presenter.view.bounds.midX,
                y: presenter.view.bounds.midY,
                width: 0,
                height: 0
            )
            popover.permittedArrowDirections = []
        }

        presenter.present(sheet, animated: true)
    }

    func webView(
        _ webView: WKWebView,
        createWebViewWith configuration: WKWebViewConfiguration,
        for navigationAction: WKNavigationAction,
        windowFeatures: WKWindowFeatures
    ) -> WKWebView? {
        if let url = navigationAction.request.url {
            UIApplication.shared.open(url)
        }
        return nil
    }

    // MARK: - Secure storage prompt bridge

    func webView(
        _ webView: WKWebView,
        runJavaScriptTextInputPanelWithPrompt prompt: String,
        defaultText: String?,
        in frame: WKFrameInfo,
        completionHandler: @escaping (String?) -> Void
    ) {
        let getPrefix = "chatdemo.secure.get:"
        let setPrefix = "chatdemo.secure.set:"
        if prompt.hasPrefix(getPrefix) {
            completionHandler(SecureKeychain.get(String(prompt.dropFirst(getPrefix.count))))
            return
        }
        if prompt.hasPrefix(setPrefix) {
            SecureKeychain.set(String(prompt.dropFirst(setPrefix.count)), defaultText ?? "")
            completionHandler("")
            return
        }
        completionHandler(defaultText)
    }

    // MARK: - WKScriptMessageHandler

    func userContentController(
        _ userContentController: WKUserContentController,
        didReceive message: WKScriptMessage
    ) {
        guard message.name == "appBridge",
              let body = message.body as? [String: Any],
              let type = body["type"] as? String else {
            return
        }

        switch type {
        case "nativeState":
            DispatchQueue.main.async { [weak self] in
                guard let model = self?.model else { return }
                model.nativeReady = true
                model.autoRead = body["autoRead"] as? Bool ?? false
                model.sidebarOpen = body["sidebarOpen"] as? Bool ?? false
                model.title = body["title"] as? String ?? ""
                model.topBarVisible = body["topBarVisible"] as? Bool ?? true
            }
        case "theme":
            if let theme = body["theme"] as? String {
                let style: UIUserInterfaceStyle = theme == "dark" ? .dark : .light
                webView?.overrideUserInterfaceStyle = style
                webView?.window?.overrideUserInterfaceStyle = style
            }
        case "download":
            guard let filename = body["filename"] as? String,
                  let base64 = body["base64"] as? String,
                  let data = Data(base64Encoded: base64) else {
                return
            }
            let safeName = filename
                .replacingOccurrences(of: "/", with: "-")
                .replacingOccurrences(of: "\\", with: "-")
            guard let destination = temporaryDownloadURL(filename: safeName) else {
                return
            }
            do {
                try data.write(to: destination, options: .atomic)
                presentShareSheet(for: [destination])
            } catch {
                // 写入失败时保持静默，网页端已经完成自己的导出流程。
            }
        default:
            break
        }
    }

    // MARK: - PHPickerViewControllerDelegate

    func picker(_ picker: PHPickerViewController, didFinishPicking results: [PHPickerResult]) {
        picker.dismiss(animated: true)

        guard !results.isEmpty else {
            finishOpenPanel(nil)
            return
        }

        let group = DispatchGroup()
        let lock = NSLock()
        var urls: [URL] = []

        for result in results {
            group.enter()
            loadFile(from: result.itemProvider) { url in
                if let url = url {
                    lock.lock()
                    urls.append(url)
                    lock.unlock()
                }
                group.leave()
            }
        }

        group.notify(queue: .main) { [weak self] in
            self?.finishOpenPanel(urls.isEmpty ? nil : urls)
        }
    }

    // MARK: - UIDocumentPickerDelegate

    func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) {
        let copies = urls.compactMap { url -> URL? in
            let accessed = url.startAccessingSecurityScopedResource()
            defer {
                if accessed {
                    url.stopAccessingSecurityScopedResource()
                }
            }
            let destination = FileManager.default.temporaryDirectory
                .appendingPathComponent(UUID().uuidString + "-" + url.lastPathComponent)
            do {
                try FileManager.default.copyItem(at: url, to: destination)
                return destination
            } catch {
                return nil
            }
        }
        finishOpenPanel(copies.isEmpty ? nil : copies)
    }

    func documentPickerWasCancelled(_ controller: UIDocumentPickerViewController) {
        finishOpenPanel(nil)
    }

    // MARK: - Helpers

    private func presentPhotoPicker(from presenter: UIViewController) {
        var configuration = PHPickerConfiguration()
        configuration.filter = .any(of: [.images, .videos])
        configuration.selectionLimit = allowsMultipleSelection ? 0 : 1
        configuration.preferredAssetRepresentationMode = .current

        let picker = PHPickerViewController(configuration: configuration)
        picker.delegate = self
        presenter.present(picker, animated: true)
    }

    private func presentDocumentPicker(from presenter: UIViewController) {
        let picker = UIDocumentPickerViewController(forOpeningContentTypes: [UTType.item], asCopy: false)
        picker.allowsMultipleSelection = allowsMultipleSelection
        picker.delegate = self
        presenter.present(picker, animated: true)
    }

    private func loadFile(from provider: NSItemProvider, completion: @escaping (URL?) -> Void) {
        let identifiers = provider.registeredTypeIdentifiers
        let preferred = identifiers.first(where: { identifier in
            guard let type = UTType(identifier) else { return false }
            return type.conforms(to: .image) || type.conforms(to: .movie)
        })
        guard let typeIdentifier = preferred ?? identifiers.first else {
            completion(nil)
            return
        }

        provider.loadFileRepresentation(forTypeIdentifier: typeIdentifier) { url, _ in
            guard let url = url else {
                completion(nil)
                return
            }
            let destination = FileManager.default.temporaryDirectory
                .appendingPathComponent(UUID().uuidString + "-" + url.lastPathComponent)
            do {
                try FileManager.default.copyItem(at: url, to: destination)
                completion(destination)
            } catch {
                completion(nil)
            }
        }
    }

    private func finishOpenPanel(_ urls: [URL]?) {
        let completion = openPanelCompletion
        openPanelCompletion = nil
        completion?(urls)
    }

    /// 每次导出使用独立临时目录，但保留原始文件名，避免系统分享面板显示 UUID 前缀。
    private func temporaryDownloadURL(filename: String) -> URL? {
        let trimmed = filename.trimmingCharacters(in: .whitespacesAndNewlines)
        let name = trimmed.isEmpty || trimmed == "." || trimmed == ".." ? "download" : trimmed
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString, isDirectory: true)
        do {
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            return directory.appendingPathComponent(name)
        } catch {
            return nil
        }
    }

    private func presentShareSheet(for urls: [URL]) {
        guard let presenter = topViewController() else { return }
        let controller = UIActivityViewController(activityItems: urls, applicationActivities: nil)
        if let popover = controller.popoverPresentationController {
            popover.sourceView = presenter.view
            popover.sourceRect = CGRect(
                x: presenter.view.bounds.midX,
                y: presenter.view.bounds.midY,
                width: 0,
                height: 0
            )
            popover.permittedArrowDirections = []
        }
        presenter.present(controller, animated: true)
    }

    private func topViewController() -> UIViewController? {
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        let window = scenes.flatMap { $0.windows }.first(where: { $0.isKeyWindow })
            ?? scenes.first?.windows.first
        var top = window?.rootViewController
        while let presented = top?.presentedViewController {
            top = presented
        }
        return top
    }
}

/// 只在本机 Keychain 中保存 API Key（kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly，不进入 iCloud 备份）。
private enum SecureKeychain {
    private static let service = "com.chruix.chatdemo.secure"

    static func get(_ account: String) -> String? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne,
        ]
        var item: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &item)
        guard status == errSecSuccess, let data = item as? Data else { return nil }
        return String(data: data, encoding: .utf8)
    }

    static func set(_ account: String, _ value: String) {
        let base: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
        ]
        SecItemDelete(base as CFDictionary)
        if value.isEmpty { return }
        var add = base
        add[kSecValueData as String] = Data(value.utf8)
        add[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        SecItemAdd(add as CFDictionary, nil)
    }
}
