import SwiftUI
import UIKit

private enum MarkdownBlock: Identifiable {
    case text(id: Int, raw: String)
    case heading(id: Int, level: Int, raw: String)
    case quote(id: Int, raw: String)
    case code(id: Int, language: String, code: String)
    case table(id: Int, headers: [String], rows: [[String]])
    case divider(id: Int)

    var id: Int {
        switch self {
        case .text(let id, _),
             .heading(let id, _, _),
             .quote(let id, _),
             .code(let id, _, _),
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

            // 代码块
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

            // Markdown 表格（至少两行，第二行为 |---| ）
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

            // 分隔线
            if trimmed == "---" || trimmed == "***" || trimmed == "___" {
                flushText()
                blocks.append(.divider(id: nextId))
                nextId += 1
                i += 1
                continue
            }

            // 标题
            if let heading = parseHeading(trimmed) {
                flushText()
                blocks.append(.heading(id: nextId, level: heading.level, raw: heading.text))
                nextId += 1
                i += 1
                continue
            }

            // 引用块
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
    if let attributed = try? AttributedString(
        markdown: raw,
        options: AttributedString.MarkdownParsingOptions(
            interpretedSyntax: .inlineOnlyPreservingWhitespace,
            failurePolicy: .returnPartiallyParsedIfPossible
        )
    ) {
        return Text(attributed)
    }
    return Text(raw)
}

struct MarkdownView: View {
    let content: String
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let blocks = MarkdownParser.parse(content)
        VStack(alignment: .leading, spacing: 10) {
            ForEach(blocks) { block in
                switch block {
                case .text(_, let raw):
                    inlineMarkdownText(raw)
                        .font(.body)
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

                case .quote(_, let raw):
                    HStack(alignment: .top, spacing: 10) {
                        Capsule()
                            .fill(Color.secondary.opacity(0.38))
                            .frame(width: 3)
                        inlineMarkdownText(raw)
                            .font(.subheadline)
                            .lineSpacing(3)
                            .foregroundStyle(.secondary)
                            .textSelection(.enabled)
                    }
                    .padding(.vertical, 2)

                case .code(_, let lang, let code):
                    CodeBlockCard(language: lang, code: code, colorScheme: colorScheme)

                case .table(_, let headers, let rows):
                    MarkdownTableCard(headers: headers, rows: rows, colorScheme: colorScheme)

                case .divider:
                    Divider()
                        .padding(.vertical, 4)
                }
            }
        }
    }

    private func headingFont(level: Int) -> Font {
        switch level {
        case 1: return .title3.weight(.bold)
        case 2: return .headline.weight(.bold)
        default: return .subheadline.weight(.semibold)
        }
    }
}

private struct CodeBlockCard: View {
    let language: String
    let code: String
    let colorScheme: ColorScheme
    @State private var copied = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text(language.isEmpty ? "code" : language)
                    .font(.caption.monospaced().weight(.medium))
                    .foregroundStyle(.secondary)
                Spacer()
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
                Text(code)
                    .font(.system(size: 13, design: .monospaced))
                    .foregroundStyle(.primary)
                    .textSelection(.enabled)
                    .padding(12)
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
    let colorScheme: ColorScheme

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 0) {
                    ForEach(Array(headers.enumerated()), id: \.offset) { _, cell in
                        inlineMarkdownText(cell)
                            .font(.subheadline.weight(.semibold))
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
                                .font(.subheadline)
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

struct MessageRowView: View {
    let message: ChatMessage
    let isLastAssistant: Bool
    let isSpeakingThis: Bool
    let accentColor: Color
    let onCopy: () -> Void
    let onSpeak: () -> Void
    let onRegenerate: () -> Void

    @Environment(\.colorScheme) private var colorScheme
    @State private var thinkingExpanded = false
    @State private var copied = false

    var body: some View {
        if message.role == .user {
            HStack {
                Spacer(minLength: 48)
                Text(message.content)
                    .font(.body)
                    .foregroundStyle(.primary)
                    .textSelection(.enabled)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 11)
                    .background(SolaTheme.userBubbleSurface(for: colorScheme))
                    .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                    .contextMenu {
                        Button("复制") { onCopy() }
                    }
            }
        } else {
            VStack(alignment: .leading, spacing: 10) {
                if !message.thinking.isEmpty {
                    thinkingCard
                }

                if message.content.isEmpty && message.isStreaming && message.errorMessage == nil {
                    HStack(spacing: 8) {
                        ProgressView()
                            .scaleEffect(0.85)
                        Text(message.thinking.isEmpty ? "正在生成..." : "思考中...")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                    .padding(.vertical, 4)
                } else if !message.content.isEmpty {
                    MarkdownView(content: message.content)
                }

                if let error = message.errorMessage, !error.isEmpty {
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

                if !message.isStreaming {
                    assistantFooter
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private var thinkingCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            Button {
                withAnimation(.spring(response: 0.3, dampingFraction: 0.84)) {
                    thinkingExpanded.toggle()
                }
            } label: {
                HStack(spacing: 6) {
                    if message.isStreaming && message.content.isEmpty {
                        ProgressView().scaleEffect(0.7)
                    } else {
                        Image(systemName: "atom")
                            .font(.footnote.weight(.medium))
                            .foregroundStyle(accentColor)
                    }
                    Text(thinkingHeaderLabel)
                        .font(.footnote.weight(.medium))
                        .foregroundStyle(.secondary)
                    Image(systemName: "chevron.right")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(.tertiary)
                        .rotationEffect(.degrees(thinkingExpanded || (message.isStreaming && message.content.isEmpty) ? 90 : 0))
                }
                .padding(.vertical, 4)
            }
            .buttonStyle(.plain)

            if thinkingExpanded || (message.isStreaming && message.content.isEmpty) {
                HStack(alignment: .top, spacing: 10) {
                    Capsule()
                        .fill(accentColor.opacity(0.45))
                        .frame(width: 2)
                    Text(message.thinking)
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

    private var thinkingHeaderLabel: String {
        if message.isStreaming && message.content.isEmpty {
            return "正在深度思考..."
        }
        if let sec = message.thinkingDurationSec {
            return "已深度思考（用时 \(sec) 秒）"
        }
        return "已深度思考"
    }

    private var assistantFooter: some View {
        HStack(spacing: 14) {
            Button {
                onCopy()
                copied = true
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.4) {
                    copied = false
                }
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

            Spacer(minLength: 8)

            if let model = message.model, !model.isEmpty {
                HStack(spacing: 4) {
                    Text(model)
                    if let usage = message.usage {
                        Text("↑\(usage.inputTokens) ↓\(usage.outputTokens)")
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
