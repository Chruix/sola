import PhotosUI
import SwiftUI

struct ModelEffortSheet: View {
    @ObservedObject var store: SolaStore
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme
    @State private var showCustomSheet = false

    var body: some View {
        let accent = store.accentColor(for: colorScheme)
        let toggleTint = store.controlTint(for: colorScheme)
        let caps = store.activeCapabilities
        let levels = store.activeThinkingLevels
        let currentOption = store.currentEffortOption
        let levelSource = store.activeConfig.thinkingLevelSource(for: store.activeConfig.model)

        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(spacing: 16) {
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
                                .lineLimit(1)
                            if caps.thinking {
                                Text(currentOption.label)
                                    .font(.subheadline.weight(.medium))
                                    .foregroundStyle(.secondary)
                            }
                            Image(systemName: "chevron.right")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(.secondary)
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 8)
                        .background(SolaTheme.sheetCardSurface(for: colorScheme), in: Capsule())
                        .overlay(Capsule().strokeBorder(SolaTheme.hairlineSeparator(for: colorScheme), lineWidth: 0.5))
                    }

                    if caps.thinking {
                        EffortStepSlider(
                            levels: levels,
                            selected: currentOption,
                            accentColor: accent,
                            onAccentColor: store.onAccentColor(for: colorScheme),
                            onSelect: { newOption in
                                if newOption != store.currentEffortOption {
                                    Haptics.selection()
                                    store.selectThinkingLevel(newOption)
                                }
                            }
                        )

                        HStack(spacing: 8) {
                            Text("挡位来源：\(levelSource)")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                            Spacer()
                            Button {
                                Haptics.light()
                                store.refreshActiveModelMetadataIfNeeded(force: true)
                            } label: {
                                HStack(spacing: 4) {
                                    if store.isRefreshingMetadata {
                                        ProgressView().controlSize(.mini)
                                    } else {
                                        Image(systemName: "arrow.clockwise")
                                    }
                                    Text("刷新")
                                }
                                .font(.caption.weight(.medium))
                                .foregroundStyle(toggleTint)
                            }
                            .buttonStyle(.plain)

                            Text("·")
                                .font(.caption)
                                .foregroundStyle(.tertiary)

                            Button("自定义挡位") {
                                Haptics.light()
                                showCustomSheet = true
                            }
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(toggleTint)
                            .buttonStyle(.plain)
                        }
                        .padding(.horizontal, 4)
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
                            .tint(toggleTint)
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
                        .tint(toggleTint)
                        .padding(.horizontal, 16)
                        .frame(minHeight: 48)
                    }
                    .background(SolaTheme.sheetCardSurface(for: colorScheme))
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
            .background(SolaTheme.sheetCanvas(for: colorScheme).ignoresSafeArea())
            .navigationTitle("模型与思考")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("完成") { dismiss() }
                }
            }
            .onAppear {
                store.refreshActiveModelMetadataIfNeeded()
            }
            .sheet(isPresented: $showCustomSheet) {
                CustomThinkingLevelsSheet(store: store)
            }
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
    }
}

private struct EffortStepSlider: View {
    let levels: [ThinkingLevelOption]
    let selected: ThinkingLevelOption
    let accentColor: Color
    let onAccentColor: Color
    let onSelect: (ThinkingLevelOption) -> Void

    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let count = max(1, levels.count)
        let selectedIdx = levels.firstIndex(where: { $0.id == selected.id }) ?? 0

        VStack(spacing: 8) {
            GeometryReader { geo in
                let width = max(1, geo.size.width)
                let thumbDiameter: CGFloat = 38
                let trackPadding: CGFloat = 4
                let minFill = min(width, thumbDiameter + trackPadding * 2)
                let usable = max(1, width - minFill)
                let progress = count > 1 ? CGFloat(selectedIdx) / CGFloat(count - 1) : 1.0
                let fillWidth = count > 1 ? (minFill + usable * progress) : width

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
                        .animation(.spring(response: 0.28, dampingFraction: 0.8), value: selectedIdx)

                    if count > 1 {
                        HStack {
                            ForEach(0..<count, id: \.self) { idx in
                                Spacer(minLength: 0)
                                Circle()
                                    .fill(idx < selectedIdx ? onAccentColor.opacity(0.6) : Color.secondary.opacity(0.45))
                                    .frame(width: 6, height: 6)
                                    .opacity(idx == selectedIdx ? 0 : 1)
                                Spacer(minLength: 0)
                            }
                        }
                        .padding(.horizontal, 12)
                    }
                }
                .contentShape(Rectangle())
                .gesture(
                    DragGesture(minimumDistance: 0)
                        .onChanged { value in
                            guard count > 1 else { return }
                            let ratio = min(1, max(0, value.location.x / width))
                            let idx = min(count - 1, max(0, Int((ratio * CGFloat(count - 1)).rounded())))
                            onSelect(levels[idx])
                        }
                )
            }
            .frame(height: 54)

            HStack {
                ForEach(levels) { step in
                    Button {
                        onSelect(step)
                    } label: {
                        Text(step.label)
                            .font(.footnote.weight(step.id == selected.id ? .semibold : .medium))
                            .foregroundStyle(step.id == selected.id ? .primary : .secondary)
                            .lineLimit(1)
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }
}

struct CustomThinkingLevelsSheet: View {
    @ObservedObject var store: SolaStore
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme

    @State private var draftLevels: [ThinkingLevelOption] = []
    @State private var newLabel = ""
    @State private var newWireId = ""
    @State private var newBudgetText = ""

    var body: some View {
        let accent = store.accentColor(for: colorScheme)
        let modelId = store.activeConfig.model
        let apiId = store.activeConfig.id

        NavigationStack {
            List {
                Section("当前模型：\(modelId)") {
                    ForEach(draftLevels) { item in
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(item.label).font(.body.weight(.medium))
                                Text("参数值: \(item.id)\(item.budgetTokens.map { " · 预算 \($0) tokens" } ?? "")")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            if !item.isOff {
                                Button(role: .destructive) {
                                    draftLevels.removeAll { $0.id == item.id }
                                } label: {
                                    Image(systemName: "minus.circle.fill")
                                        .foregroundStyle(.red.opacity(0.85))
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                }

                Section("快速增减常见挡位") {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(ThinkingLevelOption.commonPresets) { preset in
                                let enabled = draftLevels.contains(where: { $0.id == preset.id })
                                Button {
                                    Haptics.selection()
                                    if enabled {
                                        draftLevels.removeAll { $0.id == preset.id }
                                    } else {
                                        draftLevels.append(preset)
                                    }
                                } label: {
                                    HStack(spacing: 4) {
                                        Image(systemName: enabled ? "checkmark.circle.fill" : "plus.circle")
                                        Text("\(preset.label)(\(preset.id))")
                                    }
                                    .font(.caption.weight(.medium))
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 6)
                                    .background(enabled ? accent.opacity(0.16) : Color.primary.opacity(0.06), in: Capsule())
                                    .foregroundStyle(enabled ? accent : .primary)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(.vertical, 4)
                    }
                }

                Section("添加自定义挡位") {
                    TextField("显示名称（如：深度推理）", text: $newLabel)
                    TextField("请求参数值（如：xhigh / max / high）", text: $newWireId)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    TextField("可选思考预算 Tokens（如：16384）", text: $newBudgetText)
                        .keyboardType(.numberPad)
                    Button("添加到列表") {
                        let wire = newWireId.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
                        guard !wire.isEmpty else { return }
                        let label = newLabel.trimmingCharacters(in: .whitespacesAndNewlines)
                        let budget = Int(newBudgetText.trimmingCharacters(in: .whitespacesAndNewlines))
                        let option = ThinkingLevelOption(id: wire, label: label.isEmpty ? wire.uppercased() : label, budgetTokens: budget)
                        draftLevels.removeAll { $0.id == option.id }
                        draftLevels.append(option)
                        newLabel = ""
                        newWireId = ""
                        newBudgetText = ""
                    }
                    .disabled(newWireId.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }

                Section {
                    Button("恢复为模型自动识别挡位", role: .destructive) {
                        store.setCustomThinkingLevels(nil, forApiId: apiId, model: modelId)
                        dismiss()
                    }
                }
            }
            .navigationTitle("自定义思考挡位")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("保存") {
                        store.setCustomThinkingLevels(draftLevels, forApiId: apiId, model: modelId)
                        dismiss()
                    }
                }
            }
            .onAppear {
                draftLevels = store.activeThinkingLevels
            }
        }
    }
}

struct ComposerPlusPopover: View {
    @ObservedObject var store: SolaStore
    let onPickCamera: () -> Void
    let onPickRecentPhotos: () -> Void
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
                    quickMediaTile(title: "照片", symbol: "photo.on.rectangle", action: onPickRecentPhotos)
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
                        if store.settings.thinkingEnabled && store.currentEffortOption.isOff {
                            if let first = store.activeThinkingLevels.first(where: { !$0.isOff }) {
                                store.selectThinkingLevel(first)
                            }
                        } else {
                            store.saveSettings()
                        }
                    } label: {
                        HStack(spacing: 13) {
                            ThinkingGaugeView(
                                progress: store.currentEffortProgress,
                                isActive: !store.currentEffortOption.isOff,
                                accentColor: accent
                            )
                                .frame(width: 38, height: 38)
                                .background(Color.primary.opacity(0.06), in: Circle())
                            VStack(alignment: .leading, spacing: 1) {
                                Text("深度思考")
                                    .font(.system(size: 16, weight: .medium))
                                    .foregroundStyle(store.settings.thinkingEnabled ? accent : .primary)
                                Text(store.currentEffortOption.label)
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
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isMuted = false
    @State private var showTranscript = false
    @State private var voiceDraft = ""
    @State private var collapseStarted: Date?
    @FocusState private var composerFocused: Bool

    private enum OrbCollapseCurve {
        static let duration: TimeInterval = 0.5
        private static let diameters = [594.0, 270, 162, 238, 256, 240, 236]
        private static let centers = [875.0, 1101, 1217, 1233, 1220, 1212, 1210]

        static func sample(elapsed: TimeInterval, fromSize: Double, fromY: Double, toSize: Double, toY: Double) -> (Double, Double) {
            guard elapsed.isFinite, elapsed > 0 else { return (fromSize, fromY) }
            guard elapsed < duration else { return (toSize, toY) }
            let pos = elapsed / duration * 6.0
            let idx = min(5, Int(pos))
            let frac = pos - Double(idx)
            let d = diameters[idx] + (diameters[idx + 1] - diameters[idx]) * frac
            let c = centers[idx] + (centers[idx + 1] - centers[idx]) * frac
            let dProg = (d - 594.0) / (236.0 - 594.0)
            let cProg = (c - 875.0) / (1210.0 - 875.0)
            return (
                max(1, fromSize + (toSize - fromSize) * dProg),
                fromY + (toY - fromY) * cProg
            )
        }
    }

    var body: some View {
        let handsFree = store.settings.voiceService.handsFreeVoice
        let hasMessages = !store.currentMessages.isEmpty
        let persona = SolaVoicePersona.resolve(store.settings.voicePersonaId)

        GeometryReader { geo in
            let fullHeight = geo.size.height + geo.safeAreaInsets.top + geo.safeAreaInsets.bottom
            let restingDiameter = 194.0
            let restingY = fullHeight * (420.0 / 852.0) - geo.safeAreaInsets.top - (store.showVoiceSettingsInOverlay ? 72.0 : 0)
            let compactDiameter = 86.0
            let compactY = 54.0

            ZStack {
                Color.black.ignoresSafeArea()

                if showTranscript && hasMessages {
                    ScrollViewReader { proxy in
                        ScrollView(showsIndicators: false) {
                            LazyVStack(alignment: .leading, spacing: 14) {
                                Color.clear.frame(height: 112)
                                ForEach(store.currentMessages) { msg in
                                    HStack {
                                        if msg.role == .user { Spacer(minLength: 44) }
                                        Text(msg.content.isEmpty ? "…" : msg.content)
                                            .font(.system(size: 16))
                                            .lineSpacing(3)
                                            .foregroundStyle(.white)
                                            .padding(.horizontal, msg.role == .user ? 14 : 0)
                                            .padding(.vertical, msg.role == .user ? 10 : 2)
                                            .background(
                                                msg.role == .user ? Color.white.opacity(0.14) : Color.clear,
                                                in: RoundedRectangle(cornerRadius: 18, style: .continuous)
                                            )
                                        if msg.role == .assistant { Spacer(minLength: 0) }
                                    }
                                    .id(msg.id)
                                }
                                Color.clear.frame(height: 16).id("voice-bottom")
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
                    .padding(.bottom, 108)
                    .transition(.opacity)
                }

                TimelineView(.animation(minimumInterval: 1.0 / 30.0, paused: collapseStarted == nil || reduceMotion)) { timeline in
                    let targetSize = (showTranscript && hasMessages) ? compactDiameter : restingDiameter
                    let targetY = (showTranscript && hasMessages) ? compactY : restingY
                    let sampled = collapseStarted.map { start in
                        OrbCollapseCurve.sample(
                            elapsed: timeline.date.timeIntervalSince(start),
                            fromSize: restingDiameter,
                            fromY: restingY,
                            toSize: targetSize,
                            toY: targetY
                        )
                    } ?? (targetSize, targetY)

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
                            size: sampled.0,
                            accent: store.settings.accentPalette,
                            energy: speech.voiceEnergy
                        )
                    }
                    .buttonStyle(.plain)
                    .position(x: geo.size.width / 2, y: sampled.1)
                }

                VStack {
                    Spacer()

                    if !showTranscript || !hasMessages {
                        VStack(spacing: 10) {
                            Text(statusHeadline)
                                .font(.system(size: 16, weight: .semibold))
                                .foregroundStyle(.white.opacity(0.75))

                            if !speech.transcript.isEmpty {
                                Text(speech.transcript)
                                    .font(.system(size: 18, weight: .medium))
                                    .multilineTextAlignment(.center)
                                    .foregroundStyle(.white)
                                    .padding(.horizontal, 28)
                                    .lineLimit(3)
                            } else if let latest = store.currentMessages.last,
                                      latest.role == .assistant,
                                      !latest.content.isEmpty,
                                      (speech.isSpeaking || store.isStreaming) {
                                Text(latest.content)
                                    .font(.system(size: 15))
                                    .multilineTextAlignment(.center)
                                    .foregroundStyle(.white.opacity(0.82))
                                    .padding(.horizontal, 28)
                                    .lineLimit(3)
                            } else if let err = speech.errorMessage, !err.isEmpty {
                                Text(err)
                                    .font(.footnote)
                                    .foregroundStyle(.red)
                                    .multilineTextAlignment(.center)
                                    .padding(.horizontal, 28)
                            } else {
                                Text("\(persona.name) · \(handsFree ? "免提实时对话" : "单轮按键说话")")
                                    .font(.caption)
                                    .foregroundStyle(.white.opacity(0.45))
                            }
                        }
                        .padding(.bottom, 28)
                    }

                    voiceControlsBar(handsFree: handsFree, hasMessages: hasMessages)
                        .padding(.horizontal, composerFocused ? 14 : 28)
                        .padding(.bottom, 28)
                }

                if store.showVoiceSettingsInOverlay {
                    Color.black.opacity(0.55)
                        .ignoresSafeArea()
                        .onTapGesture {
                            withAnimation(.snappy(duration: 0.24)) {
                                store.showVoiceSettingsInOverlay = false
                            }
                        }
                    VStack {
                        Spacer()
                        voiceInOverlaySettingsCard
                            .padding(.horizontal, 12)
                            .padding(.bottom, 16)
                    }
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                }
            }
        }
        .foregroundStyle(.white)
        .preferredColorScheme(.dark)
        .onAppear {
            speech.voiceModeActive = true
            speech.activeVoicePersonaId = store.settings.voicePersonaId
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
            store.showVoiceSettingsInOverlay = false
            speech.deactivateVoiceModeSession()
        }
        .onChange(of: showTranscript) { visible in
            if visible && !reduceMotion {
                collapseStarted = .now
                DispatchQueue.main.asyncAfter(deadline: .now() + OrbCollapseCurve.duration) {
                    collapseStarted = nil
                }
            }
        }
        .onChange(of: store.voiceReplyDidFinishTick) { _ in
            guard store.voiceMode,
                  store.settings.voiceService.handsFreeVoice,
                  !isMuted,
                  !store.isStreaming,
                  !speech.isSpeaking,
                  !speech.isRecording else { return }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.22) {
                if store.voiceMode && store.settings.voiceService.handsFreeVoice && !isMuted && !speech.isSpeaking && !speech.isRecording && !store.isStreaming {
                    startHandsFreeCycle()
                }
            }
        }
    }

    @ViewBuilder
    private func voiceControlsBar(handsFree: Bool, hasMessages: Bool) -> some View {
        HStack(spacing: 12) {
            if showTranscript {
                HStack(spacing: 8) {
                    TextField("补充文字提问…", text: $voiceDraft)
                        .font(.system(size: 16))
                        .foregroundStyle(.white)
                        .focused($composerFocused)
                        .submitLabel(.send)
                        .onSubmit {
                            let q = voiceDraft.trimmingCharacters(in: .whitespacesAndNewlines)
                            guard !q.isEmpty else { return }
                            voiceDraft = ""
                            composerFocused = false
                            speech.cancelRecording()
                            store.draftText = q
                            store.sendCurrentDraft()
                        }
                    if !voiceDraft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                        Button {
                            let q = voiceDraft.trimmingCharacters(in: .whitespacesAndNewlines)
                            voiceDraft = ""
                            composerFocused = false
                            speech.cancelRecording()
                            store.draftText = q
                            store.sendCurrentDraft()
                        } label: {
                            Image(systemName: "arrow.up")
                                .font(.system(size: 14, weight: .bold))
                                .foregroundStyle(.black)
                                .frame(width: 28, height: 28)
                                .background(.white, in: Circle())
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 14)
                .frame(height: 50)
                .background(Color.white.opacity(0.14), in: Capsule())
            }

            Button {
                Haptics.selection()
                withAnimation(.spring(response: 0.34, dampingFraction: 0.86)) {
                    showTranscript.toggle()
                }
            } label: {
                Image(systemName: showTranscript ? "bubble.left.and.text.bubble.right.fill" : "text.bubble")
                    .font(.system(size: 19, weight: .medium))
                    .foregroundStyle(showTranscript ? .black : .white)
                    .frame(width: 52, height: 52)
                    .background(showTranscript ? Color.white : Color.white.opacity(0.14), in: Circle())
            }
            .buttonStyle(.plain)
            .disabled(!hasMessages && !showTranscript)
            .opacity(hasMessages || showTranscript ? 1 : 0.45)
            .accessibilityLabel("语音文字记录")

            if !showTranscript {
                Spacer()
            }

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
                    .font(.system(size: 21, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(width: 56, height: 56)
                    .background(
                        (isMuted || speech.isRecording) && !handsFree ? Color.red :
                            (isMuted ? Color.red.opacity(0.85) : Color.white.opacity(0.16)),
                        in: Circle()
                    )
            }
            .buttonStyle(.plain)
            .accessibilityLabel("按住说话")

            Button {
                Haptics.light()
                store.showVoiceSettingsInOverlay = false
                speech.deactivateVoiceModeSession()
                store.voiceMode = false
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundStyle(.black)
                    .frame(width: 56, height: 56)
                    .background(.white, in: Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("切换至键盘")
        }
    }

    private var voiceInOverlaySettingsCard: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Text("语音通话设置")
                    .font(.headline)
                    .foregroundStyle(.white)
                Spacer()
                Button("完成") {
                    withAnimation(.snappy(duration: 0.22)) {
                        store.showVoiceSettingsInOverlay = false
                    }
                }
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.white)
            }

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 10) {
                    ForEach(SolaVoicePersona.all) { p in
                        let selected = store.settings.voicePersonaId == p.id
                        Button {
                            Haptics.selection()
                            store.settings.voicePersonaId = p.id
                            speech.activeVoicePersonaId = p.id
                            store.saveSettings()
                        } label: {
                            VStack(alignment: .leading, spacing: 3) {
                                Text(p.name)
                                    .font(.subheadline.weight(.semibold))
                                Text(p.subtitle)
                                    .font(.caption2)
                                    .opacity(0.75)
                            }
                            .foregroundStyle(selected ? .black : .white)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 10)
                            .background(selected ? Color.white : Color.white.opacity(0.12), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            Toggle("免提连续语音（说完自动发送）", isOn: Binding(
                get: { store.settings.voiceService.handsFreeVoice },
                set: {
                    Haptics.selection()
                    store.settings.voiceService.handsFreeVoice = $0
                    store.saveSettings()
                    if $0 && !isMuted && !speech.isSpeaking && !speech.isRecording {
                        startHandsFreeCycle()
                    } else if !$0 && speech.isRecording {
                        speech.cancelRecording()
                    }
                }
            ))
            .tint(store.controlTint(for: .dark))
        }
        .padding(20)
        .background(Color(white: 0.14), in: RoundedRectangle(cornerRadius: 28, style: .continuous))
    }

    private var statusHeadline: String {
        if speech.isSpeaking { return "正在回复…（轻点球体可打断）" }
        if store.isStreaming { return "正在思考回复…" }
        if isMuted { return "麦克风已静音" }
        if speech.isRecording { return "正在聆听…" }
        return store.settings.voiceService.handsFreeVoice ? "准备就绪，可直接开口" : "点按麦克风说话"
    }

    private var primaryMicSymbol: String {
        if speech.isSpeaking || store.isStreaming { return "hand.raised.fill" }
        if store.settings.voiceService.handsFreeVoice { return isMuted ? "mic.slash.fill" : "mic.fill" }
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
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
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

struct SearchSourcesSheet: View {
    let sources: [WebSearchResult]
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                LazyVStack(spacing: 12) {
                    ForEach(Array(sources.enumerated()), id: \.element.id) { idx, src in
                        Button {
                            if let url = URL(string: src.url) {
                                openURL(url)
                            }
                        } label: {
                            VStack(alignment: .leading, spacing: 8) {
                                HStack(spacing: 8) {
                                    if let iconStr = src.siteIcon, let iconURL = URL(string: iconStr),
                                       iconStr.hasPrefix("https://") {
                                        AsyncImage(url: iconURL) { phase in
                                            if case .success(let image) = phase {
                                                image
                                                    .resizable()
                                                    .scaledToFill()
                                                    .frame(width: 20, height: 20)
                                                    .clipShape(Circle())
                                            } else {
                                                DomainMonogramBadge(siteName: src.displaySiteName, seedIndex: idx, size: 20)
                                            }
                                        }
                                    } else {
                                        DomainMonogramBadge(siteName: src.displaySiteName, seedIndex: idx, size: 20)
                                    }

                                    Text(src.displaySiteName)
                                        .font(.caption.weight(.medium))
                                        .foregroundStyle(.secondary)
                                        .lineLimit(1)

                                    if let date = src.publishedAt, !date.isEmpty {
                                        Text("· \(date)")
                                            .font(.caption2)
                                            .foregroundStyle(.tertiary)
                                            .lineLimit(1)
                                    }

                                    Spacer()

                                    Text("#\(idx + 1)")
                                        .font(.caption2.monospacedDigit().weight(.semibold))
                                        .foregroundStyle(.secondary)
                                        .padding(.horizontal, 7)
                                        .padding(.vertical, 2)
                                        .background(SolaTheme.subtleSurface(for: colorScheme), in: Capsule())
                                }

                                Text(src.title)
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(.primary)
                                    .multilineTextAlignment(.leading)
                                    .lineLimit(2)

                                if !src.snippet.isEmpty {
                                    Text(src.snippet)
                                        .font(.footnote)
                                        .foregroundStyle(.secondary)
                                        .multilineTextAlignment(.leading)
                                        .lineLimit(3)
                                }
                            }
                            .padding(14)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(SolaTheme.sheetCardSurface(for: colorScheme), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: 18, style: .continuous)
                                    .strokeBorder(SolaTheme.hairlineSeparator(for: colorScheme), lineWidth: 0.5)
                            )
                        }
                        .buttonStyle(.plain)
                        .contextMenu {
                            Button {
                                UIPasteboard.general.string = src.url
                                Haptics.light()
                            } label: {
                                Label("复制链接", systemImage: "doc.on.doc")
                            }
                            if let url = URL(string: src.url) {
                                Button {
                                    openURL(url)
                                } label: {
                                    Label("在浏览器中打开", systemImage: "safari")
                                }
                            }
                        }
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 12)
                .padding(.bottom, 28)
            }
            .background(SolaTheme.sheetCanvas(for: colorScheme).ignoresSafeArea())
            .navigationTitle("搜索来源 (\(sources.count))")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("完成") { dismiss() }
                }
            }
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
    }
}
