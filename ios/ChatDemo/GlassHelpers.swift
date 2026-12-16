import SwiftUI
import UIKit

enum SolaTheme {
    static func canvasBackground(for scheme: ColorScheme) -> Color {
        scheme == .dark ? .black : .white
    }

    static func cardSurface(for scheme: ColorScheme) -> Color {
        scheme == .dark ? Color(red: 0.11, green: 0.11, blue: 0.12) : Color(red: 0.955, green: 0.957, blue: 0.965)
    }

    static func userBubbleSurface(for scheme: ColorScheme) -> Color {
        scheme == .dark ? Color(red: 0.16, green: 0.16, blue: 0.18) : Color(red: 0.949, green: 0.949, blue: 0.960)
    }

    static func hairlineSeparator(for scheme: ColorScheme) -> Color {
        scheme == .dark ? Color.white.opacity(0.12) : Color.black.opacity(0.09)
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
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Capsule().frame(width: 20, height: 2)
            Capsule().frame(width: 13, height: 2)
        }
    }
}

/// 思考深度仪表盘图标：根据 off / low / medium / high 动态旋转指针并填充弧线。
struct ThinkingGaugeView: View {
    let effort: ReasoningEffort
    let accentColor: Color

    private var activeFraction: CGFloat {
        switch effort {
        case .off: return 0.0
        case .low: return 0.25
        case .medium: return 0.50
        case .high: return 0.75
        }
    }

    private var needleDegrees: Double {
        switch effort {
        case .off: return -110
        case .low: return -45
        case .medium: return 18
        case .high: return 88
        }
    }

    var body: some View {
        ZStack {
            Circle()
                .trim(from: 0, to: 0.75)
                .stroke(
                    Color.secondary.opacity(effort == .off ? 0.35 : 0.48),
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
                .opacity(effort == .off ? 0 : 1)

            Circle()
                .fill(effort == .off ? Color.secondary.opacity(0.7) : accentColor)
                .frame(width: 4.5, height: 4.5)

            RoundedRectangle(cornerRadius: 1)
                .fill(effort == .off ? Color.secondary.opacity(0.7) : accentColor)
                .frame(width: 2, height: 6.5)
                .offset(y: -3.2)
                .rotationEffect(.degrees(needleDegrees))
        }
        .frame(width: 22, height: 22)
        .animation(.spring(response: 0.28, dampingFraction: 0.78), value: effort)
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
