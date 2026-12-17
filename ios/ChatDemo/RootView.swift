import PhotosUI
import SwiftUI
import UIKit
import UniformTypeIdentifiers

struct RootView: View {
    @ObservedObject var store: SolaStore
    @Environment(\.colorScheme) private var colorScheme
    @State private var composerFocused = false

    @State private var dragTranslation: CGFloat = 0
    @State private var dragActive = false
    @State private var dragRejected = false

    @State private var showFileImporter = false
    @State private var showCameraPicker = false
    @State private var showRecentPhotosPanel = false
    @State private var showSystemPhotoPicker = false
    @State private var plusPhotoItems: [PhotosPickerItem] = []
    @State private var isDictatingInComposer = false
    @State private var dictationBaseDraft = ""

    @State private var previewCodeItem: PreviewCodeItem?
    @State private var lightboxItem: LightboxImageItem?
    @State private var shareCardItem: ShareCardItem?
    @State private var selectTextItem: SelectTextItem?
    @State private var expandedComposer = false
    @State private var isNearBottom = true
    @State private var lastAutoScrollAt = Date.distantPast

    private struct PreviewCodeItem: Identifiable {
        let id = UUID()
        let code: String
        let isSvg: Bool
    }

    private struct SelectTextItem: Identifiable {
        let id = UUID()
        let text: String
    }

    private struct SearchSourcesItem: Identifiable {
        let id = UUID()
        let sources: [WebSearchResult]
    }

    @State private var searchSourcesItem: SearchSourcesItem?

    var body: some View {
        let accent = store.accentColor(for: colorScheme)

        GeometryReader { geo in
            let drawerWidth = min(310, max(220, geo.size.width - 72))
            let baseOffset = store.sidebarOpen ? drawerWidth : 0
            let rawOffset = baseOffset + dragTranslation
            let clampedOffset = min(drawerWidth, max(0, rawOffset))
            let progress = drawerWidth > 0 ? (clampedOffset / drawerWidth) : 0
            let cornerRadius = progress * 52

            ZStack(alignment: .leading) {
                SidebarView(store: store)
                    .frame(width: drawerWidth)
                    .frame(maxHeight: .infinity)
                    .offset(x: (progress - 1) * 22)
                    .opacity(0.68 + progress * 0.32)
                    .allowsHitTesting(store.sidebarOpen && !dragActive)
                    .accessibilityHidden(!store.sidebarOpen)

                ZStack {
                    if store.voiceMode {
                        VoiceOverlayView(store: store, speech: store.speech)
                            .transition(.opacity.combined(with: .scale(scale: 0.98)))
                    } else {
                        mainChatArea(accent: accent)
                    }

                    if store.sidebarOpen {
                        Button {
                            Haptics.light()
                            withAnimation(.spring(response: 0.34, dampingFraction: 0.86)) {
                                store.sidebarOpen = false
                            }
                        } label: {
                            Color.white.opacity(colorScheme == .dark ? 0.06 : 0.08)
                                .ignoresSafeArea()
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("关闭边栏")
                    }

                    VStack(spacing: 8) {
                        topBarView
                            .padding(.top, 4)
                        if store.speech.isSpeaking && !store.voiceMode {
                            readAloudMiniBar(accent: accent)
                                .padding(.horizontal, 12)
                                .transition(.move(edge: .top).combined(with: .opacity))
                        }
                        Spacer(minLength: 0)
                    }
                    .opacity(store.sidebarOpen ? 0 : max(0, 1 - Double(progress) * 2.8))
                    .allowsHitTesting(!store.sidebarOpen && progress < 0.08)
                    .accessibilityHidden(store.sidebarOpen)

                    if let toast = store.toastMessage {
                        VStack {
                            Text(toast)
                                .font(.subheadline.weight(.medium))
                                .foregroundStyle(.primary)
                                .padding(.horizontal, 16)
                                .padding(.vertical, 10)
                                .solaGlassCapsule(interactive: false)
                                .padding(.top, 62)
                            Spacer()
                        }
                        .transition(.move(edge: .top).combined(with: .opacity))
                        .allowsHitTesting(false)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background {
                    ChatBackgroundLayer(
                        preset: store.settings.chatBackground,
                        colorScheme: colorScheme,
                        isVoiceMode: store.voiceMode
                    )
                    .ignoresSafeArea()
                }
                .modifier(OptionalRoundedClip(radius: cornerRadius))
                .shadow(color: Color.black.opacity(0.14 * progress), radius: 22, x: -6)
                .offset(x: clampedOffset)
                .simultaneousGesture(
                    DragGesture(minimumDistance: 14, coordinateSpace: .global)
                        .onChanged { value in
                            handleDrawerDragChange(value: value)
                        }
                        .onEnded { value in
                            handleDrawerDragEnd(value: value, drawerWidth: drawerWidth)
                        }
                )
            }
            .animation(.spring(response: 0.34, dampingFraction: 0.86), value: store.sidebarOpen)
            .animation(.snappy(duration: 0.22), value: store.showPlusSheet)
            .animation(.easeInOut(duration: 0.2), value: store.voiceMode)
            .animation(.easeInOut(duration: 0.2), value: store.toastMessage)
        }
        .sheet(isPresented: $store.showSettings) {
            SettingsRootSheet(store: store)
                .tint(.primary)
        }
        .sheet(isPresented: $store.showModelSheet) {
            ModelEffortSheet(store: store)
                .tint(.primary)
        }
        .fullScreenCover(isPresented: $showCameraPicker) {
            CameraPickerSheet { image in
                if let jpegData = image.jpegData(compressionQuality: 0.85),
                   let att = AttachmentsService.prepareImageAttachment(data: jpegData, filename: "camera.jpg") {
                    store.addDraftAttachment(att)
                }
            }
            .ignoresSafeArea()
        }
        .photosPicker(isPresented: $showSystemPhotoPicker, selection: $plusPhotoItems, maxSelectionCount: 4, matching: .images)
        .onChange(of: plusPhotoItems) { newItems in
            guard !newItems.isEmpty else { return }
            Task { @MainActor in
                for item in newItems {
                    if let data = try? await item.loadTransferable(type: Data.self),
                       let att = AttachmentsService.prepareImageAttachment(data: data, filename: "photo.jpg") {
                        store.addDraftAttachment(att)
                    }
                }
                plusPhotoItems = []
                withAnimation(.snappy(duration: 0.2)) {
                    store.showPlusSheet = false
                    showRecentPhotosPanel = false
                }
            }
        }
        .onAppear {
            store.refreshActiveModelMetadataIfNeeded()
            consumePendingWidgetActionIfAny()
        }
        .onChange(of: store.pendingWidgetAction) { _ in
            consumePendingWidgetActionIfAny()
        }
        .sheet(item: $previewCodeItem) { item in
            HtmlSvgPreviewSheet(code: item.code, isSvg: item.isSvg)
        }
        .sheet(item: $lightboxItem) { item in
            ImageLightboxSheet(item: item)
        }
        .sheet(item: $shareCardItem) { item in
            ShareCardSheet(item: item)
        }
        .sheet(item: $selectTextItem) { item in
            SelectTextSheet(text: item.text)
                .tint(.primary)
        }
        .sheet(item: $searchSourcesItem) { item in
            SearchSourcesSheet(sources: item.sources)
                .tint(store.controlTint(for: colorScheme))
        }
        .fullScreenCover(isPresented: $expandedComposer) {
            ExpandedComposerSheet(
                draftText: $store.draftText,
                accentColor: accent,
                onAccentColor: store.onAccentColor(for: colorScheme),
                isEditing: store.editingMessageId != nil,
                onSend: {
                    expandedComposer = false
                    store.sendCurrentDraft()
                }
            )
        }
        .fileImporter(
            isPresented: $showFileImporter,
            allowedContentTypes: [.item],
            allowsMultipleSelection: true
        ) { result in
            switch result {
            case .success(let urls):
                for url in urls {
                    do {
                        let att = try AttachmentsService.prepareFileAttachment(url: url)
                        store.addDraftAttachment(att)
                    } catch {
                        store.showToast(error.localizedDescription)
                    }
                }
            case .failure(let error):
                store.showToast(error.localizedDescription)
            }
        }
        .alert("请先配置 API Key", isPresented: $store.showApiConfigAlert) {
            Button("去配置") {
                store.showSettings = true
            }
            Button("取消", role: .cancel) {}
        } message: {
            Text("发送消息或使用语音前，请先在「设置 → 模型与 API」中填写你的 API Key。")
        }
    }

    // MARK: - Main Chat & Welcome Area

    @ViewBuilder
    private func mainChatArea(accent: Color) -> some View {
        Group {
            if store.isWelcome {
                welcomeCanvas
            } else {
                messagesScrollView(accent: accent)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .safeAreaInset(edge: .bottom, spacing: 0) {
            composerInsetBar(accent: accent)
        }
        .overlay(alignment: .top) { EmptyView() }
        .overlay(alignment: .bottomLeading) {
            if store.showPlusSheet {
                ZStack(alignment: .bottomLeading) {
                    Button {
                        Haptics.light()
                        withAnimation(.snappy(duration: 0.2)) {
                            store.showPlusSheet = false
                        }
                    } label: {
                        Color.black.opacity(colorScheme == .dark ? 0.28 : 0.08)
                            .ignoresSafeArea()
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("关闭更多选项")

                    ComposerPlusPopover(
                        store: store,
                        onPickCamera: {
                            withAnimation(.snappy(duration: 0.2)) {
                                store.showPlusSheet = false
                            }
                            DispatchQueue.main.asyncAfter(deadline: .now() + 0.16) {
                                if UIImagePickerController.isSourceTypeAvailable(.camera) {
                                    showCameraPicker = true
                                } else {
                                    store.showToast("当前设备暂不支持相机拍照")
                                }
                            }
                        },
                        onPickRecentPhotos: {
                            withAnimation(.snappy(duration: 0.2)) {
                                store.showPlusSheet = false
                            }
                            DispatchQueue.main.asyncAfter(deadline: .now() + 0.14) {
                                withAnimation(.spring(response: 0.34, dampingFraction: 0.86)) {
                                    showRecentPhotosPanel = true
                                }
                            }
                        },
                        onPickFiles: {
                            withAnimation(.snappy(duration: 0.2)) {
                                store.showPlusSheet = false
                            }
                            DispatchQueue.main.asyncAfter(deadline: .now() + 0.16) {
                                showFileImporter = true
                            }
                        },
                        onDismiss: {
                            withAnimation(.snappy(duration: 0.2)) {
                                store.showPlusSheet = false
                            }
                        }
                    )
                    .padding(.leading, 14)
                    .padding(.bottom, 74)
                    .transition(.scale(scale: 0.88, anchor: .bottomLeading).combined(with: .opacity))
                }
            }
        }
        .overlay(alignment: .bottom) {
            if showRecentPhotosPanel {
                ZStack(alignment: .bottom) {
                    Button {
                        withAnimation(.snappy(duration: 0.22)) {
                            showRecentPhotosPanel = false
                        }
                    } label: {
                        Color.black.opacity(colorScheme == .dark ? 0.35 : 0.12)
                            .ignoresSafeArea()
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("关闭最近照片面板")

                    RecentPhotosPanelView(
                        accentColor: accent,
                        onAccentColor: store.onAccentColor(for: colorScheme),
                        onAttachAssets: { items in
                            for att in items {
                                store.addDraftAttachment(att)
                            }
                        },
                        onOpenSystemPicker: {
                            showSystemPhotoPicker = true
                        },
                        onDismiss: {
                            withAnimation(.snappy(duration: 0.22)) {
                                showRecentPhotosPanel = false
                            }
                        }
                    )
                    .padding(.horizontal, 8)
                    .padding(.bottom, 6)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                }
            }
        }
    }

    private func consumePendingWidgetActionIfAny() {
        guard let action = store.pendingWidgetAction else { return }
        store.pendingWidgetAction = nil
        switch action {
        case .camera:
            if UIImagePickerController.isSourceTypeAvailable(.camera) {
                showCameraPicker = true
            } else {
                store.showToast("当前设备暂不支持相机拍照")
            }
        case .search:
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.18) {
                composerFocused = true
            }
        case .voice, .prompt:
            break
        }
    }

    private var welcomeCanvas: some View {
        VStack(spacing: 14) {
            Spacer(minLength: 48)

            if store.ephemeralMode {
                VStack(spacing: 12) {
                    TemporaryChatGlyph()
                        .stroke(style: StrokeStyle(lineWidth: 2.0, lineCap: .round, lineJoin: .round))
                        .frame(width: 48, height: 48)
                        .foregroundStyle(.secondary)

                    Text("无痕对话")
                        .font(.title3.weight(.semibold))
                        .foregroundStyle(.primary)

                    Text("本次对话不会保存在本地历史记录中，关闭即焚。")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 12)

                    Button {
                        Haptics.light()
                        store.toggleEphemeral()
                    } label: {
                        Text("关闭无痕模式")
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(.secondary)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 8)
                            .solaGlassCapsule(interactive: true)
                    }
                    .buttonStyle(.plain)
                    .padding(.top, 4)
                }
            } else {
                MetalVoiceOrb(
                    size: 96,
                    accent: store.settings.accentPalette,
                    energy: store.speech.voiceEnergy
                )

                Text("欢迎回来，想从哪里开始？")
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(.primary)
                    .multilineTextAlignment(.center)
                    .padding(.top, 4)

                Text("选择模型，输入问题，或从历史对话继续。")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }

            Spacer(minLength: 24)
        }
        .padding(.horizontal, 24)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .contentShape(Rectangle())
        .onTapGesture {
            if composerFocused {
                composerFocused = false
            }
        }
    }

    private func messagesScrollView(accent: Color) -> some View {
        let fontScale = store.settings.fontSize.scaleFactor
        let onAccent = store.onAccentColor(for: colorScheme)
        let options = store.allModelOptions

        return ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 20) {
                    Color.clear.frame(height: 58)

                    if let session = store.activeSession, let summary = session.compactedSummary, !summary.isEmpty {
                        HStack(spacing: 8) {
                            Image(systemName: "sparkles.rectangle.stack")
                                .font(.caption)
                            Text("已浓缩早期 \(session.compactedBeforeCount) 条消息到上下文摘要")
                                .font(.caption)
                        }
                        .foregroundStyle(.secondary)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(SolaTheme.cardSurface(for: colorScheme), in: Capsule())
                    }

                    let messages = store.currentMessages
                    let lastAssistantId = messages.last(where: { $0.role == .assistant })?.id

                    ForEach(Array(messages.enumerated()), id: \.element.id) { index, message in
                        let precedingUser = index > 0 && messages[index - 1].role == .user ? messages[index - 1].content : ""
                        let copyAction = {
                            let textToCopy = (message.isStreaming && store.streamState.messageId == message.id && !store.streamState.displayedContent.isEmpty)
                                ? store.streamState.displayedContent
                                : message.content
                            UIPasteboard.general.string = textToCopy
                            Haptics.light()
                            store.showToast("已复制")
                        }
                        let speakAction = {
                            store.speech.speak(message.content, messageId: message.id, voiceConfig: store.settings.voiceService)
                        }
                        let regenerateAction = {
                            store.regenerateLastAssistant()
                        }
                        let retryAction: (String, String) -> Void = { apiId, model in
                            store.regenerateWithModel(messageId: message.id, apiId: apiId, model: model)
                        }
                        let switchVersionAction: (Int) -> Void = { delta in
                            store.switchVersion(messageId: message.id, delta: delta)
                        }
                        let adoptCompareAction: (Bool) -> Void = { usePeer in
                            store.adoptCompareWinner(messageId: message.id, usePeer: usePeer)
                        }
                        let branchAction = {
                            store.branchToNewSession(upToMessageId: message.id)
                        }
                        let bookmarkAction = {
                            store.toggleBookmark(messageId: message.id)
                        }
                        let shareCardAction = {
                            shareCardItem = ShareCardItem(
                                prompt: precedingUser,
                                reply: message.content,
                                model: message.model ?? store.activeConfig.model
                            )
                        }
                        let followUpAction: (String) -> Void = { followUp in
                            store.sendQuickFollowUp(followUp)
                        }
                        let editAction: (ChatMessage) -> Void = { msg in
                            store.beginEditingMessage(msg)
                            DispatchQueue.main.asyncAfter(deadline: .now() + 0.08) {
                                composerFocused = true
                            }
                        }
                        let selectTextAction: (String) -> Void = { text in
                            selectTextItem = SelectTextItem(text: text)
                        }
                        let openImageAction: (UIImage, String) -> Void = { uiImg, title in
                            lightboxItem = LightboxImageItem(image: uiImg, title: title)
                        }
                        let previewCodeAction: (String, Bool) -> Void = { code, isSvg in
                            previewCodeItem = PreviewCodeItem(code: code, isSvg: isSvg)
                        }
                        let openSourcesAction: ([WebSearchResult]) -> Void = { sources in
                            searchSourcesItem = SearchSourcesItem(sources: sources)
                        }

                        if message.isStreaming && store.streamState.messageId == message.id {
                            StreamingMessageRowWrapper(
                                streamState: store.streamState,
                                baseMessage: message,
                                isLastAssistant: message.id == lastAssistantId,
                                isSpeakingThis: store.speech.isSpeaking && store.speech.speakingMessageId == message.id,
                                fontScale: fontScale,
                                accentColor: accent,
                                onAccentColor: onAccent,
                                allModelOptions: options,
                                onCopy: copyAction,
                                onSpeak: speakAction,
                                onRegenerate: regenerateAction,
                                onRetryWithModel: retryAction,
                                onSwitchVersion: switchVersionAction,
                                onAdoptCompareWinner: adoptCompareAction,
                                onBranchNewSession: branchAction,
                                onToggleBookmark: bookmarkAction,
                                onShareCard: shareCardAction,
                                onQuickFollowUp: followUpAction,
                                onBeginEditMessage: editAction,
                                onSelectText: selectTextAction,
                                onOpenImage: openImageAction,
                                onPreviewCode: previewCodeAction,
                                onOpenSources: openSourcesAction
                            )
                            .id(message.id)
                        } else {
                            MessageRowView(
                                message: message,
                                isLastAssistant: message.id == lastAssistantId,
                                isSpeakingThis: store.speech.isSpeaking && store.speech.speakingMessageId == message.id,
                                fontScale: fontScale,
                                accentColor: accent,
                                onAccentColor: onAccent,
                                allModelOptions: options,
                                onCopy: copyAction,
                                onSpeak: speakAction,
                                onRegenerate: regenerateAction,
                                onRetryWithModel: retryAction,
                                onSwitchVersion: switchVersionAction,
                                onAdoptCompareWinner: adoptCompareAction,
                                onBranchNewSession: branchAction,
                                onToggleBookmark: bookmarkAction,
                                onShareCard: shareCardAction,
                                onQuickFollowUp: followUpAction,
                                onBeginEditMessage: editAction,
                                onSelectText: selectTextAction,
                                onOpenImage: openImageAction,
                                onPreviewCode: previewCodeAction,
                                onOpenSources: openSourcesAction
                            )
                            .id(message.id)
                        }
                    }

                    Color.clear
                        .frame(height: 12)
                        .id("bottom-anchor")
                        .onAppear { isNearBottom = true }
                        .onDisappear { isNearBottom = false }
                }
                .padding(.horizontal, 16)
            }
            .scrollDismissesKeyboard(.interactively)
            .background(
                StreamScrollFollower(streamState: store.streamState) {
                    guard isNearBottom else { return }
                    let now = Date()
                    if now.timeIntervalSince(lastAutoScrollAt) >= 0.12 {
                        lastAutoScrollAt = now
                        withAnimation(.easeOut(duration: 0.14)) {
                            proxy.scrollTo("bottom-anchor", anchor: .bottom)
                        }
                    }
                }
            )
            .onChange(of: store.currentMessages.count) { _ in
                isNearBottom = true
                withAnimation(.easeOut(duration: 0.22)) {
                    proxy.scrollTo("bottom-anchor", anchor: .bottom)
                }
            }
            .overlay(alignment: .bottom) {
                if !isNearBottom && !store.currentMessages.isEmpty {
                    Button {
                        Haptics.light()
                        isNearBottom = true
                        withAnimation(.easeOut(duration: 0.25)) {
                            proxy.scrollTo("bottom-anchor", anchor: .bottom)
                        }
                    } label: {
                        Image(systemName: "arrow.down")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(.primary)
                            .frame(width: 36, height: 36)
                            .contentShape(Circle())
                    }
                    .buttonStyle(.plain)
                    .solaGlassCircle(interactive: true)
                    .padding(.bottom, 10)
                    .transition(.scale(scale: 0.85).combined(with: .opacity))
                    .accessibilityLabel("回到底部")
                }
            }
        }
    }

    @ViewBuilder
    private func readAloudMiniBar(accent: Color) -> some View {
        HStack(spacing: 16) {
            Button {
                Haptics.light()
                store.speech.togglePauseSpeaking()
            } label: {
                Image(systemName: store.speech.isPaused ? "play.fill" : "pause.fill")
                    .font(.system(size: 16, weight: .semibold))
                    .frame(width: 28, height: 28)
            }
            .accessibilityLabel(store.speech.isPaused ? "继续朗读" : "暂停朗读")

            Text(store.speech.isPaused ? "朗读已暂停" : "正在朗读回复")
                .font(.subheadline.weight(.medium))
                .foregroundStyle(.primary)

            Spacer(minLength: 0)

            Button {
                Haptics.selection()
                store.speech.cyclePlaybackRate()
            } label: {
                Text(String(format: "%.1fx", store.speech.playbackRate).replacingOccurrences(of: ".0x", with: "x"))
                    .font(.subheadline.weight(.semibold))
                    .monospacedDigit()
                    .foregroundStyle(accent)
            }
            .accessibilityLabel("调整朗读倍速")

            Button {
                Haptics.light()
                store.speech.stopSpeaking()
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 14, weight: .semibold))
                    .frame(width: 28, height: 28)
            }
            .accessibilityLabel("停止朗读")
        }
        .foregroundStyle(.primary)
        .buttonStyle(.plain)
        .padding(.horizontal, 16)
        .frame(height: 48)
        .solaGlassCapsule(interactive: true)
    }

    // MARK: - Top Glass Bar

    private var topBarView: some View {
        SolaGlassContainer(spacing: 10) {
            HStack(spacing: 10) {
                if store.editingMessageId != nil {
                    Button {
                        Haptics.light()
                        composerFocused = false
                        store.cancelEditingMessage()
                    } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: 17, weight: .semibold))
                            .foregroundStyle(.primary)
                            .frame(width: 44, height: 44)
                            .contentShape(Circle())
                    }
                    .buttonStyle(.plain)
                    .solaGlassCircle(interactive: true)
                    .accessibilityLabel("取消编辑")

                    Spacer(minLength: 0)

                    Text("编辑消息")
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundStyle(.primary)

                    Spacer(minLength: 0)

                    Color.clear.frame(width: 44, height: 44)
                } else {
                    Button {
                        Haptics.light()
                        composerFocused = false
                        store.dismissKeyboard()
                        store.sidebarOpen = true
                    } label: {
                        DrawerGlyphIcon()
                            .foregroundStyle(.primary)
                            .frame(width: 44, height: 44)
                            .contentShape(Circle())
                    }
                    .buttonStyle(.plain)
                    .solaGlassCircle(interactive: true)
                    .accessibilityLabel("打开边栏")

                    Spacer(minLength: 0)

                if store.voiceMode {
                    Spacer(minLength: 0)
                    Button {
                        Haptics.light()
                        withAnimation(.snappy(duration: 0.24)) {
                            store.showVoiceSettingsInOverlay.toggle()
                        }
                    } label: {
                        Image(systemName: "slider.horizontal.3")
                            .font(.system(size: 18, weight: .semibold))
                            .foregroundStyle(.white)
                            .frame(width: 44, height: 44)
                            .background(Color.white.opacity(0.14), in: Circle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("语音设置")
                } else {
                    Spacer(minLength: 0)

                    topModelPickerPill

                    Spacer(minLength: 0)

                    if store.isWelcome {
                        Button {
                            Haptics.light()
                            store.toggleEphemeral()
                        } label: {
                            TemporaryChatGlyph()
                                .stroke(style: StrokeStyle(lineWidth: 1.9, lineCap: .round, lineJoin: .round))
                                .frame(width: 21, height: 21)
                                .overlay {
                                    if store.ephemeralMode {
                                        Image(systemName: "checkmark")
                                            .font(.system(size: 10, weight: .bold))
                                    }
                                }
                                .frame(width: 44, height: 44)
                                .foregroundStyle(store.ephemeralMode ? store.accentColor(for: colorScheme) : .primary)
                                .contentShape(Circle())
                        }
                        .buttonStyle(.plain)
                        .solaGlassCircle(interactive: true)
                        .accessibilityLabel(store.ephemeralMode ? "退出无痕对话" : "无痕对话")
                    } else {
                        Button {
                            Haptics.light()
                            store.newChat()
                        } label: {
                            Image(systemName: "square.and.pencil")
                                .font(.system(size: 18, weight: .semibold))
                                .foregroundStyle(.primary)
                                .frame(width: 44, height: 44)
                                .contentShape(Circle())
                        }
                        .buttonStyle(.plain)
                        .solaGlassCircle(interactive: true)
                        .accessibilityLabel("开启新对话")
                    }
                }
                }
            }
            .padding(.horizontal, 16)
        }
    }

    private var topModelPickerPill: some View {
        HStack(spacing: 4) {
            Text(store.activeConfig.model)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(.primary)
                .lineLimit(1)
                .truncationMode(.middle)
            Image(systemName: "chevron.down")
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(.secondary)
        }
        .padding(.horizontal, 12)
        .frame(height: 36)
        .frame(maxWidth: 196)
        .solaGlassCapsule(interactive: true)
        .overlay {
            NativeModelPicker(
                configs: store.settings.apiConfigs,
                activeApiId: store.activeConfig.id,
                activeModel: store.activeConfig.model,
                thinkingLevels: store.activeThinkingLevels,
                currentEffort: store.currentEffortOption,
                onSelectModel: { apiId, model in
                    Haptics.selection()
                    store.selectModel(apiId: apiId, model: model)
                },
                onSelectEffort: { option in
                    Haptics.selection()
                    store.selectThinkingLevel(option)
                }
            )
        }
    }

    // MARK: - Bottom Native Liquid Glass Composer

    private func composerInsetBar(accent: Color) -> some View {
        let onAccent = store.onAccentColor(for: colorScheme)
        let hasText = !store.draftText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || !store.draftAttachments.isEmpty
        let canvas = SolaTheme.canvasBackground(for: colorScheme)
        let slashOpen = store.draftText.hasPrefix("/") && !store.draftText.contains(" ") && !store.draftText.contains("\n")
        let isCompact = !composerFocused
            && !hasText
            && store.activePreset == nil
            && store.compareTarget == nil
            && store.editingMessageId == nil
            && !isDictatingInComposer
            && !store.isStreaming

        return VStack(spacing: 8) {
            if slashOpen {
                slashPaletteView
            }

            // 附件缩略图 / 对比 / 预设提示词条（注意：绝不因开启联网搜索改变输入框外观）
            if !store.draftAttachments.isEmpty || store.compareTarget != nil || store.activePreset != nil {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(store.draftAttachments) { att in
                            draftAttachmentChip(att)
                        }
                        if let preset = store.activePreset {
                            HStack(spacing: 4) {
                                Menu {
                                    Button("默认助手（无预设）") { store.setPreset(nil) }
                                    ForEach(store.settings.promptPresets) { item in
                                        Button {
                                            store.setPreset(item.id)
                                        } label: {
                                            HStack {
                                                Text(item.name)
                                                if item.id == preset.id {
                                                    Image(systemName: "checkmark")
                                                }
                                            }
                                        }
                                    }
                                } label: {
                                    HStack(spacing: 5) {
                                        Image(systemName: "sparkles").font(.caption2)
                                        Text(preset.name).font(.caption.weight(.medium))
                                    }
                                    .foregroundStyle(.primary)
                                }
                                Button {
                                    store.setPreset(nil)
                                } label: {
                                    Image(systemName: "xmark.circle.fill")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                                .buttonStyle(.plain)
                            }
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .solaGlassCapsule(interactive: true)
                        }
                        if let target = store.compareTarget {
                            HStack(spacing: 5) {
                                Image(systemName: "rectangle.split.2x1").font(.caption2)
                                Text("对比: \(target.model)").font(.caption)
                                Button {
                                    store.compareTarget = nil
                                } label: {
                                    Image(systemName: "xmark.circle.fill").font(.caption)
                                }
                            }
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .solaGlassCapsule(interactive: true)
                        }
                    }
                    .padding(.horizontal, 16)
                }
            }

            SolaGlassContainer(spacing: 8) {
                if isDictatingInComposer {
                    composerDictationBar(accent: accent, onAccent: onAccent)
                } else if isCompact {
                    compactComposerBar(accent: accent, onAccent: onAccent)
                } else {
                    expandedComposerCard(accent: accent, onAccent: onAccent, hasText: hasText)
                }
            }
            .padding(.horizontal, isCompact ? 16 : 12)
            .padding(.top, 4)
            .padding(.bottom, 10)
            .animation(.spring(response: 0.30, dampingFraction: 0.86), value: isCompact)
        }
        .background(
            LinearGradient(
                colors: store.settings.chatBackground == .default
                    ? [canvas.opacity(0), canvas.opacity(0.88), canvas]
                    : [canvas.opacity(0), canvas.opacity(0.45), canvas.opacity(0.78)],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea(edges: .bottom)
        )
    }

    @ViewBuilder
    private func compactComposerBar(accent: Color, onAccent: Color) -> some View {
        HStack(spacing: 6) {
            Button {
                Haptics.light()
                composerFocused = false
                withAnimation(.snappy(duration: 0.22)) {
                    store.showPlusSheet.toggle()
                }
            } label: {
                Image(systemName: store.showPlusSheet ? "xmark" : "plus")
                    .font(.system(size: 18, weight: .medium))
                    .foregroundStyle(.primary)
                    .frame(width: 34, height: 34)
                    .contentShape(Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("更多选项")

            Button {
                composerFocused = true
            } label: {
                Text(store.ephemeralMode ? "发起无痕对话" : "发消息或按住说话")
                    .font(.system(size: 17))
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .frame(height: 36)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("发消息或按住说话")
            .accessibilityIdentifier("focusComposer")

            Button {
                Haptics.light()
                composerFocused = false
                store.showModelSheet = true
            } label: {
                ThinkingGaugeView(
                    progress: store.currentEffortProgress,
                    isActive: !store.currentEffortOption.isOff,
                    accentColor: accent
                )
                    .frame(width: 32, height: 34)
                    .contentShape(Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("模型与思考")

            Button {
                Haptics.light()
                composerFocused = false
                startComposerDictation()
            } label: {
                Image(systemName: "mic")
                    .font(.system(size: 18, weight: .medium))
                    .foregroundStyle(.primary)
                    .frame(width: 32, height: 34)
                    .contentShape(Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("语音输入")

            Button {
                Haptics.light()
                composerFocused = false
                if store.ensureApiKeyForSending() {
                    store.voiceMode = true
                }
            } label: {
                VoiceBarsIcon()
                    .foregroundStyle(onAccent)
                    .frame(width: 34, height: 34)
                    .background(accent, in: Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("开始语音")
        }
        .padding(.horizontal, 10)
        .frame(height: 50)
        .solaGlassCapsule(interactive: true)
    }

    @ViewBuilder
    private func expandedComposerCard(accent: Color, onAccent: Color, hasText: Bool) -> some View {
        let placeholder = store.editingMessageId != nil ? "修改问题内容…" : (store.ephemeralMode ? "发起无痕对话" : "发消息或按住说话")

        VStack(alignment: .leading, spacing: 6) {
            ZStack(alignment: .topLeading) {
                if store.draftText.isEmpty {
                    Text(placeholder)
                        .font(.system(size: 17))
                        .foregroundStyle(.secondary)
                        .padding(.top, 5)
                        .allowsHitTesting(false)
                }

                SolaComposerTextView(
                    text: $store.draftText,
                    focused: $composerFocused,
                    placeholder: placeholder,
                    returnKeySends: store.settings.returnKeySends,
                    accentTint: accent
                ) {
                    if hasText && !store.isStreaming {
                        composerFocused = false
                        store.sendCurrentDraft()
                    }
                }
            }
            .padding(.horizontal, 6)
            .padding(.trailing, store.draftText.count > 100 || store.draftText.contains("\n") ? 30 : 0)
            .overlay(alignment: .topTrailing) {
                if store.draftText.count > 100 || store.draftText.contains("\n") {
                    Button {
                        Haptics.light()
                        composerFocused = false
                        expandedComposer = true
                    } label: {
                        Image(systemName: "arrow.up.left.and.arrow.down.right")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(.secondary)
                            .frame(width: 28, height: 28)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("全屏编辑")
                }
            }

            HStack(spacing: 8) {
                Button {
                    Haptics.light()
                    composerFocused = false
                    withAnimation(.snappy(duration: 0.22)) {
                        store.showPlusSheet.toggle()
                    }
                } label: {
                    Image(systemName: store.showPlusSheet ? "xmark" : "plus")
                        .font(.system(size: 18, weight: .medium))
                        .foregroundStyle(.primary)
                        .frame(width: 34, height: 34)
                        .contentShape(Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("更多选项")

                Button {
                    Haptics.light()
                    composerFocused = false
                    store.showModelSheet = true
                } label: {
                    ThinkingGaugeView(
                        progress: store.currentEffortProgress,
                        isActive: !store.currentEffortOption.isOff,
                        accentColor: accent
                    )
                        .frame(width: 32, height: 34)
                        .contentShape(Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("模型与思考")

                Spacer(minLength: 0)

                if !hasText && !store.isStreaming {
                    Button {
                        Haptics.light()
                        composerFocused = false
                        startComposerDictation()
                    } label: {
                        Image(systemName: "mic")
                            .font(.system(size: 18, weight: .medium))
                            .foregroundStyle(.primary)
                            .frame(width: 32, height: 34)
                            .contentShape(Circle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("语音输入")
                }

                if store.isStreaming {
                    Button {
                        Haptics.light()
                        store.stopStreaming()
                    } label: {
                        Image(systemName: "stop.fill")
                            .font(.system(size: 13, weight: .bold))
                            .foregroundStyle(onAccent)
                            .frame(width: 34, height: 34)
                            .background(accent, in: Circle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("停止生成")
                } else if hasText {
                    Button {
                        Haptics.light()
                        composerFocused = false
                        store.sendCurrentDraft()
                    } label: {
                        Image(systemName: "arrow.up")
                            .font(.system(size: 15, weight: .bold))
                            .foregroundStyle(onAccent)
                            .frame(width: 34, height: 34)
                            .background(accent, in: Circle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("发送")
                } else {
                    Button {
                        Haptics.light()
                        composerFocused = false
                        if store.ensureApiKeyForSending() {
                            store.voiceMode = true
                        }
                    } label: {
                        VoiceBarsIcon()
                            .foregroundStyle(onAccent)
                            .frame(width: 34, height: 34)
                            .background(accent, in: Circle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("开始语音")
                }
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .solaGlassRounded(26, interactive: true)
    }

    @ViewBuilder
    private func composerDictationBar(accent: Color, onAccent: Color) -> some View {
        VStack(spacing: 6) {
            if !store.speech.transcript.isEmpty {
                Text(store.speech.transcript)
                    .font(.subheadline)
                    .foregroundStyle(.primary)
                    .lineLimit(2)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                    .solaGlassRounded(16, interactive: false)
            } else if let err = store.speech.errorMessage, !err.isEmpty {
                Text(err)
                    .font(.caption)
                    .foregroundStyle(.red)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 12)
            }

            HStack(spacing: 8) {
                Button {
                    Haptics.light()
                    store.speech.cancelRecording()
                    store.draftText = dictationBaseDraft
                    isDictatingInComposer = false
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(.primary)
                        .frame(width: 34, height: 34)
                        .background(Color.primary.opacity(0.08), in: Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("取消听写")

                DictationWaveformView(levels: store.speech.waveformLevels, tint: accent.opacity(0.85))
                    .frame(height: 26)
                    .frame(maxWidth: .infinity)

                Button {
                    Haptics.light()
                    store.speech.stopRecording()
                    isDictatingInComposer = false
                } label: {
                    Image(systemName: "checkmark")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(.primary)
                        .frame(width: 34, height: 34)
                        .background(Color.primary.opacity(0.1), in: Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("完成听写")

                Button {
                    Haptics.light()
                    store.speech.stopRecording()
                    isDictatingInComposer = false
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.38) {
                        if !store.draftText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                            store.sendCurrentDraft()
                        }
                    }
                } label: {
                    Image(systemName: "arrow.up")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundStyle(onAccent)
                        .frame(width: 34, height: 34)
                        .background(accent, in: Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("发送听写")
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
            .frame(minHeight: 50)
            .solaGlassRounded(26, interactive: true)
        }
    }

    private func startComposerDictation() {
        dictationBaseDraft = store.draftText
        isDictatingInComposer = true
        store.speech.startRecording(
            handsFree: false,
            onPartial: { partial in
                store.draftText = combineDictation(base: dictationBaseDraft, partial: partial)
            },
            onFinal: { finalText in
                store.draftText = combineDictation(base: dictationBaseDraft, partial: finalText)
                isDictatingInComposer = false
            }
        )
    }

    private func combineDictation(base: String, partial: String) -> String {
        let trimmedBase = base.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedPartial = partial.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmedBase.isEmpty { return trimmedPartial }
        if trimmedPartial.isEmpty { return base }
        return "\(base)\(base.hasSuffix(" ") || base.hasSuffix("\n") ? "" : " ")\(trimmedPartial)"
    }

    private func draftAttachmentChip(_ att: ChatAttachment) -> some View {
        ZStack(alignment: .topTrailing) {
            if att.kind == .image, let b64 = att.base64Data,
               let data = Data(base64Encoded: b64),
               let img = UIImage(data: data) {
                Image(uiImage: img)
                    .resizable()
                    .scaledToFill()
                    .frame(width: 56, height: 56)
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            } else {
                HStack(spacing: 5) {
                    Image(systemName: "doc.text.fill").font(.caption)
                    Text(att.filename).font(.caption).lineLimit(1)
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 8)
                .background(SolaTheme.cardSurface(for: colorScheme), in: RoundedRectangle(cornerRadius: 12))
            }

            Button {
                store.removeDraftAttachment(att.id)
            } label: {
                Image(systemName: "xmark.circle.fill")
                    .font(.system(size: 15))
                    .foregroundStyle(.white, Color.black.opacity(0.65))
            }
            .offset(x: 4, y: -4)
        }
        .padding(.top, 4)
    }

    private var slashPaletteView: some View {
        VStack(alignment: .leading, spacing: 2) {
            slashRow(title: "/ghost", subtitle: "切换无痕临时对话") {
                store.draftText = ""
                store.toggleEphemeral()
            }
            if !store.compareOptions.isEmpty {
                slashRow(title: "/compare", subtitle: "从 + 菜单选择双模型并排对比") {
                    store.draftText = ""
                    store.showPlusSheet = true
                }
            }
            if store.activeSessionId != nil {
                slashRow(title: "/compact", subtitle: "浓缩当前对话早期轮次") {
                    store.draftText = ""
                    store.compactCurrentSession()
                }
            }
            slashRow(title: "/clear", subtitle: "清空当前输入并开启新对话") {
                store.newChat()
            }
            if store.settings.mcpConfig.enabled {
                slashRow(title: "/tool 名称 {\"arg\":1}", subtitle: "调用远程 MCP 工具") {
                    store.draftText = "/tool "
                }
            }
            ForEach(store.settings.promptPresets) { preset in
                slashRow(title: "/\(preset.name)", subtitle: "套用系统提示词预设") {
                    store.draftText = ""
                    store.setPreset(preset.id)
                }
            }
        }
        .padding(8)
        .solaGlassRounded(18, interactive: true)
        .padding(.horizontal, 12)
    }

    private func slashRow(title: String, subtitle: String, action: @escaping () -> Void) -> some View {
        Button {
            Haptics.light()
            action()
        } label: {
            HStack {
                Text(title).font(.subheadline.weight(.semibold)).foregroundStyle(.primary)
                Spacer()
                Text(subtitle).font(.caption).foregroundStyle(.secondary)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    // MARK: - Full-Screen 1:1 Interactive Swipe Drawer Logic

    private func handleDrawerDragChange(value: DragGesture.Value) {
        guard !store.voiceMode && !store.showSettings && !store.showModelSheet && !store.showPlusSheet && !store.showConversationSearch else {
            return
        }
        if dragRejected { return }

        let dx = value.translation.width
        let dy = value.translation.height

        if !dragActive {
            if abs(dy) > abs(dx) * 0.9 && abs(dy) > 10 {
                dragRejected = true
                return
            }
            guard abs(dx) > abs(dy) * 1.25 && abs(dx) > 14 else { return }
            if !store.sidebarOpen && dx <= 0 {
                dragRejected = true
                return
            }
            if store.sidebarOpen && dx >= 0 {
                dragRejected = true
                return
            }
            dragActive = true
            composerFocused = false
            store.dismissKeyboard()
        }

        dragTranslation = dx
    }

    private func handleDrawerDragEnd(value: DragGesture.Value, drawerWidth: CGFloat) {
        defer {
            dragActive = false
            dragRejected = false
            withAnimation(.spring(response: 0.34, dampingFraction: 0.86)) {
                dragTranslation = 0
            }
        }
        guard dragActive else { return }

        let predictedEndX = value.predictedEndTranslation.width
        let threshold = drawerWidth * 0.28

        withAnimation(.spring(response: 0.34, dampingFraction: 0.86)) {
            if !store.sidebarOpen {
                if value.translation.width > threshold || predictedEndX > drawerWidth * 0.45 {
                    Haptics.light()
                    store.sidebarOpen = true
                }
            } else {
                if value.translation.width < -threshold || predictedEndX < -drawerWidth * 0.45 {
                    store.sidebarOpen = false
                }
            }
        }
    }
}

/// 贯穿顶部状态栏、灵动岛与底部安全区的全屏氛围背景层。
private struct ChatBackgroundLayer: View {
    let preset: ChatBackgroundPreset
    let colorScheme: ColorScheme
    let isVoiceMode: Bool

    var body: some View {
        ZStack {
            SolaTheme.canvasBackground(for: colorScheme)

            if !isVoiceMode, let stops = preset.ambientGradientColors(for: colorScheme), !stops.isEmpty {
                LinearGradient(
                    colors: stops,
                    startPoint: .top,
                    endPoint: .bottom
                )

                if let primaryGlow = stops.first {
                    RadialGradient(
                        colors: [primaryGlow.opacity(0.85), .clear],
                        center: .top,
                        startRadius: 10,
                        endRadius: 520
                    )
                }
            }
        }
    }
}

/// 隔离观察 60Hz 流式滚动节拍，避免主 Chat View 因 `scrollTick` 重绘。
private struct StreamScrollFollower: View {
    @ObservedObject var streamState: ActiveStreamState
    let onTick: () -> Void

    var body: some View {
        Color.clear
            .onChange(of: streamState.scrollTick) { _ in
                onTick()
            }
    }
}
