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
                    // 顶部当前模型与当前强度摘要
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

                        if caps.search {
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
                    .background(SolaTheme.cardSurface(for: colorScheme))
                    .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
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

struct ComposerPlusSheet: View {
    @ObservedObject var store: SolaStore
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let caps = store.activeCapabilities
        let accent = store.accentColor(for: colorScheme)

        NavigationStack {
            List {
                if caps.thinking {
                    Toggle(isOn: Binding(
                        get: { store.settings.thinkingEnabled },
                        set: { enabled in
                            Haptics.selection()
                            store.settings.thinkingEnabled = enabled
                            if enabled && store.settings.reasoningEffort == .off {
                                store.settings.reasoningEffort = .medium
                            }
                            store.saveSettings()
                        }
                    )) {
                        Label("深度思考", systemImage: "atom")
                    }
                    .tint(accent)
                }

                if caps.search {
                    Toggle(isOn: Binding(
                        get: { store.settings.searchEnabled },
                        set: { enabled in
                            Haptics.selection()
                            store.settings.searchEnabled = enabled
                            store.saveSettings()
                        }
                    )) {
                        Label("智能搜索", systemImage: "globe")
                    }
                    .tint(accent)
                }

                Button {
                    dismiss()
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
                        store.showModelSheet = true
                    }
                } label: {
                    HStack {
                        Label("模型与思考强度", systemImage: "gauge.with.dots.needle.33percent")
                            .foregroundStyle(.primary)
                        Spacer()
                        Text(store.activeConfig.model)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                }

                Toggle(isOn: Binding(
                    get: { store.ephemeralMode },
                    set: { _ in
                        Haptics.selection()
                        store.toggleEphemeral()
                        dismiss()
                    }
                )) {
                    Label("无痕对话", systemImage: "eye.slash")
                }
                .tint(accent)

                Button {
                    store.newChat()
                    dismiss()
                } label: {
                    Label("开启新对话", systemImage: "square.and.pencil")
                        .foregroundStyle(.primary)
                }
            }
            .navigationTitle("对话选项")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("关闭") { dismiss() }
                }
            }
        }
        .presentationDetents([.medium])
        .presentationDragIndicator(.visible)
    }
}

struct VoiceOverlayView: View {
    @ObservedObject var store: SolaStore
    @ObservedObject var speech: SpeechService
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let accent = store.accentColor(for: colorScheme)
        let onAccent = store.onAccentColor(for: colorScheme)

        VStack(spacing: 24) {
            Spacer()

            MetalVoiceOrb(
                size: 168,
                accent: store.settings.accentPalette,
                energy: speech.voiceEnergy
            )

            VStack(spacing: 8) {
                Text(speech.isRecording ? "正在聆听..." : "点按或长按说话")
                    .font(.headline)
                    .foregroundStyle(.secondary)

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
            .frame(minHeight: 72)

            Spacer()

            HStack(spacing: 18) {
                Button {
                    Haptics.light()
                    speech.toggleRecording(onPartial: { _ in }, onFinal: { text in
                        store.voiceMode = false
                        store.draftText = text
                        store.sendCurrentDraft()
                    })
                } label: {
                    Image(systemName: speech.isRecording ? "stop.fill" : "mic.fill")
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
                    speech.cancelRecording()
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
    }
}
