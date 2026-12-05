import Foundation

/// The hard currency's rules (gems.json).
public struct GemsDef: Codable, Sendable {
    public struct Earn: Codable, Sendable {
        public var valleyLevel: Int
        public var buildingRestored: Int
        public var pageCompleted: Int
    }
    public struct FinishNow: Codable, Sendable {
        /// cost = max(minimum, ceil(remainingMinutes ^ exponent / divisor))
        public var exponent: Double
        public var divisor: Double
        public var minimum: Int
        /// The app asks before spending more than this on one timer.
        public var confirmAbove: Int
    }
    public struct Exchange: Codable, Sendable, Identifiable {
        public var id: String
        public var gems: Int
        public var multiplier: Int
        public var art: String?
    }
    public struct GearChest: Codable, Sendable, Identifiable {
        public var id: String
        /// Guaranteed rarity (index into gear.json rarities).
        public var rarity: Int
        public var gems: Int
        public var art: String?
    }
    public struct Pack: Codable, Sendable, Identifiable {
        /// App Store product id after the bundle id (e.g. "gems.80").
        public var product: String
        public var gems: Int
        public var badge: String?
        public var art: String?
        public var id: String { product }
    }
    public var welcome: Int
    public var earn: Earn
    public var finishNow: FinishNow
    public var exchange: [Exchange]
    public var coinsBase: Int
    public var coinsPerValleyLevel: Int
    public var gearChests: [GearChest]
    public var packs: [Pack]
}

public enum GemError: Error, Equatable {
    case notEnough(need: Int, have: Int)
    case nothingToFinish
    case bagFull
    case unknownProduct
    case unknown
}

/// Gems: earned a few times in play, bought in packs, spent on finishing timers, coins and exclusive gear.
/// Every change goes through here so the balance never goes negative and a purchase is never credited twice.
public extension Engine {
    var gemsDef: GemsDef? { content.gems }

    // MARK: Earning

    /// Saves from before gems existed get the same welcome gift a new farm starts with (once).
    @discardableResult
    func grantWelcomeGems(_ s: inout GameState) -> Int {
        guard !s.welcomeGemsGiven, let g = gemsDef else { return 0 }
        s.welcomeGemsGiven = true
        s.gems += g.welcome
        s.gemsEarned += g.welcome
        return g.welcome
    }

    internal func earnGems(_ s: inout GameState, _ n: Int, at: Date, report r: inout ProgressReport) {
        guard n > 0 else { return }
        s.gems += n
        s.gemsEarned += n
        r.add(.gemsEarned(n), at: at)
    }

    // MARK: Buying

    /// Credits a purchased pack once per App Store transaction. Returns the gems added (0 when it was already credited).
    @discardableResult
    func creditGemPack(product: String, transaction: String, _ s: inout GameState) throws -> Int {
        guard let pack = gemsDef?.packs.first(where: { $0.product == product }) else { throw GemError.unknownProduct }
        guard !s.gemPurchases.contains(transaction) else { return 0 }
        s.gemPurchases.append(transaction)
        if s.gemPurchases.count > 500 { s.gemPurchases.removeFirst(s.gemPurchases.count - 500) }
        s.gems += pack.gems
        s.gemsBought += pack.gems
        return pack.gems
    }

    // MARK: Spending

    private func spendGems(_ n: Int, _ s: inout GameState) throws {
        guard n >= 0 else { throw GemError.unknown }
        guard s.gems >= n else { throw GemError.notEnough(need: n, have: s.gems) }
        s.gems -= n
        s.gemsSpent += n
    }

    /// What finishing a timer with this much time left costs.
    func finishNowCost(remaining seconds: Double) -> Int {
        guard let f = gemsDef?.finishNow, seconds > 0 else { return 0 }
        let minutes = seconds / 60
        return max(f.minimum, Int((pow(minutes, f.exponent) / f.divisor).rounded(.up)))
    }

    /// The cost to finish this bed, stove or post right now (nil when nothing is growing, cooking or working there).
    func finishNowCost(_ source: FarmWork.Source, _ s: GameState, at now: Date) -> Int? {
        guard let w = farmWork(s).first(where: { $0.source == source }), w.readyAt > now else { return nil }
        return finishNowCost(remaining: w.readyAt.timeIntervalSince(now))
    }

    /// Finishes a timer at once: it becomes ready now, as if collected the moment it finished (so it is fresh).
    @discardableResult
    func finishNow(_ source: FarmWork.Source, _ s: inout GameState, at now: Date) throws -> Int {
        guard let w = farmWork(s).first(where: { $0.source == source }), w.readyAt > now else { throw GemError.nothingToFinish }
        let left = w.readyAt.timeIntervalSince(now)
        let cost = finishNowCost(remaining: left)
        try spendGems(cost, &s)
        try makeReady(source, earlierBy: left, &s)
        return cost
    }

    /// Developer tool: every bed, stove and post that's working becomes ready now, free.
    @discardableResult
    func devFinishAll(_ s: inout GameState, at now: Date) -> Int {
        var n = 0
        for w in farmWork(s) where w.readyAt > now {
            if (try? makeReady(w.source, earlierBy: w.readyAt.timeIntervalSince(now), &s)) != nil { n += 1 }
        }
        return n
    }

    private func makeReady(_ source: FarmWork.Source, earlierBy left: Double, _ s: inout GameState) throws {
        switch source {
        case .bed(let i):
            guard s.beds.indices.contains(i), let t = s.beds[i].plantedAt else { throw GemError.unknown }
            s.beds[i].plantedAt = t.addingTimeInterval(-left)
        case .stove(let i):
            guard s.stoves.indices.contains(i), let t = s.stoves[i].startedAt else { throw GemError.unknown }
            s.stoves[i].startedAt = t.addingTimeInterval(-left)
        case .post(let id, let i):
            guard var list = s.posts[id], list.indices.contains(i), let t = list[i].startedAt else { throw GemError.unknown }
            list[i].startedAt = t.addingTimeInterval(-left)
            s.posts[id] = list
        }
    }

    /// Coins an exchange offer gives at this Valley level.
    func exchangeCoins(_ offer: GemsDef.Exchange, _ s: GameState) -> Int {
        guard let g = gemsDef else { return 0 }
        return offer.multiplier * (g.coinsBase + g.coinsPerValleyLevel * valleyLevel(s))
    }

    @discardableResult
    func exchangeGems(_ offerID: String, _ s: inout GameState) throws -> Int {
        guard let offer = gemsDef?.exchange.first(where: { $0.id == offerID }) else { throw GemError.unknown }
        let coins = exchangeCoins(offer, s)
        try spendGems(offer.gems, &s)
        s.coins += coins
        return coins
    }

    /// The item level a chest piece of this base comes at: the best of the skills it helps.
    func chestItemLevel(_ base: GearDef.Base, _ s: GameState) -> Int {
        let skills = base.skills.contains("all") ? content.skills.map(\.id) : base.skills
        return max(1, skills.map { level($0, s) }.max() ?? 1)
    }

    /// Workshop gear only gems can buy: the player picks the piece, the rarity is guaranteed, the lines are rolled.
    func buyGearChest(_ chestID: String, base baseID: String, _ s: inout GameState, at now: Date) throws -> (GearPiece, ProgressReport) {
        guard let chest = gemsDef?.gearChests.first(where: { $0.id == chestID }),
              let g = content.gear, let base = g.base(baseID), g.rarities.indices.contains(chest.rarity) else { throw GemError.unknown }
        guard s.gearBag.count < gearBagSize(s) else { throw GemError.bagFull }
        try spendGems(chest.gems, &s)
        var r = ProgressReport(from: now, to: now)
        let piece = rollGear(&s, base: base, ilvl: chestItemLevel(base, s), craft: true, rarity: chest.rarity)
        storeGear(piece, &s, at: now, report: &r)
        return (piece, r)
    }
}
