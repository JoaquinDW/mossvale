import Foundation

/// Plain values shared through the App Group so widgets can track completion without the engine.
struct WidgetSnapshot: Codable, Equatable {
    struct Work: Codable, Equatable {
        let name: String
        let art: String
        let readyAt: Date
    }

    let work: [Work]
    let language: String

    func readyCount(at date: Date) -> Int {
        work.lazy.filter { $0.readyAt <= date }.count
    }

    func nextWork(at date: Date) -> Work? {
        work.lazy.filter { $0.readyAt > date }.min { $0.readyAt < $1.readyAt }
    }

    func timelineDates(from date: Date) -> [Date] {
        [date] + Set(work.map(\.readyAt).filter { $0 > date }).sorted()
    }

    private static let key = "mv.widgetSnapshot"
    static let farmURL = URL(string: "mossvale://farm-status")

    static func load(group: String) -> WidgetSnapshot? {
        guard let data = UserDefaults(suiteName: group)?.data(forKey: key) else { return nil }
        return try? JSONDecoder().decode(WidgetSnapshot.self, from: data)
    }

    func save(group: String) {
        guard let data = try? JSONEncoder().encode(self) else { return }
        UserDefaults(suiteName: group)?.set(data, forKey: Self.key)
    }

    static func empty(language: String) -> WidgetSnapshot {
        WidgetSnapshot(work: [], language: language)
    }

    static func placeholder(at date: Date) -> WidgetSnapshot {
        WidgetSnapshot(work: [
            Work(name: "Turnips", art: "zone_garden_plots", readyAt: date),
            Work(name: "Minnow", art: "zone_mill_creek", readyAt: date.addingTimeInterval(900))
        ], language: "en")
    }
}
