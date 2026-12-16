import PhotosUI
import SwiftUI

struct ModelEffortSheet: View {
    @ObservedObject var store: SolaStore
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let accent = store.accentColor(for: colorScheme)
        let caps = store.activeCapabilities
        let effort = store.currentEffort

        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(spacing: 18) {
                    Menu {
                        ForEach(store.settings.apiConfigs) { api in
                            Section(api.name) {
                                let models = api.models.isEmpty ? [api.model] : api.models
                                ForEach(models, id: \.self) { m in
                                    Button {
                                        Haptics.selection()
                                        store.selectModel(apiId: api.id, model: m)
                                    } label: {
                                        HStack {
                                            Text(m)
                                            if api.id == store.activeConfig.id && m == store.activeConfig.model {
                                                Image(systemName: "checkmark")
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    } label: {
                        HStack(spacing: 6) {
                            Text(store.activeConfig.model)
                                .font(.headline.weight(.semibold))
                                .foregroundStyle(.primary)
                            if caps.thinking {
                                Text(effort.label)
                                    .font(.subheadline.weight(.medium))
                                    .foregroundStyle(.secondary)
                            }
                            Image(systemName: "chevron.right")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(.secondary)
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 8)
                        .background(SolaTheme.cardSurface(for: colorScheme), in: Capsule())
                    }

                    if caps.thinking {
                        EffortStepSlider(
                            effort: effort,
                            accentColor: accent,
                            onAccentColor: store.onAccentColor(for: colorScheme),
                            onSelect: { newEffort in
                                if newEffort != store.currentEffort {
                                    Haptics.selection()
                                    store.applyEffort(newEffort)
                                }
                            }
                        )
                    }

                    VStack(spacing: 0) {
                        HStack {
                            Text("模型")
                                .foregroundStyle(.primary)
                            Spacer()
                            Menu {
                                ForEach(store.settings.apiConfigs) { api in
                                    Section(api.name) {
                                        let models = api.models.isEmpty ? [api.model] : api.models
                                        ForEach(models, id: \.self) { m in
                                            Button(m) {
                                                Haptics.selection()
                                                store.selectModel(apiId: api.id, model: m)
                                            }
                                        }
                                    }
                                }
                            } label: {
                                HStack(spacing: 4) {
                                    Text(store.activeConfig.model)
                                        .foregroundStyle(.secondary)
                                        .lineLimit(1)
                                    Image(systemName: "chevron.up.chevron.down")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                            }
                        }
                        .padding(.horizontal, 16)
                        .frame(minHeight: 48)

                        if store.canUseSearch {
                            Divider().padding(.leading, 16)
                            Toggle("智能搜索", isOn: Binding(
                                get: { store.settings.searchEnabled },
                                set: {
                                    Haptics.selection()
                                    store.settings.searchEnabled = $0
                                    store.saveSettings()
                                }
                            ))
                            .tint(accent)
                            .padding(.horizontal, 16)
                            .frame(minHeight: 48)
                        }

                        Divider().padding(.leading, 16)
                        Toggle("自动朗读", isOn: Binding(
                            get: { store.settings.autoRead },
                            set: {
                                Haptics.selection()
                                store.settings.autoRead = $0
                                store.saveSettings()
                            }
                        ))
                        .tint(accent)
                        .padding(.horizontal, 16)
                        .frame(minHeight: 48)
                    }
                    .background(SolaTheme.settingsCardSurface(for: colorScheme))
                    .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 24, style: .continuous)
                            .strokeBorder(SolaTheme.hairlineSeparator(for: colorScheme), lineWidth: 0.5)
                    )
                }
                .padding(.horizontal, 18)
                .padding(.top, 12)
                .padding(.bottom, 24)
            }
            .navigationTitle("模型与思考")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("完成") { dismiss() }
                }
            }
        }
        .presentationDetents([.medium])
        .presentationDragIndicator(.visible)
    }
}

private struct EffortStepSlider: View {
    let effort: ReasoningEffort
    let accentColor: Color
    let onAccentColor: Color
    let onSelect: (ReasoningEffort) -> Void

    @Environment(\.colorScheme) private var colorScheme
    private let steps = ReasoningEffort.allCases

    var body: some View {
        VStack(spacing: 8) {
            GeometryReader { geo in
                let width = max(1, geo.size.width)
                let thumbDiameter: CGFloat = 38
                let trackPadding: CGFloat = 4
                let minFill = thumbDiameter + trackPadding * 2
                let usable = max(1, width - minFill)
                let progress = CGFloat(effort.stepIndex) / 3.0
                let fillWidth = minFill + usable * progress

                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(SolaTheme.cardSurface(for: colorScheme))
                        .overlay(
                            Capsule().strokeBorder(SolaTheme.hairlineSeparator(for: colorScheme), lineWidth: 0.5)
                        )

                    Capsule()
                        .fill(accentColor)
                        .frame(width: fillWidth, height: 46)
                        .padding(.leading, trackPadding)
                        .overlay(alignment: .trailing) {
                            Circle()
                                .fill(onAccentColor)
                                .frame(width: thumbDiameter, height: thumbDiameter)
                                .shadow(color: Color.black.opacity(0.16), radius: 4, y: 1)
                                .padding(.trailing, trackPadding)
                        }
                        .animation(.spring(response: 0.28, dampingFraction: 0.8), value: effort)

                    HStack {
                        ForEach(steps) { step in
                            Spacer(minLength: 0)
                            Circle()
                                .fill(step.stepIndex < effort.stepIndex ? onAccentColor.opacity(0.6) : Color.secondary.opacity(0.45))
                                .frame(width: 6, height: 6)
                                .opacity(step == effort ? 0 : 1)
                            Spacer(minLength: 0)
                        }
                    }
                    .padding(.horizontal, 12)
                }
                .contentShape(Rectangle())
                .gesture(
                    DragGesture(minimumDistance: 0)
                        .onChanged { value in
                            let ratio = min(1, max(0, value.location.x / width))
                            let idx = Int((ratio * 3.0).rounded())
                            onSelect(ReasoningEffort.fromIndex(idx))
                        }
                )
            }
            .frame(height: 54)

            HStack {
                ForEach(steps) { step in
                    Button {
                        onSelect(step)
                    } label: {
                        Text(step.label)
                            .font(.footnote.weight(step == effort ? .semibold : .medium))
                            .foregroundStyle(step == effort ? .primary : .secondary)
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }
}

struct ComposerPlusPopover: View {
    @ObservedObject var store: SolaStore
    @Binding var photoItems: [PhotosPickerItem]
    let onPickCamera: () -> Void
    let onPickFiles: () -> Void
    let onDismiss: () -> Void

    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let caps = store.activeCapabilities
        let accent = store.accentColor(for: colorScheme)

        VStack(alignment: .leading, spacing: 0) {
            if caps.vision || caps.files {
                HStack(spacing: 10) {
                    quickMediaTile(title: "相机", symbol: "camera", action: onPickCamera)

                    PhotosPicker(selection: $photoItems, maxSelectionCount: 4, matching: .images) {
                        quickMediaTileLabel(title: "照片", symbol: "photo.on.rectangle")
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("照片")

                    quickMediaTile(title: "文件", symbol: "doc", action: onPickFiles)
                }
                .padding(.horizontal, 14)
                .padding(.top, 14)
                .padding(.bottom, 12)

                Divider()
                    .opacity(0.45)
                    .padding(.horizontal, 16)
            }

            VStack(spacing: 0) {
                if caps.thinking {
                    Button {
                        Haptics.selection()
                        store.settings.thinkingEnabled.toggle()
                        if store.settings.thinkingEnabled && store.settings.reasoningEffort == .off {
                            store.settings.reasoningEffort = .medium
                        }
                        store.saveSettings()
                    } label: {
                        HStack(spacing: 13) {
                            ThinkingGaugeView(effort: store.currentEffort, accentColor: accent)
                                .frame(width: 38, height: 38)
                                .background(Color.primary.opacity(0.06), in: Circle())
                            VStack(alignment: .leading, spacing: 1) {
                                Text("深度思考")
                                    .font(.system(size: 16, weight: .medium))
                                    .foregroundStyle(store.settings.thinkingEnabled ? accent : .primary)
                                Text(store.currentEffort.label)
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            if store.settings.thinkingEnabled {
                                Image(systemName: "checkmark")
                                    .font(.system(size: 14, weight: .semibold))
                                    .foregroundStyle(accent)
                            }
                        }
                        .padding(.horizontal, 14)
                        .frame(height: 54)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }

                if store.canUseSearch {
                    popoverRow(
                        title: "联网搜索",
                        symbol: "globe",
                        selected: store.settings.searchEnabled,
                        accent: accent
                    ) {
                        Haptics.selection()
                        store.settings.searchEnabled.toggle()
                        store.saveSettings()
                    }
                }

                if !store.compareOptions.isEmpty {
                    Menu {
                        if store.compareTarget != nil {
                            Button("关闭双模型对比", role: .destructive) {
                                store.compareTarget = nil
                                onDismiss()
                            }
                        }
                        ForEach(Array(store.compareOptions.enumerated()), id: \.offset) { _, opt in
                            Button("\(opt.model) · \(opt.api.name)") {
                                store.compareTarget = (opt.api.id, opt.model)
                                onDismiss()
                            }
                        }
                    } label: {
                        HStack(spacing: 13) {
                            Image(systemName: "rectangle.split.2x1")
                                .font(.system(size: 16, weight: .medium))
                                .frame(width: 38, height: 38)
                                .background(Color.primary.opacity(0.06), in: Circle())
                            Text("双模型对比")
                                .font(.system(size: 16, weight: .medium))
                            Spacer()
                            Text(store.compareTarget?.model ?? "关闭")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                        }
                        .foregroundStyle(store.compareTarget != nil ? accent : .primary)
                        .padding(.horizontal, 14)
                        .frame(height: 52)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }

                if let detectedUrl = store.detectedDraftURL {
                    popoverRow(title: "抓取链接正文", symbol: "link", selected: false, accent: accent) {
                        onDismiss()
                        store.readDetectedUrlIntoDraft(detectedUrl)
                    }
                }

                Menu {
                    Button {
                        Haptics.selection()
                        store.setPreset(nil)
                        onDismiss()
                    } label: {
                        HStack {
                            Text("默认助手")
                            if store.activePreset == nil { Image(systemName: "checkmark") }
                        }
                    }
                    ForEach(store.settings.promptPresets) { preset in
                        Button {
                            Haptics.selection()
                            store.setPreset(preset.id)
                            onDismiss()
                        } label: {
                            HStack {
                                Text(preset.name)
                                if store.activePreset?.id == preset.id { Image(systemName: "checkmark") }
                            }
                        }
                    }
                    Divider()
                    Button {
                        onDismiss()
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.16) {
                            store.showSettings = true
                        }
                    } label: {
                        Label("新建 / 管理提示词", systemImage: "slider.horizontal.3")
                    }
                } label: {
                    HStack(spacing: 13) {
                        Image(systemName: "sparkles")
                            .font(.system(size: 16, weight: .medium))
                            .frame(width: 38, height: 38)
                            .background(Color.primary.opacity(0.06), in: Circle())
                        Text("提示词预设")
                            .font(.system(size: 16, weight: .medium))
                        Spacer()
                        Text(store.activePreset?.name ?? "默认")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                    .foregroundStyle(store.activePreset != nil ? accent : .primary)
                    .padding(.horizontal, 14)
                    .frame(height: 52)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)

                Button {
                    Haptics.light()
                    onDismiss()
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.14) {
                        store.showModelSheet = true
                    }
                } label: {
                    HStack(spacing: 13) {
                        Image(systemName: "cpu")
                            .font(.system(size: 16, weight: .medium))
                            .frame(width: 38, height: 38)
                            .background(Color.primary.opacity(0.06), in: Circle())
                        Text("切换模型")
                            .font(.system(size: 16, weight: .medium))
                            .lineLimit(1)
                        Spacer()
                        Text(store.activeConfig.model)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                            .truncationMode(.middle)
                    }
                    .foregroundStyle(.primary)
                    .padding(.horizontal, 14)
                    .frame(height: 52)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)

                Button {
                    Haptics.selection()
                    store.toggleEphemeral()
                    onDismiss()
                } label: {
                    HStack(spacing: 13) {
                        TemporaryChatGlyph()
                            .stroke(style: StrokeStyle(lineWidth: 1.7, lineCap: .round, lineJoin: .round))
                            .frame(width: 17, height: 17)
                            .frame(width: 38, height: 38)
                            .background(Color.primary.opacity(0.06), in: Circle())
                        Text("无痕对话")
                            .font(.system(size: 16, weight: .medium))
                        Spacer()
                        if store.ephemeralMode {
                            Image(systemName: "checkmark")
                                .font(.system(size: 14, weight: .semibold))
                                .foregroundStyle(accent)
                        }
                    }
                    .foregroundStyle(store.ephemeralMode ? accent : .primary)
                    .padding(.horizontal, 14)
                    .frame(height: 52)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)

                if !store.isWelcome {
                    popoverRow(title: "开启新对话", symbol: "square.and.pencil", selected: false, accent: accent) {
                        store.newChat()
                        onDismiss()
                    }
                }
            }
            .padding(.vertical, 6)
        }
        .frame(width: 288)
        .background(
            SolaTheme.cardSurface(for: colorScheme).opacity(0.92),
            in: RoundedRectangle(cornerRadius: 32, style: .continuous)
        )
        .solaGlassRounded(32, interactive: true)
        .shadow(color: Color.black.opacity(colorScheme == .dark ? 0.45 : 0.14), radius: 22, y: 8)
    }

    private func quickMediaTile(title: String, symbol: String, action: @escaping () -> Void) -> some View {
        Button {
            Haptics.light()
            action()
        } label: {
            quickMediaTileLabel(title: title, symbol: symbol)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title)
    }

    private func quickMediaTileLabel(title: String, symbol: String) -> some View {
        VStack(spacing: 6) {
            Image(systemName: symbol)
                .font(.system(size: 19, weight: .medium))
                .foregroundStyle(.primary)
            Text(title)
                .font(.caption.weight(.medium))
                .foregroundStyle(.primary)
        }
        .frame(maxWidth: .infinity)
        .frame(height: 64)
        .background(Color.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .contentShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
    }

    private func popoverRow(
        title: String,
        symbol: String,
        selected: Bool,
        accent: Color,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: 13) {
                Image(systemName: symbol)
                    .font(.system(size: 16, weight: .medium))
                    .frame(width: 38, height: 38)
                    .background(Color.primary.opacity(0.06), in: Circle())
                Text(title)
                    .font(.system(size: 16, weight: .medium))
                Spacer()
                if selected {
                    Image(systemName: "checkmark")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(accent)
                }
            }
            .foregroundStyle(selected ? accent : .primary)
            .padding(.horizontal, 14)
            .frame(height: 52)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

struct CameraPickerSheet: UIViewControllerRepresentable {
    let onCapture: (UIImage) -> Void
    @Environment(\.dismiss) private var dismiss

    func makeCoordinator() -> Coordinator {
        Coordinator(onCapture: onCapture, dismiss: dismiss)
    }

    func makeUIViewController(context: Context) -> UIImagePickerController {
        let picker = UIImagePickerController()
        picker.sourceType = .camera
        picker.delegate = context.coordinator
        return picker
    }

    func updateUIViewController(_ uiViewController: UIImagePickerController, context: Context) {}

    final class Coordinator: NSObject, UINavigationControllerDelegate, UIImagePickerControllerDelegate {
        let onCapture: (UIImage) -> Void
        let dismiss: DismissAction

        init(onCapture: @escaping (UIImage) -> Void, dismiss: DismissAction) {
            self.onCapture = onCapture
            self.dismiss = dismiss
        }

        func imagePickerController(_ picker: UIImagePickerController, didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) {
            if let image = info[.originalImage] as? UIImage {
                onCapture(image)
            }
            dismiss()
        }

        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
            dismiss()
        }
    }
}

struct VoiceOverlayView: View {
    @ObservedObject var store: SolaStore
    @ObservedObject var speech: SpeechService
    @Environment(\.colorScheme) private var colorScheme
    @State private var isMuted = false

    var body: some View {
        let accent = store.accentColor(for: colorScheme)
        let onAccent = store.onAccentColor(for: colorScheme)
        let handsFree = store.settings.voiceService.handsFreeVoice
        let hasMessages = !store.currentMessages.isEmpty

        VStack(spacing: 16) {
            if hasMessages {
                ScrollViewReader { proxy in
                    ScrollView(showsIndicators: false) {
                        LazyVStack(alignment: .leading, spacing: 14) {
                            Color.clear.frame(height: 54)
                            ForEach(store.currentMessages) { msg in
                                HStack {
                                    if msg.role == .user { Spacer(minLength: 42) }
                                    Text(msg.content.isEmpty ? "…" : msg.content)
                                        .font(.system(size: 16))
                                        .lineSpacing(3)
                                        .foregroundStyle(.primary)
                                        .padding(msg.role == .user ? 12 : 0)
                                        .background(
                                            msg.role == .user ? SolaTheme.userBubbleSurface(for: colorScheme) : .clear,
                                            in: RoundedRectangle(cornerRadius: 18, style: .continuous)
                                        )
                                    if msg.role == .assistant { Spacer(minLength: 0) }
                                }
                                .id(msg.id)
                            }
                            Color.clear.frame(height: 6).id("voice-bottom")
                        }
                        .padding(.horizontal, 20)
                    }
                    .onChange(of: store.currentMessages.count) { _ in
                        withAnimation { proxy.scrollTo("voice-bottom", anchor: .bottom) }
                    }
                    .onChange(of: store.currentMessages.last?.content) { _ in
                        proxy.scrollTo("voice-bottom", anchor: .bottom)
                    }
                }
            } else {
                Spacer()
            }

            Button {
                if speech.isSpeaking || store.isStreaming {
                    Haptics.light()
                    speech.stopSpeaking()
                    store.stopStreaming()
                    if handsFree && !isMuted {
                        startHandsFreeCycle()
                    }
                }
            } label: {
                MetalVoiceOrb(
                    size: hasMessages ? 88 : 168,
                    accent: store.settings.accentPalette,
                    energy: speech.voiceEnergy
                )
            }
            .buttonStyle(.plain)
            .animation(.spring(response: 0.42, dampingFraction: 0.84), value: hasMessages)

            VStack(spacing: 10) {
                HStack(spacing: 10) {
                    Text(statusHeadline)
                        .font(.headline)
                        .foregroundStyle(.secondary)

                    Button {
                        Haptics.selection()
                        store.settings.voiceService.handsFreeVoice.toggle()
                        store.saveSettings()
                        if store.settings.voiceService.handsFreeVoice && !isMuted {
                            startHandsFreeCycle()
                        } else if !store.settings.voiceService.handsFreeVoice && speech.isRecording {
                            speech.cancelRecording()
                        }
                    } label: {
                        Text("免提连续对话")
                            .font(.caption.weight(.medium))
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .background(
                                handsFree ? accent.opacity(0.16) : SolaTheme.cardSurface(for: colorScheme),
                                in: Capsule()
                            )
                            .foregroundStyle(handsFree ? accent : .secondary)
                    }
                    .buttonStyle(.plain)
                }

                if !speech.transcript.isEmpty {
                    Text(speech.transcript)
                        .font(.body)
                        .multilineTextAlignment(.center)
                        .foregroundStyle(.primary)
                        .padding(.horizontal, 28)
                        .lineLimit(3)
                } else if let err = speech.errorMessage, !err.isEmpty {
                    Text(err)
                        .font(.footnote)
                        .foregroundStyle(.red)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 28)
                }
            }
            .frame(minHeight: hasMessages ? 52 : 76)

            if !hasMessages {
                Spacer()
            }

            HStack(spacing: 18) {
                Button {
                    Haptics.light()
                    if speech.isSpeaking || store.isStreaming {
                        speech.stopSpeaking()
                        store.stopStreaming()
                        if handsFree && !isMuted {
                            startHandsFreeCycle()
                        }
                    } else if handsFree {
                        isMuted.toggle()
                        if isMuted {
                            speech.cancelRecording()
                        } else {
                            startHandsFreeCycle()
                        }
                    } else if speech.isRecording {
                        speech.stopRecording()
                    } else {
                        startSingleTurnCapture()
                    }
                } label: {
                    Image(systemName: primaryMicSymbol)
                        .font(.system(size: 24, weight: .semibold))
                        .foregroundStyle(speech.isRecording ? .red : .primary)
                        .frame(width: 68, height: 68)
                        .contentShape(Circle())
                }
                .buttonStyle(.plain)
                .solaGlassCircle(interactive: true)
                .accessibilityLabel("按住说话")

                Button {
                    Haptics.light()
                    speech.deactivateVoiceModeSession()
                    store.voiceMode = false
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 20, weight: .semibold))
                        .foregroundStyle(onAccent)
                        .frame(width: 56, height: 56)
                        .background(accent, in: Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("切换至键盘")
            }
            .padding(.bottom, 32)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(SolaTheme.canvasBackground(for: colorScheme))
        .onAppear {
            speech.voiceModeActive = true
            isMuted = false
            if handsFree && !store.isStreaming && !speech.isSpeaking {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
                    if store.voiceMode && store.settings.voiceService.handsFreeVoice && !isMuted && !speech.isRecording {
                        startHandsFreeCycle()
                    }
                }
            }
        }
        .onDisappear {
            speech.deactivateVoiceModeSession()
        }
        .onChange(of: store.voiceReplyDidFinishTick) { _ in
            guard store.voiceMode,
                  store.settings.voiceService.handsFreeVoice,
                  !isMuted,
                  !store.isStreaming,
                  !speech.isSpeaking,
                  !speech.isRecording else { return }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
                if store.voiceMode && store.settings.voiceService.handsFreeVoice && !isMuted && !speech.isSpeaking && !speech.isRecording && !store.isStreaming {
                    startHandsFreeCycle()
                }
            }
        }
    }

    private var statusHeadline: String {
        if speech.isSpeaking { return "正在回复…（轻点球体可打断）" }
        if store.isStreaming { return "正在思考与生成…" }
        if isMuted { return "已静音（轻点恢复聆听）" }
        if speech.isRecording { return "正在聆听…" }
        return store.settings.voiceService.handsFreeVoice ? "免提待命中…" : "点按麦克风说话"
    }

    private var primaryMicSymbol: String {
        if speech.isSpeaking || store.isStreaming { return "hand.raised.fill" }
        if store.settings.voiceService.handsFreeVoice { return isMuted ? "mic.slash.fill" : "stop.fill" }
        return speech.isRecording ? "stop.fill" : "mic.fill"
    }

    private func startSingleTurnCapture() {
        speech.startRecording(
            handsFree: false,
            onPartial: { _ in },
            onFinal: { text in
                store.draftText = text
                store.sendCurrentDraft()
            }
        )
    }

    private func startHandsFreeCycle() {
        guard store.voiceMode, store.settings.voiceService.handsFreeVoice, !isMuted else { return }
        speech.startRecording(
            handsFree: true,
            onBargeIn: {
                store.stopStreaming()
            },
            onIdleRestart: {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) {
                    if store.voiceMode && store.settings.voiceService.handsFreeVoice && !isMuted && !speech.isSpeaking && !speech.isRecording && !store.isStreaming {
                        startHandsFreeCycle()
                    }
                }
            },
            onPartial: { _ in },
            onFinal: { text in
                store.draftText = text
                store.sendCurrentDraft()
            }
        )
    }
}

struct SelectTextSheet: View {
    let text: String
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                Text(text)
                    .font(.system(size: 17))
                    .lineSpacing(5)
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(20)
            }
            .navigationTitle("自由选字")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("完成") { dismiss() }
                }
            }
        }
        .presentationDetents([.medium, .large])
    }
}

struct ExpandedComposerSheet: View {
    @Binding var draftText: String
    let accentColor: Color
    let onAccentColor: Color
    let isEditing: Bool
    let onSend: () -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme
    @FocusState private var focused: Bool

    var body: some View {
        let canSend = !draftText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty

        VStack(spacing: 0) {
            HStack {
                Text(isEditing ? "编辑消息" : "全屏输入")
                    .font(.headline)
                    .foregroundStyle(.primary)
                Spacer()
                Button {
                    dismiss()
                } label: {
                    Image(systemName: "arrow.down.right.and.arrow.up.left")
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundStyle(.primary)
                        .frame(width: 44, height: 44)
                        .contentShape(Circle())
                }
                .buttonStyle(.plain)
                .solaGlassCircle(interactive: true)
                .accessibilityLabel("收起全屏输入")
            }
            .padding(.horizontal, 16)
            .padding(.top, 8)

            TextEditor(text: $draftText)
                .font(.system(size: 17))
                .scrollContentBackground(.hidden)
                .focused($focused)
                .padding(.horizontal, 16)
                .padding(.vertical, 8)

            HStack {
                Text("\(draftText.count) 字")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Spacer()
                Button {
                    Haptics.light()
                    onSend()
                } label: {
                    Image(systemName: "arrow.up")
                        .font(.system(size: 17, weight: .bold))
                        .foregroundStyle(onAccentColor)
                        .frame(width: 40, height: 40)
                        .background(canSend ? accentColor : Color.secondary.opacity(0.35), in: Circle())
                }
                .disabled(!canSend)
                .buttonStyle(.plain)
                .accessibilityLabel("发送消息")
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 18)
        }
        .background(SolaTheme.canvasBackground(for: colorScheme))
        .onAppear {
            focused = true
        }
    }
}
