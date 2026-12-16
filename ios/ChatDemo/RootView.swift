import SwiftUI
import UIKit

struct RootView: View {
    @ObservedObject var store: SolaStore
    @Environment(\.colorScheme) private var colorScheme
    @FocusState private var composerFocused: Bool

    @State private var dragTranslation: CGFloat = 0
    @State private var dragActive = false
    @State private var dragRejected = false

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
                // 下层：原生侧边栏抽屉，随进度平滑视差进入
                SidebarView(store: store)
                    .frame(width: drawerWidth)
                    .frame(maxHeight: .infinity)
                    .offset(x: (progress - 1) * 22)
                    .opacity(0.68 + progress * 0.32)
                    .allowsHitTesting(store.sidebarOpen && !dragActive)
                    .accessibilityHidden(!store.sidebarOpen)

                // 上层：主对话视图
                ZStack {
                    if store.voiceMode {
                        VoiceOverlayView(store: store, speech: store.speech)
                            .transition(.opacity.combined(with: .scale(scale: 0.98)))
                    } else {
                        mainChatArea(accent: accent)
                    }

                    // 抽屉打开时覆盖推开的主卡：点击任意区域或左上角 = 按钮收起抽屉
                    if store.sidebarOpen {
                        Color.white.opacity(colorScheme == .dark ? 0.06 : 0.08)
                            .ignoresSafeArea()
                            .contentShape(Rectangle())
                            .onTapGesture {
                                Haptics.light()
                                withAnimation(.spring(response: 0.34, dampingFraction: 0.86)) {
                                    store.sidebarOpen = false
                                }
                            }
                            .overlay(alignment: .topLeading) {
                                Button {
                                    Haptics.light()
                                    withAnimation(.spring(response: 0.34, dampingFraction: 0.86)) {
                                        store.sidebarOpen = false
                                    }
                                } label: {
                                    DrawerGlyphIcon()
                                        .foregroundStyle(.primary)
                                        .frame(width: 44, height: 44)
                                        .contentShape(Circle())
                                }
                                .buttonStyle(.plain)
                                .solaGlassCircle(interactive: true)
                                .accessibilityLabel("关闭边栏")
                                .padding(.leading, 16)
                                .padding(.top, 6)
                            }
                    }

                    // 顶部浮层顶栏（抽屉打开时由推开卡接管，不再重复显示）
                    if !store.sidebarOpen {
                        VStack {
                            topBarView
                                .padding(.top, 4)
                            Spacer(minLength: 0)
                        }
                    }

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
                .background(SolaTheme.canvasBackground(for: colorScheme))
                .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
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
            .animation(.easeInOut(duration: 0.2), value: store.voiceMode)
            .animation(.easeInOut(duration: 0.2), value: store.toastMessage)
        }
        .sheet(isPresented: $store.showSettings) {
            SettingsRootSheet(store: store)
                .tint(store.accentColor(for: colorScheme))
        }
        .sheet(isPresented: $store.showModelSheet) {
            ModelEffortSheet(store: store)
                .tint(store.accentColor(for: colorScheme))
        }
        .sheet(isPresented: $store.showPlusSheet) {
            ComposerPlusSheet(store: store)
                .tint(store.accentColor(for: colorScheme))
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
        .background(SolaTheme.canvasBackground(for: colorScheme))
        .safeAreaInset(edge: .bottom, spacing: 0) {
            composerInsetBar(accent: accent)
        }
    }

    private var welcomeCanvas: some View {
        VStack(spacing: 14) {
            Spacer(minLength: 48)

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

            if store.ephemeralMode {
                HStack(spacing: 6) {
                    Image(systemName: "eye.slash")
                        .font(.caption.weight(.semibold))
                    Text("无痕对话：本轮消息不会写入本地历史")
                        .font(.caption.weight(.medium))
                }
                .foregroundStyle(.secondary)
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(SolaTheme.cardSurface(for: colorScheme), in: Capsule())
                .padding(.top, 4)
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
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 20) {
                    // 为顶部悬浮玻璃顶栏预留安全顶部空间
                    Color.clear.frame(height: 58)

                    let messages = store.currentMessages
                    let lastAssistantId = messages.last(where: { $0.role == .assistant })?.id

                    ForEach(messages) { message in
                        MessageRowView(
                            message: message,
                            isLastAssistant: message.id == lastAssistantId,
                            isSpeakingThis: store.speech.isSpeaking && store.speech.speakingMessageId == message.id,
                            accentColor: accent,
                            onCopy: {
                                UIPasteboard.general.string = message.content
                                Haptics.light()
                                store.showToast("已复制")
                            },
                            onSpeak: {
                                store.speech.speak(message.content, messageId: message.id)
                            },
                            onRegenerate: {
                                store.regenerateLastAssistant()
                            }
                        )
                        .id(message.id)
                    }

                    Color.clear
                        .frame(height: 10)
                        .id("bottom-anchor")
                }
                .padding(.horizontal, 16)
            }
            .scrollDismissesKeyboard(.interactively)
            .onChange(of: store.currentMessages.count) { _ in
                withAnimation(.easeOut(duration: 0.25)) {
                    proxy.scrollTo("bottom-anchor", anchor: .bottom)
                }
            }
            .onChange(of: store.currentMessages.last?.content) { _ in
                proxy.scrollTo("bottom-anchor", anchor: .bottom)
            }
        }
    }

    // MARK: - Top Glass Bar

    private var topBarView: some View {
        SolaGlassContainer(spacing: 10) {
            HStack(spacing: 10) {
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
                    Button {
                        Haptics.light()
                        store.voiceMode = false
                        store.showSettings = true
                    } label: {
                        Image(systemName: "slider.horizontal.3")
                            .font(.system(size: 18, weight: .semibold))
                            .foregroundStyle(.primary)
                            .frame(width: 44, height: 44)
                            .contentShape(Circle())
                    }
                    .buttonStyle(.plain)
                    .solaGlassCircle(interactive: true)
                    .accessibilityLabel("语音设置")
                } else if store.isWelcome {
                    Button {
                        Haptics.light()
                        store.toggleEphemeral()
                    } label: {
                        Image(systemName: store.ephemeralMode ? "eye.slash.fill" : "eye.slash")
                            .font(.system(size: 18, weight: .semibold))
                            .solaSymbolMorph()
                            .foregroundStyle(.primary)
                            .frame(width: 44, height: 44)
                            .background(store.ephemeralMode ? Color.primary.opacity(0.12) : Color.clear, in: Circle())
                            .contentShape(Circle())
                    }
                    .buttonStyle(.plain)
                    .solaGlassCircle(interactive: true)
                    .accessibilityLabel(store.ephemeralMode ? "退出无痕对话" : "无痕对话")
                } else {
                    HStack(spacing: 0) {
                        Button {
                            Haptics.light()
                            store.settings.autoRead.toggle()
                            store.saveSettings()
                            store.showToast(store.settings.autoRead ? "已开启自动朗读" : "已关闭自动朗读")
                        } label: {
                            Image(systemName: store.settings.autoRead ? "speaker.wave.2.fill" : "speaker.slash.fill")
                                .font(.system(size: 17, weight: .semibold))
                                .solaSymbolMorph()
                                .foregroundStyle(.primary)
                                .frame(width: 36, height: 44)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(store.settings.autoRead ? "关闭自动朗读" : "开启自动朗读")

                        Button {
                            Haptics.light()
                            store.newChat()
                        } label: {
                            Image(systemName: "square.and.pencil")
                                .font(.system(size: 17, weight: .semibold))
                                .foregroundStyle(.primary)
                                .frame(width: 36, height: 44)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("开启新对话")
                    }
                    .padding(.horizontal, 6)
                    .solaGlassCapsule(interactive: true)
                }
            }
            .padding(.horizontal, 16)
        }
    }

    // MARK: - Bottom Native Liquid Glass Composer

    private func composerInsetBar(accent: Color) -> some View {
        let onAccent = store.onAccentColor(for: colorScheme)
        let hasText = !store.draftText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        let canvas = SolaTheme.canvasBackground(for: colorScheme)

        return SolaGlassContainer(spacing: 8) {
            HStack(alignment: .bottom, spacing: 6) {
                // 左侧 + 选项钮（不依赖 API Key 阻断）
                Button {
                    Haptics.light()
                    composerFocused = false
                    store.showPlusSheet = true
                } label: {
                    Image(systemName: "plus")
                        .font(.system(size: 19, weight: .medium))
                        .foregroundStyle(.primary)
                        .frame(width: 34, height: 36)
                        .contentShape(Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("更多选项")

                // 文本框：无割裂选中描边，搜索开关开启时不改变输入框形态
                TextField("发消息或按住说话", text: $store.draftText, axis: .vertical)
                    .font(.body)
                    .lineLimit(1...5)
                    .focused($composerFocused)
                    .submitLabel(.send)
                    .onSubmit {
                        if hasText && !store.isStreaming {
                            store.sendCurrentDraft()
                        }
                    }
                    .padding(.vertical, 7)

                // 思考深度仪表盘钮：动态指针 + 点击弹出 ModelEffortSheet
                Button {
                    Haptics.light()
                    composerFocused = false
                    store.showModelSheet = true
                } label: {
                    ThinkingGaugeView(effort: store.currentEffort, accentColor: accent)
                        .frame(width: 32, height: 36)
                        .contentShape(Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("模型与思考")

                // 语音听写麦克风（输入文字或回复流式期间隐藏，保持极简）
                if store.speech.isRecording || (!hasText && !store.isStreaming) {
                    Button {
                        Haptics.light()
                        if store.speech.isRecording {
                            store.speech.stopRecording()
                        } else if store.ensureApiKeyForSending() {
                            store.speech.startRecording(
                                onPartial: { partial in
                                    store.draftText = partial
                                },
                                onFinal: { finalText in
                                    store.draftText = finalText
                                }
                            )
                        }
                    } label: {
                        Image(systemName: store.speech.isRecording ? "stop.circle.fill" : "mic")
                            .font(.system(size: 18, weight: .medium))
                            .foregroundStyle(store.speech.isRecording ? .red : .primary)
                            .frame(width: 32, height: 36)
                            .contentShape(Circle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(store.speech.isRecording ? "停止听写" : "语音输入")
                }

                // 主圆按钮：停止 / 发送 / 沉浸语音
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
                        Image(systemName: "waveform")
                            .font(.system(size: 15, weight: .bold))
                            .foregroundStyle(onAccent)
                            .frame(width: 34, height: 34)
                            .background(accent, in: Circle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("开始语音")
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .frame(minHeight: 50)
            .solaGlassRounded(26, interactive: true)
            .padding(.horizontal, 12)
            .padding(.top, 4)
            .padding(.bottom, 10)
        }
        .background(
            LinearGradient(
                colors: [canvas.opacity(0), canvas.opacity(0.88), canvas],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea(edges: .bottom)
        )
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
