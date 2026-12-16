import Photos
import SwiftUI
import UIKit

/// 对齐 chatgpt-ios-ui `ComposerTextView`：UIKit `UITextView` 精确行高排版 + 回车发送 / 换行可切换。
struct SolaComposerTextView: UIViewRepresentable {
    @Binding var text: String
    @Binding var focused: Bool
    var placeholder: String = "发消息或按住说话"
    var returnKeySends: Bool = true
    var accentTint: Color = .primary
    var maximumHeight: CGFloat = 176
    var onSend: () -> Void

    func makeUIView(context: Context) -> UITextView {
        let view = UITextView()
        view.backgroundColor = .clear
        view.textColor = .label
        view.font = .systemFont(ofSize: 17)
        view.textContainerInset = UIEdgeInsets(top: 4, left: 0, bottom: 4, right: 0)
        view.textContainer.lineFragmentPadding = 0
        view.contentInset = .zero
        view.delegate = context.coordinator
        view.returnKeyType = returnKeySends ? .send : .default
        view.enablesReturnKeyAutomatically = false
        view.accessibilityIdentifier = "messageComposer"
        view.accessibilityLabel = placeholder
        view.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        view.setContentHuggingPriority(.defaultLow, for: .horizontal)
        return view
    }

    func updateUIView(_ view: UITextView, context: Context) {
        context.coordinator.parent = self
        let paragraph = NSMutableParagraphStyle()
        paragraph.minimumLineHeight = 23
        paragraph.maximumLineHeight = 23
        let attributes: [NSAttributedString.Key: Any] = [
            .font: UIFont.systemFont(ofSize: 17),
            .foregroundColor: UIColor.label,
            .paragraphStyle: paragraph,
        ]
        if view.text != text {
            view.attributedText = NSAttributedString(string: text, attributes: attributes)
        }
        view.tintColor = UIColor(accentTint)
        view.typingAttributes = attributes
        view.accessibilityLabel = placeholder

        let targetReturnType: UIReturnKeyType = returnKeySends ? .send : .default
        if view.returnKeyType != targetReturnType {
            view.returnKeyType = targetReturnType
            view.reloadInputViews()
        }

        if focused && !view.isFirstResponder {
            DispatchQueue.main.async {
                if self.focused && !view.isFirstResponder {
                    view.becomeFirstResponder()
                }
            }
        } else if !focused && view.isFirstResponder {
            DispatchQueue.main.async {
                if !self.focused && view.isFirstResponder {
                    view.resignFirstResponder()
                }
            }
        }
    }

    @available(iOS 16.0, *)
    func sizeThatFits(_ proposal: ProposedViewSize, uiView: UITextView, context: Context) -> CGSize? {
        guard let width = proposal.width, width > 0 else { return nil }
        let fitted = uiView.sizeThatFits(CGSize(width: width, height: .greatestFiniteMagnitude))
        let height = min(maximumHeight, max(31, ceil(fitted.height)))
        uiView.isScrollEnabled = fitted.height > maximumHeight
        return CGSize(width: width, height: height)
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(parent: self)
    }

    final class Coordinator: NSObject, UITextViewDelegate {
        var parent: SolaComposerTextView

        init(parent: SolaComposerTextView) {
            self.parent = parent
        }

        func textViewDidChange(_ textView: UITextView) {
            if parent.text != textView.text {
                parent.text = textView.text
            }
            textView.invalidateIntrinsicContentSize()
        }

        func textView(_ textView: UITextView, shouldChangeTextIn range: NSRange, replacementText text: String) -> Bool {
            if parent.returnKeySends && text == "\n" {
                parent.onSend()
                return false
            }
            return true
        }

        func textViewDidBeginEditing(_ textView: UITextView) {
            if !parent.focused {
                DispatchQueue.main.async {
                    self.parent.focused = true
                }
            }
        }

        func textViewDidEndEditing(_ textView: UITextView) {
            if parent.focused {
                DispatchQueue.main.async {
                    self.parent.focused = false
                }
            }
        }
    }
}

/// 对齐 chatgpt-ios-ui `NativeModelPicker`：带解释副标题头的原生 `UIMenu`，支持按接口切模型及快速调节思考挡位。
struct NativeModelPicker: UIViewRepresentable {
    let configs: [ApiConfig]
    let activeApiId: String
    let activeModel: String
    let thinkingLevels: [ThinkingLevelOption]
    let currentEffort: ThinkingLevelOption
    let onSelectModel: (String, String) -> Void
    let onSelectEffort: (ThinkingLevelOption) -> Void

    func makeUIView(context: Context) -> UIButton {
        let button = UIButton(type: .system)
        button.showsMenuAsPrimaryAction = true
        button.preferredMenuElementOrder = .fixed
        button.accessibilityIdentifier = "top.modelPicker"
        return button
    }

    func updateUIView(_ button: UIButton, context: Context) {
        button.accessibilityLabel = "选择模型，当前为 \(activeModel)"

        var topChildren: [UIMenuElement] = configs.map { api in
            let modelList = api.models.isEmpty ? [api.model] : api.models
            let actions = modelList.map { modelName in
                UIAction(
                    title: modelName,
                    state: (api.id == activeApiId && modelName == activeModel) ? .on : .off
                ) { _ in
                    onSelectModel(api.id, modelName)
                }
            }
            return UIMenu(
                title: "\(api.name) · \(api.protocolType.shortLabel)",
                options: .displayInline,
                children: actions
            )
        }

        if thinkingLevels.count > 1 {
            let effortActions = thinkingLevels.map { option in
                UIAction(
                    title: option.label,
                    subtitle: option.isOff ? nil : option.id,
                    state: option.id == currentEffort.id ? .on : .off
                ) { _ in
                    onSelectEffort(option)
                }
            }
            topChildren.append(
                UIMenu(
                    title: "思考强度（当前：\(currentEffort.label)）",
                    options: [],
                    children: effortActions
                )
            )
        }

        button.menu = UIMenu(
            title: "选择当前对话模型\n按接口配置分组",
            children: topChildren
        )
    }
}

/// 对齐 chatgpt-ios-ui `RecentPhotosPanel`：内联最近照片网格（支持数字序号多选，无权限/点击全部照片无缝降级系统相册）。
@MainActor
final class RecentPhotosLoader: ObservableObject {
    @Published var assets: [PHAsset] = []
    @Published var thumbnails: [String: UIImage] = [:]
    @Published var authStatus: PHAuthorizationStatus = PHPhotoLibrary.authorizationStatus(for: .readWrite)

    private let imageManager = PHCachingImageManager()

    func loadIfNeeded() {
        let status = PHPhotoLibrary.authorizationStatus(for: .readWrite)
        authStatus = status
        switch status {
        case .authorized, .limited:
            fetchRecentAssets()
        case .notDetermined:
            PHPhotoLibrary.requestAuthorization(for: .readWrite) { [weak self] newStatus in
                Task { @MainActor [weak self] in
                    guard let self else { return }
                    self.authStatus = newStatus
                    if newStatus == .authorized || newStatus == .limited {
                        self.fetchRecentAssets()
                    }
                }
            }
        default:
            break
        }
    }

    private func fetchRecentAssets() {
        let options = PHFetchOptions()
        options.sortDescriptors = [NSSortDescriptor(key: "creationDate", ascending: false)]
        options.fetchLimit = 36
        let fetched = PHAsset.fetchAssets(with: .image, options: options)
        var list: [PHAsset] = []
        list.reserveCapacity(fetched.count)
        fetched.enumerateObjects { asset, _, _ in
            list.append(asset)
        }
        assets = list

        let reqOptions = PHImageRequestOptions()
        reqOptions.deliveryMode = .opportunistic
        reqOptions.resizeMode = .fast
        reqOptions.isNetworkAccessAllowed = true
        let targetSize = CGSize(width: 240, height: 240)
        for asset in list {
            let localId = asset.localIdentifier
            imageManager.requestImage(for: asset, targetSize: targetSize, contentMode: .aspectFill, options: reqOptions) { [weak self] image, _ in
                guard let image else { return }
                Task { @MainActor [weak self] in
                    self?.thumbnails[localId] = image
                }
            }
        }
    }

    func exportImageData(for asset: PHAsset) async -> Data? {
        await withCheckedContinuation { continuation in
            let opts = PHImageRequestOptions()
            opts.isNetworkAccessAllowed = true
            opts.deliveryMode = .highQualityFormat
            opts.version = .current
            PHImageManager.default().requestImageDataAndOrientation(for: asset, options: opts) { data, _, _, _ in
                continuation.resume(returning: data)
            }
        }
    }
}

struct RecentPhotosPanelView: View {
    let accentColor: Color
    let onAccentColor: Color
    let onAttachAssets: ([ChatAttachment]) -> Void
    let onOpenSystemPicker: () -> Void
    let onDismiss: () -> Void

    @StateObject private var loader = RecentPhotosLoader()
    @State private var selectedIds: [String] = []
    @State private var isLoadingSelection = false
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        VStack(spacing: 0) {
            ZStack(alignment: .bottom) {
                if loader.authStatus == .authorized || loader.authStatus == .limited {
                    if loader.assets.isEmpty {
                        VStack(spacing: 12) {
                            Image(systemName: "photo.on.rectangle.angled")
                                .font(.system(size: 32))
                                .foregroundStyle(.secondary)
                            Text("最近相册暂无可显示照片")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        }
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                    } else {
                        GeometryReader { geo in
                            let cell = max(60, (geo.size.width - 4) / 3)
                            ScrollView(showsIndicators: false) {
                                LazyVGrid(
                                    columns: Array(repeating: GridItem(.flexible(), spacing: 2), count: 3),
                                    spacing: 2
                                ) {
                                    ForEach(loader.assets, id: \.localIdentifier) { asset in
                                        let id = asset.localIdentifier
                                        let selIdx = selectedIds.firstIndex(of: id)
                                        Button {
                                            Haptics.selection()
                                            if let existing = selIdx {
                                                selectedIds.remove(at: existing)
                                            } else if selectedIds.count < 6 {
                                                selectedIds.append(id)
                                            }
                                        } label: {
                                            ZStack(alignment: .bottomTrailing) {
                                                if let img = loader.thumbnails[id] {
                                                    Image(uiImage: img)
                                                        .resizable()
                                                        .scaledToFill()
                                                        .frame(width: cell, height: cell)
                                                        .clipped()
                                                } else {
                                                    Rectangle()
                                                        .fill(Color.primary.opacity(0.08))
                                                        .frame(width: cell, height: cell)
                                                        .overlay {
                                                            Image(systemName: "photo")
                                                                .foregroundStyle(.secondary)
                                                        }
                                                }

                                                if selIdx != nil {
                                                    Color.black.opacity(0.22)
                                                }

                                                if let idx = selIdx {
                                                    Text("\(idx + 1)")
                                                        .font(.system(size: 14, weight: .bold))
                                                        .foregroundStyle(onAccentColor)
                                                        .frame(width: 24, height: 24)
                                                        .background(accentColor, in: Circle())
                                                        .overlay(Circle().stroke(.white, lineWidth: 1.5))
                                                        .padding(6)
                                                }
                                            }
                                            .frame(width: cell, height: cell)
                                        }
                                        .buttonStyle(.plain)
                                    }
                                }
                                .padding(.bottom, 78)
                            }
                        }
                    }
                } else {
                    VStack(spacing: 14) {
                        Image(systemName: "photo.stack")
                            .font(.system(size: 32))
                            .foregroundStyle(.secondary)
                        Text("未授予完整相册读取权限")
                            .font(.headline)
                        Text("你仍可通过「所有照片」调用系统安全选择器单次选图。")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 28)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .padding(.bottom, 48)
                }

                HStack {
                    Button {
                        Haptics.light()
                        onDismiss()
                    } label: {
                        Image(systemName: "chevron.left")
                            .font(.system(size: 17, weight: .semibold))
                            .foregroundStyle(.primary)
                            .frame(width: 44, height: 44)
                            .contentShape(Circle())
                    }
                    .buttonStyle(.plain)
                    .solaGlassCircle(interactive: true)
                    .accessibilityLabel("关闭最近照片")

                    Spacer()

                    Button {
                        Haptics.light()
                        if selectedIds.isEmpty {
                            onDismiss()
                            DispatchQueue.main.asyncAfter(deadline: .now() + 0.14) {
                                onOpenSystemPicker()
                            }
                        } else {
                            commitSelection()
                        }
                    } label: {
                        HStack(spacing: 6) {
                            if isLoadingSelection {
                                ProgressView().controlSize(.small)
                            }
                            Text(selectedIds.isEmpty ? "所有照片" : "添加 \(selectedIds.count) 张照片")
                                .font(.system(size: 16, weight: .semibold))
                        }
                        .foregroundStyle(selectedIds.isEmpty ? Color.primary : onAccentColor)
                        .padding(.horizontal, 20)
                        .frame(height: 44)
                        .background(
                            selectedIds.isEmpty ? AnyShapeStyle(SolaTheme.cardSurface(for: colorScheme)) : AnyShapeStyle(accentColor),
                            in: Capsule()
                        )
                    }
                    .buttonStyle(.plain)
                    .disabled(isLoadingSelection)
                }
                .padding(.horizontal, 18)
                .padding(.bottom, 16)
            }
            .frame(height: 332)
            .background(SolaTheme.settingsCanvas(for: colorScheme))
            .clipShape(RoundedRectangle(cornerRadius: 34, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 34, style: .continuous)
                    .strokeBorder(SolaTheme.hairlineSeparator(for: colorScheme), lineWidth: 0.6)
            )
            .shadow(color: Color.black.opacity(colorScheme == .dark ? 0.45 : 0.16), radius: 22, y: 8)
        }
        .onAppear {
            loader.loadIfNeeded()
        }
    }

    private func commitSelection() {
        let picked = selectedIds.compactMap { id in
            loader.assets.first(where: { $0.localIdentifier == id })
        }
        guard !picked.isEmpty else {
            onDismiss()
            return
        }
        isLoadingSelection = true
        Task { @MainActor in
            var result: [ChatAttachment] = []
            for asset in picked {
                if let data = await loader.exportImageData(for: asset),
                   let att = AttachmentsService.prepareImageAttachment(data: data, filename: "photo.jpg") {
                    result.append(att)
                }
            }
            isLoadingSelection = false
            onAttachAssets(result)
            onDismiss()
        }
    }
}
