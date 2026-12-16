import SwiftUI

private struct SessionGroup: Identifiable {
    let key: String
    let label: String
    let sessions: [ChatSession]
    var id: String { key }
}

private struct MarkdownExportItem: Identifiable {
    let id = UUID()
    let url: URL
    let title: String
}

struct SidebarView: View {
    @ObservedObject var store: SolaStore
    @Environment(\.colorScheme) private var colorScheme
    @State private var renamingSession: ChatSession?
    @State private var renameText = ""
    @State private var deletingSession: ChatSession?
    @State private var exportingMarkdown: MarkdownExportItem?

    var body: some View {
        let accent = store.accentColor(for: colorScheme)
        let onAccent = store.onAccentColor(for: colorScheme)

        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 10) {
                Text("Sola")
                    .font(.system(size: 22, weight: .bold))
                    .foregroundStyle(.primary)
                Spacer()
                Button {
                    Haptics.light()
                    store.showConversationSearch = true
                } label: {
                    Image(systemName: "magnifyingglass")
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundStyle(.primary)
                        .frame(width: 44, height: 44)
                        .contentShape(Circle())
                }
                .buttonStyle(.plain)
                .solaGlassCircle(interactive: true)
                .accessibilityLabel("搜索对话内容")
            }
            .padding(.horizontal, 22)
            .padding(.top, 8)
            .padding(.bottom, 12)

            if store.sessions.isEmpty {
                VStack(spacing: 8) {
                    Spacer()
                    Text("还没有历史对话")
                        .font(.subheadline)
                        .foregroundStyle(.tertiary)
                    Spacer()
                }
                .frame(maxWidth: .infinity)
            } else {
                ScrollView(showsIndicators: false) {
                    LazyVStack(alignment: .leading, spacing: 18) {
                        ForEach(groupedSessions()) { group in
                            VStack(alignment: .leading, spacing: 4) {
                                Text(group.label)
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(.secondary)
                                    .padding(.horizontal, 18)
                                    .padding(.bottom, 2)

                                ForEach(group.sessions) { session in
                                    sessionRow(session)
                                }
                            }
                        }
                    }
                    .padding(.vertical, 4)
                }
            }

            HStack(spacing: 12) {
                Button {
                    Haptics.light()
                    store.newChat()
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: "square.and.pencil")
                            .font(.system(size: 16, weight: .semibold))
                        Text("开启新对话")
                            .font(.system(size: 16, weight: .semibold))
                    }
                    .foregroundStyle(onAccent)
                    .padding(.horizontal, 22)
                    .frame(height: 48)
                    .background(accent, in: Capsule())
                }
                .buttonStyle(.plain)

                Spacer()

                Button {
                    Haptics.light()
                    store.sidebarOpen = false
                    store.showSettings = true
                } label: {
                    Image(systemName: "gearshape")
                        .font(.system(size: 19, weight: .semibold))
                        .foregroundStyle(.primary)
                        .frame(width: 48, height: 48)
                        .contentShape(Circle())
                }
                .buttonStyle(.plain)
                .solaGlassCircle(interactive: true)
                .accessibilityLabel("设置")
            }
            .padding(.horizontal, 22)
            .padding(.top, 10)
            .padding(.bottom, 12)
        }
        .background(SolaTheme.canvasBackground(for: colorScheme))
        .alert("重命名对话", isPresented: Binding(
            get: { renamingSession != nil },
            set: { if !$0 { renamingSession = nil } }
        )) {
            TextField("对话标题", text: $renameText)
            Button("取消", role: .cancel) { renamingSession = nil }
            Button("确定") {
                if let target = renamingSession {
                    store.renameSession(target.id, title: renameText)
                }
                renamingSession = nil
            }
        }
        .confirmationDialog(
            "永久删除对话",
            isPresented: Binding(
                get: { deletingSession != nil },
                set: { if !$0 { deletingSession = nil } }
            ),
            titleVisibility: .visible
        ) {
            Button("删除", role: .destructive) {
                if let target = deletingSession {
                    store.deleteSession(target.id)
                }
                deletingSession = nil
            }
            Button("取消", role: .cancel) { deletingSession = nil }
        } message: {
            Text("删除后该对话将无法恢复。")
        }
        .sheet(isPresented: $store.showConversationSearch) {
            ConversationSearchSheet(store: store)
                .tint(store.accentColor(for: colorScheme))
        }
        .sheet(item: $exportingMarkdown) { item in
            NavigationStack {
                VStack(spacing: 18) {
                    Image(systemName: "doc.richtext")
                        .font(.system(size: 42))
                        .foregroundStyle(.secondary)
                    Text("\(item.title).md")
                        .font(.headline)
                    ShareLink(item: item.url) {
                        Label("导出 / 分享 Markdown", systemImage: "square.and.arrow.up")
                            .font(.headline)
                            .padding(.horizontal, 22)
                            .padding(.vertical, 12)
                            .background(accent, in: Capsule())
                            .foregroundStyle(onAccent)
                    }
                }
                .padding()
                .navigationTitle("导出对话")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("关闭") { exportingMarkdown = nil }
                    }
                }
            }
            .presentationDetents([.height(280)])
        }
    }

    private func prepareMarkdownExport(_ session: ChatSession) {
        let md = SolaPersistence.formatSessionMarkdown(session)
        let safeTitle = (session.title.isEmpty ? "sola-chat" : session.title)
            .replacingOccurrences(of: "/", with: "-")
            .replacingOccurrences(of: ":", with: "-")
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("\(safeTitle).md")
        try? Data(md.utf8).write(to: url, options: .atomic)
        exportingMarkdown = MarkdownExportItem(url: url, title: safeTitle)
    }

    private func sessionRow(_ session: ChatSession) -> some View {
        let isActive = !store.ephemeralMode && store.activeSessionId == session.id
        return HStack(spacing: 8) {
            Button {
                Haptics.light()
                store.selectSession(session.id)
            } label: {
                HStack(spacing: 8) {
                    if session.pinned {
                        Image(systemName: "pin.fill")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                    Text(session.title.isEmpty ? "新对话" : session.title)
                        .font(.body)
                        .foregroundStyle(.primary)
                        .lineLimit(1)
                    Spacer(minLength: 4)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            Menu {
                Button {
                    store.togglePin(session.id)
                } label: {
                    Label(session.pinned ? "取消置顶" : "置顶对话", systemImage: session.pinned ? "pin.slash" : "pin")
                }
                Button {
                    renameText = session.title
                    renamingSession = session
                } label: {
                    Label("重命名", systemImage: "pencil")
                }
                Button {
                    prepareMarkdownExport(session)
                } label: {
                    Label("导出 Markdown", systemImage: "doc.text")
                }
                Button(role: .destructive) {
                    deletingSession = session
                } label: {
                    Label("删除", systemImage: "trash")
                }
            } label: {
                Image(systemName: "ellipsis")
                    .font(.subheadline)
                    .foregroundStyle(.tertiary)
                    .frame(width: 28, height: 28)
                    .contentShape(Rectangle())
            }
            .accessibilityLabel("更多")
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 9)
        .background(
            isActive ? SolaTheme.userBubbleSurface(for: colorScheme) : Color.clear,
            in: RoundedRectangle(cornerRadius: 12, style: .continuous)
        )
        .padding(.horizontal, 10)
        .contextMenu {
            Button(session.pinned ? "取消置顶" : "置顶对话") { store.togglePin(session.id) }
            Button("重命名") {
                renameText = session.title
                renamingSession = session
            }
            Button("导出 Markdown") { prepareMarkdownExport(session) }
            Button("删除", role: .destructive) { deletingSession = session }
        }
    }

    private func groupedSessions() -> [SessionGroup] {
        let sorted = store.sessions.sorted { $0.updatedAt > $1.updatedAt }
        let pinned = sorted.filter(\.pinned)
        let unpinned = sorted.filter { !$0.pinned }

        let calendar = Calendar.current
        let now = Date()
        let startOfToday = calendar.startOfDay(for: now)
        let startOfYesterday = calendar.date(byAdding: .day, value: -1, to: startOfToday) ?? startOfToday
        let startOf7Days = calendar.date(byAdding: .day, value: -7, to: startOfToday) ?? startOfToday
        let startOf30Days = calendar.date(byAdding: .day, value: -30, to: startOfToday) ?? startOfToday

        var today: [ChatSession] = []
        var yesterday: [ChatSession] = []
        var week: [ChatSession] = []
        var month: [ChatSession] = []
        var earlier: [ChatSession] = []

        for s in unpinned {
            if s.updatedAt >= startOfToday {
                today.append(s)
            } else if s.updatedAt >= startOfYesterday {
                yesterday.append(s)
            } else if s.updatedAt >= startOf7Days {
                week.append(s)
            } else if s.updatedAt >= startOf30Days {
                month.append(s)
            } else {
                earlier.append(s)
            }
        }

        var result: [SessionGroup] = []
        if !pinned.isEmpty { result.append(SessionGroup(key: "pinned", label: "置顶", sessions: pinned)) }
        if !today.isEmpty { result.append(SessionGroup(key: "today", label: "今天", sessions: today)) }
        if !yesterday.isEmpty { result.append(SessionGroup(key: "yesterday", label: "昨天", sessions: yesterday)) }
        if !week.isEmpty { result.append(SessionGroup(key: "7d", label: "7 天内", sessions: week)) }
        if !month.isEmpty { result.append(SessionGroup(key: "30d", label: "30 天内", sessions: month)) }
        if !earlier.isEmpty { result.append(SessionGroup(key: "earlier", label: "更早", sessions: earlier)) }
        return result
    }
}

struct ConversationSearchSheet: View {
    @ObservedObject var store: SolaStore
    @Environment(\.dismiss) private var dismiss
    @State private var query = ""
    @State private var filterTab = 0

    private var matchingSessions: [ChatSession] {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let base = store.sessions.sorted { $0.updatedAt > $1.updatedAt }
        guard !q.isEmpty else { return base }
        return base.filter { session in
            if session.title.lowercased().contains(q) { return true }
            return session.messages.contains { $0.content.lowercased().contains(q) }
        }
    }

    private var matchingBookmarks: [(session: ChatSession, message: ChatMessage)] {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let base = store.bookmarkedItems
        guard !q.isEmpty else { return base }
        return base.filter {
            $0.session.title.lowercased().contains(q) || $0.message.content.lowercased().contains(q)
        }
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                Picker("检索范围", selection: $filterTab) {
                    Text("全部").tag(0)
                    Text("已收藏").tag(1)
                }
                .pickerStyle(.segmented)
                .padding(.horizontal, 16)
                .padding(.vertical, 8)

                List {
                    if filterTab == 0 {
                        if matchingSessions.isEmpty {
                            Text("未找到匹配的对话内容")
                                .foregroundStyle(.secondary)
                        } else {
                            ForEach(matchingSessions) { session in
                                Button {
                                    store.selectSession(session.id)
                                    dismiss()
                                } label: {
                                    VStack(alignment: .leading, spacing: 4) {
                                        Text(session.title)
                                            .font(.headline)
                                            .foregroundStyle(.primary)
                                        if let snippet = session.messages.last(where: { !$0.content.isEmpty })?.content {
                                            Text(snippet)
                                                .font(.subheadline)
                                                .foregroundStyle(.secondary)
                                                .lineLimit(2)
                                        }
                                    }
                                    .padding(.vertical, 2)
                                }
                            }
                        }
                    } else {
                        if matchingBookmarks.isEmpty {
                            Text("暂无收藏的回复")
                                .foregroundStyle(.secondary)
                        } else {
                            ForEach(matchingBookmarks, id: \.message.id) { entry in
                                Button {
                                    store.selectSession(entry.session.id)
                                    dismiss()
                                } label: {
                                    VStack(alignment: .leading, spacing: 4) {
                                        HStack {
                                            Image(systemName: "star.fill")
                                                .font(.caption2)
                                                .foregroundStyle(.orange)
                                            Text(entry.session.title)
                                                .font(.caption.weight(.semibold))
                                                .foregroundStyle(.secondary)
                                        }
                                        Text(entry.message.content)
                                            .font(.subheadline)
                                            .foregroundStyle(.primary)
                                            .lineLimit(3)
                                    }
                                    .padding(.vertical, 2)
                                }
                            }
                        }
                    }
                }
            }
            .navigationTitle("搜索与收藏")
            .navigationBarTitleDisplayMode(.inline)
            .searchable(text: $query, prompt: "搜索标题或聊天内容...")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("关闭") { dismiss() }
                }
            }
        }
    }
}
