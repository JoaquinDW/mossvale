import WidgetKit
import SwiftUI

private var appGroup: String { Bundle.main.object(forInfoDictionaryKey: "MVAppGroup") as? String ?? "group.com.mossvale.app" }
private var deviceLanguage: String { Locale.current.language.languageCode?.identifier ?? "en" }

private func W(_ key: String, _ lang: String) -> String {
    let text: [String: [String: String]] = [
        "ready": ["en": "%@ to collect", "es": "%@ para recoger"],
        "idle": ["en": "Farm at rest", "es": "Granja en reposo"],
        "open": ["en": "Open the farm", "es": "Abre la granja"],
        "name": ["en": "Farm status", "es": "Estado de la granja"],
        "desc": ["en": "See what's ready to collect and what will finish next.", "es": "Mira qué puedes recoger y qué estará listo después."],
    ]
    return text[key]?[lang] ?? text[key]?["en"] ?? key
}

struct Entry: TimelineEntry {
    let date: Date
    let snap: WidgetSnapshot

    var ready: Int { snap.readyCount(at: date) }
    var next: WidgetSnapshot.Work? { snap.nextWork(at: date) }
    var readyText: String { String(format: W("ready", snap.language), ready.formatted()) }
}

struct Provider: TimelineProvider {
    func placeholder(in context: Context) -> Entry {
        let now = Date.now
        return Entry(date: now, snap: .placeholder(at: now))
    }

    func getSnapshot(in context: Context, completion: @escaping (Entry) -> Void) {
        completion(context.isPreview ? placeholder(in: context) : Entry(date: .now, snap: current))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<Entry>) -> Void) {
        let snap = current
        let entries = snap.timelineDates(from: .now).map { Entry(date: $0, snap: snap) }
        completion(Timeline(entries: entries, policy: .never))
    }

    private var current: WidgetSnapshot {
        WidgetSnapshot.load(group: appGroup) ?? .empty(language: deviceLanguage)
    }
}

private let paper = Color(red: 0.11, green: 0.24, blue: 0.23)
private let ink = Color(red: 0.96, green: 0.92, blue: 0.82)
private let gold = Color(red: 0.92, green: 0.80, blue: 0.49)

struct HomeWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: Entry

    var body: some View {
        HStack(spacing: 10) {
            if family == .systemMedium {
                Image(entry.next?.art ?? "zone_garden_plots")
                    .resizable().scaledToFit().frame(maxWidth: 112)
                    .accessibilityHidden(true)
            }
            VStack(alignment: .leading, spacing: 6) {
                if entry.ready > 0 {
                    Label(entry.readyText, systemImage: "basket.fill")
                        .font(.system(.headline, design: .serif)).foregroundStyle(gold)
                }
                if let next = entry.next {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(next.name).lineLimit(2).font(entry.ready > 0 ? .caption : .headline)
                        Text(timerInterval: entry.date...next.readyAt, countsDown: true)
                            .font(.system(.subheadline, design: .rounded).weight(.semibold).monospacedDigit())
                    }
                    .accessibilityElement(children: .combine)
                } else if entry.ready == 0 {
                    Text(W("idle", entry.snap.language)).font(.system(.headline, design: .serif))
                    Text(W("open", entry.snap.language)).font(.caption).foregroundStyle(ink.opacity(0.8))
                } else {
                    Text(W("open", entry.snap.language)).font(.caption).foregroundStyle(ink.opacity(0.8))
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .foregroundStyle(ink)
        .containerBackground(for: .widget) { paper }
        .widgetURL(WidgetSnapshot.farmURL)
    }
}

struct LockWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: Entry

    var body: some View {
        Group {
            switch family {
            case .accessoryCircular:
                VStack(spacing: 2) {
                    Image(systemName: entry.ready > 0 ? "basket.fill" : entry.next == nil ? "leaf.fill" : "clock")
                        .font(.caption)
                    if entry.ready > 0 {
                        Text(entry.ready.formatted()).font(.headline)
                    } else if let next = entry.next {
                        Text(timerInterval: entry.date...next.readyAt, countsDown: true)
                            .font(.caption2.monospacedDigit()).multilineTextAlignment(.center).minimumScaleFactor(0.7)
                    }
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(entry.ready > 0 ? entry.readyText : entry.next?.name ?? W("idle", entry.snap.language))
            case .accessoryInline:
                if entry.ready > 0 {
                    Label(entry.readyText, systemImage: "basket.fill")
                } else if let next = entry.next {
                    Text("\(next.name) · \(next.readyAt, style: .timer)")
                } else {
                    Text(W("idle", entry.snap.language))
                }
            default:
                VStack(alignment: .leading, spacing: 3) {
                    if entry.ready > 0 {
                        Label(entry.readyText, systemImage: "basket.fill").font(.headline)
                    }
                    if let next = entry.next {
                        Text(next.name).lineLimit(1).font(entry.ready > 0 ? .caption : .headline)
                        if entry.ready == 0 {
                            Text(timerInterval: entry.date...next.readyAt, countsDown: true).font(.caption.monospacedDigit())
                        }
                    } else if entry.ready == 0 {
                        Text(W("idle", entry.snap.language)).font(.headline)
                    }
                }
            }
        }
        .containerBackground(for: .widget) { Color.clear }
        .widgetURL(WidgetSnapshot.farmURL)
    }
}

struct MossvaleHomeWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "MossvaleHome", provider: Provider()) { HomeWidgetView(entry: $0) }
            .configurationDisplayName(W("name", deviceLanguage))
            .description(W("desc", deviceLanguage))
            .supportedFamilies([.systemSmall, .systemMedium])
    }
}

struct MossvaleLockWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "MossvaleLock", provider: Provider()) { LockWidgetView(entry: $0) }
            .configurationDisplayName(W("name", deviceLanguage))
            .description(W("desc", deviceLanguage))
            .supportedFamilies([.accessoryCircular, .accessoryRectangular, .accessoryInline])
    }
}

@main
struct MossvaleWidgetBundle: WidgetBundle {
    var body: some Widget {
        MossvaleHomeWidget()
        MossvaleLockWidget()
    }
}
