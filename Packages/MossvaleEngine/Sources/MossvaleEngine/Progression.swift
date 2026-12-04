import Foundation

// MARK: - Valley level (renown), building upgrades, production rates

public extension Engine {
    /// Current Valley level (1-based).
    func valleyLevel(_ s: GameState) -> Int {
        guard let v = content.valley else { return 1 }
        return max(1, v.thresholds.filter { s.renown >= $0 }.count)
    }

    var maxValleyLevel: Int { content.valley?.thresholds.count ?? 1 }

    /// Renown into the current level and the size of the level (for a progress bar). nil `next` = max level.
    func valleyProgress(_ s: GameState) -> (into: Int, span: Int?) {
        guard let v = content.valley else { return (0, nil) }
        let l = valleyLevel(s)
        let cur = v.thresholds[l - 1]
        guard l < v.thresholds.count else { return (s.renown - cur, nil) }
        return (s.renown - cur, v.thresholds[l] - cur)
    }

    /// The next Valley level that gives something, and what.
    func nextValleyReward(_ s: GameState) -> ValleyDef.LevelReward? {
        let l = valleyLevel(s)
        return content.valley?.rewards.first { $0.level > l }
    }

    func renownFor(_ r: RequestDef) -> Int {
        guard let p = content.valley?.points else { return 0 }
        return p.requestBase + p.requestPerOrder * r.order
    }

    internal func addRenown(_ s: inout GameState, _ points: Int, at: Date, report r: inout ProgressReport) {
        guard points > 0, let v = content.valley else { return }
        let before = valleyLevel(s)
        s.renown += points
        r.renown += points
        let after = valleyLevel(s)
        guard after > before else { return }
        for lvl in (before + 1)...after {
            r.add(.valleyLevelUp(level: lvl), at: at)
            earnGems(&s, gemsDef?.earn.valleyLevel ?? 0, at: at, report: &r)
            for reward in v.rewards where reward.level == lvl {
                guard let rw = reward.reward else { continue }
                switch rw.type {
                case "coins": s.coins += rw.amount ?? 0
                case "item": if let id = rw.id { gain(&s, item: id, qty: rw.amount ?? 1, at: at, report: &r) }
                case "cosmetic": if let id = rw.id { s.cosmetics.insert(id); r.add(.cosmeticUnlocked(id), at: at) }
                default: break
                }
            }
        }
    }

    // MARK: Building upgrades

    func buildingLevel(_ id: String, _ s: GameState) -> Int { s.buildings[id]?.level ?? 0 }

    func maxBuildingLevel(_ b: BuildingDef) -> Int { 1 + (b.upgrades?.count ?? 0) }

    /// The next upgrade of a restored building, if any.
    func nextUpgrade(_ b: BuildingDef, _ s: GameState) -> UpgradeDef? {
        guard s.isRestored(b.id) else { return nil }
        let lvl = buildingLevel(b.id, s)
        return b.upgrades?.first { $0.level == lvl + 1 }
    }

    func canUpgrade(_ b: BuildingDef, _ s: GameState) -> Bool {
        guard let u = nextUpgrade(b, s) else { return false }
        return s.coins >= u.cost.coins && u.cost.items.allSatisfy { s.count($0.item) >= $0.qty }
    }

    /// Any restored building whose next upgrade can be paid right now.
    func affordableUpgrade(_ s: GameState) -> BuildingDef? {
        content.buildings.first { canUpgrade($0, s) }
    }

    @discardableResult
    func upgrade(_ buildingID: String, _ s: inout GameState, at now: Date) throws -> ProgressReport {
        guard let b = content.buildingByID[buildingID] else { throw CommandError.unknown }
        guard let u = nextUpgrade(b, s) else { throw CommandError.notAvailable }
        guard canUpgrade(b, s) else { throw CommandError.notEnoughItems }
        var rep = ProgressReport(from: now, to: now)
        s.coins -= u.cost.coins
        for i in u.cost.items { s.inventory[i.item, default: 0] -= i.qty; rep.consumed[i.item, default: 0] += i.qty }
        s.buildings[b.id]?.level = u.level
        rep.add(.buildingUpgraded(building: b.id, level: u.level), at: now)
        addRenown(&s, u.level * (content.valley?.points.upgradePerLevel ?? 0), at: now, report: &rep)
        return rep
    }

    // MARK: Rates

    /// Expected main items per hour for an activity with every current bonus (mastery doubles included).
    func itemsPerHour(_ a: ActivityDef, _ s: GameState) -> Double {
        let d = actionDuration(a, s)
        let doubleChance = Double(masteryLevel(a.id, s)) * content.balance.masteryDoublePerLevel
        return 3600 / d * Double(a.outputs.first?.qty ?? 1) * (1 + doubleChance)
    }

    func xpPerHour(_ a: ActivityDef, _ s: GameState) -> Double {
        3600 / actionDuration(a, s) * Double(xpPerAction(a, s))
    }
}
