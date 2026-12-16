import AVFoundation
import Foundation
import ObjectiveC.runtime
import PhotosUI
import Security
import Speech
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
        disableWKWebViewInputAccessoryBar(webView)
        if #available(iOS 16.4, *) {
            webView.isInspectable = true
        }

        context.coordinator.webView = webView
        context.coordinator.model?.webView = webView
        context.coordinator.schemeHandler = schemeHandler
        webView.load(URLRequest(url: LocalSchemeHandler.indexURL))
        disableWKWebViewInputAccessoryBar(webView)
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
      // 原生安全存储：window.prompt 由 Coordinator 的 WKUIDelegate 拦截，读写 iOS Keychain（失败时原生侧落本地隔离保护文件，并返回 ok/err）。
      window.__chatDemoSecureStorage = {
        get: function (key) { try { var v = window.prompt('chatdemo.secure.get:' + key); return v === null ? '' : v; } catch (e) { return ''; } },
        set: function (key, value) { try { return window.prompt('chatdemo.secure.set:' + key, value) === 'ok'; } catch (e) { return false; } }
      };
      // 原生系统语音识别（iOS SFSpeechRecognizer）
      window.__chatDemoNativeSpeech = {
        start: function (locale) { window.webkit.messageHandlers.appBridge.postMessage({ type: 'speechStart', locale: locale || 'zh-CN' }); },
        stop: function () { window.webkit.messageHandlers.appBridge.postMessage({ type: 'speechStop' }); },
        cancel: function () { window.webkit.messageHandlers.appBridge.postMessage({ type: 'speechCancel' }); }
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
    private lazy var speechManager = NativeSpeechManager { [weak self] payload in
        self?.emitSpeechEvent(payload)
    }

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
            let ok = SecureKeychain.set(String(prompt.dropFirst(setPrefix.count)), defaultText ?? "")
            completionHandler(ok ? "ok" : "err")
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
                let wasReady = model.nativeReady
                model.nativeReady = true
                model.autoRead = body["autoRead"] as? Bool ?? false
                model.sidebarOpen = body["sidebarOpen"] as? Bool ?? false
                model.title = body["title"] as? String ?? ""
                model.topBarVisible = body["topBarVisible"] as? Bool ?? true
                model.isEmpty = body["isEmpty"] as? Bool ?? true
                model.voiceMode = body["voiceMode"] as? Bool ?? false
                model.ephemeralMode = body["ephemeralMode"] as? Bool ?? false
                if !wasReady {
                    model.flushPendingCalls()
                }
            }
        case "drawerDrag":
            let dragging = body["dragging"] as? Bool ?? false
            DispatchQueue.main.async { [weak self] in
                self?.model?.drawerDragging = dragging
            }
        case "haptic":
            let style = body["style"] as? String ?? "light"
            DispatchQueue.main.async {
                switch style {
                case "selection":
                    UISelectionFeedbackGenerator().selectionChanged()
                case "success":
                    UINotificationFeedbackGenerator().notificationOccurred(.success)
                case "medium":
                    UIImpactFeedbackGenerator(style: .medium).impactOccurred()
                default:
                    UIImpactFeedbackGenerator(style: .light).impactOccurred()
                }
            }
        case "biometricLock":
            let enabled = body["enabled"] as? Bool ?? false
            UserDefaults.standard.set(enabled, forKey: "sola.biometricLock")
            DispatchQueue.main.async { [weak self] in
                self?.model?.biometricLockEnabled = enabled
            }
        case "speechStart":
            let locale = body["locale"] as? String ?? "zh-CN"
            speechManager.start(localeIdentifier: locale)
        case "speechStop":
            speechManager.stop()
        case "speechCancel":
            speechManager.cancel()
        case "theme":
            if let theme = body["theme"] as? String {
                let style: UIUserInterfaceStyle = theme == "dark" ? .dark : .light
                webView?.overrideUserInterfaceStyle = style
                webView?.window?.overrideUserInterfaceStyle = style
            }
        case "saveSnapshot":
            guard let base64 = body["base64"] as? String,
                  let data = Data(base64Encoded: base64),
                  let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first else {
                return
            }
            let rawName = (body["filename"] as? String ?? "sola-backup.enc")
                .replacingOccurrences(of: "/", with: "-")
                .replacingOccurrences(of: "\\", with: "-")
            let dest = docs.appendingPathComponent(rawName.isEmpty ? "sola-backup.enc" : rawName)
            try? data.write(to: dest, options: .atomic)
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

    private func emitSpeechEvent(_ payload: [String: Any]) {
        guard let data = try? JSONSerialization.data(withJSONObject: payload),
              let json = String(data: data, encoding: .utf8) else {
            return
        }
        DispatchQueue.main.async { [weak self] in
            self?.webView?.evaluateJavaScript(
                "window.__chatDemoNativeSpeechCallback && window.__chatDemoNativeSpeechCallback(\(json))",
                completionHandler: nil
            )
        }
    }
}

/// 基于 iOS 系统 Speech 框架的本地实时语音转写，不依赖第三方语音 Key。
private final class NativeSpeechManager {
    private let onEvent: ([String: Any]) -> Void
    private let audioEngine = AVAudioEngine()
    private var recognitionRequest: SFSpeechAudioBufferRecognitionRequest?
    private var recognitionTask: SFSpeechRecognitionTask?
    private var lastTranscript = ""
    private var stopping = false
    private var cancelled = false
    private var fallbackWorkItem: DispatchWorkItem?

    init(onEvent: @escaping ([String: Any]) -> Void) {
        self.onEvent = onEvent
    }

    deinit {
        tearDown()
    }

    func start(localeIdentifier: String) {
        cancel()
        cancelled = false
        stopping = false
        lastTranscript = ""

        requestPermissions { [weak self] granted in
            guard let self = self, !self.cancelled else { return }
            guard granted else {
                self.onEvent(["type": "error", "message": "Permission denied"])
                return
            }
            self.beginRecognition(localeIdentifier: localeIdentifier)
        }
    }

    func stop() {
        guard !cancelled && !stopping else { return }
        stopping = true
        stopAudioCapture()
        recognitionRequest?.endAudio()

        let workItem = DispatchWorkItem { [weak self] in
            guard let self = self, self.stopping, !self.cancelled else { return }
            let transcript = self.lastTranscript
            self.tearDown()
            self.onEvent(["type": "final", "text": transcript])
        }
        fallbackWorkItem = workItem
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5, execute: workItem)
    }

    func cancel() {
        cancelled = true
        stopping = false
        tearDown()
    }

    private func requestPermissions(_ completion: @escaping (Bool) -> Void) {
        SFSpeechRecognizer.requestAuthorization { speechStatus in
            guard speechStatus == .authorized else {
                DispatchQueue.main.async { completion(false) }
                return
            }
            if #available(iOS 17.0, *) {
                AVAudioApplication.requestRecordPermission { micGranted in
                    DispatchQueue.main.async { completion(micGranted) }
                }
            } else {
                AVAudioSession.sharedInstance().requestRecordPermission { micGranted in
                    DispatchQueue.main.async { completion(micGranted) }
                }
            }
        }
    }

    private func beginRecognition(localeIdentifier: String) {
        guard let recognizer = SFSpeechRecognizer(locale: Locale(identifier: localeIdentifier)) ?? SFSpeechRecognizer(),
              recognizer.isAvailable else {
            onEvent(["type": "error", "message": "Speech recognizer unavailable"])
            return
        }

        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.record, mode: .measurement, options: .duckOthers)
            try session.setActive(true, options: .notifyOthersOnDeactivation)

            let request = SFSpeechAudioBufferRecognitionRequest()
            request.shouldReportPartialResults = true
            recognitionRequest = request

            let inputNode = audioEngine.inputNode
            let format = inputNode.outputFormat(forBus: 0)
            inputNode.removeTap(onBus: 0)
            inputNode.installTap(onBus: 0, bufferSize: 1024, format: format) { [weak request] buffer, _ in
                request?.append(buffer)
            }

            audioEngine.prepare()
            try audioEngine.start()

            recognitionTask = recognizer.recognitionTask(with: request) { [weak self] result, error in
                guard let self = self, !self.cancelled else { return }
                if let result = result {
                    let text = result.bestTranscription.formattedString
                    self.lastTranscript = text
                    if result.isFinal {
                        self.tearDown()
                        self.onEvent(["type": "final", "text": text])
                        return
                    } else {
                        self.onEvent(["type": "partial", "text": text])
                    }
                }
                if let error = error {
                    let fallback = self.lastTranscript
                    let wasStopping = self.stopping
                    self.tearDown()
                    if wasStopping && !fallback.isEmpty {
                        self.onEvent(["type": "final", "text": fallback])
                    } else {
                        self.onEvent(["type": "error", "message": error.localizedDescription])
                    }
                }
            }
        } catch {
            tearDown()
            onEvent(["type": "error", "message": error.localizedDescription])
        }
    }

    private func stopAudioCapture() {
        if audioEngine.isRunning {
            audioEngine.stop()
        }
        audioEngine.inputNode.removeTap(onBus: 0)
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }

    private func tearDown() {
        fallbackWorkItem?.cancel()
        fallbackWorkItem = nil
        stopping = false
        stopAudioCapture()
        recognitionRequest?.endAudio()
        recognitionRequest = nil
        recognitionTask?.cancel()
        recognitionTask = nil
    }
}

/// 优先将 API Key 保存在本机 Keychain（不进入 iCloud 备份）；若重签名/无 Keychain 权限（如 -34018），
/// 自动回退到应用私有 Application Support 保护文件（同样禁用备份与设备级保护），确保密钥不会静默丢失。
private enum SecureKeychain {
    private static let service = "com.chruix.chatdemo.secure"
    private static let lock = NSLock()

    private static var fallbackFileURL: URL? {
        guard let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first else {
            return nil
        }
        return dir.appendingPathComponent("sola-secure-keys.plist")
    }

    private static func readFallback(_ account: String) -> String? {
        lock.lock()
        defer { lock.unlock() }
        guard let url = fallbackFileURL,
              let data = try? Data(contentsOf: url),
              let plist = try? PropertyListSerialization.propertyList(from: data, options: [], format: nil) as? [String: String] else {
            return nil
        }
        return plist[account]
    }

    @discardableResult
    private static func writeFallback(_ account: String, _ value: String?) -> Bool {
        lock.lock()
        defer { lock.unlock() }
        guard let url = fallbackFileURL else { return false }
        let dir = url.deletingLastPathComponent()
        do {
            try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
            var dict: [String: String] = [:]
            if let existing = try? Data(contentsOf: url),
               let plist = try? PropertyListSerialization.propertyList(from: existing, options: [], format: nil) as? [String: String] {
                dict = plist
            }
            if let value, !value.isEmpty {
                dict[account] = value
            } else {
                dict.removeValue(forKey: account)
            }
            let encoded = try PropertyListSerialization.data(fromPropertyList: dict, format: .binary, options: 0)
            try encoded.write(to: url, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
            var resourceValues = URLResourceValues()
            resourceValues.isExcludedFromBackup = true
            var mutableURL = url
            try? mutableURL.setResourceValues(resourceValues)
            return true
        } catch {
            return false
        }
    }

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
        if status == errSecSuccess, let data = item as? Data, let value = String(data: data, encoding: .utf8) {
            return value
        }
        return readFallback(account)
    }

    @discardableResult
    static func set(_ account: String, _ value: String) -> Bool {
        let base: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
        ]
        SecItemDelete(base as CFDictionary)
        if value.isEmpty {
            _ = writeFallback(account, nil)
            return true
        }
        var add = base
        add[kSecValueData as String] = Data(value.utf8)
        add[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        let status = SecItemAdd(add as CFDictionary, nil)
        if status == errSecSuccess {
            _ = writeFallback(account, nil)
            return true
        }
        return writeFallback(account, value)
    }
}

private final class NoInputAccessoryHelper: NSObject {
    @objc var inputAccessoryView: UIView? { nil }
}

/// 隐藏 WKWebView 默认表单工具条（^ v ✓），贴近原生输入体验。
private func disableWKWebViewInputAccessoryBar(_ webView: WKWebView) {
    guard let target = webView.scrollView.subviews.first(where: {
        String(describing: type(of: $0)).hasPrefix("WKContent")
    }) else {
        return
    }
    let subClassName = "\(type(of: target))_SolaNoAccessory"
    let selector = #selector(getter: UIResponder.inputAccessoryView)
    var subClass: AnyClass? = NSClassFromString(subClassName)
    if subClass == nil, let baseClass = object_getClass(target) {
        if let allocated = objc_allocateClassPair(baseClass, subClassName, 0),
           let method = class_getInstanceMethod(NoInputAccessoryHelper.self, selector) {
            class_addMethod(allocated, selector, method_getImplementation(method), method_getTypeEncoding(method))
            objc_registerClassPair(allocated)
            subClass = allocated
        }
    }
    if let cls = subClass {
        object_setClass(target, cls)
    }
}
