import SwiftUI
import UIKit

private enum MarkdownBlock: Identifiable {
    case text(id: Int, raw: String)
    case heading(id: Int, level: Int, raw: String)
    case quote(id: Int, raw: String)
    case bulletItem(id: Int, raw: String)
    case orderedItem(id: Int, number: String, raw: String)
    case taskItem(id: Int, checked: Bool, raw: String)
    case code(id: Int, language: String, code: String)
    case mathDisplay(id: Int, latex: String)
    case table(id: Int, headers: [String], rows: [[String]])
    case divider(id: Int)

    var id: Int {
        switch self {
        case .text(let id, _),
             .heading(let id, _, _),
             .quote(let id, _),
             .bulletItem(let id, _),
             .orderedItem(let id, _, _),
             .taskItem(let id, _, _),
             .code(let id, _, _),
             .mathDisplay(let id, _),
             .table(let id, _, _),
             .divider(let id):
            return id
        }
    }
}

private enum MarkdownParser {
    static func parse(_ source: String) -> [MarkdownBlock] {
        let normalized = source.replacingOccurrences(of: "\r\n", with: "\n")
        let lines = normalized.components(separatedBy: "\n")
        var blocks: [MarkdownBlock] = []
        var i = 0
        var nextId = 0
        var textBuffer: [String] = []

        func flushText() {
            let joined = textBuffer.joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines)
            textBuffer.removeAll(keepingCapacity: true)
            if !joined.isEmpty {
                blocks.append(.text(id: nextId, raw: joined))
                nextId += 1
            }
        }

        while i < lines.count {
            let line = lines[i]
            let trimmed = line.trimmingCharacters(in: .whitespaces)

            // 1. 围栏代码块
            if trimmed.hasPrefix("```") {
                flushText()
                let lang = String(trimmed.dropFirst(3)).trimmingCharacters(in: .whitespaces)
                var codeLines: [String] = []
                i += 1
                while i < lines.count {
                    if lines[i].trimmingCharacters(in: .whitespaces).hasPrefix("```") {
                        i += 1
                        break
                    }
                    codeLines.append(lines[i])
                    i += 1
                }
                blocks.append(.code(id: nextId, language: lang, code: codeLines.joined(separator: "\n")))
                nextId += 1
                continue
            }

            // 2. 块级数学公式 $$...$$ 或 \[...\]
            if trimmed.hasPrefix("$$") || trimmed.hasPrefix("\\[") {
                let isBracket = trimmed.hasPrefix("\\[")
                let closeToken = isBracket ? "\\]" : "$$"
                let openLen = 2
                let restOfLine = String(trimmed.dropFirst(openLen))
                if let endRange = restOfLine.range(of: closeToken) {
                    flushText()
                    let formula = String(restOfLine[..<endRange.lowerBound]).trimmingCharacters(in: .whitespacesAndNewlines)
                    blocks.append(.mathDisplay(id: nextId, latex: formula))
                    nextId += 1
                    i += 1
                    continue
                } else {
                    flushText()
                    var formulaLines: [String] = []
                    if !restOfLine.isEmpty { formulaLines.append(restOfLine) }
                    i += 1
                    while i < lines.count {
                        let cur = lines[i].trimmingCharacters(in: .whitespaces)
                        if cur.hasSuffix(closeToken) || cur == closeToken {
                            let bodyPart = String(cur.dropLast(closeToken.count))
                            if !bodyPart.isEmpty { formulaLines.append(bodyPart) }
                            i += 1
                            break
                        }
                        formulaLines.append(lines[i])
                        i += 1
                    }
                    blocks.append(.mathDisplay(id: nextId, latex: formulaLines.joined(separator: "\n")))
                    nextId += 1
                    continue
                }
            }

            // 3. Markdown 表格
            if trimmed.hasPrefix("|"), i + 1 < lines.count, isTableSeparator(lines[i + 1]) {
                flushText()
                let headers = splitTableRow(line)
                var rows: [[String]] = []
                i += 2
                while i < lines.count {
                    let rowLine = lines[i].trimmingCharacters(in: .whitespaces)
                    guard rowLine.hasPrefix("|") else { break }
                    rows.append(splitTableRow(lines[i]))
                    i += 1
                }
                blocks.append(.table(id: nextId, headers: headers, rows: rows))
                nextId += 1
                continue
            }

            // 4. 分隔线
            if trimmed == "---" || trimmed == "***" || trimmed == "___" {
                flushText()
                blocks.append(.divider(id: nextId))
                nextId += 1
                i += 1
                continue
            }

            // 5. 标题
            if let heading = parseHeading(trimmed) {
                flushText()
                blocks.append(.heading(id: nextId, level: heading.level, raw: heading.text))
                nextId += 1
                i += 1
                continue
            }

            // 6. 任务列表
            if trimmed.hasPrefix("- [ ] ") || trimmed.hasPrefix("* [ ] ") {
                flushText()
                blocks.append(.taskItem(id: nextId, checked: false, raw: String(trimmed.dropFirst(6))))
                nextId += 1
                i += 1
                continue
            }
            if trimmed.hasPrefix("- [x] ") || trimmed.hasPrefix("- [X] ") || trimmed.hasPrefix("* [x] ") || trimmed.hasPrefix("* [X] ") {
                flushText()
                blocks.append(.taskItem(id: nextId, checked: true, raw: String(trimmed.dropFirst(6))))
                nextId += 1
                i += 1
                continue
            }

            // 7. 无序列表
            if trimmed.hasPrefix("- ") || trimmed.hasPrefix("* ") || trimmed.hasPrefix("+ ") {
                flushText()
                blocks.append(.bulletItem(id: nextId, raw: String(trimmed.dropFirst(2))))
                nextId += 1
                i += 1
                continue
            }

            // 8. 有序列表
            if let ord = parseOrderedItem(trimmed) {
                flushText()
                blocks.append(.orderedItem(id: nextId, number: ord.number, raw: ord.text))
                nextId += 1
                i += 1
                continue
            }

            // 9. 引用块
            if trimmed.hasPrefix("> ") || trimmed == ">" {
                flushText()
                var quoteLines: [String] = []
                while i < lines.count {
                    let qt = lines[i].trimmingCharacters(in: .whitespaces)
                    if qt.hasPrefix("> ") {
                        quoteLines.append(String(qt.dropFirst(2)))
                        i += 1
                    } else if qt == ">" {
                        quoteLines.append("")
                        i += 1
                    } else {
                        break
                    }
                }
                blocks.append(.quote(id: nextId, raw: quoteLines.joined(separator: "\n")))
                nextId += 1
                continue
            }

            textBuffer.append(line)
            i += 1
        }
        flushText()
        return blocks
    }

    private static func parseHeading(_ line: String) -> (level: Int, text: String)? {
        var hashes = 0
        for ch in line {
            if ch == "#" { hashes += 1 } else { break }
        }
        guard (1...4).contains(hashes) else { return nil }
        let rest = line.dropFirst(hashes)
        guard rest.first == " " else { return nil }
        return (hashes, String(rest.dropFirst()).trimmingCharacters(in: .whitespaces))
    }

    private static func parseOrderedItem(_ line: String) -> (number: String, text: String)? {
        guard let dotRange = line.range(of: ". ") else { return nil }
        let prefix = String(line[..<dotRange.lowerBound])
        guard !prefix.isEmpty, prefix.allSatisfy(\.isNumber) else { return nil }
        return (prefix, String(line[dotRange.upperBound...]))
    }

    private static func isTableSeparator(_ line: String) -> Bool {
        let trimmed = line.trimmingCharacters(in: .whitespaces)
        guard trimmed.contains("|") && trimmed.contains("-") else { return false }
        let allowed = CharacterSet(charactersIn: "|-: ")
        return trimmed.unicodeScalars.allSatisfy { allowed.contains($0) }
    }

    private static func splitTableRow(_ line: String) -> [String] {
        var trimmed = line.trimmingCharacters(in: .whitespaces)
        if trimmed.hasPrefix("|") { trimmed.removeFirst() }
        if trimmed.hasSuffix("|") { trimmed.removeLast() }
        return trimmed.components(separatedBy: "|").map { $0.trimmingCharacters(in: .whitespaces) }
    }
}

private func inlineMarkdownText(_ raw: String) -> Text {
    let withMath = LatexConverter.renderInlineMathInText(raw)
    if let attributed = try? AttributedString(
        markdown: withMath,
        options: AttributedString.MarkdownParsingOptions(
            interpretedSyntax: .inlineOnlyPreservingWhitespace,
            failurePolicy: .returnPartiallyParsedIfPossible
        )
    ) {
        return Text(attributed)
    }
    return Text(withMath)
}

private enum CodeSyntaxHighlighter {
    private static let keywords = [
        "func", "var", "let", "struct", "class", "enum", "protocol", "extension", "import", "return",
        "if", "else", "guard", "for", "while", "switch", "case", "default", "break", "continue",
        "async", "await", "throws", "try", "catch", "true", "false", "nil", "null", "undefined",
        "const", "function", "export", "from", "type", "interface", "def", "None", "True", "False",
    ]

    static func highlight(_ code: String, colorScheme: ColorScheme) -> AttributedString {
        var result = AttributedString(code)
        result.font = .system(size: 13, design: .monospaced)
        result.foregroundColor = colorScheme == .dark ? Color(white: 0.92) : Color(white: 0.14)

        let keywordColor = colorScheme == .dark ? Color(red: 0.99, green: 0.48, blue: 0.62) : Color(red: 0.68, green: 0.12, blue: 0.42)
        let stringColor = colorScheme == .dark ? Color(red: 0.99, green: 0.56, blue: 0.42) : Color(red: 0.76, green: 0.18, blue: 0.12)
        let commentColor = Color.secondary
        let numberColor = colorScheme == .dark ? Color(red: 0.58, green: 0.78, blue: 1.0) : Color(red: 0.11, green: 0.34, blue: 0.78)

        let ns = code as NSString
        let fullRange = NSRange(location: 0, length: ns.length)

        // 关键词
        let kwPattern = "\\b(" + keywords.joined(separator: "|") + ")\\b"
        if let regex = try? NSRegularExpression(pattern: kwPattern) {
            for match in regex.matches(in: code, range: fullRange) {
                if let range = Range(match.range, in: result) {
                    result[range].foregroundColor = keywordColor
                }
            }
        }

        // 数字
        if let numRegex = try? NSRegularExpression(pattern: #"\b\d+(\.\d+)?\b"#) {
            for match in numRegex.matches(in: code, range: fullRange) {
                if let range = Range(match.range, in: result) {
                    result[range].foregroundColor = numberColor
                }
            }
        }

        // 字符串
        if let strRegex = try? NSRegularExpression(pattern: #"("[^"\\]*(?:\\.[^"\\]*)*"|'[^'\\]*(?:\\.[^'\\]*)*')"#) {
            for match in strRegex.matches(in: code, range: fullRange) {
                if let range = Range(match.range, in: result) {
                    result[range].foregroundColor = stringColor
                }
            }
        }

        // 单行注释 (// 或 #)
        if let cmtRegex = try? NSRegularExpression(pattern: #"(//.*|#[^\n]*)"#) {
            for match in cmtRegex.matches(in: code, range: fullRange) {
                if let range = Range(match.range, in: result) {
                    result[range].foregroundColor = commentColor
                }
            }
        }

        return result
    }
}

struct MarkdownView: View {
    let content: String
    var fontScale: CGFloat = 1.0
    var isStreaming: Bool = false
    var onPreviewCode: ((String, Bool) -> Void)? = nil

    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let blocks = MarkdownParser.parse(content)
        VStack(alignment: .leading, spacing: 10) {
            ForEach(blocks) { block in
                switch block {
                case .text(_, let raw):
                    inlineMarkdownText(raw)
                        .font(.system(size: 16 * fontScale))
                        .lineSpacing(4)
                        .foregroundStyle(.primary)
                        .textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .leading)

                case .heading(_, let level, let raw):
                    inlineMarkdownText(raw)
                        .font(headingFont(level: level))
                        .foregroundStyle(.primary)
                        .padding(.top, 4)
                        .textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .leading)

                case .bulletItem(_, let raw):
                    HStack(alignment: .top, spacing: 8) {
                        Text("•")
                            .font(.system(size: 16 * fontScale, weight: .bold))
                            .foregroundStyle(.secondary)
                        inlineMarkdownText(raw)
                            .font(.system(size: 16 * fontScale))
                            .lineSpacing(4)
                            .foregroundStyle(.primary)
                            .textSelection(.enabled)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)

                case .orderedItem(_, let num, let raw):
                    HStack(alignment: .top, spacing: 6) {
                        Text("\(num).")
                            .font(.system(size: 15 * fontScale, weight: .medium))
                            .foregroundStyle(.secondary)
                        inlineMarkdownText(raw)
                            .font(.system(size: 16 * fontScale))
                            .lineSpacing(4)
                            .foregroundStyle(.primary)
                            .textSelection(.enabled)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)

                case .taskItem(_, let checked, let raw):
                    HStack(alignment: .top, spacing: 8) {
                        Image(systemName: checked ? "checkmark.square.fill" : "square")
                            .font(.system(size: 15 * fontScale))
                            .foregroundStyle(checked ? Color.accentColor : Color.secondary)
                            .padding(.top, 2)
                        inlineMarkdownText(raw)
                            .font(.system(size: 16 * fontScale))
                            .lineSpacing(4)
                            .foregroundStyle(checked ? .secondary : .primary)
                            .textSelection(.enabled)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)

                case .quote(_, let raw):
                    HStack(alignment: .top, spacing: 10) {
                        Capsule()
                            .fill(Color.secondary.opacity(0.38))
                            .frame(width: 3)
                        inlineMarkdownText(raw)
                            .font(.system(size: 15 * fontScale))
                            .lineSpacing(3)
                            .foregroundStyle(.secondary)
                            .textSelection(.enabled)
                    }
                    .padding(.vertical, 2)

                case .mathDisplay(_, let latex):
                    MathFormulaView(latex: latex, fontScale: fontScale)

                case .code(_, let lang, let code):
                    if lang.lowercased() == "mermaid" {
                        MermaidDiagramView(source: code)
                    } else {
                        CodeBlockCard(
                            language: lang,
                            code: code,
                            isStreaming: isStreaming,
                            colorScheme: colorScheme,
                            onPreview: onPreviewCode
                        )
                    }

                case .table(_, let headers, let rows):
                    MarkdownTableCard(headers: headers, rows: rows, fontScale: fontScale, colorScheme: colorScheme)

                case .divider:
                    Divider()
                        .padding(.vertical, 4)
                }
            }
        }
    }

    private func headingFont(level: Int) -> Font {
        switch level {
        case 1: return .system(size: 21 * fontScale, weight: .bold)
        case 2: return .system(size: 19 * fontScale, weight: .bold)
        default: return .system(size: 17 * fontScale, weight: .semibold)
        }
    }
}

private struct CodeBlockCard: View {
    let language: String
    let code: String
    let isStreaming: Bool
    let colorScheme: ColorScheme
    let onPreview: ((String, Bool) -> Void)?

    @State private var copied = false
    @State private var expanded = false

    private var lines: [String] {
        code.components(separatedBy: "\n")
    }

    private var shouldCollapse: Bool {
        !isStreaming && !expanded && lines.count > 24
    }

    private var visibleCode: String {
        if shouldCollapse {
            return lines.prefix(16).joined(separator: "\n")
        }
        return code
    }

    private var canPreview: Bool {
        let lower = language.lowercased()
        return lower == "html" || lower == "htm" || lower == "svg"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 12) {
                Text(language.isEmpty ? "code" : language)
                    .font(.caption.monospaced().weight(.medium))
                    .foregroundStyle(.secondary)
                Spacer()

                if canPreview, let onPreview {
                    Button {
                        Haptics.light()
                        onPreview(code, language.lowercased() == "svg")
                    } label: {
                        Label("预览", systemImage: "play.rectangle")
                            .font(.caption.weight(.medium))
                            .foregroundStyle(.secondary)
                    }
                    .buttonStyle(.plain)
                }

                Button {
                    UIPasteboard.general.string = code
                    Haptics.light()
                    copied = true
                    DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
                        copied = false
                    }
                } label: {
                    Label(copied ? "已复制" : "复制", systemImage: copied ? "checkmark" : "doc.on.doc")
                        .font(.caption.weight(.medium))
                        .foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(SolaTheme.hairlineSeparator(for: colorScheme).opacity(0.5))

            ScrollView(.horizontal, showsIndicators: false) {
                Text(CodeSyntaxHighlighter.highlight(visibleCode, colorScheme: colorScheme))
                    .textSelection(.enabled)
                    .padding(12)
            }

            if !isStreaming && lines.count > 24 {
                Divider()
                Button {
                    withAnimation(.easeInOut(duration: 0.2)) {
                        expanded.toggle()
                    }
                } label: {
                    HStack {
                        Spacer()
                        Text(expanded ? "收起代码" : "展开全部 (\(lines.count) 行)")
                            .font(.caption.weight(.medium))
                            .foregroundStyle(.secondary)
                        Spacer()
                    }
                    .padding(.vertical, 8)
                }
                .buttonStyle(.plain)
            }
        }
        .background(SolaTheme.cardSurface(for: colorScheme))
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(SolaTheme.hairlineSeparator(for: colorScheme), lineWidth: 0.5)
        )
    }
}

private struct MarkdownTableCard: View {
    let headers: [String]
    let rows: [[String]]
    var fontScale: CGFloat = 1.0
    let colorScheme: ColorScheme

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 0) {
                    ForEach(Array(headers.enumerated()), id: \.offset) { _, cell in
                        inlineMarkdownText(cell)
                            .font(.system(size: 14 * fontScale, weight: .semibold))
                            .frame(minWidth: 96, alignment: .leading)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 8)
                    }
                }
                .background(SolaTheme.hairlineSeparator(for: colorScheme).opacity(0.4))

                ForEach(Array(rows.enumerated()), id: \.offset) { _, row in
                    Divider()
                    HStack(spacing: 0) {
                        ForEach(0..<max(headers.count, row.count), id: \.self) { colIdx in
                            let val = colIdx < row.count ? row[colIdx] : ""
                            inlineMarkdownText(val)
                                .font(.system(size: 14 * fontScale))
                                .frame(minWidth: 96, alignment: .leading)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 7)
                        }
                    }
                }
            }
        }
        .background(SolaTheme.cardSurface(for: colorScheme))
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(SolaTheme.hairlineSeparator(for: colorScheme), lineWidth: 0.5)
        )
    }
}

// MARK: - 聊天消息行（支持版本分支、双模型对比、附件预览、更多菜单与花费估算）

struct MessageRowView: View {
    let message: ChatMessage
    let isLastAssistant: Bool
    let isSpeakingThis: Bool
    let fontScale: CGFloat
    let accentColor: Color
    let onAccentColor: Color
    let allModelOptions: [(api: ApiConfig, model: String)]

    let onCopy: () -> Void
    let onSpeak: () -> Void
    let onRegenerate: () -> Void
    let onRetryWithModel: (String, String) -> Void
    let onSwitchVersion: (Int) -> Void
    let onAdoptCompareWinner: (Bool) -> Void
    let onBranchNewSession: () -> Void
    let onToggleBookmark: () -> Void
    let onShareCard: () -> Void
    let onQuickFollowUp: (String) -> Void
    let onEditUserMessage: (String) -> Void
    let onOpenImage: (UIImage, String) -> Void
    let onPreviewCode: (String, Bool) -> Void

    @Environment(\.colorScheme) private var colorScheme
    @State private var thinkingExpanded = false
    @State private var copied = false
    @State private var compareTab = 0
    @State private var editingPrompt = false
    @State private var editedPromptText = ""

    var body: some View {
        if message.role == .user {
            userMessageView
        } else {
            assistantMessageView
        }
    }

    private var userMessageView: some View {
        VStack(alignment: .trailing, spacing: 8) {
            if !message.attachments.isEmpty {
                HStack(spacing: 8) {
                    ForEach(message.attachments) { att in
                        if att.kind == .image, let b64 = att.base64Data,
                           let data = Data(base64Encoded: b64),
                           let uiImg = UIImage(data: data) {
                            Button {
                                onOpenImage(uiImg, att.filename)
                            } label: {
                                Image(uiImage: uiImg)
                                    .resizable()
                                    .scaledToFill()
                                    .frame(width: 72, height: 72)
                                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                            }
                            .buttonStyle(.plain)
                        } else {
                            HStack(spacing: 5) {
                                Image(systemName: "doc.text")
                                    .font(.caption)
                                Text(att.filename)
                                    .font(.caption)
                                    .lineLimit(1)
                            }
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .background(SolaTheme.cardSurface(for: colorScheme), in: RoundedRectangle(cornerRadius: 12))
                        }
                    }
                }
            }

            if !message.content.isEmpty {
                HStack {
                    Spacer(minLength: 48)
                    Text(message.content)
                        .font(.system(size: 16 * fontScale))
                        .foregroundStyle(.primary)
                        .textSelection(.enabled)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 11)
                        .background(SolaTheme.userBubbleSurface(for: colorScheme))
                        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                        .contextMenu {
                            Button { onCopy() } label: {
                                Label("复制", systemImage: "doc.on.doc")
                            }
                            Button {
                                editedPromptText = message.content
                                editingPrompt = true
                            } label: {
                                Label("编辑并重发", systemImage: "pencil")
                            }
                        }
                }
            }
        }
        .alert("编辑消息并重新提问", isPresented: $editingPrompt) {
            TextField("输入新问题", text: $editedPromptText)
            Button("取消", role: .cancel) {}
            Button("发送") {
                let clean = editedPromptText.trimmingCharacters(in: .whitespacesAndNewlines)
                if !clean.isEmpty {
                    onEditUserMessage(clean)
                }
            }
        }
    }

    @ViewBuilder
    private var assistantMessageView: some View {
        VStack(alignment: .leading, spacing: 10) {
            if let peer = message.comparePeer {
                Picker("对比版本", selection: $compareTab) {
                    Text(message.model ?? "模型 A").tag(0)
                    Text(peer.model ?? "模型 B").tag(1)
                }
                .pickerStyle(.segmented)
            }

            let showingPeer = (message.comparePeer != nil && compareTab == 1)
            let displayThinking = showingPeer ? (message.comparePeer?.thinking ?? "") : message.thinking
            let displayThinkingSec = showingPeer ? message.comparePeer?.thinkingDurationSec : message.thinkingDurationSec
            let displayContent = showingPeer ? (message.comparePeer?.content ?? "") : message.content
            let displayError = showingPeer ? message.comparePeer?.errorMessage : message.errorMessage
            let displayStreaming = showingPeer ? message.comparePeerStreaming : message.isStreaming
            let displayModel = showingPeer ? message.comparePeer?.model : message.model
            let displayUsage = showingPeer ? message.comparePeer?.usage : message.usage

            if !displayThinking.isEmpty {
                thinkingCard(text: displayThinking, durationSec: displayThinkingSec, streaming: displayStreaming, hasContent: !displayContent.isEmpty)
            }

            if displayContent.isEmpty && displayStreaming && displayError == nil {
                HStack(spacing: 8) {
                    ProgressView().scaleEffect(0.85)
                    Text(displayThinking.isEmpty ? "正在生成..." : "思考中...")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                .padding(.vertical, 4)
            } else if !displayContent.isEmpty {
                MarkdownView(
                    content: displayContent,
                    fontScale: fontScale,
                    isStreaming: displayStreaming,
                    onPreviewCode: onPreviewCode
                )
            }

            if let error = displayError, !error.isEmpty {
                HStack(alignment: .top, spacing: 8) {
                    Image(systemName: "exclamationmark.circle.fill")
                        .foregroundStyle(.red)
                    Text(error)
                        .font(.subheadline)
                        .foregroundStyle(.red)
                        .textSelection(.enabled)
                }
                .padding(10)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color.red.opacity(0.08))
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            }

            if message.comparePeer != nil && !message.isStreaming && !message.comparePeerStreaming {
                HStack {
                    Button {
                        Haptics.success()
                        onAdoptCompareWinner(compareTab == 1)
                        compareTab = 0
                    } label: {
                        Text("采用此回答（保留另一分支）")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(onAccentColor)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 7)
                            .background(accentColor, in: Capsule())
                    }
                    .buttonStyle(.plain)
                    Spacer()
                }
            }

            if !message.isStreaming {
                assistantFooter(model: displayModel, usage: displayUsage)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func thinkingCard(text: String, durationSec: Int?, streaming: Bool, hasContent: Bool) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Button {
                withAnimation(.spring(response: 0.3, dampingFraction: 0.84)) {
                    thinkingExpanded.toggle()
                }
            } label: {
                HStack(spacing: 6) {
                    if streaming && !hasContent {
                        ProgressView().scaleEffect(0.7)
                    } else {
                        Image(systemName: "atom")
                            .font(.footnote.weight(.medium))
                            .foregroundStyle(accentColor)
                    }
                    Text(thinkingHeaderLabel(durationSec: durationSec, streaming: streaming, hasContent: hasContent))
                        .font(.footnote.weight(.medium))
                        .foregroundStyle(.secondary)
                    Image(systemName: "chevron.right")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(.tertiary)
                        .rotationEffect(.degrees(thinkingExpanded || (streaming && !hasContent) ? 90 : 0))
                }
                .padding(.vertical, 4)
            }
            .buttonStyle(.plain)

            if thinkingExpanded || (streaming && !hasContent) {
                HStack(alignment: .top, spacing: 10) {
                    Capsule()
                        .fill(accentColor.opacity(0.45))
                        .frame(width: 2)
                    Text(text)
                        .font(.footnote)
                        .lineSpacing(3)
                        .foregroundStyle(.secondary)
                        .textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
    }

    private func thinkingHeaderLabel(durationSec: Int?, streaming: Bool, hasContent: Bool) -> String {
        if streaming && !hasContent { return "正在深度思考..." }
        if let sec = durationSec { return "已深度思考（用时 \(sec) 秒）" }
        return "已深度思考"
    }

    private func assistantFooter(model: String?, usage: TokenUsage?) -> some View {
        HStack(spacing: 12) {
            if message.versions.count > 1 {
                HStack(spacing: 4) {
                    Button {
                        onSwitchVersion(-1)
                    } label: {
                        Image(systemName: "chevron.left").font(.caption2.weight(.semibold))
                    }
                    .disabled(message.activeVersionIndex <= 0)

                    Text("\(message.activeVersionIndex + 1) / \(message.versions.count)")
                        .font(.caption2.monospacedDigit())

                    Button {
                        onSwitchVersion(1)
                    } label: {
                        Image(systemName: "chevron.right").font(.caption2.weight(.semibold))
                    }
                    .disabled(message.activeVersionIndex >= message.versions.count - 1)
                }
                .foregroundStyle(.secondary)
                .buttonStyle(.plain)
            }

            Button {
                onCopy()
                copied = true
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.4) { copied = false }
            } label: {
                Image(systemName: copied ? "checkmark" : "doc.on.doc")
                    .font(.system(size: 14, weight: .medium))
            }
            .accessibilityLabel("复制")

            Button {
                onSpeak()
            } label: {
                Image(systemName: isSpeakingThis ? "stop.circle" : "speaker.wave.2")
                    .font(.system(size: 14, weight: .medium))
            }
            .accessibilityLabel(isSpeakingThis ? "停止朗读" : "朗读")

            if isLastAssistant {
                Button {
                    onRegenerate()
                } label: {
                    Image(systemName: "arrow.clockwise")
                        .font(.system(size: 14, weight: .medium))
                }
                .accessibilityLabel("重新生成")
            }

            Menu {
                Menu {
                    ForEach(Array(allModelOptions.enumerated()), id: \.offset) { _, opt in
                        Button("\(opt.model) · \(opt.api.name)") {
                            onRetryWithModel(opt.api.id, opt.model)
                        }
                    }
                } label: {
                    Label("换模型重答", systemImage: "cpu")
                }

                Menu {
                    Button("深入追问") { onQuickFollowUp("请针对以上内容进一步深入展开，给出更多细节或示例。") }
                    Button("简明解释") { onQuickFollowUp("请用通俗易懂的三两句话简要概括上面的内容。") }
                    Button("中英互译") { onQuickFollowUp("请把以上内容翻译为英文（若是英文则翻译为中文）。") }
                } label: {
                    Label("快捷追问", systemImage: "text.bubble")
                }

                Button {
                    onBranchNewSession()
                } label: {
                    Label("从此分支新建", systemImage: "arrow.triangle.branch")
                }

                Button {
                    onToggleBookmark()
                } label: {
                    Label(message.bookmarked ? "取消收藏" : "收藏回复", systemImage: message.bookmarked ? "star.fill" : "star")
                }

                Button {
                    onShareCard()
                } label: {
                    Label("生成分享图", systemImage: "photo")
                }
            } label: {
                Image(systemName: message.bookmarked ? "star.fill" : "ellipsis")
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(message.bookmarked ? Color.orange : Color.secondary)
            }
            .accessibilityLabel("更多")

            Spacer(minLength: 6)

            if let model, !model.isEmpty {
                HStack(spacing: 4) {
                    Text(model)
                    if let usage {
                        Text("↑\(usage.inputTokens) ↓\(usage.outputTokens)")
                    }
                    if let cost = PricingEstimator.formattedCost(model: model, usage: usage) {
                        Text(cost)
                    }
                }
                .font(.caption2)
                .foregroundStyle(.tertiary)
                .lineLimit(1)
            }
        }
        .foregroundStyle(.secondary)
        .buttonStyle(.plain)
        .padding(.top, 2)
    }
}
