import SwiftUI
import WidgetKit

private struct SolaWidgetEntry: TimelineEntry {
    let date: Date
}

private struct SolaWidgetProvider: TimelineProvider {
    func placeholder(in context: Context) -> SolaWidgetEntry {
        SolaWidgetEntry(date: Date())
    }

    func getSnapshot(in context: Context, completion: @escaping (SolaWidgetEntry) -> Void) {
        completion(SolaWidgetEntry(date: Date()))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<SolaWidgetEntry>) -> Void) {
        let entry = SolaWidgetEntry(date: Date())
        let refresh = Calendar.current.date(byAdding: .hour, value: 6, to: Date()) ?? Date().addingTimeInterval(21600)
        completion(Timeline(entries: [entry], policy: .after(refresh)))
    }
}

private struct SolaWidgetContentView: View {
    @Environment(\.widgetFamily) private var family

    var body: some View {
        Group {
            switch family {
            case .accessoryCircular:
                accessoryCircularView
            case .accessoryRectangular:
                accessoryRectangularView
            case .systemSmall:
                homeWidgetView(compact: true)
            default:
                homeWidgetView(compact: false)
            }
        }
        .widgetURL(URL(string: "sola://ask")!)
    }

    private var accessoryCircularView: some View {
        ZStack {
            if #available(iOSApplicationExtension 16.0, *) {
                AccessoryWidgetBackground()
            }
            HStack(spacing: 2.5) {
                ForEach(Array([7.0, 14.0, 10.0, 5.5].enumerated()), id: \.offset) { _, h in
                    Capsule().frame(width: 2.2, height: h)
                }
            }
        }
    }

    private var accessoryRectangularView: some View {
        HStack(spacing: 10) {
            ZStack {
                Circle().fill(Color.primary.opacity(0.16))
                    .frame(width: 32, height: 32)
                Image(systemName: "waveform")
                    .font(.system(size: 15, weight: .semibold))
            }
            VStack(alignment: .leading, spacing: 2) {
                Text("问 Sola")
                    .font(.system(size: 14, weight: .semibold))
                Text("点击提问或开启语音对话")
                    .font(.system(size: 11))
                    .opacity(0.75)
                    .lineLimit(1)
            }
            Spacer(minLength: 0)
        }
    }

    private func homeWidgetView(compact: Bool) -> some View {
        GeometryReader { geo in
            let rowHeight = max(40, (geo.size.height - 10) / 2)
            VStack(spacing: 10) {
                Link(destination: URL(string: "sola://ask")!) {
                    HStack(spacing: 10) {
                        ZStack {
                            Circle()
                                .fill(Color.white)
                                .frame(width: 28, height: 28)
                            Text("S")
                                .font(.system(size: 15, weight: .bold))
                                .foregroundStyle(Color.black)
                        }
                        Text(compact ? "提问" : "向 Sola 提问")
                            .font(.system(size: 16, weight: .medium))
                            .foregroundStyle(Color.white.opacity(0.85))
                        Spacer(minLength: 0)
                    }
                    .padding(.horizontal, 12)
                    .frame(maxWidth: .infinity)
                    .frame(height: rowHeight)
                    .background(Color.white.opacity(0.16), in: Capsule())
                }

                HStack(spacing: 8) {
                    if compact {
                        quickCircle(url: "sola://search", symbol: "globe", size: rowHeight)
                        Spacer(minLength: 0)
                        quickVoiceCircle(size: rowHeight)
                    } else {
                        quickCircle(url: "sola://camera", symbol: "camera", size: rowHeight)
                        Spacer(minLength: 0)
                        quickCircle(url: "sola://search", symbol: "globe", size: rowHeight)
                        Spacer(minLength: 0)
                        quickCircle(url: "sola://ask", symbol: "sparkles", size: rowHeight)
                        Spacer(minLength: 0)
                        quickVoiceCircle(size: rowHeight)
                    }
                }
            }
        }
    }

    private func quickCircle(url: String, symbol: String, size: CGFloat) -> some View {
        Link(destination: URL(string: url)!) {
            Image(systemName: symbol)
                .font(.system(size: 19, weight: .medium))
                .foregroundStyle(.white)
                .frame(width: size, height: size)
                .background(Color.white.opacity(0.16), in: Circle())
        }
    }

    private func quickVoiceCircle(size: CGFloat) -> some View {
        Link(destination: URL(string: "sola://voice")!) {
            HStack(spacing: 3) {
                ForEach(Array([8.0, 17.0, 12.0, 6.5].enumerated()), id: \.offset) { _, h in
                    Capsule()
                        .fill(Color.black)
                        .frame(width: 2.3, height: h)
                }
            }
            .frame(width: size, height: size)
            .background(Color.white, in: Circle())
        }
    }
}

private struct SolaWidgetContainerView: View {
    let entry: SolaWidgetEntry

    var body: some View {
        if #available(iOSApplicationExtension 17.0, *) {
            SolaWidgetContentView()
                .containerBackground(Color(red: 0.06, green: 0.06, blue: 0.07), for: .widget)
        } else {
            SolaWidgetContentView()
                .padding(14)
                .background(Color(red: 0.06, green: 0.06, blue: 0.07))
        }
    }
}

struct SolaQuickWidget: Widget {
    let kind: String = "SolaQuickWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: SolaWidgetProvider()) { entry in
            SolaWidgetContainerView(entry: entry)
        }
        .configurationDisplayName("Sola 快捷入口")
        .description("从主屏幕或锁屏一键发起提问、联网搜索、拍照识图与语音对话。")
        .supportedFamilies(supportedFamilies)
    }

    private var supportedFamilies: [WidgetFamily] {
        if #available(iOSApplicationExtension 16.0, *) {
            return [.systemSmall, .systemMedium, .accessoryCircular, .accessoryRectangular]
        }
        return [.systemSmall, .systemMedium]
    }
}

@main
struct SolaWidgetsBundle: WidgetBundle {
    var body: some Widget {
        SolaQuickWidget()
    }
}
