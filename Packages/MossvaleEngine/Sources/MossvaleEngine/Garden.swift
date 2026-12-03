import Foundation

/// The garden beds: an active loop beside the idle one. Plant a crop (one of it is the seed), wait in real time,
/// water it once when it asks, and harvest. Harvesting right after it ripens ("fresh") gives more and can turn
/// the harvest golden; after that the crop just waits, it never withers.
public struct GardenDef: Codable, Sendable {
    public struct Crop: Codable, Sendable {
        /// The farming activity this crop stands for (its item, level and lock).
        public var activity: String
        /// Grow time in seconds.
        public var seconds: Double
        /// What one harvest gives at bed level 1, before bonuses.
        public var yield: Int
    }
    public var requires: Requirements?
    /// Free beds: some from the start, more when these buildings are restored.
    public var startBeds: Int
    public var buildingBeds: [String: Int]?
    /// Price of each extra bed, in order.
    public var bedPrices: [Int]
    /// Price to take a bed from level n+1 to n+2.
    public var upgradeCosts: [Int]
    /// Extra yield per bed level above 1 (0.15 = +15%).
    public var yieldPerLevel: Double
    /// The crop asks for water from this share of its growth on.
    public var waterAt: Double
    /// Watering skips this share of the total grow time.
    public var waterSkip: Double
    /// How long a ripe crop stays fresh: this share of its grow time, clamped to [freshMin, freshMax] seconds.
    public var freshFraction: Double
    public var freshMin: Double
    public var freshMax: Double
    /// Extra yield for a fresh harvest (0.5 = +50%).
    public var freshBonus: Double
    /// Chance that a fresh harvest turns golden.
    public var goldenChance: Double
    public var goldenMultiplier: Double
    public var goldenCoinsPerMinute: Double
    public var goldenCoinsMin: Int
    public var crops: [Crop]

    public func crop(_ activity: String) -> Crop? { crops.first { $0.activity == activity } }
}

/// One garden bed in the save.
public struct Bed: Codable, Equatable, Sendable {
    /// The crop growing here (an activity id), nil when empty.
    public var crop: String?
    public var plantedAt: Date?
    public var watered: Bool = false
    public var level: Int = 1
    /// What was planted last (for "plant again").
    public var lastCrop: String?
    public init(crop: String? = nil, plantedAt: Date? = nil, watered: Bool = false, level: Int = 1, lastCrop: String? = nil) {
        self.crop = crop; self.plantedAt = plantedAt; self.watered = watered; self.level = level; self.lastCrop = lastCrop
    }
}

public enum BedPhase: Equatable, Sendable {
    case empty
    /// `thirsty`: it can be watered now.
    case growing(progress: Double, remaining: Double, thirsty: Bool)
    /// `freshLeft`: seconds left in the fresh window (0 = no longer fresh).
    case ripe(freshLeft: Double)

    public var isRipe: Bool { if case .ripe = self { return true }; return false }
    public var isFresh: Bool { if case .ripe(let f) = self { return f > 0 }; return false }
}

public struct HarvestResult: Equatable, Sendable {
    public var item: String
    public var qty: Int
    public var fresh: Bool
    public var golden: Bool
    public var coins: Int
}

public enum GardenError: Error, Equatable { case locked, noSeed, busy, notRipe, alreadyWatered, notThirsty, notEnoughCoins, maxed, unknown }

public extension Engine {
    var garden: GardenDef? { content.garden }

    func isGardenOpen(_ s: GameState) -> Bool {
        guard let g = garden else { return false }
        return requirementsMet(g.requires, s) == nil
    }

    /// Beds that come free: the starting ones plus those restored buildings add.
    func freeBeds(_ s: GameState) -> Int {
        guard let g = garden else { return 0 }
        return g.startBeds + (g.buildingBeds ?? [:]).filter { s.isRestored($0.key) }.values.reduce(0, +)
    }

    /// Beds bought with coins (older saves only kept the list, so anything beyond the free beds counts).
    func boughtBeds(_ s: GameState) -> Int { max(s.bedsBought, s.beds.count - freeBeds(s)) }

    /// The beds as they stand: free ones plus bought ones, new ones empty.
    func beds(_ s: GameState) -> [Bed] {
        guard isGardenOpen(s) else { return [] }
        let n = freeBeds(s) + boughtBeds(s)
        return s.beds.count >= n ? s.beds : s.beds + Array(repeating: Bed(), count: n - s.beds.count)
    }

    func gardenCrops() -> [(crop: GardenDef.Crop, activity: ActivityDef)] {
        (garden?.crops ?? []).compactMap { c in content.activityByID[c.activity].map { (c, $0) } }
    }

    /// The item a crop grows (also its seed).
    func cropItem(_ activity: String) -> String? { content.activityByID[activity]?.primaryOutput }

    func cropLock(_ activity: String, _ s: GameState) -> LockReason? {
        guard let a = content.activityByID[activity] else { return nil }
        return lockReason(a, s)
    }

    /// Grow time of the crop now in a bed, after watering.
    func growSeconds(_ bed: Bed) -> Double {
        guard let c = bed.crop, let g = garden, let crop = g.crop(c) else { return 0 }
        return crop.seconds * (bed.watered ? 1 - g.waterSkip : 1)
    }

    func ripeAt(_ bed: Bed) -> Date? {
        guard let p = bed.plantedAt, bed.crop != nil else { return nil }
        return p.addingTimeInterval(growSeconds(bed))
    }

    func freshWindow(_ activity: String) -> Double {
        guard let g = garden, let c = g.crop(activity) else { return 0 }
        return min(g.freshMax, max(g.freshMin, c.seconds * g.freshFraction))
    }

    func phase(_ bed: Bed, at now: Date) -> BedPhase {
        guard let c = bed.crop, let planted = bed.plantedAt, let g = garden, let crop = g.crop(c), let ripe = ripeAt(bed) else { return .empty }
        if now >= ripe {
            return .ripe(freshLeft: max(0, freshWindow(c) - now.timeIntervalSince(ripe)))
        }
        let elapsed = max(0, now.timeIntervalSince(planted))
        let total = growSeconds(bed)
        let progress = min(1, elapsed / max(1, total))
        let thirsty = !bed.watered && elapsed >= crop.seconds * g.waterAt
        return .growing(progress: progress, remaining: ripe.timeIntervalSince(now), thirsty: thirsty)
    }

    /// Items a harvest gives before the fresh and golden bonuses: the crop's yield, the bed's level, and how
    /// fast the farmer would work it (tools, mastery and speed bonuses all count).
    func baseYield(_ activity: String, bedLevel: Int, _ s: GameState) -> Int {
        guard let g = garden, let crop = g.crop(activity), let a = content.activityByID[activity] else { return 0 }
        let boost = a.duration / max(0.1, actionDuration(a, s))
        return max(1, Int((Double(crop.yield) * (1 + g.yieldPerLevel * Double(bedLevel - 1)) * boost).rounded()))
    }

    func freshYield(_ activity: String, bedLevel: Int, _ s: GameState) -> Int {
        Int((Double(baseYield(activity, bedLevel: bedLevel, s)) * (1 + (garden?.freshBonus ?? 0))).rounded())
    }

    /// The next bed's price, or nil when all are bought.
    func nextBedPrice(_ s: GameState) -> Int? {
        garden?.bedPrices[safe: boughtBeds(s)]
    }

    func upgradeCost(_ bed: Bed) -> Int? { garden?.upgradeCosts[safe: bed.level - 1] }

    // MARK: Commands

    /// Plants `activity` in bed `i`, using one of its item as the seed.
    func plant(_ activity: String, bed i: Int, _ s: inout GameState, at now: Date) throws {
        try openBeds(&s)
        guard s.beds.indices.contains(i), let g = garden, g.crop(activity) != nil, let item = cropItem(activity) else { throw GardenError.unknown }
        guard s.beds[i].crop == nil else { throw GardenError.busy }
        if cropLock(activity, s) != nil { throw GardenError.locked }
        if isFreeSeed(activity, s) {
            // Tomás's spare seeds: never stuck without the first crop.
        } else {
            guard s.count(item) >= 1 else { throw GardenError.noSeed }
            s.inventory[item, default: 0] -= 1
        }
        s.beds[i].crop = activity
        s.beds[i].plantedAt = now
        s.beds[i].watered = false
        s.beds[i].lastCrop = activity
    }

    func water(bed i: Int, _ s: inout GameState, at now: Date) throws {
        try openBeds(&s)
        guard s.beds.indices.contains(i) else { throw GardenError.unknown }
        guard case .growing(_, _, let thirsty) = phase(s.beds[i], at: now) else { throw GardenError.notThirsty }
        if s.beds[i].watered { throw GardenError.alreadyWatered }
        guard thirsty else { throw GardenError.notThirsty }
        s.beds[i].watered = true
    }

    /// Harvests a ripe bed: items, farming XP (as if grown by hand) and, when golden, coins.
    func harvest(bed i: Int, _ s: inout GameState, at now: Date) throws -> (HarvestResult, ProgressReport) {
        try openBeds(&s)
        guard s.beds.indices.contains(i), let g = garden, let activity = s.beds[i].crop,
              let a = content.activityByID[activity], let item = cropItem(activity) else { throw GardenError.unknown }
        let ph = phase(s.beds[i], at: now)
        guard ph.isRipe else { throw GardenError.notRipe }
        var r = ProgressReport(from: now, to: now)
        let level = s.beds[i].level
        var qty = ph.isFresh ? freshYield(activity, bedLevel: level, s) : baseYield(activity, bedLevel: level, s)
        var golden = false, coins = 0
        if ph.isFresh {
            s.bedCounter &+= 1
            golden = DeterministicRNG.value(seed: s.seed ^ 0xBB67_AE85_84CA_A73B, counter: s.bedCounter) < g.goldenChance
        }
        if golden {
            qty = Int((Double(qty) * g.goldenMultiplier).rounded())
            coins = max(g.goldenCoinsMin, Int(((g.crop(activity)?.seconds ?? 60) / 60 * g.goldenCoinsPerMinute).rounded()))
            s.coins += coins
        }
        gain(&s, item: item, qty: qty, at: now, report: &r)
        let xp = Int((Double(a.xp * qty) * xpMultiplier(a.skill, modifiers(s))).rounded())
        addXP(&s, skill: a.skill, amount: xp, at: now, report: &r)
        s.actionCounts[activity, default: 0] += qty     // crops build mastery as they're harvested
        s.beds[i].crop = nil
        s.beds[i].plantedAt = nil
        s.beds[i].watered = false
        s.gardenHarvests += 1
        return (HarvestResult(item: item, qty: qty, fresh: ph.isFresh, golden: golden, coins: coins), r)
    }

    func buyBed(_ s: inout GameState) throws {
        try openBeds(&s)
        guard let price = nextBedPrice(s) else { throw GardenError.maxed }
        guard s.coins >= price else { throw GardenError.notEnoughCoins }
        s.coins -= price
        s.bedsBought = boughtBeds(s) + 1
        s.beds = beds(s)
    }

    func upgradeBed(_ i: Int, _ s: inout GameState) throws {
        try openBeds(&s)
        guard s.beds.indices.contains(i) else { throw GardenError.unknown }
        guard let cost = upgradeCost(s.beds[i]) else { throw GardenError.maxed }
        guard s.coins >= cost else { throw GardenError.notEnoughCoins }
        s.coins -= cost
        s.beds[i].level += 1
    }

    /// A crop you have none of (and none growing) is free to plant in one bed: that's how a newly unlocked crop
    /// gets its first seed, and selling or donating the last of one can never leave the farm without it.
    func isFreeSeed(_ activity: String, _ s: GameState) -> Bool {
        guard garden?.crop(activity) != nil, let item = cropItem(activity) else { return false }
        return s.count(item) == 0 && !beds(s).contains { $0.crop == activity }
    }

    /// When the next bed ripens (for a notification), if any is growing.
    func nextRipeAt(_ s: GameState, after now: Date) -> Date? {
        beds(s).compactMap(ripeAt).filter { $0 > now }.min()
    }

    private func openBeds(_ s: inout GameState) throws {
        guard isGardenOpen(s) else { throw GardenError.locked }
        s.beds = beds(s)
    }
}
