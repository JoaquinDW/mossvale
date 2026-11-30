import Foundation

/// What the app shares with its widgets (via the App Group). Plain values only, so the widget needs no engine.
struct WidgetSnapshot: Codable, Equatable {
    var farmerName: String
    var activityName: String?
    var activityArt: String?
    var skillName: String?
    var skillLevel: Int?
    var skillID: String?
    var offlineCapAt: Date
    var offlineCapSeconds: Double
    var lastSyncedAt: Date
    var queueDoneAt: Date?
    var nextGoal: String?
    var language: String

    static let key = "mv.widgetSnapshot"

    static func load(group: String) -> WidgetSnapshot? {
        guard let d = UserDefaults(suiteName: group)?.data(forKey: key) else { return nil }
        return try? JSONDecoder().decode(WidgetSnapshot.self, from: d)
    }

    func save(group: String) {
        guard let d = try? JSONEncoder().encode(self) else { return }
        UserDefaults(suiteName: group)?.set(d, forKey: Self.key)
    }

    static let placeholder = WidgetSnapshot(
        farmerName: "Farmer", activityName: "Grow turnips", activityArt: "activity_grow_turnip", skillName: "Farming",
        skillLevel: 3, skillID: "farming", offlineCapAt: Date().addingTimeInterval(9 * 3600), offlineCapSeconds: 12 * 3600,
        lastSyncedAt: Date().addingTimeInterval(-3 * 3600), queueDoneAt: nil, nextGoal: "Carrots at Farming 4", language: "en")
}
