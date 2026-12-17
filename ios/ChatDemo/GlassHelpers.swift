import SwiftUI
import UIKit

enum SolaTheme {
    static func canvasBackground(for scheme: ColorScheme) -> Color {
        scheme == .dark ? .black : .white
    }

    static func cardSurface(for scheme: ColorScheme) -> Color {
        scheme == .dark ? Color(red: 0.11, green: 0.11, blue: 0.125) : Color(red: 0.955, green: 0.957, blue: 0.965)
    }

    static func settingsCanvas(for scheme: ColorScheme) -> Color {
        scheme == .dark ? Color(red: 0.04, green: 0.04, blue: 0.05) : Color(uiColor: .systemGroupedBackground)
    }

    static func settingsCardSurface(for scheme: ColorScheme) -> Color {
        scheme == .dark ? Color(red: 0.11, green: 0.11, blue: 0.125) : .white
    }

    static func sheetCanvas(for scheme: ColorScheme) -> Color {
        scheme == .dark ? Color(red: 0.05, green: 0.05, blue: 0.065) : Color(red: 0.96, green: 0.962, blue: 0.97)
    }

    static func sheetCardSurface(for scheme: ColorScheme) -> Color {
        scheme == .dark ? Color(red: 0.118, green: 0.118, blue: 0.138) : .white
    }

    static func subtleSurface(for scheme: ColorScheme) -> Color {
        scheme == .dark ? Color.white.opacity(0.055) : Color.black.opacity(0.032)
    }

    static func userBubbleSurface(for scheme: ColorScheme) -> Color {
        scheme == .dark ? Color(red: 0.145, green: 0.145, blue: 0.165) : Color(red: 0.949, green: 0.949, blue: 0.960)
    }

    static func hairlineSeparator(for scheme: ColorScheme) -> Color {
        scheme == .dark ? Color.white.opacity(0.085) : Color.black.opacity(0.08)
    }
}

struct OptionalRoundedClip: ViewModifier {
    let radius: CGFloat

    @ViewBuilder
    func body(content: Content) -> some View {
        if radius > 0.5 {
            content.clipShape(RoundedRectangle(cornerRadius: radius, style: .continuous))
        } else {
            content
        }
    }
}

enum Haptics {
    static func light() {
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
    }

    static func selection() {
        UISelectionFeedbackGenerator().selectionChanged()
    }

    static func success() {
        UINotificationFeedbackGenerator().notificationOccurred(.success)
    }
}

struct SolaGlassContainer<Content: View>: View {
    let spacing: CGFloat
    @ViewBuilder let content: () -> Content

    init(spacing: CGFloat = 10, @ViewBuilder content: @escaping () -> Content) {
        self.spacing = spacing
        self.content = content
    }

    var body: some View {
        if #available(iOS 26.0, *) {
            GlassEffectContainer(spacing: spacing) {
                content()
            }
        } else {
            content()
        }
    }
}

extension View {
    @ViewBuilder
    func solaGlassCircle(interactive: Bool = true) -> some View {
        if #available(iOS 26.0, *) {
            self.glassEffect(interactive ? .regular.interactive() : .regular, in: .circle)
        } else {
            self
                .background(.ultraThinMaterial, in: Circle())
                .overlay(Circle().strokeBorder(.secondary.opacity(0.24), lineWidth: 0.5))
        }
    }

    @ViewBuilder
    func solaGlassCapsule(interactive: Bool = true) -> some View {
        if #available(iOS 26.0, *) {
            self.glassEffect(interactive ? .regular.interactive() : .regular, in: Capsule())
        } else {
            self
                .background(.ultraThinMaterial, in: Capsule())
                .overlay(Capsule().strokeBorder(.secondary.opacity(0.24), lineWidth: 0.5))
        }
    }

    @ViewBuilder
    func solaGlassRounded(_ cornerRadius: CGFloat, interactive: Bool = true) -> some View {
        if #available(iOS 26.0, *) {
            self.glassEffect(
                interactive ? .regular.interactive() : .regular,
                in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
            )
        } else {
            self
                .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                        .strokeBorder(.secondary.opacity(0.24), lineWidth: 0.5)
                )
        }
    }

    @ViewBuilder
    func solaSymbolMorph() -> some View {
        if #available(iOS 17.0, *) {
            self.contentTransition(.symbolEffect(.replace))
        } else {
            self
        }
    }
}

/// 非对称双线抽屉图标（对齐 ChatGPT iOS）
struct DrawerGlyphIcon: View {
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let tint = colorScheme == .dark ? Color.white : Color.black
        VStack(alignment: .leading, spacing: 6) {
            Capsule().fill(tint).frame(width: 20, height: 2)
            Capsule().fill(tint).frame(width: 13, height: 2)
        }
    }
}

/// 思考深度仪表盘图标：根据当前挡位进度（0...1）动态旋转指针并填充弧线（支持任意数量模型/自定义挡位）。
struct ThinkingGaugeView: View {
    let progress: CGFloat
    let isActive: Bool
    let accentColor: Color

    init(progress: CGFloat, isActive: Bool, accentColor: Color) {
        self.progress = min(1, max(0, progress))
        self.isActive = isActive
        self.accentColor = accentColor
    }

    init(effort: ReasoningEffort, accentColor: Color) {
        switch effort {
        case .off:
            self.progress = 0
            self.isActive = false
        case .low:
            self.progress = 0.33
            self.isActive = true
        case .medium:
            self.progress = 0.67
            self.isActive = true
        case .high:
            self.progress = 1.0
            self.isActive = true
        }
        self.accentColor = accentColor
    }

    private var activeFraction: CGFloat {
        isActive ? max(0.18, progress * 0.75) : 0
    }

    private var needleDegrees: Double {
        guard isActive else { return -110 }
        return -110 + Double(progress) * 200
    }

    var body: some View {
        ZStack {
            Circle()
                .trim(from: 0, to: 0.75)
                .stroke(
                    Color.primary.opacity(isActive ? 0.42 : 0.34),
                    style: StrokeStyle(lineWidth: 2, lineCap: .round)
                )
                .rotationEffect(.degrees(135))

            Circle()
                .trim(from: 0, to: activeFraction)
                .stroke(
                    accentColor,
                    style: StrokeStyle(lineWidth: 2.1, lineCap: .round)
                )
                .rotationEffect(.degrees(135))
                .opacity(isActive ? 1 : 0)

            Circle()
                .fill(isActive ? accentColor : Color.primary.opacity(0.78))
                .frame(width: 4.5, height: 4.5)

            RoundedRectangle(cornerRadius: 1)
                .fill(isActive ? accentColor : Color.primary.opacity(0.78))
                .frame(width: 2, height: 6.5)
                .offset(y: -3.2)
                .rotationEffect(.degrees(needleDegrees))
        }
        .frame(width: 22, height: 22)
        .animation(.spring(response: 0.28, dampingFraction: 0.78), value: needleDegrees)
    }
}

/// 虚线对话气泡图标（对标 ChatGPT iOS Temporary Chat 按钮）
struct TemporaryChatGlyph: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        let center = CGPoint(x: rect.midX, y: rect.midY)
        let radius = rect.width * 0.45
        for (start, end) in [(205.0, 264.0), (282.0, 346.0), (4.0, 67.0), (85.0, 132.0), (154.0, 186.0)] {
            path.move(
                to: CGPoint(
                    x: center.x + cos(start * .pi / 180) * radius,
                    y: center.y + sin(start * .pi / 180) * radius
                )
            )
            path.addArc(
                center: center,
                radius: radius,
                startAngle: .degrees(start),
                endAngle: .degrees(end),
                clockwise: false
            )
        }
        path.move(to: CGPoint(x: rect.width * 0.15, y: rect.height * 0.72))
        path.addLine(to: CGPoint(x: rect.width * 0.10, y: rect.height * 0.97))
        path.addLine(to: CGPoint(x: rect.width * 0.32, y: rect.height * 0.88))
        return path
    }
}

/// 实时听写波形胶囊条（对标 ChatGPT iOS DictationWaveform）
struct DictationWaveformView: View {
    let levels: [CGFloat]
    var tint: Color = .secondary

    var body: some View {
        GeometryReader { geo in
            let availableWidth = max(12, geo.size.width)
            let availableHeight = max(8, geo.size.height)
            let count = Int(min(128, max(8, floor(availableWidth / 6))))
            let peak = min(availableHeight, 24)
            let baseline: CGFloat = 3

            HStack(spacing: 3) {
                ForEach(0..<count, id: \.self) { idx in
                    let sample = levels.isEmpty ? 0 : levels[idx % levels.count]
                    let clamped = sample.isFinite ? min(1, max(0, sample)) : 0
                    Capsule()
                        .fill(tint)
                        .frame(width: 3, height: baseline + clamped * (peak - baseline))
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .animation(.easeOut(duration: 0.08), value: levels)
        }
        .clipped()
    }
}

/// 水平镜像复制图标（对齐 ChatGPT iOS ChatCopySymbol）
@MainActor
enum ChatCopySymbol {
    private static let symbol = (UIImage(systemName: "square.on.square") ?? UIImage())
        .withHorizontallyFlippedOrientation()
    static var image: Image { Image(uiImage: symbol).renderingMode(.template) }
}

/// 4 根波形柱图标（对齐 ChatGPT iOS VoiceBars）
struct VoiceBarsIcon: View {
    var body: some View {
        HStack(spacing: 2.2) {
            ForEach(Array([8.5, 17.5, 12.5, 6.8].enumerated()), id: \.offset) { _, h in
                Capsule()
                    .frame(width: 2.5, height: h)
            }
        }
        .frame(width: 20, height: 20)
    }
}

/// 极简 11pt 呼吸圆点（对齐 ChatGPT iOS 消息等待态，替代生硬的转圈菊花）
struct StreamingPulseDot: View {
    @State private var expanded = false

    var body: some View {
        Circle()
            .fill(.primary)
            .frame(width: 11, height: 11)
            .scaleEffect(expanded ? 1.16 : 0.80)
            .opacity(expanded ? 0.95 : 0.42)
            .onAppear {
                withAnimation(.easeInOut(duration: 0.85).repeatForever(autoreverses: true)) {
                    expanded = true
                }
            }
            .accessibilityLabel("正在生成")
    }
}

/// 26pt 圆角分组卡片（对齐 ChatGPT iOS GroupCard）
struct SolaGroupCard<Content: View>: View {
    var outlined: Bool = false
    @Environment(\.colorScheme) private var colorScheme
    @ViewBuilder var content: () -> Content

    var body: some View {
        VStack(spacing: 0) {
            content()
        }
        .background(SolaTheme.settingsCardSurface(for: colorScheme), in: RoundedRectangle(cornerRadius: 26, style: .continuous))
        .overlay {
            if outlined {
                RoundedRectangle(cornerRadius: 26, style: .continuous)
                    .strokeBorder(SolaTheme.hairlineSeparator(for: colorScheme), lineWidth: 0.7)
            }
        }
    }
}

/// 52pt 统一行设置行（对齐 ChatGPT iOS SettingsRow）
struct SolaSettingsRow: View {
    let title: String
    var icon: String? = nil
    var detail: String? = nil
    var chevron: Bool = true
    var color: Color = .primary
    var pickerIndicator: Bool = false
    var detailDot: Color? = nil

    var body: some View {
        HStack(spacing: 14) {
            if let icon {
                Image(systemName: icon)
                    .font(.system(size: 19, weight: .regular))
                    .foregroundStyle(color)
                    .frame(width: 24)
            }
            Text(title)
                .foregroundStyle(.primary)
            Spacer(minLength: 8)
            HStack(spacing: 6) {
                if let detailDot {
                    Circle()
                        .fill(detailDot)
                        .frame(width: 12, height: 12)
                        .accessibilityHidden(true)
                }
                if let detail, !detail.isEmpty {
                    Text(detail)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                }
                if pickerIndicator {
                    Image(systemName: "chevron.up.chevron.down")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(.secondary)
                        .accessibilityHidden(true)
                }
            }
            if chevron && !pickerIndicator {
                Image(systemName: "chevron.right")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(.tertiary)
            }
        }
        .font(.system(size: 17))
        .padding(.horizontal, 18)
        .frame(minHeight: 52)
        .contentShape(Rectangle())
    }
}

struct SolaRowDivider: View {
    @Environment(\.colorScheme) private var colorScheme
    var body: some View {
        Divider()
            .overlay(SolaTheme.hairlineSeparator(for: colorScheme))
            .padding(.leading, 52)
            .padding(.trailing, 16)
    }
}
