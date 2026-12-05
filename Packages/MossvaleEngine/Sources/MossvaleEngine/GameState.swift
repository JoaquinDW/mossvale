import Foundation

/// One queued job. `remaining == nil` repeats until inputs run out (or forever for gathering).
public struct TaskEntry: Codable, Equatable, Hashable, Sendable {
    public var activity: String
    public var remaining: Int?
    public init(activity: String, remaining: Int? = nil) { self.activity = activity; self.remaining = remaining }
}

/// A worker: the farmer (slot 0) or the Pro helper (slot 1).
/// Crafts run from `queue` in order; when it is empty the slot returns to `fallback` (a gathering activity).
public struct Slot: Codable, Equatable, Sendable {
    public var queue: [TaskEntry] = []
    public var fallback: String?
    /// Seconds already spent on the current action.
    public var progress: Double = 0
    public init(fallback: String? = nil) { self.fallback = fallback }
    public var currentActivity: String? { queue.first?.activity ?? fallback }
    public var isIdle: Bool { currentActivity == nil }
}

public struct BuildingProgress: Codable, Equatable, Sendable {
    public var deposited: [String: Int] = [:]
    public var coinsDeposited: Int = 0
    public var restored: Bool = false
    public var restoredAt: Date?
    /// 0 = ruined, 1 = restored, 2…5 = upgraded.
    public var level: Int = 0
    public init(deposited: [String: Int] = [:], coinsDeposited: Int = 0, restored: Bool = false, restoredAt: Date? = nil, level: Int? = nil) {
        self.deposited = deposited; self.coinsDeposited = coinsDeposited; self.restored = restored; self.restoredAt = restoredAt
        self.level = level ?? (restored ? 1 : 0)
    }
    enum CodingKeys: String, CodingKey { case deposited, coinsDeposited, restored, restoredAt, level }
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        deposited = try c.decodeIfPresent([String: Int].self, forKey: .deposited) ?? [:]
        coinsDeposited = try c.decodeIfPresent(Int.self, forKey: .coinsDeposited) ?? 0
        restored = try c.decodeIfPresent(Bool.self, forKey: .restored) ?? false
        restoredAt = try c.decodeIfPresent(Date.self, forKey: .restoredAt)
        level = try c.decodeIfPresent(Int.self, forKey: .level) ?? (restored ? 1 : 0)
    }
}

/// A gift a villager left at the door, waiting to be opened. Its contents are rolled when it is left.
public struct PendingGift: Codable, Equatable, Identifiable, Sendable {
    public var id: String
    public var villager: String
    /// The `GiftEntry` it came from (for the villager's line).
    public var entry: String
    public var at: Date
    public var items: [ItemQty]
    public var coins: Int
    public var cosmetic: String?
    public init(id: String, villager: String, entry: String, at: Date, items: [ItemQty], coins: Int, cosmetic: String?) {
        self.id = id; self.villager = villager; self.entry = entry; self.at = at; self.items = items; self.coins = coins; self.cosmetic = cosmetic
    }
}

/// The whole save game. Pure value type: encode it, sync it, simulate it.
public struct GameState: Codable, Equatable, Sendable {
    public static let currentVersion = 1
    public var version: Int = GameState.currentVersion
    public var contentVersion: Int
    public var farmerName: String
    public var createdAt: Date
    /// Simulation has been applied up to this moment.
    public var lastSimulatedAt: Date
    /// Seconds of future time that will not be credited (accrued when the device clock moves backwards).
    public var timeDebt: Double = 0
    public var seed: UInt64
    public var rngCounter: UInt64 = 0

    public var coins: Int = 0
    public var skillXP: [String: Int] = [:]
    public var inventory: [String: Int] = [:]
    /// Completed actions per activity (drives mastery).
    public var actionCounts: [String: Int] = [:]
    public var slots: [Slot] = [Slot()]
    public var buildings: [String: BuildingProgress] = [:]
    public var friendship: [String: Int] = [:]
    public var completedRequests: Set<String> = []
    public var discovered: Set<String> = []
    public var completedPages: Set<String> = []
    public var claimedFriendshipLevels: Set<String> = []
    public var cosmetics: Set<String> = []
    public var pets: Set<String> = []
    public var equippedCosmetic: String?
    public var activePet: String?
    public var isPro: Bool = false
    /// Optional future hook (e.g. rewarded "double harvest for 1 hour"). Never forced, unused in MVP.
    public var boostUntil: Date?
    public var totalActions: Int = 0
    /// Lifetime amount obtained per item (drives collection stars).
    public var lifetime: [String: Int] = [:]
    /// Valley renown: earned by everything you do; drives the Valley level.
    public var renown: Int = 0
    /// Gifts waiting at the door (at most one per villager).
    public var gifts: [PendingGift] = []
    /// When each villager last left a gift (cooldown).
    public var lastGiftAt: [String: Date] = [:]
    /// Simulated seconds since the last hourly gift check.
    public var giftClock: Double = 0
    /// Draws taken from the gift random stream (separate from actions, so gifts never shift action results).
    public var giftCounter: UInt64 = 0
    /// Equipment you own, and what's worn in each slot (slot → piece id).
    public var gearBag: [GearPiece] = []
    public var equipped: [String: String] = [:]
    public var gearCounter: UInt64 = 0
    /// Talent ranks learned (node id → rank).
    public var talents: [String: Int] = [:]
    /// Garden beds (empty until the garden opens), the draws taken for golden harvests, and harvests so far.
    public var beds: [Bed] = []
    public var bedCounter: UInt64 = 0
    public var gardenHarvests: Int = 0
    /// Beds bought with coins (free beds come from the start and from buildings).
    public var bedsBought: Int = 0
    /// Kitchen stoves (empty until they open), the order board, the draws taken for orders, and totals so far.
    public var stoves: [Stove] = []
    /// Workbenches, pens and outings: each owned structure's posts, by structure id.
    public var posts: [String: [Post]] = [:]
    public var orders: [Order] = []
    public var orderCounter: UInt64 = 0
    public var ordersFilled: Int = 0
    public var potsCooked: Int = 0
    /// Fishing casts: when the last bonus cast was, and how many casts (and perfect ones) so far.
    public var lastCastAt: Date?
    public var casts: Int = 0
    public var perfectCasts: Int = 0
    /// Stable id for this farm: the key a future account or cloud save attaches to.
    public var playerID: String = ""

    /// Derived from the farm's own random seed and start time, so it never changes and needs no network.
    static func makePlayerID(seed: UInt64, createdAt: Date) -> String {
        "mv-" + String(seed, radix: 16) + "-" + String(Int(createdAt.timeIntervalSince1970), radix: 36)
    }
    /// When this copy was last written (set by the app on every save; picks between copies).
    public var savedAt: Date?
    /// The hard currency, and where it came from / went (lifetime totals).
    public var gems: Int = 0
    public var gemsEarned: Int = 0
    public var gemsBought: Int = 0
    public var gemsSpent: Int = 0
    /// App Store transactions already credited (so a purchase is never counted twice, even after a restore).
    public var gemPurchases: [String] = []
    public var welcomeGemsGiven: Bool = false
    /// The building or request the player chose to work toward (nil: follow the next building).
    public var pinnedGoal: PinnedGoal?

    public init(content: GameContent, farmerName: String, now: Date, seed: UInt64) {
        self.contentVersion = content.contentVersion
        self.farmerName = farmerName
        self.createdAt = now
        self.lastSimulatedAt = now
        self.seed = seed
        self.playerID = GameState.makePlayerID(seed: seed, createdAt: now)
        self.gems = content.gems?.welcome ?? 0
        self.gemsEarned = self.gems
        self.welcomeGemsGiven = true
        self.coins = content.balance.startingCoins
        for s in content.skills { skillXP[s.id] = 0 }
        // Starter (wooden) tools are owned from the beginning.
        for i in content.items where i.tool?.tier == 0 { inventory[i.id] = 1 }
        // A handful of the first crop to sow: crops only grow in the garden, and a crop is its own seed.
        if let first = content.garden?.crops.first, let seed = content.activityByID[first.activity]?.primaryOutput { inventory[seed] = 3 }
    }

    // Tolerant decoding: fields added in later versions fall back to their defaults, so old saves always load.
    enum CodingKeys: String, CodingKey {
        case version, contentVersion, farmerName, createdAt, lastSimulatedAt, timeDebt, seed, rngCounter, coins, skillXP,
             inventory, actionCounts, slots, buildings, friendship, completedRequests, discovered, completedPages,
             claimedFriendshipLevels, cosmetics, pets, equippedCosmetic, activePet, isPro, boostUntil, totalActions, lifetime, renown,
             gifts, lastGiftAt, giftClock, giftCounter, gearBag, equipped, gearCounter, talents, beds, bedCounter, gardenHarvests, bedsBought,
             stoves, orders, orderCounter, ordersFilled, potsCooked, lastCastAt, casts, perfectCasts, posts,
             playerID, savedAt, gems, gemsEarned, gemsBought, gemsSpent, gemPurchases, welcomeGemsGiven, pinnedGoal
    }
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        func v<T: Decodable>(_ k: CodingKeys, _ d: T) throws -> T { try c.decodeIfPresent(T.self, forKey: k) ?? d }
        version = try v(.version, GameState.currentVersion)
        contentVersion = try v(.contentVersion, 1)
        farmerName = try v(.farmerName, "")
        createdAt = try c.decode(Date.self, forKey: .createdAt)
        lastSimulatedAt = try c.decode(Date.self, forKey: .lastSimulatedAt)
        timeDebt = try v(.timeDebt, 0)
        seed = try c.decode(UInt64.self, forKey: .seed)
        rngCounter = try v(.rngCounter, 0)
        coins = try v(.coins, 0)
        skillXP = try v(.skillXP, [:])
        inventory = try v(.inventory, [:])
        actionCounts = try v(.actionCounts, [:])
        slots = try v(.slots, [Slot()])
        buildings = try v(.buildings, [:])
        friendship = try v(.friendship, [:])
        completedRequests = try v(.completedRequests, [])
        discovered = try v(.discovered, [])
        completedPages = try v(.completedPages, [])
        claimedFriendshipLevels = try v(.claimedFriendshipLevels, [])
        cosmetics = try v(.cosmetics, [])
        pets = try v(.pets, [])
        equippedCosmetic = try c.decodeIfPresent(String.self, forKey: .equippedCosmetic)
        activePet = try c.decodeIfPresent(String.self, forKey: .activePet)
        isPro = try v(.isPro, false)
        boostUntil = try c.decodeIfPresent(Date.self, forKey: .boostUntil)
        totalActions = try v(.totalActions, 0)
        lifetime = try v(.lifetime, [:])
        renown = try v(.renown, 0)
        gifts = try v(.gifts, [])
        lastGiftAt = try v(.lastGiftAt, [:])
        giftClock = try v(.giftClock, 0)
        giftCounter = try v(.giftCounter, 0)
        gearBag = try v(.gearBag, [])
        equipped = try v(.equipped, [:])
        gearCounter = try v(.gearCounter, 0)
        talents = try v(.talents, [:])
        beds = try v(.beds, [])
        bedCounter = try v(.bedCounter, 0)
        gardenHarvests = try v(.gardenHarvests, 0)
        bedsBought = try v(.bedsBought, 0)
        stoves = try v(.stoves, [])
        posts = try v(.posts, [:])
        orders = try v(.orders, [])
        orderCounter = try v(.orderCounter, 0)
        ordersFilled = try v(.ordersFilled, 0)
        potsCooked = try v(.potsCooked, 0)
        lastCastAt = try c.decodeIfPresent(Date.self, forKey: .lastCastAt)
        casts = try v(.casts, 0)
        perfectCasts = try v(.perfectCasts, 0)
        playerID = try v(.playerID, GameState.makePlayerID(seed: seed, createdAt: createdAt))
        savedAt = try c.decodeIfPresent(Date.self, forKey: .savedAt)
        gems = max(0, try v(.gems, 0))
        gemsEarned = try v(.gemsEarned, 0)
        gemsBought = try v(.gemsBought, 0)
        gemsSpent = try v(.gemsSpent, 0)
        gemPurchases = try v(.gemPurchases, [])
        welcomeGemsGiven = try v(.welcomeGemsGiven, false)
        pinnedGoal = try? c.decodeIfPresent(PinnedGoal.self, forKey: .pinnedGoal)
    }

    public func count(_ item: String) -> Int { inventory[item] ?? 0 }
    public func isRestored(_ building: String) -> Bool { buildings[building]?.restored ?? false }
}

/// Deterministic, order-independent random numbers: draw N is a pure function of (seed, N).
struct DeterministicRNG {
    static func value(seed: UInt64, counter: UInt64) -> Double {
        var z = seed &+ counter &* 0x9E37_79B9_7F4A_7C15
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        z = z ^ (z >> 31)
        return Double(z >> 11) / Double(1 << 53)
    }
}

extension GameState {
    mutating func nextRandom() -> Double {
        rngCounter &+= 1
        return DeterministicRNG.value(seed: seed, counter: rngCounter)
    }
    /// Separate stream for gifts: same seed, different salt and counter.
    mutating func nextGiftRandom() -> Double {
        giftCounter &+= 1
        return DeterministicRNG.value(seed: seed ^ 0x6A09_E667_F3BC_C909, counter: giftCounter)
    }
}

public extension XPTable {
    func level(forXP xp: Int) -> Int {
        // binary search for highest level whose cumulative XP <= xp
        var lo = 0, hi = cumulativeXP.count - 1
        while lo < hi {
            let mid = (lo + hi + 1) / 2
            if cumulativeXP[mid] <= xp { lo = mid } else { hi = mid - 1 }
        }
        return lo + 1
    }
    func xp(forLevel level: Int) -> Int { cumulativeXP[max(0, min(maxLevel, level) - 1)] }
    /// 0...1 progress through the current level.
    func progress(xp: Int) -> Double {
        let l = level(forXP: xp)
        guard l < maxLevel else { return 1 }
        let a = Double(self.xp(forLevel: l)), b = Double(self.xp(forLevel: l + 1))
        return (Double(xp) - a) / (b - a)
    }
}
