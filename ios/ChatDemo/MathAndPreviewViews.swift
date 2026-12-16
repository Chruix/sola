import SwiftUI
import UIKit
import WebKit

// MARK: - 1. 原生 LaTeX 数学公式渲染器

private enum MathNode {
    case text(String)
    case fraction(AnyView?, String, String, [MathNode], [MathNode])
    case sqrt([MathNode])
    case script(base: [MathNode], sub: [MathNode]?, sup: [MathNode]?)
    case row([MathNode])
}

private indirect enum MathAST: Identifiable {
    case symbol(id: Int, text: String)
    case fraction(id: Int, num: [MathAST], den: [MathAST])
    case root(id: Int, body: [MathAST])
    case script(id: Int, base: MathAST, sub: [MathAST]?, sup: [MathAST]?)
    case group(id: Int, items: [MathAST])

    var id: Int {
        switch self {
        case .symbol(let id, _),
             .fraction(let id, _, _),
             .root(let id, _),
             .script(let id, _, _, _),
             .group(let id, _):
            return id
        }
    }
}

enum LatexConverter {
    private static let commandMap: [String: String] = [
        "alpha": "α", "beta": "β", "gamma": "γ", "delta": "δ", "epsilon": "ε", "varepsilon": "ε",
        "zeta": "ζ", "eta": "η", "theta": "θ", "iota": "ι", "kappa": "κ", "lambda": "λ",
        "mu": "μ", "nu": "ν", "xi": "ξ", "pi": "π", "rho": "ρ", "sigma": "σ", "tau": "τ",
        "upsilon": "υ", "phi": "φ", "varphi": "φ", "chi": "χ", "psi": "ψ", "omega": "ω",
        "Gamma": "Γ", "Delta": "Δ", "Theta": "Θ", "Lambda": "Λ", "Xi": "Ξ", "Pi": "Π",
        "Sigma": "Σ", "Phi": "Φ", "Psi": "Ψ", "Omega": "Ω",
        "sum": "∑", "prod": "∏", "int": "∫", "iint": "∬", "oint": "∮", "infty": "∞",
        "partial": "∂", "nabla": "∇", "pm": "±", "mp": "∓", "times": "×", "div": "÷",
        "cdot": "·", "ast": "*", "leq": "≤", "le": "≤", "geq": "≥", "ge": "≥",
        "neq": "≠", "ne": "≠", "approx": "≈", "equiv": "≡", "sim": "∼", "propto": "∝",
        "rightarrow": "→", "to": "→", "leftarrow": "←", "leftrightarrow": "↔",
        "Rightarrow": "⇒", "Leftarrow": "⇐", "Leftrightarrow": "⇔", "mapsto": "↦",
        "in": "∈", "notin": "∉", "subset": "⊂", "subseteq": "⊆", "cup": "∪", "cap": "∩",
        "emptyset": "∅", "forall": "∀", "exists": "∃", "neg": "¬", "land": "∧", "lor": "∨",
        "ldots": "…", "cdots": "⋯", "quad": " ", "qquad": "  ", "left": "", "right": "",
        "sin": "sin", "cos": "cos", "tan": "tan", "log": "log", "ln": "ln", "exp": "exp",
        "lim": "lim", "max": "max", "min": "min", "sup": "sup", "inf": "inf", "det": "det",
    ]

    private static let supChars: [Character: Character] = [
        "0": "⁰", "1": "¹", "2": "²", "3": "³", "4": "⁴", "5": "⁵", "6": "⁶", "7": "⁷", "8": "⁸", "9": "⁹",
        "+": "⁺", "-": "⁻", "=": "⁼", "(": "⁽", ")": "⁾", "n": "ⁿ", "i": "ⁱ", "x": "ˣ", "y": "ʸ",
    ]

    private static let subChars: [Character: Character] = [
        "0": "₀", "1": "₁", "2": "₂", "3": "₃", "4": "₄", "5": "₅", "6": "₆", "7": "₇", "8": "₈", "9": "₉",
        "+": "₊", "-": "₋", "=": "₌", "(": "₍", ")": "₎", "i": "ᵢ", "j": "ⱼ", "n": "ₙ", "x": "ₓ",
    ]

    /// 将正文中行内数学 `$...$` / `\(...\)` 转成干净 Unicode 数学排版，保证段落自然换行。
    static func renderInlineMathInText(_ raw: String) -> String {
        var out = raw
        // \( ... \)
        out = replaceRegex(out, pattern: #"\\\((.+?)\\\)"#) { inner in
            flattenToUnicode(inner)
        }
        // 单行 $ ... $（避开 $$...$$ 与价格 $100）
        out = replaceRegex(out, pattern: #"(?<!\$)\$(?!\s)([^\$\n]+?)(?<!\s)\$(?!\$)"#) { inner in
            flattenToUnicode(inner)
        }
        return out
    }

    static func flattenToUnicode(_ latex: String) -> String {
        var result = ""
        let chars = Array(latex.trimmingCharacters(in: .whitespacesAndNewlines))
        var i = 0

        func readBracedOrChar() -> String {
            while i < chars.count && chars[i] == " " { i += 1 }
            guard i < chars.count else { return "" }
            if chars[i] == "{" {
                i += 1
                var depth = 1
                var buf = ""
                while i < chars.count && depth > 0 {
                    if chars[i] == "{" { depth += 1 }
                    else if chars[i] == "}" {
                        depth -= 1
                        if depth == 0 { i += 1; break }
                    }
                    buf.append(chars[i])
                    i += 1
                }
                return buf
            }
            if chars[i] == "\\" {
                i += 1
                var cmd = ""
                while i < chars.count && chars[i].isLetter {
                    cmd.append(chars[i])
                    i += 1
                }
                return commandMap[cmd] ?? cmd
            }
            let ch = chars[i]
            i += 1
            return String(ch)
        }

        while i < chars.count {
            let ch = chars[i]
            if ch == "\\" {
                i += 1
                var cmd = ""
                while i < chars.count && chars[i].isLetter {
                    cmd.append(chars[i])
                    i += 1
                }
                if cmd.isEmpty && i < chars.count {
                    result.append(chars[i])
                    i += 1
                    continue
                }
                if cmd == "frac" || cmd == "dfrac" || cmd == "tfrac" {
                    let num = flattenToUnicode(readBracedOrChar())
                    let den = flattenToUnicode(readBracedOrChar())
                    result += "(\(num))/(\(den))"
                } else if cmd == "sqrt" {
                    let inner = flattenToUnicode(readBracedOrChar())
                    result += "√(\(inner))"
                } else if ["text", "mathrm", "mathbf", "mathit", "operatorname"].contains(cmd) {
                    result += readBracedOrChar()
                } else if let mapped = commandMap[cmd] {
                    result += mapped
                } else {
                    result += cmd
                }
            } else if ch == "^" {
                i += 1
                let arg = flattenToUnicode(readBracedOrChar())
                if arg.allSatisfy({ supChars[$0] != nil }) {
                    result += String(arg.compactMap { supChars[$0] })
                } else {
                    result += "^\(arg)"
                }
            } else if ch == "_" {
                i += 1
                let arg = flattenToUnicode(readBracedOrChar())
                if arg.allSatisfy({ subChars[$0] != nil }) {
                    result += String(arg.compactMap { subChars[$0] })
                } else {
                    result += "_\(arg)"
                }
            } else if ch == "{" || ch == "}" {
                i += 1
            } else {
                result.append(ch)
                i += 1
            }
        }
        return result
    }

    private static func replaceRegex(_ source: String, pattern: String, transform: (String) -> String) -> String {
        guard let regex = try? NSRegularExpression(pattern: pattern, options: []) else { return source }
        let ns = source as NSString
        let matches = regex.matches(in: source, range: NSRange(location: 0, length: ns.length))
        guard !matches.isEmpty else { return source }
        var out = source
        for match in matches.reversed() {
            guard match.numberOfRanges >= 2,
                  let fullRange = Range(match.range(at: 0), in: out),
                  let innerRange = Range(match.range(at: 1), in: out) else { continue }
            let replacement = transform(String(out[innerRange]))
            out.replaceSubrange(fullRange, with: replacement)
        }
        return out
    }

    fileprivate static func parseAST(_ latex: String) -> [MathAST] {
        let chars = Array(latex.trimmingCharacters(in: .whitespacesAndNewlines))
        var i = 0
        var idCounter = 0
        func nextId() -> Int { idCounter += 1; return idCounter }

        func skipSpaces() {
            while i < chars.count && (chars[i] == " " || chars[i] == "\t" || chars[i] == "\n") {
                i += 1
            }
        }

        func readGroupOrAtom() -> [MathAST] {
            skipSpaces()
            guard i < chars.count else { return [] }
            if chars[i] == "{" {
                i += 1
                let inner = parseSequence(stopAtBrace: true)
                return inner
            }
            if let atom = parseSingleAtom() {
                return [atom]
            }
            return []
        }

        func readCommandName() -> String {
            var cmd = ""
            while i < chars.count && chars[i].isLetter {
                cmd.append(chars[i])
                i += 1
            }
            if cmd.isEmpty && i < chars.count {
                cmd.append(chars[i])
                i += 1
            }
            return cmd
        }

        func parseSingleAtom() -> MathAST? {
            skipSpaces()
            guard i < chars.count else { return nil }
            let ch = chars[i]
            if ch == "}" { return nil }
            if ch == "{" {
                i += 1
                let items = parseSequence(stopAtBrace: true)
                return .group(id: nextId(), items: items)
            }
            if ch == "\\" {
                i += 1
                let cmd = readCommandName()
                if cmd == "frac" || cmd == "dfrac" || cmd == "tfrac" {
                    let num = readGroupOrAtom()
                    let den = readGroupOrAtom()
                    return .fraction(id: nextId(), num: num, den: den)
                }
                if cmd == "sqrt" {
                    // 跳过可选 [n]
                    skipSpaces()
                    if i < chars.count && chars[i] == "[" {
                        while i < chars.count && chars[i] != "]" { i += 1 }
                        if i < chars.count { i += 1 }
                    }
                    let body = readGroupOrAtom()
                    return .root(id: nextId(), body: body)
                }
                if ["text", "mathrm", "mathbf", "mathit", "operatorname"].contains(cmd) {
                    let items = readGroupOrAtom()
                    return .group(id: nextId(), items: items)
                }
                if let mapped = commandMap[cmd] {
                    return mapped.isEmpty ? nil : .symbol(id: nextId(), text: mapped)
                }
                return .symbol(id: nextId(), text: cmd)
            }
            i += 1
            if ch == "-" { return .symbol(id: nextId(), text: "−") }
            return .symbol(id: nextId(), text: String(ch))
        }

        func parseSequence(stopAtBrace: Bool) -> [MathAST] {
            var nodes: [MathAST] = []
            while i < chars.count {
                skipSpaces()
                guard i < chars.count else { break }
                if stopAtBrace && chars[i] == "}" {
                    i += 1
                    break
                }
                guard let base = parseSingleAtom() else {
                    if !stopAtBrace && chars[i] == "}" { i += 1 }
                    continue
                }
                var sub: [MathAST]?
                var sup: [MathAST]?
                while true {
                    skipSpaces()
                    guard i < chars.count else { break }
                    if chars[i] == "_" && sub == nil {
                        i += 1
                        sub = readGroupOrAtom()
                    } else if chars[i] == "^" && sup == nil {
                        i += 1
                        sup = readGroupOrAtom()
                    } else {
                        break
                    }
                }
                if sub != nil || sup != nil {
                    nodes.append(.script(id: nextId(), base: base, sub: sub, sup: sup))
                } else {
                    nodes.append(base)
                }
            }
            return nodes
        }

        return parseSequence(stopAtBrace: false)
    }
}

struct MathFormulaView: View {
    let latex: String
    var fontScale: CGFloat = 1.0
    @Environment(\.colorScheme) private var colorScheme
    @State private var copied = false

    var body: some View {
        let ast = LatexConverter.parseAST(latex)
        VStack(alignment: .trailing, spacing: 6) {
            ScrollView(.horizontal, showsIndicators: false) {
                MathASTRow(nodes: ast, fontSize: 18 * fontScale)
                    .padding(.vertical, 12)
                    .padding(.horizontal, 16)
                    .frame(maxWidth: .infinity, alignment: .center)
            }
            Button {
                UIPasteboard.general.string = latex
                Haptics.light()
                copied = true
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.4) {
                    copied = false
                }
            } label: {
                Label(copied ? "已复制 LaTeX" : "复制公式", systemImage: copied ? "checkmark" : "doc.on.doc")
                    .font(.caption2.weight(.medium))
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 10)
                    .padding(.bottom, 8)
            }
            .buttonStyle(.plain)
        }
        .background(SolaTheme.cardSurface(for: colorScheme))
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(SolaTheme.hairlineSeparator(for: colorScheme), lineWidth: 0.5)
        )
    }
}

private struct MathASTRow: View {
    let nodes: [MathAST]
    let fontSize: CGFloat

    var body: some View {
        HStack(alignment: .center, spacing: 2) {
            ForEach(nodes) { node in
                MathASTNodeView(node: node, fontSize: fontSize)
            }
        }
    }
}

private struct MathASTNodeView: View {
    let node: MathAST
    let fontSize: CGFloat

    var body: some View {
        switch node {
        case .symbol(_, let text):
            Text(text)
                .font(.system(size: fontSize, design: .serif))
                .foregroundStyle(.primary)

        case .group(_, let items):
            AnyView(MathASTRow(nodes: items, fontSize: fontSize))

        case .fraction(_, let num, let den):
            AnyView(
                VStack(spacing: 3) {
                    MathASTRow(nodes: num, fontSize: fontSize * 0.84)
                        .padding(.horizontal, 4)
                    Rectangle()
                        .fill(Color.primary.opacity(0.85))
                        .frame(height: 1.2)
                    MathASTRow(nodes: den, fontSize: fontSize * 0.84)
                        .padding(.horizontal, 4)
                }
                .fixedSize(horizontal: true, vertical: false)
                .padding(.horizontal, 3)
            )

        case .root(_, let bodyNodes):
            AnyView(
                HStack(alignment: .center, spacing: 1) {
                    Text("√")
                        .font(.system(size: fontSize * 1.15, weight: .light, design: .serif))
                    VStack(spacing: 1) {
                        Rectangle()
                            .fill(Color.primary.opacity(0.85))
                            .frame(height: 1.1)
                        MathASTRow(nodes: bodyNodes, fontSize: fontSize * 0.92)
                            .padding(.horizontal, 3)
                    }
                    .fixedSize(horizontal: true, vertical: false)
                }
            )

        case .script(_, let base, let sub, let sup):
            AnyView(
                HStack(alignment: .center, spacing: 1) {
                    MathASTNodeView(node: base, fontSize: fontSize)
                    VStack(alignment: .leading, spacing: 0) {
                        if let sup {
                            MathASTRow(nodes: sup, fontSize: fontSize * 0.68)
                                .offset(y: -fontSize * 0.22)
                        }
                        if let sub {
                            MathASTRow(nodes: sub, fontSize: fontSize * 0.68)
                                .offset(y: fontSize * 0.22)
                        }
                    }
                }
            )
        }
    }
}

// MARK: - 2. Mermaid 原生流程图 / 时序图预览

struct MermaidDiagramView: View {
    let source: String
    @Environment(\.colorScheme) private var colorScheme
    @State private var showCode = false

    private struct FlowEdge: Identifiable {
        let id = UUID()
        let from: String
        let to: String
        let label: String
    }

    private func parseFlowEdges() -> [FlowEdge] {
        let lines = source.components(separatedBy: .newlines)
        var edges: [FlowEdge] = []
        let arrowPatterns = ["-->", "->>", "->", "---"]
        for raw in lines {
            let line = raw.trimmingCharacters(in: .whitespaces)
            guard !line.isEmpty,
                  !line.hasPrefix("graph"),
                  !line.hasPrefix("flowchart"),
                  !line.hasPrefix("sequenceDiagram") else { continue }
            for arrow in arrowPatterns {
                if let range = line.range(of: arrow) {
                    let lhs = cleanNodeLabel(String(line[..<range.lowerBound]))
                    var rhsRaw = String(line[range.upperBound...]).trimmingCharacters(in: .whitespaces)
                    var edgeLabel = ""
                    if rhsRaw.hasPrefix("|"), let endBar = rhsRaw.dropFirst().firstIndex(of: "|") {
                        edgeLabel = String(rhsRaw[rhsRaw.index(after: rhsRaw.startIndex)..<endBar]).trimmingCharacters(in: .whitespaces)
                        rhsRaw = String(rhsRaw[rhsRaw.index(after: endBar)...]).trimmingCharacters(in: .whitespaces)
                    } else if let colon = line.firstIndex(of: ":"), arrow == "->>" {
                        edgeLabel = String(line[line.index(after: colon)...]).trimmingCharacters(in: .whitespaces)
                        rhsRaw = String(line[range.upperBound..<colon])
                    }
                    let rhs = cleanNodeLabel(rhsRaw)
                    if !lhs.isEmpty && !rhs.isEmpty {
                        edges.append(FlowEdge(from: lhs, to: rhs, label: edgeLabel))
                    }
                    break
                }
            }
        }
        return edges
    }

    private func cleanNodeLabel(_ raw: String) -> String {
        var s = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if let startBracket = s.firstIndex(where: { $0 == "[" || $0 == "(" || $0 == "{" }),
           let endBracket = s.lastIndex(where: { $0 == "]" || $0 == ")" || $0 == "}" }),
           startBracket < endBracket {
            s = String(s[s.index(after: startBracket)..<endBracket])
        }
        return s.trimmingCharacters(in: CharacterSet(charactersIn: "\"'` "))
    }

    var body: some View {
        let edges = parseFlowEdges()
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Label("Mermaid 图表", systemImage: "point.3.connected.trianglepath.dotted")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                Spacer()
                Picker("", selection: $showCode) {
                    Text("图表").tag(false)
                    Text("源码").tag(true)
                }
                .pickerStyle(.segmented)
                .frame(width: 112)
            }

            if showCode || edges.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    Text(source)
                        .font(.system(size: 13, design: .monospaced))
                        .textSelection(.enabled)
                }
            } else {
                VStack(alignment: .leading, spacing: 8) {
                    ForEach(edges) { edge in
                        HStack(spacing: 8) {
                            Text(edge.from)
                                .font(.caption.weight(.medium))
                                .padding(.horizontal, 10)
                                .padding(.vertical, 6)
                                .background(SolaTheme.canvasBackground(for: colorScheme), in: RoundedRectangle(cornerRadius: 8))
                            VStack(spacing: 2) {
                                if !edge.label.isEmpty {
                                    Text(edge.label)
                                        .font(.caption2)
                                        .foregroundStyle(.secondary)
                                }
                                Image(systemName: "arrow.right")
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(.secondary)
                            }
                            Text(edge.to)
                                .font(.caption.weight(.medium))
                                .padding(.horizontal, 10)
                                .padding(.vertical, 6)
                                .background(SolaTheme.canvasBackground(for: colorScheme), in: RoundedRectangle(cornerRadius: 8))
                        }
                    }
                }
            }
        }
        .padding(12)
        .background(SolaTheme.cardSurface(for: colorScheme))
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(SolaTheme.hairlineSeparator(for: colorScheme), lineWidth: 0.5)
        )
    }
}

// MARK: - 3. HTML / SVG 按需安全沙盒预览

struct HtmlSvgPreviewSheet: View {
    let code: String
    let isSvg: Bool
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            SandboxedPreviewWebView(code: code, isSvg: isSvg)
                .ignoresSafeArea(edges: .bottom)
                .navigationTitle(isSvg ? "SVG 预览" : "HTML 实时预览")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("关闭") { dismiss() }
                    }
                }
        }
    }
}

private struct SandboxedPreviewWebView: UIViewRepresentable {
    let code: String
    let isSvg: Bool

    func makeUIView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        config.websiteDataStore = .nonPersistent()
        let webView = WKWebView(frame: .zero, configuration: config)
        webView.isOpaque = false
        webView.backgroundColor = .systemBackground
        return webView
    }

    func updateUIView(_ uiView: WKWebView, context: Context) {
        let html: String
        if isSvg {
            html = """
            <!DOCTYPE html><html><head><meta name="viewport" content="width=device-width,initial-scale=1">
            <meta http-equiv="Content-Security-Policy" content="default-src 'none'; img-src data:; style-src 'unsafe-inline';">
            <style>html,body{margin:0;padding:16px;display:flex;justify-content:center;align-items:center;min-height:100vh;background:transparent;}svg{max-width:100%;height:auto;}</style>
            </head><body>\(code)</body></html>
            """
        } else {
            let escaped = code
                .replacingOccurrences(of: "&", with: "&amp;")
                .replacingOccurrences(of: "\"", with: "&quot;")
            html = """
            <!DOCTYPE html><html><head><meta name="viewport" content="width=device-width,initial-scale=1">
            <style>html,body,iframe{margin:0;padding:0;width:100%;height:100vh;border:none;}</style></head>
            <body><iframe sandbox="allow-scripts" srcdoc="\(escaped)"></iframe></body></html>
            """
        }
        uiView.loadHTMLString(html, baseURL: nil)
    }
}

// MARK: - 4. 图片灯箱（手势缩放 + 分享）

struct LightboxImageItem: Identifiable {
    let id = UUID()
    let image: UIImage
    let title: String
}

struct ImageLightboxSheet: View {
    let item: LightboxImageItem
    @Environment(\.dismiss) private var dismiss
    @State private var scale: CGFloat = 1.0

    var body: some View {
        NavigationStack {
            ZStack {
                Color.black.ignoresSafeArea()
                Image(uiImage: item.image)
                    .resizable()
                    .scaledToFit()
                    .scaleEffect(scale)
                    .gesture(
                        MagnificationGesture()
                            .onChanged { value in
                                scale = min(4.0, max(1.0, value))
                            }
                    )
                    .onTapGesture(count: 2) {
                        withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
                            scale = scale > 1.2 ? 1.0 : 2.0
                        }
                    }
            }
            .navigationTitle(item.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbarColorScheme(.dark, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("关闭") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    ShareLink(item: Image(uiImage: item.image), preview: SharePreview(item.title, image: Image(uiImage: item.image))) {
                        Image(systemName: "square.and.arrow.up")
                    }
                }
            }
        }
    }
}

// MARK: - 5. 高清分享长图导出

struct ShareCardItem: Identifiable {
    let id = UUID()
    let prompt: String
    let reply: String
    let model: String
}

struct ShareCardSheet: View {
    let item: ShareCardItem
    @Environment(\.dismiss) private var dismiss
    @State private var renderedImage: UIImage?

    private var cardContent: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("Sola · 素语")
                    .font(.headline.weight(.bold))
                Spacer()
                if !item.model.isEmpty {
                    Text(item.model)
                        .font(.caption.weight(.medium))
                        .foregroundStyle(.secondary)
                }
            }

            if !item.prompt.isEmpty {
                Text(item.prompt)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.primary)
                    .padding(12)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color(red: 0.94, green: 0.94, blue: 0.95), in: RoundedRectangle(cornerRadius: 14))
            }

            Text(LatexConverter.renderInlineMathInText(item.reply))
                .font(.subheadline)
                .lineSpacing(4)
                .foregroundStyle(.primary)

            Divider()

            Text("Generated locally by Sola")
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
        .padding(20)
        .frame(width: 360, alignment: .leading)
        .background(Color.white)
        .environment(\.colorScheme, .light)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                cardContent
                    .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                    .shadow(color: Color.black.opacity(0.08), radius: 14, y: 4)
                    .padding(20)
            }
            .navigationTitle("分享图预览")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("关闭") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    if let renderedImage {
                        ShareLink(item: Image(uiImage: renderedImage), preview: SharePreview("Sola 分享图", image: Image(uiImage: renderedImage))) {
                            Label("分享", systemImage: "square.and.arrow.up")
                        }
                    }
                }
            }
            .onAppear {
                renderShareImage()
            }
        }
    }

    @MainActor
    private func renderShareImage() {
        let renderer = ImageRenderer(content: cardContent)
        renderer.scale = 3.0
        renderedImage = renderer.uiImage
    }
}
