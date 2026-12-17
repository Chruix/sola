import SwiftUI

struct SettingsRootSheet: View {
    @ObservedObject var store: SolaStore
    @ObservedObject var speech: SpeechService
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme

    init(store: SolaStore) {
        self.store = store
        self.speech = store.speech
    }

    var body: some View {
        let accent = store.accentColor(for: colorScheme)
        let onAccent = store.onAccentColor(for: colorScheme)

        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 22) {
                    VStack(spacing: 7) {
                        ZStack {
                            Circle()
                                .fill(accent)
                                .frame(width: 56, height: 56)
                            Text("S")
                                .font(.system(size: 24, weight: .bold))
                                .foregroundStyle(onAccent)
                        }
                        Text("Sola 素语")
                            .font(.system(size: 17, weight: .semibold))
                            .foregroundStyle(.primary)
                        Text("本地优先 · 纯原生客户端")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.top, 2)

                    VStack(alignment: .leading, spacing: 8) {
                        settingsSectionHeader("模型与对话")
                        SolaGroupCard {
                            NavigationLink {
                                ApiSettingsView(store: store)
                            } label: {
                                SolaSettingsRow(title: "模型与 API", icon: "cpu", detail: store.activeConfig.model)
                            }
                            SolaRowDivider()
                            NavigationLink {
                                ChatAndInputSettingsView(store: store)
                            } label: {
                                SolaSettingsRow(
                                    title: "对话与输入",
                                    icon: "bubble.left.and.text.bubble.right",
                                    detail: store.settings.returnKeySends ? "回车发送" : "回车换行"
                                )
                            }
                            SolaRowDivider()
                            NavigationLink {
                                PersonalizationView(store: store)
                            } label: {
                                SolaSettingsRow(
                                    title: "个性化与提示词库",
                                    icon: "sparkles",
                                    detail: store.activePreset?.name ?? "\(store.settings.promptPresets.count) 条预设"
                                )
                            }
                            SolaRowDivider()
                            NavigationLink {
                                VoiceSettingsView(store: store, speech: speech)
                            } label: {
                                SolaSettingsRow(
                                    title: "语音与朗读",
                                    icon: "waveform",
                                    detail: SolaVoicePersona.resolve(store.settings.voicePersonaId).name
                                )
                            }
                        }
                    }

                    VStack(alignment: .leading, spacing: 8) {
                        settingsSectionHeader("外观、安全与关于")
                        SolaGroupCard {
                            NavigationLink {
                                AppearanceSettingsView(store: store)
                            } label: {
                                SolaSettingsRow(
                                    title: "外观与字体",
                                    icon: "paintpalette",
                                    detail: "\(store.settings.themePreference.label) · \(store.settings.fontSize.label)",
                                    detailDot: accent
                                )
                            }
                            SolaRowDivider()
                            NavigationLink {
                                DataAndSecuritySettingsView(store: store)
                            } label: {
                                SolaSettingsRow(
                                    title: "数据与安全",
                                    icon: "lock.shield",
                                    detail: store.settings.biometricLockEnabled ? "面容锁定开启" : "\(store.sessions.count) 条对话"
                                )
                            }
                            SolaRowDivider()
                            NavigationLink {
                                AboutSettingsView()
                            } label: {
                                SolaSettingsRow(title: "关于 Sola", icon: "info.circle", detail: "0.2.0 (build 14)")
                            }
                        }
                    }
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 28)
            }
            .buttonStyle(.plain)
            .background(SolaTheme.settingsCanvas(for: colorScheme).ignoresSafeArea())
            .navigationTitle("设置")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("关闭") { dismiss() }
                }
            }
        }
    }

    private func settingsSectionHeader(_ title: String) -> some View {
        Text(title)
            .font(.system(size: 15, weight: .semibold))
            .foregroundStyle(.secondary)
            .padding(.leading, 16)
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
                                Text(modelName).foregroundStyle(.primary)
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

struct ChatAndInputSettingsView: View {
    @ObservedObject var store: SolaStore
    @Environment(\.colorScheme) private var colorScheme
    @State private var showCustomLevels = false

    var body: some View {
        let toggleTint = store.controlTint(for: colorScheme)

        Form {
            Section {
                Toggle("键盘右下角回车直接发送消息", isOn: Binding(
                    get: { store.settings.returnKeySends },
                    set: {
                        Haptics.selection()
                        store.settings.returnKeySends = $0
                        store.saveSettings()
                    }
                ))
                .tint(toggleTint)
            } header: {
                Text("输入交互")
            } footer: {
                Text("开启时按下键盘「发送」直接发出消息（可通过全屏编辑器多行输入）；关闭时回车插入换行。")
            }

            Section {
                NavigationLink {
                    LocationSettingsView(store: store)
                } label: {
                    LabeledContent("所在地区与实时时间") {
                        Text(store.settings.userLocation.displayLabel)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                }
            } header: {
                Text("实时时空上下文")
            } footer: {
                Text("Sola 会自动把设备当前本地日期、精确时间、星期与您设置的地区实时注入对话，解决时效性问答与本地生活查询不准的问题。")
            }

            Section("模型能力与搜索") {
                Button {
                    showCustomLevels = true
                } label: {
                    LabeledContent("思考挡位配置（\(store.activeConfig.model)）") {
                        Text("\(store.currentEffortOption.label) · \(store.activeConfig.thinkingLevelSource(for: store.activeConfig.model))")
                            .foregroundStyle(.secondary)
                    }
                }
                .foregroundStyle(.primary)

                NavigationLink {
                    ModelParamsView(store: store)
                } label: {
                    Text("基础模型参数与上下文预算")
                }

                NavigationLink {
                    SearchServiceSettingsView(store: store)
                } label: {
                    LabeledContent("联网搜索服务") {
                        Text(store.settings.searchService.provider == .builtin ? "内置（免配置）" : store.settings.searchService.provider.label)
                            .foregroundStyle(.secondary)
                    }
                }

                NavigationLink {
                    McpSettingsView(store: store)
                } label: {
                    LabeledContent("远程工具（HTTP MCP）") {
                        Text(store.settings.mcpConfig.enabled ? "已开启" : "已关闭")
                            .foregroundStyle(.secondary)
                    }
                }
            }
        }
        .navigationTitle("对话与输入")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $showCustomLevels) {
            CustomThinkingLevelsSheet(store: store)
        }
    }
}

struct LocationSettingsView: View {
    @ObservedObject var store: SolaStore

    var body: some View {
        let loc = store.settings.userLocation
        let provinces = UserLocation.chinaProvinces.map(\.name)
        let cities = UserLocation.cities(forProvince: loc.province)

        Form {
            Section("国家 / 地区") {
                Picker("国家 / 地区", selection: Binding(
                    get: { store.settings.userLocation.regionCode },
                    set: { newCode in
                        Haptics.selection()
                        store.settings.userLocation.regionCode = newCode
                        if newCode != "CN" {
                            store.settings.userLocation.province = ""
                            store.settings.userLocation.city = ""
                        }
                        store.saveSettings()
                    }
                )) {
                    ForEach(UserLocation.countryOptions, id: \.code) { opt in
                        Text(opt.name).tag(opt.code)
                    }
                }

                if loc.regionCode == "CN" {
                    Picker("省份 / 直辖市", selection: Binding(
                        get: { store.settings.userLocation.province },
                        set: { newProv in
                            Haptics.selection()
                            store.settings.userLocation.province = newProv
                            let available = UserLocation.cities(forProvince: newProv)
                            if available.count == 1 {
                                store.settings.userLocation.city = available[0]
                            } else if !available.contains(store.settings.userLocation.city) {
                                store.settings.userLocation.city = ""
                            }
                            store.saveSettings()
                        }
                    )) {
                        ForEach(provinces, id: \.self) { prov in
                            Text(prov).tag(prov == "不具体到省份" ? "" : prov)
                        }
                    }

                    if !cities.isEmpty && cities.count > 1 {
                        Picker("城市", selection: Binding(
                            get: { store.settings.userLocation.city },
                            set: { newCity in
                                Haptics.selection()
                                store.settings.userLocation.city = newCity
                                store.saveSettings()
                            }
                        )) {
                            Text("不具体到城市").tag("")
                            ForEach(cities, id: \.self) { city in
                                Text(city).tag(city)
                            }
                        }
                    }
                } else if loc.regionCode != "AUTO" {
                    TextField("城市或详细位置（可选，如 Tokyo / London）", text: Binding(
                        get: { store.settings.userLocation.customLabel },
                        set: {
                            store.settings.userLocation.customLabel = $0
                            store.saveSettings()
                        }
                    ))
                    .autocorrectionDisabled()
                }
            }

            Section {
                Text(UserLocation.currentTemporalContext(location: store.settings.userLocation))
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .textSelection(.enabled)
            } header: {
                Text("当前注入模型的实时上下文")
            } footer: {
                Text("日期与时间始终实时读取系统时钟与当前时区；地区信息仅保存在本机并随每次对话发往当前选定模型。")
            }
        }
        .navigationTitle("所在地区设置")
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct DataAndSecuritySettingsView: View {
    @ObservedObject var store: SolaStore
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let toggleTint = store.controlTint(for: colorScheme)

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
                .tint(toggleTint)
            } header: {
                Text("访问保护")
            } footer: {
                Text("开启后，冷启动或从后台切回前台时需验证面容 ID 或设备密码解锁。")
            }

            Section("同步与备份") {
                NavigationLink {
                    SyncSettingsView(store: store)
                } label: {
                    LabeledContent("加密云同步 (WebDAV)") {
                        Text(store.settings.syncConfig.enabled ? "已启用" : "未启用")
                            .foregroundStyle(.secondary)
                    }
                }

                NavigationLink {
                    DataSettingsView(store: store)
                } label: {
                    LabeledContent("数据导出、导入与清理") {
                        Text("\(store.sessions.count) 条对话")
                            .foregroundStyle(.secondary)
                    }
                }
            }
        }
        .navigationTitle("数据与安全")
        .navigationBarTitleDisplayMode(.inline)
    }
}

// MARK: - 模型与 API 管理 + 本机发现

struct ApiSettingsView: View {
    @ObservedObject var store: SolaStore
    @Environment(\.colorScheme) private var colorScheme
    @State private var editingConfig: ApiConfig?
    @State private var showAddSheet = false
    @State private var showCustomLevels = false
    @State private var discovering = false
    @State private var discoveryStatus: String?

    var body: some View {
        List {
            Section("当前对话模型") {
                NavigationLink {
                    CurrentModelView(store: store)
                } label: {
                    LabeledContent("切换模型") {
                        Text(store.activeConfig.model)
                            .foregroundStyle(.secondary)
                    }
                }
                Button {
                    showCustomLevels = true
                } label: {
                    LabeledContent("当前模型思考挡位") {
                        Text("\(store.activeThinkingLevels.count) 档（\(store.activeConfig.thinkingLevelSource(for: store.activeConfig.model))）")
                            .foregroundStyle(.secondary)
                    }
                }
                .foregroundStyle(.primary)
            }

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
                Text("API Key 仅在本机 Keychain / 应用私有保护存储中持久化，原生 URLSession 支持局域网中转直连，无 CORS 限制。")
            }

            Section {
                Button {
                    showAddSheet = true
                } label: {
                    Label("添加 API", systemImage: "plus.circle.fill")
                }

                Button {
                    Task { await runLocalDiscovery() }
                } label: {
                    HStack {
                        Label("探测本机模型 (Ollama / LM Studio)", systemImage: "antenna.radiowaves.left.and.right")
                        Spacer()
                        if discovering { ProgressView() }
                    }
                }
                .disabled(discovering)
            } footer: {
                if let discoveryStatus {
                    Text(discoveryStatus)
                }
            }
        }
        .listStyle(.insetGrouped)
        .navigationTitle("模型与 API")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(item: $editingConfig) { config in
            ApiConfigEditorSheet(store: store, initialConfig: config, isNew: false)
                .tint(.primary)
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
                .tint(.primary)
        }
        .sheet(isPresented: $showCustomLevels) {
            CustomThinkingLevelsSheet(store: store)
        }
    }

    @MainActor
    private func runLocalDiscovery() async {
        discovering = true
        discoveryStatus = nil
        defer { discovering = false }
        let found = await LocalDiscoveryService.discoverProviders()
        if found.isEmpty {
            discoveryStatus = "未在 127.0.0.1:11434 或 1234 检测到本机模型服务。"
        } else {
            let added = store.addDiscoveredConfigs(found)
            discoveryStatus = "探测到 \(found.count) 个本机服务，新增 \(added) 项配置。"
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
    @State private var fetchedMetadata: [String: ModelMetadata] = [:]
    @State private var showModelPicker = false

    private let isNew: Bool
    private let existingMetadata: [String: ModelMetadata]
    private let existingCustomLevels: [String: [ThinkingLevelOption]]

    init(store: SolaStore, initialConfig: ApiConfig, isNew: Bool) {
        self.store = store
        self.isNew = isNew
        self.existingMetadata = initialConfig.modelMetadata
        self.existingCustomLevels = initialConfig.customThinkingLevels
        _configId = State(initialValue: initialConfig.id)
        _protocolType = State(initialValue: initialConfig.protocolType)
        _name = State(initialValue: initialConfig.name)
        _origin = State(initialValue: initialConfig.origin)
        _apiKey = State(initialValue: initialConfig.apiKey)
        _modelsText = State(initialValue: initialConfig.models.joined(separator: ", "))
        _fetchedMetadata = State(initialValue: initialConfig.modelMetadata)
    }

    private func buildCandidateConfig() -> ApiConfig {
        let parsedModels = modelsText
            .split(separator: ",")
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
        let finalModels = parsedModels.isEmpty ? protocolType.defaultModels : parsedModels
        let mergedMeta = existingMetadata.merging(fetchedMetadata) { _, newest in newest }
        return ApiConfig(
            id: configId,
            name: name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? protocolType.shortLabel : name.trimmingCharacters(in: .whitespacesAndNewlines),
            protocolType: protocolType,
            origin: origin.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? protocolType.defaultOrigin : origin.trimmingCharacters(in: .whitespacesAndNewlines),
            apiKey: apiKey.trimmingCharacters(in: .whitespacesAndNewlines),
            models: finalModels,
            model: finalModels[0],
            modelMetadata: mergedMeta,
            customThinkingLevels: existingCustomLevels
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
            let fetched = try await APIClient.fetchModelsWithMetadata(config: buildCandidateConfig())
            fetchedCandidates = fetched.models
            fetchedMetadata = fetched.metadata
            store.applyFetchedMetadata(fetched.metadata, forApiId: configId)
            statusIsError = false
            statusMessage = "已获取 \(fetched.models.count) 个模型并同步思考挡位参数。"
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
                                Image(systemName: "checkmark").foregroundStyle(.tint)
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

// MARK: - 外观、字体大小与聊天背景

struct AppearanceSettingsView: View {
    @ObservedObject var store: SolaStore
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let toggleTint = store.controlTint(for: colorScheme)

        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 24) {
                VStack(alignment: .leading, spacing: 8) {
                    Text("主题与字体")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(.secondary)
                        .padding(.leading, 16)
                    SolaGroupCard {
                        Menu {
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
                        } label: {
                            SolaSettingsRow(
                                title: "主题模式",
                                icon: colorScheme == .dark ? "moon" : "sun.max",
                                detail: store.settings.themePreference.label,
                                chevron: false,
                                pickerIndicator: true
                            )
                        }
                        SolaRowDivider()
                        Menu {
                            Picker("正文字号", selection: Binding(
                                get: { store.settings.fontSize },
                                set: {
                                    store.settings.fontSize = $0
                                    store.saveSettings()
                                }
                            )) {
                                ForEach(FontSizePreference.allCases) { size in
                                    Text(size.label).tag(size)
                                }
                            }
                        } label: {
                            SolaSettingsRow(
                                title: "正文字号",
                                icon: "textformat.size",
                                detail: store.settings.fontSize.label,
                                chevron: false,
                                pickerIndicator: true
                            )
                        }
                    }
                }

                VStack(alignment: .leading, spacing: 10) {
                    Text("聊天氛围背景")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(.secondary)
                        .padding(.leading, 16)
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 12) {
                            ForEach(ChatBackgroundPreset.allCases) { bg in
                                let selected = store.settings.chatBackground == bg
                                let swatch = bg.previewSwatchColors(for: colorScheme)
                                Button {
                                    Haptics.selection()
                                    store.settings.chatBackground = bg
                                    store.saveSettings()
                                } label: {
                                    VStack(spacing: 8) {
                                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                                            .fill(
                                                LinearGradient(
                                                    colors: swatch,
                                                    startPoint: .top,
                                                    endPoint: .bottom
                                                )
                                            )
                                            .frame(width: 72, height: 92)
                                            .overlay(
                                                RoundedRectangle(cornerRadius: 16, style: .continuous)
                                                    .strokeBorder(
                                                        selected ? toggleTint : SolaTheme.hairlineSeparator(for: colorScheme),
                                                        lineWidth: selected ? 2 : 0.6
                                                    )
                                            )
                                            .overlay(alignment: .bottomTrailing) {
                                                if selected {
                                                    Image(systemName: "checkmark.circle.fill")
                                                        .font(.system(size: 16))
                                                        .foregroundStyle(toggleTint)
                                                        .padding(6)
                                                }
                                            }
                                        Text(bg.label)
                                            .font(.caption.weight(selected ? .semibold : .regular))
                                            .foregroundStyle(selected ? .primary : .secondary)
                                    }
                                }
                                .buttonStyle(.plain)
                                .accessibilityLabel(bg.label)
                            }
                        }
                        .padding(.horizontal, 4)
                    }
                }

                VStack(alignment: .leading, spacing: 8) {
                    Text("强调色")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(.secondary)
                        .padding(.leading, 16)
                    SolaGroupCard {
                        ForEach(Array(AccentPalette.allCases.enumerated()), id: \.element.id) { idx, palette in
                            if idx > 0 { SolaRowDivider() }
                            let active = store.settings.accentPalette == palette
                            let paletteColor = palette.accentColor(for: colorScheme)
                            let tintColor = palette.controlTint(for: colorScheme)
                            Button {
                                Haptics.selection()
                                store.settings.accentPalette = palette
                                store.saveSettings()
                            } label: {
                                HStack(spacing: 14) {
                                    ZStack {
                                        Circle()
                                            .fill(paletteColor)
                                            .frame(width: 24, height: 24)
                                            .overlay(Circle().strokeBorder(SolaTheme.hairlineSeparator(for: colorScheme), lineWidth: 0.5))
                                        Circle()
                                            .strokeBorder(tintColor.opacity(0.65), lineWidth: 1.5)
                                            .frame(width: 30, height: 30)
                                    }
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(palette.label)
                                            .font(.system(size: 17))
                                            .foregroundStyle(.primary)
                                        Text(palette.subtitle)
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                    }
                                    Spacer()
                                    if active {
                                        Image(systemName: "checkmark")
                                            .font(.body.weight(.semibold))
                                            .foregroundStyle(tintColor)
                                    }
                                }
                                .padding(.horizontal, 18)
                                .frame(minHeight: 58)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel(palette.label)
                        }
                    }
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 12)
            .padding(.bottom, 28)
        }
        .buttonStyle(.plain)
        .background(SolaTheme.settingsCanvas(for: colorScheme).ignoresSafeArea())
        .navigationTitle("外观与字体")
        .navigationBarTitleDisplayMode(.inline)
    }
}

// MARK: - 个性化与系统提示词预设库

struct PersonalizationView: View {
    @ObservedObject var store: SolaStore
    @Environment(\.colorScheme) private var colorScheme
    @State private var editingPreset: SystemPromptPreset?
    @State private var showNewPreset = false

    var body: some View {
        let accent = store.accentColor(for: colorScheme)
        let activeId = store.activePreset?.id

        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 20) {
                SolaGroupCard {
                    Button {
                        Haptics.selection()
                        store.setDefaultPreset(nil)
                        store.setPreset(nil)
                    } label: {
                        HStack(spacing: 12) {
                            VStack(alignment: .leading, spacing: 3) {
                                Text("默认助手（无预设）")
                                    .font(.system(size: 17, weight: .medium))
                                    .foregroundStyle(.primary)
                                Text(store.settings.modelParams.systemPrompt)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                    .lineLimit(1)
                            }
                            Spacer()
                            if activeId == nil {
                                Image(systemName: "checkmark")
                                    .font(.body.weight(.semibold))
                                    .foregroundStyle(accent)
                            }
                        }
                        .padding(.horizontal, 18)
                        .padding(.vertical, 12)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)

                    ForEach(store.settings.promptPresets) { preset in
                        SolaRowDivider()
                        HStack(spacing: 10) {
                            Button {
                                Haptics.selection()
                                store.setDefaultPreset(preset.id)
                                store.setPreset(preset.id)
                                store.showToast("已启用预设：\(preset.name)")
                            } label: {
                                HStack(spacing: 10) {
                                    VStack(alignment: .leading, spacing: 3) {
                                        HStack(spacing: 6) {
                                            Text(preset.name)
                                                .font(.system(size: 17, weight: .medium))
                                                .foregroundStyle(.primary)
                                            if activeId == preset.id {
                                                Text("使用中")
                                                    .font(.caption2.weight(.semibold))
                                                    .foregroundStyle(accent)
                                                    .padding(.horizontal, 7)
                                                    .padding(.vertical, 2)
                                                    .background(accent.opacity(0.14), in: Capsule())
                                            }
                                        }
                                        Text(preset.content)
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                            .lineLimit(2)
                                    }
                                    Spacer()
                                    if activeId == preset.id {
                                        Image(systemName: "checkmark")
                                            .font(.body.weight(.semibold))
                                            .foregroundStyle(accent)
                                    }
                                }
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)

                            Button {
                                editingPreset = preset
                            } label: {
                                Image(systemName: "pencil")
                                    .font(.subheadline)
                                    .foregroundStyle(.secondary)
                                    .frame(width: 32, height: 32)
                                    .background(Color.primary.opacity(0.06), in: Circle())
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel("编辑 \(preset.name)")

                            Button(role: .destructive) {
                                if store.settings.activePromptPresetId == preset.id {
                                    store.setDefaultPreset(nil)
                                }
                                store.settings.promptPresets.removeAll { $0.id == preset.id }
                                store.saveSettings()
                            } label: {
                                Image(systemName: "trash")
                                    .font(.subheadline)
                                    .foregroundStyle(.red.opacity(0.85))
                                    .frame(width: 32, height: 32)
                                    .background(Color.red.opacity(0.08), in: Circle())
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel("删除 \(preset.name)")
                        }
                        .padding(.horizontal, 18)
                        .padding(.vertical, 12)
                    }
                }

                SolaGroupCard {
                    Button {
                        showNewPreset = true
                    } label: {
                        SolaSettingsRow(title: "新建提示词", icon: "plus.circle.fill", chevron: false)
                    }
                    .buttonStyle(.plain)
                }

                Text("轻点预设即可立即启用；在聊天中点按「+ → 提示词预设」或输入 `/` 亦可快速切换，支持变量 {{date}}、{{time}}、{{model}}。")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 16)
            }
            .padding(.horizontal, 16)
            .padding(.top, 12)
            .padding(.bottom, 28)
        }
        .background(SolaTheme.settingsCanvas(for: colorScheme).ignoresSafeArea())
        .navigationTitle("个性化与提示词库")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $showNewPreset) {
            PresetEditorSheet(preset: SystemPromptPreset(name: "", content: "")) { saved in
                store.settings.promptPresets.append(saved)
                store.setDefaultPreset(saved.id)
                store.setPreset(saved.id)
                store.saveSettings()
            }
            .tint(.primary)
        }
        .sheet(item: $editingPreset) { preset in
            PresetEditorSheet(preset: preset) { saved in
                if let idx = store.settings.promptPresets.firstIndex(where: { $0.id == saved.id }) {
                    store.settings.promptPresets[idx] = saved
                    store.saveSettings()
                }
            }
            .tint(.primary)
        }
    }
}

private struct PresetEditorSheet: View {
    let initialPreset: SystemPromptPreset
    let onSave: (SystemPromptPreset) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var name: String
    @State private var content: String

    init(preset: SystemPromptPreset, onSave: @escaping (SystemPromptPreset) -> Void) {
        self.initialPreset = preset
        self.onSave = onSave
        _name = State(initialValue: preset.name)
        _content = State(initialValue: preset.content)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("预设名称") {
                    TextField("例如：代码架构师 / 英文润色", text: $name)
                }
                Section {
                    TextEditor(text: $content)
                        .frame(minHeight: 160)
                } header: {
                    Text("提示词内容")
                } footer: {
                    Text("可用变量：{{date}}、{{time}}、{{model}}")
                }
            }
            .navigationTitle(initialPreset.name.isEmpty ? "新建提示词" : "编辑提示词")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("保存") {
                        let cleanName = name.trimmingCharacters(in: .whitespacesAndNewlines)
                        let cleanContent = content.trimmingCharacters(in: .whitespacesAndNewlines)
                        guard !cleanName.isEmpty, !cleanContent.isEmpty else { return }
                        onSave(SystemPromptPreset(id: initialPreset.id, name: cleanName, content: cleanContent, updatedAt: Date()))
                        dismiss()
                    }
                    .disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || content.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
        }
    }
}

// MARK: - 基础模型参数与 HTTP MCP 远程工具

struct ModelParamsView: View {
    @ObservedObject var store: SolaStore
    @Environment(\.colorScheme) private var colorScheme
    @State private var tempText: String
    @State private var maxTokensText: String
    @State private var budgetText: String
    @State private var systemPrompt: String

    init(store: SolaStore) {
        self.store = store
        _tempText = State(initialValue: store.settings.modelParams.temperature.map { String($0) } ?? "")
        _maxTokensText = State(initialValue: store.settings.modelParams.maxTokens.map { String($0) } ?? "")
        _budgetText = State(initialValue: String(store.settings.modelParams.contextTokenBudget))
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

                LabeledContent("上下文 Token 预算") {
                    TextField("24000", text: $budgetText)
                        .keyboardType(.numberPad)
                        .multilineTextAlignment(.trailing)
                        .frame(maxWidth: 110)
                        .onChange(of: budgetText) { val in
                            if let parsed = Int(val.trimmingCharacters(in: .whitespaces)), parsed >= 2000 {
                                store.settings.modelParams.contextTokenBudget = parsed
                                store.saveSettings()
                            }
                        }
                }

                Picker("轻量辅助模型", selection: Binding(
                    get: {
                        if let apiId = store.settings.modelParams.helperApiId,
                           let model = store.settings.modelParams.helperModel {
                            return "\(apiId)::\(model)"
                        }
                        return ""
                    },
                    set: { newValue in
                        if newValue.isEmpty {
                            store.settings.modelParams.helperApiId = nil
                            store.settings.modelParams.helperModel = nil
                        } else {
                            let parts = newValue.components(separatedBy: "::")
                            if parts.count == 2 {
                                store.settings.modelParams.helperApiId = parts[0]
                                store.settings.modelParams.helperModel = parts[1]
                            }
                        }
                        store.saveSettings()
                    }
                )) {
                    Text("跟随当前对话模型").tag("")
                    ForEach(Array(store.allModelOptions.enumerated()), id: \.offset) { _, opt in
                        Text("\(opt.model) · \(opt.api.name)").tag("\(opt.api.id)::\(opt.model)")
                    }
                }

                Toggle("上下文超限前自动浓缩历史", isOn: Binding(
                    get: { store.settings.modelParams.autoCompact },
                    set: {
                        store.settings.modelParams.autoCompact = $0
                        store.saveSettings()
                    }
                ))
                .tint(store.controlTint(for: colorScheme))
            } header: {
                Text("生成与记忆参数")
            } footer: {
                Text("留空使用服务端默认；超出上下文预算时使用辅助模型浓缩早期轮次（亦可输入 /compact 手动触发）。")
            }

            Section("默认系统提示词") {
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

            Section("远程工具（HTTP MCP）") {
                NavigationLink {
                    McpSettingsView(store: store)
                } label: {
                    LabeledContent("启用远程 HTTP MCP 工具") {
                        Text(store.settings.mcpConfig.enabled ? "已开启" : "已关闭")
                            .foregroundStyle(.secondary)
                    }
                }
            }
        }
        .navigationTitle("基础模型参数")
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct McpSettingsView: View {
    @ObservedObject var store: SolaStore
    @Environment(\.colorScheme) private var colorScheme
    @State private var loadingTools = false
    @State private var tools: [McpToolInfo] = []
    @State private var statusMsg: String?

    var body: some View {
        Form {
            Section {
                Toggle("启用 HTTP MCP 工具", isOn: Binding(
                    get: { store.settings.mcpConfig.enabled },
                    set: {
                        store.settings.mcpConfig.enabled = $0
                        store.saveSettings()
                    }
                ))
                .tint(store.controlTint(for: colorScheme))
                TextField("MCP JSON-RPC 端点 (https://...)", text: Binding(
                    get: { store.settings.mcpConfig.endpoint },
                    set: { store.settings.mcpConfig.endpoint = $0; store.saveSettings() }
                ))
                .keyboardType(.URL)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()

                SecureField("Bearer API Key（可选）", text: Binding(
                    get: { store.settings.mcpConfig.apiKey },
                    set: { store.settings.mcpConfig.apiKey = $0; store.saveSettings() }
                ))
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
            } footer: {
                Text("开启后可在输入区通过 /tool 名称 {\"arg\":1} 实时调用远程工具并注入上下文。")
            }

            if store.settings.mcpConfig.enabled {
                Section("可用工具列表") {
                    Button {
                        Task { await loadTools() }
                    } label: {
                        HStack {
                            Text("拉取工具列表")
                            Spacer()
                            if loadingTools { ProgressView() }
                        }
                    }
                    if let statusMsg {
                        Text(statusMsg).font(.caption).foregroundStyle(.secondary)
                    }
                    ForEach(tools) { tool in
                        VStack(alignment: .leading, spacing: 3) {
                            Text(tool.name).font(.headline)
                            if let desc = tool.description {
                                Text(desc).font(.caption).foregroundStyle(.secondary)
                            }
                        }
                    }
                }
            }
        }
        .navigationTitle("HTTP MCP 远程工具")
        .navigationBarTitleDisplayMode(.inline)
    }

    @MainActor
    private func loadTools() async {
        loadingTools = true
        statusMsg = nil
        defer { loadingTools = false }
        do {
            tools = try await McpClient.listTools(config: store.settings.mcpConfig)
            statusMsg = tools.isEmpty ? "服务端未返回可用工具。" : "已发现 \(tools.count) 个工具。"
        } catch {
            statusMsg = "拉取失败：\(error.localizedDescription)"
        }
    }
}

// MARK: - 联网搜索服务、语音、隐私、加密同步、数据管理、关于

struct SearchServiceSettingsView: View {
    @ObservedObject var store: SolaStore
    @State private var testing = false
    @State private var statusMsg: String?

    var body: some View {
        Form {
            Section("搜索提供方") {
                Picker("提供方", selection: Binding(
                    get: { store.settings.searchService.provider },
                    set: {
                        store.settings.searchService.provider = $0
                        store.saveSettings()
                    }
                )) {
                    ForEach(SearchProvider.allCases) { p in
                        Text(p.label).tag(p)
                    }
                }
                .tint(.primary)
            }

            if store.settings.searchService.provider == .builtin {
                Section {
                    Button {
                        Task { await testSearch() }
                    } label: {
                        HStack {
                            Text("测试内置联网搜索")
                            Spacer()
                            if testing { ProgressView() }
                        }
                    }
                    if let statusMsg {
                        Text(statusMsg).font(.caption).foregroundStyle(.secondary)
                    }
                } footer: {
                    Text("零配置客户端联网搜索（无需 API Key），已为所有 OpenAI / Anthropic / Gemini / DeepSeek 模型开放工具调用与前置检索注入。")
                }
            }

            if store.settings.searchService.provider == .custom {
                Section {
                    TextField("搜索接口 URL (支持 ?q= 查询)", text: Binding(
                        get: { store.settings.searchService.endpoint },
                        set: { store.settings.searchService.endpoint = $0; store.saveSettings() }
                    ))
                    .keyboardType(.URL)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()

                    SecureField("API Key（可选）", text: Binding(
                        get: { store.settings.searchService.apiKey },
                        set: { store.settings.searchService.apiKey = $0; store.saveSettings() }
                    ))
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()

                    Button {
                        Task { await testSearch() }
                    } label: {
                        HStack {
                            Text("测试搜索连接")
                            Spacer()
                            if testing { ProgressView() }
                        }
                    }
                    if let statusMsg {
                        Text(statusMsg).font(.caption).foregroundStyle(.secondary)
                    }
                } footer: {
                    Text("配置自定义搜索端点后，OpenAI / Anthropic / Gemini 等协议也可配合联网搜索使用。")
                }
            }
        }
        .navigationTitle("联网搜索服务")
        .navigationBarTitleDisplayMode(.inline)
    }

    @MainActor
    private func testSearch() async {
        testing = true
        statusMsg = nil
        defer { testing = false }
        do {
            let results = try await WebSearchRouter.search(query: "SwiftUI", config: store.settings.searchService)
            statusMsg = "连接成功，返回 \(results.count) 条结果。"
        } catch {
            statusMsg = "测试失败：\(error.localizedDescription)"
        }
    }
}

struct VoiceSettingsView: View {
    @ObservedObject var store: SolaStore
    @ObservedObject var speech: SpeechService
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        Form {
            Section("声音与音色") {
                Picker("语音音色", selection: Binding(
                    get: { store.settings.voicePersonaId },
                    set: {
                        Haptics.selection()
                        store.settings.voicePersonaId = $0
                        speech.activeVoicePersonaId = $0
                        store.saveSettings()
                    }
                )) {
                    ForEach(SolaVoicePersona.all) { p in
                        Text("\(p.name)（\(p.subtitle)）").tag(p.id)
                    }
                }
            }

            Section("基础行为") {
                Toggle("免提连续语音（说完自动流式接听与回复）", isOn: Binding(
                    get: { store.settings.voiceService.handsFreeVoice },
                    set: { Haptics.selection(); store.settings.voiceService.handsFreeVoice = $0; store.saveSettings() }
                ))
                .tint(store.controlTint(for: colorScheme))
                Toggle("文字聊天回复完成后自动朗读", isOn: Binding(
                    get: { store.settings.autoRead },
                    set: { Haptics.selection(); store.settings.autoRead = $0; store.saveSettings() }
                ))
                .tint(store.controlTint(for: colorScheme))
            }

            Section("TTS 朗读引擎") {
                Picker("朗读来源", selection: Binding(
                    get: { store.settings.voiceService.ttsProvider },
                    set: { store.settings.voiceService.ttsProvider = $0; store.saveSettings() }
                )) {
                    ForEach(VoiceProvider.allCases) { p in
                        Text(p.label).tag(p)
                    }
                }

                if store.settings.voiceService.ttsProvider == .openai {
                    TextField("OpenAI /v1 地址", text: Binding(
                        get: { store.settings.voiceService.origin },
                        set: { store.settings.voiceService.origin = $0; store.saveSettings() }
                    ))
                    .keyboardType(.URL)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()

                    SecureField("语音 API Key", text: Binding(
                        get: { store.settings.voiceService.apiKey },
                        set: { store.settings.voiceService.apiKey = $0; store.saveSettings() }
                    ))
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()

                    TextField("音色（如 alloy / nova）", text: Binding(
                        get: { store.settings.voiceService.ttsVoice },
                        set: { store.settings.voiceService.ttsVoice = $0; store.saveSettings() }
                    ))
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                }
            }

            Section("试听与控制") {
                Button {
                    speech.speak("你好，我是 Sola，当前朗读工作正常。", messageId: nil, voiceConfig: store.settings.voiceService)
                } label: {
                    Label("试听当前朗读", systemImage: "speaker.wave.2")
                }
                if speech.isSpeaking {
                    Button("停止当前朗读", role: .destructive) { speech.stopSpeaking() }
                }
            }
        }
        .navigationTitle("语音与朗读")
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct PrivacySettingsView: View {
    @ObservedObject var store: SolaStore
    @Environment(\.colorScheme) private var colorScheme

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
                .tint(store.controlTint(for: colorScheme))
            } footer: {
                Text("开启后，每次冷启动或从后台切回前台时需验证面容 ID 或设备密码解锁。")
            }
        }
        .navigationTitle("隐私与锁定")
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct SyncSettingsView: View {
    @ObservedObject var store: SolaStore
    @Environment(\.colorScheme) private var colorScheme
    @State private var busy = false
    @State private var statusMsg: String?

    var body: some View {
        Form {
            Section {
                Toggle("启用端到端加密同步", isOn: Binding(
                    get: { store.settings.syncConfig.enabled },
                    set: { store.settings.syncConfig.enabled = $0; store.saveSettings() }
                ))
                .tint(store.controlTint(for: colorScheme))
            } footer: {
                Text("使用 PBKDF2-SHA256 + AES-256-GCM（SOL1 格式）在本地加密后再上传，与 Web 端加密格式完全互通。")
            }

            Section("WebDAV 服务与口令") {
                TextField("WebDAV 目录地址 (https://...)", text: Binding(
                    get: { store.settings.syncConfig.endpoint },
                    set: { store.settings.syncConfig.endpoint = $0; store.saveSettings() }
                ))
                .keyboardType(.URL)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()

                TextField("用户名（可选）", text: Binding(
                    get: { store.settings.syncConfig.username },
                    set: { store.settings.syncConfig.username = $0; store.saveSettings() }
                ))
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()

                SecureField("密码（可选）", text: Binding(
                    get: { store.settings.syncConfig.password },
                    set: { store.settings.syncConfig.password = $0; store.saveSettings() }
                ))

                SecureField("加密口令（用于加密与解密）", text: Binding(
                    get: { store.settings.syncConfig.passphrase },
                    set: { store.settings.syncConfig.passphrase = $0; store.saveSettings() }
                ))
            }

            Section("同步操作") {
                Button("测试 WebDAV 连接") { Task { await runTest() } }.disabled(busy)
                Button("加密上传当前对话到 WebDAV") { Task { await runUpload() } }.disabled(busy || store.sessions.isEmpty)
                Button("从 WebDAV 下载解密并恢复") { Task { await runRestore() } }.disabled(busy)
                Button("保存加密快照到「文件 / Documents」") { saveLocalEncrypted() }.disabled(busy || store.sessions.isEmpty)

                if busy { ProgressView() }
                if let statusMsg {
                    Text(statusMsg).font(.caption).foregroundStyle(.secondary)
                }
            }
        }
        .navigationTitle("加密云同步")
        .navigationBarTitleDisplayMode(.inline)
    }

    @MainActor
    private func runTest() async {
        busy = true; statusMsg = nil; defer { busy = false }
        do {
            try await EncryptedSyncService.testWebDav(config: store.settings.syncConfig)
            statusMsg = "WebDAV 连接成功。"
        } catch {
            statusMsg = "连接失败：\(error.localizedDescription)"
        }
    }

    @MainActor
    private func runUpload() async {
        busy = true; statusMsg = nil; defer { busy = false }
        do {
            guard let json = SolaPersistence.exportBackupJSON(sessions: store.sessions) else { return }
            let cipher = try EncryptedSyncService.encrypt(plain: json, passphrase: store.settings.syncConfig.passphrase)
            try await EncryptedSyncService.uploadWebDav(config: store.settings.syncConfig, payload: cipher)
            statusMsg = "已加密上传 \(store.sessions.count) 条对话。"
        } catch {
            statusMsg = "上传失败：\(error.localizedDescription)"
        }
    }

    @MainActor
    private func runRestore() async {
        busy = true; statusMsg = nil; defer { busy = false }
        do {
            let cipher = try await EncryptedSyncService.downloadWebDav(config: store.settings.syncConfig)
            let plain = try EncryptedSyncService.decrypt(encoded: cipher, passphrase: store.settings.syncConfig.passphrase)
            let imported = try SolaPersistence.importBackupJSON(data: plain)
            store.importSessions(imported)
            statusMsg = "解密并合并导入 \(imported.count) 条对话。"
        } catch {
            statusMsg = "恢复失败：\(error.localizedDescription)"
        }
    }

    @MainActor
    private func saveLocalEncrypted() {
        do {
            guard let json = SolaPersistence.exportBackupJSON(sessions: store.sessions) else { return }
            let cipher = try EncryptedSyncService.encrypt(plain: json, passphrase: store.settings.syncConfig.passphrase)
            let url = try SolaPersistence.saveEncryptedSnapshotToDocuments(data: cipher, filename: store.settings.syncConfig.filename)
            statusMsg = "已保存到文件 App：\(url.lastPathComponent)"
        } catch {
            statusMsg = "保存失败：\(error.localizedDescription)"
        }
    }
}

struct DataSettingsView: View {
    @ObservedObject var store: SolaStore
    @State private var confirmClear = false
    @State private var showImport = false
    @State private var exportURL: URL?

    var body: some View {
        Form {
            Section("本机存储") {
                LabeledContent("历史会话数量") {
                    Text("\(store.sessions.count)")
                }
                if let exportURL {
                    ShareLink(item: exportURL) {
                        Label("导出 / 分享全部对话 (JSON)", systemImage: "square.and.arrow.up")
                    }
                }
                Button {
                    showImport = true
                } label: {
                    Label("从 JSON 备份导入对话", systemImage: "square.and.arrow.down")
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
        .fileImporter(isPresented: $showImport, allowedContentTypes: [.json]) { result in
            if case .success(let url) = result {
                let accessed = url.startAccessingSecurityScopedResource()
                defer { if accessed { url.stopAccessingSecurityScopedResource() } }
                if let data = try? Data(contentsOf: url),
                   let imported = try? SolaPersistence.importBackupJSON(data: data) {
                    store.importSessions(imported)
                    prepareExport()
                } else {
                    store.showToast("导入失败：JSON 格式无效")
                }
            }
        }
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
                LabeledContent("版本") { Text("0.2.0 (build 14)") }
                LabeledContent("技术架构") { Text("100% 原生 SwiftUI + Metal + WidgetKit + Liquid Glass") }
                LabeledContent("数据策略") { Text("纯本地存储，不设账号系统与云端中继") }
            }
        }
        .navigationTitle("关于 Sola")
        .navigationBarTitleDisplayMode(.inline)
    }
}
