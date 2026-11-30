import WidgetKit
import SwiftUI

private var appGroup: String { Bundle.main.object(forInfoDictionaryKey: "MVAppGroup") as? String ?? "group.com.mossvale.app" }

private func W(_ key: String, _ lang: String) -> String {
    let t: [String: [String: String]] = [
        "full": ["en": "Basket full", "es": "Cesta llena"],
        "fullIn": ["en": "Full in", "es": "Llena en"],
        "idle": ["en": "Resting", "es": "Descansando"],
        "open": ["en": "Open to choose an activity", "es": "Abre para elegir actividad"],
        "name": ["en": "Current activity", "es": "Actividad actual"],
        "desc": ["en": "What your farmer is doing and when the basket fills.", "es": "Qué hace tu personaje y cuándo se llena la cesta."],
        "next": ["en": "Next", "es": "Próximo"],
    ]
    return t[key]?[lang] ?? t[key]?["en"] ?? key
}

struct Entry: TimelineEntry {
    let date: Date
    let snap: WidgetSnapshot
}

struct Provider: TimelineProvider {
    func placeholder(in context: Context) -> Entry { Entry(date: .now, snap: .placeholder) }
    func getSnapshot(in context: Context, completion: @escaping (Entry) -> Void) {
        completion(Entry(date: .now, snap: WidgetSnapshot.load(group: appGroup) ?? .placeholder))
    }
    func getTimeline(in context: Context, completion: @escaping (Timeline<Entry>) -> Void) {
        let snap = WidgetSnapshot.load(group: appGroup) ?? .placeholder
        // Two entries: now, and the moment the basket fills (text timers update by themselves in between).
        var entries = [Entry(date: .now, snap: snap)]
        if snap.offlineCapAt > .now { entries.append(Entry(date: snap.offlineCapAt, snap: snap)) }
        completion(Timeline(entries: entries, policy: .never))
    }
}

private extension WidgetSnapshot {
    var capProgress: Double {
        let total = offlineCapSeconds
        let left = offlineCapAt.timeIntervalSinceNow
        return min(1, max(0, 1 - left / max(1, total)))
    }
    var isFull: Bool { offlineCapAt <= .now }
}

private let moss = Color(red: 0.18, green: 0.43, blue: 0.32)
private let paper = Color(red: 0.11, green: 0.24, blue: 0.23)   // teal board backdrop
private let ink = Color(red: 0.96, green: 0.92, blue: 0.82)     // cream text

struct HomeWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: Entry
    var body: some View {
        let s = entry.snap
        HStack(spacing: 12) {
            if family == .systemMedium {
                art(s).frame(width: 120)
            }
            VStack(alignment: .leading, spacing: 4) {
                Text(s.activityName ?? W("idle", s.language)).font(.system(.headline, design: .serif)).foregroundStyle(ink).lineLimit(2)
                if let sk = s.skillName, let lv = s.skillLevel {
                    Text("\(sk) · \(lv)").font(.caption).foregroundStyle(ink.opacity(0.7))
                }
                Spacer(minLength: 2)
                if s.isFull {
                    Label(W("full", s.language), systemImage: "basket.fill").font(.caption.weight(.semibold)).foregroundStyle(moss)
                } else {
                    Text(W("fullIn", s.language)).font(.caption2).foregroundStyle(ink.opacity(0.7))
                    Text(s.offlineCapAt, style: .relative).font(.system(.subheadline, design: .rounded).weight(.semibold)).foregroundStyle(ink)
                    ProgressView(value: s.capProgress).tint(Color(red: 0.92, green: 0.8, blue: 0.49))
                }
                if family == .systemMedium, let next = s.nextGoal {
                    Text("\(W("next", s.language)): \(next)").font(.caption2).foregroundStyle(ink.opacity(0.7)).lineLimit(1)
                }
            }
        }
        .containerBackground(for: .widget) { paper }
        .widgetURL(URL(string: "mossvale://home"))
    }

    @ViewBuilder private func art(_ s: WidgetSnapshot) -> some View {
        if let a = s.activityArt, UIImage(named: a) != nil { Image(a).resizable().scaledToFit() }
        else { Image("zone_garden_plots").resizable().scaledToFit() }
    }
}

struct LockWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: Entry
    var body: some View {
        let s = entry.snap
        switch family {
        case .accessoryCircular:
            Gauge(value: s.capProgress) {
                Image(systemName: "basket.fill")
            } currentValueLabel: {
                Image(systemName: s.isFull ? "checkmark" : "leaf.fill")
            }
            .gaugeStyle(.accessoryCircular)
            .containerBackground(for: .widget) { Color.clear }
        case .accessoryInline:
            if s.isFull { Text("\(W("full", s.language))") } else { Text("\(s.activityName ?? "") · \(s.offlineCapAt, style: .relative)") }
        default:
            VStack(alignment: .leading, spacing: 2) {
                Text(s.activityName ?? W("idle", s.language)).font(.headline).lineLimit(1)
                if s.isFull { Text(W("full", s.language)).font(.caption) }
                else { HStack(spacing: 4) { Text(W("fullIn", s.language)); Text(s.offlineCapAt, style: .relative) }.font(.caption) }
                ProgressView(value: s.capProgress)
            }
            .containerBackground(for: .widget) { Color.clear }
        }
    }
}

struct MossvaleHomeWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "MossvaleHome", provider: Provider()) { HomeWidgetView(entry: $0) }
            .configurationDisplayName(W("name", Locale.current.language.languageCode?.identifier ?? "en"))
            .description(W("desc", Locale.current.language.languageCode?.identifier ?? "en"))
            .supportedFamilies([.systemSmall, .systemMedium])
    }
}

struct MossvaleLockWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "MossvaleLock", provider: Provider()) { LockWidgetView(entry: $0) }
            .configurationDisplayName(W("name", Locale.current.language.languageCode?.identifier ?? "en"))
            .description(W("desc", Locale.current.language.languageCode?.identifier ?? "en"))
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
