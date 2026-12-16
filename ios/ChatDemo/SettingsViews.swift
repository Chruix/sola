import SwiftUI

struct SettingsRootSheet: View {
    @ObservedObject var store: SolaStore
    @ObservedObject var speech: SpeechService
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme
    @State private var initialSection: String?

    init(store: SolaStore, initialSection: String? = nil) {
        self.store = store
        self.speech = store.speech
        self._initialSection = State(initialValue: initialSection)
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    HStack(spacing: 14) {
                        ZStack {
                            Circle()
                                .fill(store.accentColor(for: colorScheme))
                                .frame(width: 52, height: 52)
                            Text("S")
                                .font(.system(size: 24, weight: .bold))
                                .foregroundStyle(store.onAccentColor(for: colorScheme))
                        }
                        VStack(alignment: .leading, spacing: 3) {
                            Text("Sola 素语")
                                .font(.headline)
                            Text("本地优先 · 多模型原生客户端")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .padding(.vertical, 4)
                }

                Section("模型与接口") {
                    NavigationLink {
                        CurrentModelView(store: store)
                    } label: {
                        LabeledContent("当前模型") {
                            Text(store.activeConfig.model)
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                        }
                    }

                    NavigationLink {
                        ApiSettingsView(store: store)
                    } label: {
                        LabeledContent("模型与 API") {
                            Text(store.activeConfig.name)
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                        }
                    }

                    NavigationLink {
                        ModelParamsView(store: store)
                    } label: {
                        Text("基础模型参数")
                    }
                }

                Section("体验与外观") {
                    NavigationLink {
                        AppearanceSettingsView(store: store)
                    } label: {
                        LabeledContent("外观") {
                            Text(store.settings.themePreference.label)
                                .foregroundStyle(.secondary)
                        }
                    }

                    NavigationLink {
                        VoiceSettingsView(store: store, speech: speech)
                    } label: {
                        LabeledContent("语音与朗读") {
                            Text(store.settings.autoRead ? "自动朗读开启" : "手动朗读")
                                .foregroundStyle(.secondary)
                        }
                    }
                }

                Section("隐私与数据") {
                    NavigationLink {
                        PrivacySettingsView(store: store)
                    } label: {
                        LabeledContent("面容 ID 锁定") {
                            Text(store.settings.biometricLockEnabled ? "已开启" : "已关闭")
                                .foregroundStyle(.secondary)
                        }
                    }

                    NavigationLink {
                        DataSettingsView(store: store)
                    } label: {
                        LabeledContent("数据管理") {
                            Text("\(store.sessions.count) 条对话")
                                .foregroundStyle(.secondary)
                        }
                    }

                    NavigationLink {
                        AboutSettingsView()
                    } label: {
                        LabeledContent("关于 Sola") {
                            Text("0.2.0 (build 10)")
                                .foregroundStyle(.secondary)
                        }
                    }
                }
            }
            .listStyle(.insetGrouped)
            .navigationTitle("设置")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("关闭") { dismiss() }
                }
            }
        }
    }
}

// MARK: - 当前模型选择

struct CurrentModelView: View {
    @ObservedObject var store: SolaStore
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        List {
            ForEach(store.settings.apiConfigs) { api in
                Section(header: Text("\(api.name) · \(api.protocolType.shortLabel)")) {
                    let models = api.models.isEmpty ? [api.model] : api.models
                    ForEach(models, id: \.self) { modelName in
                        let selected = (api.id == store.activeConfig.id && modelName == store.activeConfig.model)
                        Button {
                            Haptics.selection()
                            store.selectModel(apiId: api.id, model: modelName)
                            dismiss()
                        } label: {
                            HStack {
                                Text(modelName)
                                    .foregroundStyle(.primary)
                                Spacer()
                                if selected {
                                    Image(systemName: "checkmark")
                                        .font(.body.weight(.semibold))
                                        .foregroundStyle(.tint)
                                }
                            }
                        }
                    }
                }
            }
        }
        .listStyle(.insetGrouped)
        .navigationTitle("当前模型")
        .navigationBarTitleDisplayMode(.inline)
    }
}

// MARK: - 模型与 API 管理

struct ApiSettingsView: View {
    @ObservedObject var store: SolaStore
    @Environment(\.colorScheme) private var colorScheme
    @State private var editingConfig: ApiConfig?
    @State private var showAddSheet = false

    var body: some View {
        List {
            Section {
                ForEach(store.settings.apiConfigs) { config in
                    let isActive = config.id == store.activeConfig.id
                    Button {
                        editingConfig = config
                    } label: {
                        HStack(spacing: 12) {
                            VStack(alignment: .leading, spacing: 4) {
                                HStack(spacing: 6) {
                                    Text(config.name)
                                        .font(.headline)
                                        .foregroundStyle(.primary)
                                    Text(config.protocolType.shortLabel)
                                        .font(.caption2.weight(.medium))
                                        .padding(.horizontal, 6)
                                        .padding(.vertical, 2)
                                        .background(Color.secondary.opacity(0.14), in: Capsule())
                                        .foregroundStyle(.secondary)
                                }
                                Text(config.origin)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                    .lineLimit(1)
                                Text("当前模型：\(config.model) · \(config.apiKey.isEmpty ? "未填写 Key" : "Key 已安全保存")")
                                    .font(.caption2)
                                    .foregroundStyle(.tertiary)
                                    .lineLimit(1)
                            }
                            Spacer()
                            if isActive {
                                Text("使用中")
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(.tint)
                            }
                            Image(systemName: "chevron.right")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(.tertiary)
                        }
                        .padding(.vertical, 2)
                    }
                    .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                        if store.settings.apiConfigs.count > 1 {
                            Button("删除", role: .destructive) {
                                store.deleteApiConfig(id: config.id)
                            }
                        }
                        if !isActive {
                            Button("设为当前") {
                                store.selectModel(apiId: config.id, model: config.model)
                            }
                            .tint(.accentColor)
                        }
                    }
                }
            } footer: {
                Text("API Key 仅在本机 Keychain / 应用私有保护存储中持久化，支持 HTTP/HTTPS 局域网中转网关直连，无浏览器跨域限制。")
            }

            Section {
                Button {
                    showAddSheet = true
                } label: {
                    Label("添加 API", systemImage: "plus.circle.fill")
                }
            }
        }
        .listStyle(.insetGrouped)
        .navigationTitle("模型与 API")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(item: $editingConfig) { config in
            ApiConfigEditorSheet(store: store, initialConfig: config, isNew: false)
                .tint(store.accentColor(for: colorScheme))
        }
        .sheet(isPresented: $showAddSheet) {
            let fresh = ApiConfig(
                id: "api-\(UUID().uuidString.prefix(8).lowercased())",
                name: "OpenAI 兼容",
                protocolType: .openai,
                origin: ApiProtocol.openai.defaultOrigin,
                apiKey: "",
                models: ApiProtocol.openai.defaultModels,
                model: ApiProtocol.openai.defaultModels[0]
            )
            ApiConfigEditorSheet(store: store, initialConfig: fresh, isNew: true)
                .tint(store.accentColor(for: colorScheme))
        }
    }
}

struct ApiConfigEditorSheet: View {
    @ObservedObject var store: SolaStore
    @Environment(\.dismiss) private var dismiss

    @State private var configId: String
    @State private var protocolType: ApiProtocol
    @State private var name: String
    @State private var origin: String
    @State private var apiKey: String
    @State private var modelsText: String
    @State private var showKey = false
    @State private var testingConnection = false
    @State private var fetchingModels = false
    @State private var statusMessage: String?
    @State private var statusIsError = false
    @State private var fetchedCandidates: [String] = []
    @State private var showModelPicker = false

    private let isNew: Bool

    init(store: SolaStore, initialConfig: ApiConfig, isNew: Bool) {
        self.store = store
        self.isNew = isNew
        _configId = State(initialValue: initialConfig.id)
        _protocolType = State(initialValue: initialConfig.protocolType)
        _name = State(initialValue: initialConfig.name)
        _origin = State(initialValue: initialConfig.origin)
        _apiKey = State(initialValue: initialConfig.apiKey)
        _modelsText = State(initialValue: initialConfig.models.joined(separator: ", "))
    }

    private func buildCandidateConfig() -> ApiConfig {
        let parsedModels = modelsText
            .split(separator: ",")
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
        let finalModels = parsedModels.isEmpty ? protocolType.defaultModels : parsedModels
        return ApiConfig(
            id: configId,
            name: name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? protocolType.shortLabel : name.trimmingCharacters(in: .whitespacesAndNewlines),
            protocolType: protocolType,
            origin: origin.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? protocolType.defaultOrigin : origin.trimmingCharacters(in: .whitespacesAndNewlines),
            apiKey: apiKey.trimmingCharacters(in: .whitespacesAndNewlines),
            models: finalModels,
            model: finalModels[0]
        )
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Picker("接口协议", selection: $protocolType) {
                        ForEach(ApiProtocol.allCases) { proto in
                            Text(proto.displayName).tag(proto)
                        }
                    }
                    .onChange(of: protocolType) { newProto in
                        if isNew {
                            name = newProto.shortLabel
                            origin = newProto.defaultOrigin
                            modelsText = newProto.defaultModels.joined(separator: ", ")
                        }
                    }
                } footer: {
                    Text(protocolType.protocolHint)
                }

                Section("服务配置") {
                    TextField("名称（如：我的中转）", text: $name)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()

                    TextField("API 地址（https://... 或 http://局域网IP:端口）", text: $origin)
                        .keyboardType(.URL)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()

                    HStack {
                        if showKey {
                            TextField("请输入 API Key", text: $apiKey)
                                .textInputAutocapitalization(.never)
                                .autocorrectionDisabled()
                        } else {
                            SecureField("请输入 API Key", text: $apiKey)
                                .textInputAutocapitalization(.never)
                                .autocorrectionDisabled()
                        }
                        Button {
                            showKey.toggle()
                        } label: {
                            Image(systemName: showKey ? "eye.slash" : "eye")
                                .foregroundStyle(.secondary)
                        }
                        .buttonStyle(.plain)
                    }
                }

                Section {
                    TextField("模型列表（逗号分隔）", text: $modelsText, axis: .vertical)
                        .lineLimit(2...4)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()

                    Button {
                        Task { await performFetchModels() }
                    } label: {
                        HStack {
                            Text("获取模型")
                            Spacer()
                            if fetchingModels {
                                ProgressView()
                            } else {
                                Image(systemName: "arrow.down.circle")
                            }
                        }
                    }
                    .disabled(fetchingModels || testingConnection)

                    Button {
                        Task { await performTestConnection() }
                    } label: {
                        HStack {
                            Text("测试连接")
                            Spacer()
                            if testingConnection {
                                ProgressView()
                            } else {
                                Image(systemName: "bolt.horizontal.circle")
                            }
                        }
                    }
                    .disabled(fetchingModels || testingConnection)
                } header: {
                    Text("模型")
                } footer: {
                    if let statusMessage {
                        Text(statusMessage)
                            .foregroundStyle(statusIsError ? Color.red : Color.green)
                    } else {
                        Text("多个模型请用英文逗号分隔；点击“获取模型”可从服务端多选。")
                    }
                }
            }
            .navigationTitle(isNew ? "添加 API" : "编辑 API")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("确定") {
                        store.saveApiConfig(buildCandidateConfig())
                        dismiss()
                    }
                }
            }
            .sheet(isPresented: $showModelPicker) {
                ModelPickerSheet(
                    candidates: fetchedCandidates,
                    initiallySelected: modelsText.split(separator: ",").map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }
                ) { selected in
                    modelsText = selected.joined(separator: ", ")
                }
            }
        }
    }

    @MainActor
    private func performTestConnection() async {
        testingConnection = true
        statusMessage = nil
        defer { testingConnection = false }
        do {
            let count = try await APIClient.testConnection(config: buildCandidateConfig())
            statusIsError = false
            statusMessage = "连接成功，检测到 \(count) 个可用模型。"
        } catch {
            statusIsError = true
            statusMessage = "连接失败：\(error.localizedDescription)"
        }
    }

    @MainActor
    private func performFetchModels() async {
        fetchingModels = true
        statusMessage = nil
        defer { fetchingModels = false }
        do {
            let models = try await APIClient.fetchModels(config: buildCandidateConfig())
            fetchedCandidates = models
            statusIsError = false
            statusMessage = "已获取 \(models.count) 个模型。"
            showModelPicker = true
        } catch {
            statusIsError = true
            statusMessage = "获取模型失败：\(error.localizedDescription)"
        }
    }
}

private struct ModelPickerSheet: View {
    let candidates: [String]
    let onConfirm: ([String]) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var selected: Set<String>
    @State private var query = ""

    init(candidates: [String], initiallySelected: [String], onConfirm: @escaping ([String]) -> Void) {
        self.candidates = candidates
        self.onConfirm = onConfirm
        let initialSet = Set(initiallySelected.filter { candidates.contains($0) })
        _selected = State(initialValue: initialSet.isEmpty ? Set(candidates.prefix(3)) : initialSet)
    }

    private var filtered: [String] {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if q.isEmpty { return candidates }
        return candidates.filter { $0.lowercased().contains(q) }
    }

    var body: some View {
        NavigationStack {
            List {
                ForEach(filtered, id: \.self) { id in
                    let isChecked = selected.contains(id)
                    Button {
                        if isChecked { selected.remove(id) } else { selected.insert(id) }
                    } label: {
                        HStack {
                            Text(id).foregroundStyle(.primary)
                            Spacer()
                            if isChecked {
                                Image(systemName: "checkmark")
                                    .foregroundStyle(.tint)
                            }
                        }
                    }
                }
            }
            .navigationTitle("选择模型")
            .navigationBarTitleDisplayMode(.inline)
            .searchable(text: $query, prompt: "筛选模型名称...")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("更新列表") {
                        let ordered = candidates.filter { selected.contains($0) }
                        onConfirm(ordered.isEmpty ? Array(candidates.prefix(1)) : ordered)
                        dismiss()
                    }
                    .disabled(selected.isEmpty)
                }
            }
        }
    }
}

// MARK: - 外观、参数、语音、隐私、数据、关于

struct AppearanceSettingsView: View {
    @ObservedObject var store: SolaStore
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        Form {
            Section("主题外观") {
                Picker("主题模式", selection: Binding(
                    get: { store.settings.themePreference },
                    set: {
                        store.settings.themePreference = $0
                        store.saveSettings()
                    }
                )) {
                    ForEach(ThemePreference.allCases) { theme in
                        Text(theme.label).tag(theme)
                    }
                }
                .pickerStyle(.segmented)
            }

            Section("强调色") {
                ForEach(AccentPalette.allCases) { palette in
                    let active = store.settings.accentPalette == palette
                    Button {
                        Haptics.selection()
                        store.settings.accentPalette = palette
                        store.saveSettings()
                    } label: {
                        HStack(spacing: 12) {
                            Circle()
                                .fill(palette.accentColor(for: colorScheme))
                                .frame(width: 22, height: 22)
                                .overlay(Circle().strokeBorder(Color.secondary.opacity(0.3), lineWidth: 0.5))
                            Text(palette.label)
                                .foregroundStyle(.primary)
                            Spacer()
                            if active {
                                Image(systemName: "checkmark")
                                    .foregroundStyle(.tint)
                            }
                        }
                    }
                }
            }
        }
        .navigationTitle("外观")
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct ModelParamsView: View {
    @ObservedObject var store: SolaStore
    @State private var tempText: String
    @State private var maxTokensText: String
    @State private var systemPrompt: String

    init(store: SolaStore) {
        self.store = store
        _tempText = State(initialValue: store.settings.modelParams.temperature.map { String($0) } ?? "")
        _maxTokensText = State(initialValue: store.settings.modelParams.maxTokens.map { String($0) } ?? "")
        _systemPrompt = State(initialValue: store.settings.modelParams.systemPrompt)
    }

    var body: some View {
        Form {
            Section {
                LabeledContent("温度 temperature") {
                    TextField("默认", text: $tempText)
                        .keyboardType(.decimalPad)
                        .multilineTextAlignment(.trailing)
                        .frame(maxWidth: 110)
                        .onChange(of: tempText) { val in
                            store.settings.modelParams.temperature = Double(val.trimmingCharacters(in: .whitespaces))
                            store.saveSettings()
                        }
                }

                LabeledContent("最大输出 Token") {
                    TextField("默认", text: $maxTokensText)
                        .keyboardType(.numberPad)
                        .multilineTextAlignment(.trailing)
                        .frame(maxWidth: 110)
                        .onChange(of: maxTokensText) { val in
                            store.settings.modelParams.maxTokens = Int(val.trimmingCharacters(in: .whitespaces))
                            store.saveSettings()
                        }
                }
            } header: {
                Text("生成参数")
            } footer: {
                Text("留空使用服务端默认值；数值支持度因模型而异。")
            }

            Section("系统提示词") {
                TextEditor(text: $systemPrompt)
                    .frame(minHeight: 110)
                    .onChange(of: systemPrompt) { val in
                        store.settings.modelParams.systemPrompt = val
                        store.saveSettings()
                    }
                Button("恢复默认提示词") {
                    systemPrompt = ModelParameters.defaultSystemPrompt
                    store.settings.modelParams.systemPrompt = ModelParameters.defaultSystemPrompt
                    store.saveSettings()
                }
            }
        }
        .navigationTitle("基础模型参数")
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct VoiceSettingsView: View {
    @ObservedObject var store: SolaStore
    @ObservedObject var speech: SpeechService

    var body: some View {
        Form {
            Section {
                Toggle("回复完成后自动朗读", isOn: Binding(
                    get: { store.settings.autoRead },
                    set: {
                        Haptics.selection()
                        store.settings.autoRead = $0
                        store.saveSettings()
                    }
                ))
            } footer: {
                Text("语音识别与朗读均直接调用系统 Speech / AVSpeechSynthesizer 引擎，无需额外配置语音 Key。")
            }

            Section("试听与控制") {
                Button {
                    speech.speak("你好，我是 Sola，当前系统朗读工作正常。", messageId: nil)
                } label: {
                    Label("试听系统朗读", systemImage: "speaker.wave.2")
                }
                if speech.isSpeaking {
                    Button("停止当前朗读", role: .destructive) {
                        speech.stopSpeaking()
                    }
                }
            }
        }
        .navigationTitle("语音与朗读")
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct PrivacySettingsView: View {
    @ObservedObject var store: SolaStore

    var body: some View {
        Form {
            Section {
                Toggle("面容 ID / 密码锁定 Sola", isOn: Binding(
                    get: { store.settings.biometricLockEnabled },
                    set: {
                        Haptics.selection()
                        store.settings.biometricLockEnabled = $0
                        store.saveSettings()
                    }
                ))
            } footer: {
                Text("开启后，每次冷启动或从后台切回前台时需验证面容 ID 或设备密码解锁。")
            }
        }
        .navigationTitle("隐私与锁定")
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct DataSettingsView: View {
    @ObservedObject var store: SolaStore
    @State private var confirmClear = false
    @State private var exportURL: URL?

    var body: some View {
        Form {
            Section("本机存储") {
                LabeledContent("历史会话数量") {
                    Text("\(store.sessions.count)")
                }
                if let exportURL {
                    ShareLink(item: exportURL) {
                        Label("分享 / 保存对话备份 (JSON)", systemImage: "square.and.arrow.up")
                    }
                } else {
                    Button {
                        prepareExport()
                    } label: {
                        Label("准备导出全部对话 (JSON)", systemImage: "square.and.arrow.up")
                    }
                    .disabled(store.sessions.isEmpty)
                }
            }

            Section {
                Button("清空所有历史对话", role: .destructive) {
                    confirmClear = true
                }
                .disabled(store.sessions.isEmpty)
            } footer: {
                Text("清空操作仅删除聊天记录，不会清除已配置的 API 服务与密钥。")
            }
        }
        .navigationTitle("数据管理")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear { prepareExport() }
        .confirmationDialog("确认清空所有对话？", isPresented: $confirmClear, titleVisibility: .visible) {
            Button("清空", role: .destructive) {
                store.clearAllSessions()
                exportURL = nil
            }
            Button("取消", role: .cancel) {}
        }
    }

    private func prepareExport() {
        guard !store.sessions.isEmpty,
              let data = SolaPersistence.exportBackupJSON(sessions: store.sessions) else {
            exportURL = nil
            return
        }
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("sola-sessions-backup.json")
        try? data.write(to: url, options: .atomic)
        exportURL = url
    }
}

struct AboutSettingsView: View {
    var body: some View {
        Form {
            Section {
                LabeledContent("应用名称") { Text("Sola（素语）") }
                LabeledContent("版本") { Text("0.2.0 (build 10)") }
                LabeledContent("技术架构") { Text("100% 原生 SwiftUI + Metal + Liquid Glass") }
                LabeledContent("数据策略") { Text("纯本地存储，不设账号系统与云端中继") }
            }
        }
        .navigationTitle("关于 Sola")
        .navigationBarTitleDisplayMode(.inline)
    }
}
