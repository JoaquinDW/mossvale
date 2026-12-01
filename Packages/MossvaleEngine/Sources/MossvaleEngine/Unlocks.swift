import Foundation

/// Everything a building opens up when restored, spelled out so the UI can say it plainly:
/// new places (and the crafts practised there), new activities and recipes, who moves into the valley,
/// which buildings can be restored next, and the bonuses.
public struct RestorationPreview: Sendable {
    public struct Place: Sendable {
        public var zone: String
        public var skills: [String]
        public var activities: Int
    }
    public var places: [Place] = []
    /// Activities and recipes that become possible (zone opened or building required), easiest first.
    public var activities: [ActivityDef] = []
    /// Villagers who arrive in the valley.
    public var villagers: [String] = []
    /// Buildings that can be restored afterwards.
    public var nextBuildings: [String] = []
    /// Bonuses and other effects (everything in `unlocks` except new places).
    public var bonuses: [Unlock] = []

    public var isEmpty: Bool { places.isEmpty && activities.isEmpty && villagers.isEmpty && nextBuildings.isEmpty && bonuses.isEmpty }
}

public extension Engine {
    func restorationPreview(_ b: BuildingDef) -> RestorationPreview {
        var p = RestorationPreview()
        let zones = content.zones.filter { $0.unlockedBy == b.id }.map(\.id)
            + b.unlocks.filter { $0.type == "zone" }.compactMap(\.zone)
        for z in Array(NSOrderedSet(array: zones)) as? [String] ?? [] {
            let acts = content.activities.filter { $0.zone == z }
            let skills = content.skills.filter { $0.zone == z }.map(\.id)
            p.places.append(.init(zone: z, skills: skills, activities: acts.count))
        }
        p.activities = content.activities
            .filter { a in zones.contains(a.zone) || a.requires?.building == b.id }
            .sorted { ($0.level, $0.id) < ($1.level, $1.id) }
        p.villagers = content.villagers.filter { $0.requires.building == b.id }.map(\.id)
        p.nextBuildings = content.buildings.filter { $0.requires.building == b.id }.map(\.id)
        p.bonuses = b.unlocks.filter { $0.type != "zone" }
        return p
    }

    /// Activities the player can start right now (unlocked, any inputs aside). Used to spot what's new.
    func unlockedActivityIDs(_ s: GameState) -> Set<String> {
        Set(content.activities.filter { lockReason($0, s) == nil }.map(\.id))
    }
}
