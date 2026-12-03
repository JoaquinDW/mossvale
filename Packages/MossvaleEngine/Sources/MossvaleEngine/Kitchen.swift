import Foundation

/// The kitchen's active loop, beside the worker's idle cooking: stoves and the order board.
///
/// Stoves: pick a dish, its ingredients go into the pot, and it cooks in real time. Halfway through the pot boils
/// and asks to be stirred (stirring saves time). When it's done the dish stays "just right" for a while: taking it
/// out then gives extra portions. After that it simply waits, warm; nothing ever burns.
///
/// Order board: villagers pin orders for dishes and crops. Filling one pays far better than selling, and a new
/// order arrives a little later. An order you don't want can be swapped, but its replacement takes longer.
public struct KitchenDef: Codable, Sendable {
    public struct Dish: Codable, Sendable {
        /// The cooking activity this pot makes (its inputs, output and lock).
        public var activity: String
        /// Cooking time in seconds.
        public var seconds: Double
        /// Portions in one pot (the ingredients are the recipe's × portions).
        public var portions: Int
    }
    public struct Orders: Codable, Sendable {
        public var requires: Requirements?
        public var slots: Int
        /// The work an order stands for, in seconds of the farmer's time (gathering included).
        public var minEffort: Double
        public var maxEffort: Double
        /// Orders grow with the cooking level: effort × (1 + effortPerLevel × (level − 1)).
        public var effortPerLevel: Double
        public var maxLines: Int
        /// Coins per second of that work (selling pays roughly a quarter of this).
        public var coinsPerSecond: Double
        /// …and never less than this many times what the items would sell for.
        public var valueMultiplier: Double
        /// Share of the XP the items would have given, paid again on delivery.
        public var xpFraction: Double
        public var renown: Int
        public var friendship: Int
        /// Chance that a line after the first asks for a crop rather than a dish (when crops can be grown).
        public var cropChance: Double
        /// Seconds until the next order arrives after delivering one / after swapping one.
        public var deliveredWait: Double
        public var skipWait: Double
    }
    public var requires: Requirements?
    public var startStoves: Int
    public var stovePrices: [Int]
    /// Price to take a stove from level n+1 to n+2.
    public var upgradeCosts: [Int]
    /// Extra portions per stove level above 1 (0.2 = +20%).
    public var portionsPerLevel: Double
    /// The pot boils from this share of its cooking on.
    public var stirAt: Double
    /// Stirring skips this share of the cooking time.
    public var stirSkip: Double
    /// How long a dish stays just right: this share of its cooking time, clamped to [perfectMin, perfectMax] seconds.
    public var perfectFraction: Double
    public var perfectMin: Double
    public var perfectMax: Double
    /// Extra portions for a dish taken out just right (0.5 = +50%).
    public var perfectBonus: Double
    public var dishes: [Dish]
    public var orders: Orders

    public func dish(_ activity: String) -> Dish? { dishes.first { $0.activity == activity } }
}

/// One stove in the save.
public struct Stove: Codable, Equatable, Sendable {
    /// The dish cooking here (an activity id), nil when the stove is free.
    public var dish: String?
    public var startedAt: Date?
    public var stirred: Bool = false
    public var level: Int = 1
    /// What was cooked last (for "cook again").
    public var lastDish: String?
    public init(dish: String? = nil, startedAt: Date? = nil, stirred: Bool = false, level: Int = 1, lastDish: String? = nil) {
        self.dish = dish; self.startedAt = startedAt; self.stirred = stirred; self.level = level; self.lastDish = lastDish
    }
}

public enum PotPhase: Equatable, Sendable {
    case empty
    /// `boiling`: it can be stirred now.
    case cooking(progress: Double, remaining: Double, boiling: Bool)
    /// `perfectLeft`: seconds left while it's just right (0 = it's simply ready).
    case done(perfectLeft: Double)

    public var isDone: Bool { if case .done = self { return true }; return false }
    public var isPerfect: Bool { if case .done(let p) = self { return p > 0 }; return false }
}

public struct PotResult: Equatable, Sendable {
    public var item: String
    public var qty: Int
    public var perfect: Bool
}

/// One order pinned to the board. Its rewards are fixed when it's pinned.
public struct Order: Codable, Equatable, Sendable, Identifiable {
    public var id: UInt64
    public var villager: String
    public var items: [ItemQty]
    public var coins: Int
    public var xp: [XPReward]
    public var renown: Int
    public var friendship: Int
    /// The order shows on the board from this moment (a new order "arrives" a while after the last one).
    public var availableAt: Date
}

extension XPReward: Equatable {
    public static func == (a: XPReward, b: XPReward) -> Bool { a.skill == b.skill && a.amount == b.amount }
}

public enum KitchenError: Error, Equatable { case locked, missingIngredients, busy, notDone, notBoiling, notEnoughCoins, maxed, notArrived, notEnoughItems, unknown }

public extension Engine {
    var kitchen: KitchenDef? { content.kitchen }

    // MARK: Stoves

    func areStovesOpen(_ s: GameState) -> Bool {
        guard let k = kitchen else { return false }
        return requirementsMet(k.requires, s) == nil
    }

    /// The stoves as they stand (a new save has `startStoves` free ones once they open).
    func stoves(_ s: GameState) -> [Stove] {
        guard let k = kitchen, areStovesOpen(s) else { return [] }
        return s.stoves.count >= k.startStoves ? s.stoves : s.stoves + Array(repeating: Stove(), count: k.startStoves - s.stoves.count)
    }

    func stoveDishes() -> [(dish: KitchenDef.Dish, activity: ActivityDef)] {
        (kitchen?.dishes ?? []).compactMap { d in content.activityByID[d.activity].map { (d, $0) } }
    }

    /// What one pot of `activity` takes.
    func potInputs(_ activity: String) -> [ItemQty] {
        guard let d = kitchen?.dish(activity), let a = content.activityByID[activity] else { return [] }
        return a.inputs.map { ItemQty(item: $0.item, qty: $0.qty * d.portions) }
    }

    func canFillPot(_ activity: String, _ s: GameState) -> Bool {
        let inputs = potInputs(activity)
        return !inputs.isEmpty && inputs.allSatisfy { s.count($0.item) >= $0.qty }
    }

    func cookSeconds(_ stove: Stove) -> Double {
        guard let d = stove.dish, let k = kitchen, let dish = k.dish(d) else { return 0 }
        return dish.seconds * (stove.stirred ? 1 - k.stirSkip : 1)
    }

    func doneAt(_ stove: Stove) -> Date? {
        guard let t = stove.startedAt, stove.dish != nil else { return nil }
        return t.addingTimeInterval(cookSeconds(stove))
    }

    func perfectWindow(_ activity: String) -> Double {
        guard let k = kitchen, let d = k.dish(activity) else { return 0 }
        return min(k.perfectMax, max(k.perfectMin, d.seconds * k.perfectFraction))
    }

    func phase(_ stove: Stove, at now: Date) -> PotPhase {
        guard let d = stove.dish, let started = stove.startedAt, let k = kitchen, let dish = k.dish(d), let done = doneAt(stove) else { return .empty }
        if now >= done { return .done(perfectLeft: max(0, perfectWindow(d) - now.timeIntervalSince(done))) }
        let elapsed = max(0, now.timeIntervalSince(started))
        let total = cookSeconds(stove)
        let boiling = !stove.stirred && elapsed >= dish.seconds * k.stirAt
        return .cooking(progress: min(1, elapsed / max(1, total)), remaining: done.timeIntervalSince(now), boiling: boiling)
    }

    /// Portions a pot gives before the "just right" bonus: the dish's portions, the stove's level, and how
    /// fast the farmer cooks (mastery and speed bonuses count).
    func potPortions(_ activity: String, stoveLevel: Int, _ s: GameState) -> Int {
        guard let k = kitchen, let d = k.dish(activity), let a = content.activityByID[activity] else { return 0 }
        let out = Double(d.portions * (a.outputs.first?.qty ?? 1))
        let boost = a.duration / max(0.1, actionDuration(a, s))
        return max(1, Int((out * (1 + k.portionsPerLevel * Double(stoveLevel - 1)) * boost).rounded()))
    }

    func perfectPortions(_ activity: String, stoveLevel: Int, _ s: GameState) -> Int {
        Int((Double(potPortions(activity, stoveLevel: stoveLevel, s)) * (1 + (kitchen?.perfectBonus ?? 0))).rounded())
    }

    func nextStovePrice(_ s: GameState) -> Int? {
        guard let k = kitchen else { return nil }
        return k.stovePrices[safe: stoves(s).count - k.startStoves]
    }

    func upgradeCost(_ stove: Stove) -> Int? { kitchen?.upgradeCosts[safe: stove.level - 1] }

    /// When the next pot is done (for a notification), if any is cooking.
    func nextPotDoneAt(_ s: GameState, after now: Date) -> Date? {
        stoves(s).compactMap(doneAt).filter { $0 > now }.min()
    }

    /// Puts a pot of `activity` on stove `i`; its ingredients are used now.
    func startPot(_ activity: String, stove i: Int, _ s: inout GameState, at now: Date) throws {
        try openStoves(&s)
        guard s.stoves.indices.contains(i), kitchen?.dish(activity) != nil, let a = content.activityByID[activity] else { throw KitchenError.unknown }
        guard s.stoves[i].dish == nil else { throw KitchenError.busy }
        if lockReason(a, s) != nil { throw KitchenError.locked }
        guard canFillPot(activity, s) else { throw KitchenError.missingIngredients }
        for i in potInputs(activity) { s.inventory[i.item, default: 0] -= i.qty }
        s.stoves[i] = Stove(dish: activity, startedAt: now, stirred: false, level: s.stoves[i].level, lastDish: activity)
    }

    func stir(stove i: Int, _ s: inout GameState, at now: Date) throws {
        try openStoves(&s)
        guard s.stoves.indices.contains(i) else { throw KitchenError.unknown }
        guard case .cooking(_, _, let boiling) = phase(s.stoves[i], at: now), boiling else { throw KitchenError.notBoiling }
        s.stoves[i].stirred = true
    }

    /// Takes a finished pot off the stove: the dishes and the cooking XP they'd have given.
    func takeOut(stove i: Int, _ s: inout GameState, at now: Date) throws -> (PotResult, ProgressReport) {
        try openStoves(&s)
        guard s.stoves.indices.contains(i), let activity = s.stoves[i].dish, let a = content.activityByID[activity] else { throw KitchenError.unknown }
        let ph = phase(s.stoves[i], at: now)
        guard ph.isDone else { throw KitchenError.notDone }
        var r = ProgressReport(from: now, to: now)
        let level = s.stoves[i].level
        let qty = ph.isPerfect ? perfectPortions(activity, stoveLevel: level, s) : potPortions(activity, stoveLevel: level, s)
        gain(&s, item: a.primaryOutput, qty: qty, at: now, report: &r)
        let xp = Int((Double(a.xp * qty) * xpMultiplier(a.skill, modifiers(s))).rounded())
        addXP(&s, skill: a.skill, amount: xp, at: now, report: &r)
        s.actionCounts[activity, default: 0] += qty     // dishes build mastery as they come off the stove
        s.stoves[i].dish = nil
        s.stoves[i].startedAt = nil
        s.stoves[i].stirred = false
        s.potsCooked += 1
        return (PotResult(item: a.primaryOutput, qty: qty, perfect: ph.isPerfect), r)
    }

    func buyStove(_ s: inout GameState) throws {
        try openStoves(&s)
        guard let price = nextStovePrice(s) else { throw KitchenError.maxed }
        guard s.coins >= price else { throw KitchenError.notEnoughCoins }
        s.coins -= price
        s.stoves.append(Stove())
    }

    func upgradeStove(_ i: Int, _ s: inout GameState) throws {
        try openStoves(&s)
        guard s.stoves.indices.contains(i) else { throw KitchenError.unknown }
        guard let cost = upgradeCost(s.stoves[i]) else { throw KitchenError.maxed }
        guard s.coins >= cost else { throw KitchenError.notEnoughCoins }
        s.coins -= cost
        s.stoves[i].level += 1
    }

    private func openStoves(_ s: inout GameState) throws {
        guard areStovesOpen(s) else { throw KitchenError.locked }
        s.stoves = stoves(s)
    }

    // MARK: Order board

    func isOrderBoardOpen(_ s: GameState) -> Bool {
        guard let k = kitchen else { return false }
        return requirementsMet(k.orders.requires, s) == nil
    }

    /// The board as it stands. Until the first order is handled, the opening orders are drawn on the fly
    /// (the same ones every time); handling one writes them into the save.
    func orders(_ s: GameState, at now: Date) -> [Order] {
        guard let k = kitchen, isOrderBoardOpen(s) else { return [] }
        var out = s.orders
        var counter = s.orderCounter
        while out.count < k.orders.slots {
            counter &+= 1
            out.append(makeOrder(id: counter, s, availableAt: now))
        }
        return out
    }

    func canFill(_ o: Order, _ s: GameState) -> Bool { o.items.allSatisfy { s.count($0.item) >= $0.qty } }

    /// Hands over the order in slot `i`: coins, XP, renown and friendship; the next order arrives a little later.
    func fillOrder(_ i: Int, _ s: inout GameState, at now: Date) throws -> ProgressReport {
        try openOrders(&s, at: now)
        guard let k = kitchen, s.orders.indices.contains(i) else { throw KitchenError.unknown }
        let o = s.orders[i]
        guard now >= o.availableAt else { throw KitchenError.notArrived }
        guard canFill(o, s) else { throw KitchenError.notEnoughItems }
        var r = ProgressReport(from: now, to: now)
        for x in o.items { s.inventory[x.item, default: 0] -= x.qty; r.consumed[x.item, default: 0] += x.qty }
        s.coins += o.coins
        for x in o.xp { addXP(&s, skill: x.skill, amount: x.amount, at: now, report: &r) }
        addRenown(&s, o.renown, at: now, report: &r)
        if content.villagerByID[o.villager] != nil { addFriendship(&s, villager: o.villager, points: o.friendship, at: now, report: &r) }
        s.ordersFilled += 1
        s.orderCounter &+= 1
        s.orders[i] = makeOrder(id: s.orderCounter, s, availableAt: now.addingTimeInterval(k.orders.deliveredWait))
        return r
    }

    /// Takes down an order nobody wants to make; a new one is pinned after a longer wait.
    func swapOrder(_ i: Int, _ s: inout GameState, at now: Date) throws {
        try openOrders(&s, at: now)
        guard let k = kitchen, s.orders.indices.contains(i) else { throw KitchenError.unknown }
        guard now >= s.orders[i].availableAt else { throw KitchenError.notArrived }
        s.orderCounter &+= 1
        s.orders[i] = makeOrder(id: s.orderCounter, s, availableAt: now.addingTimeInterval(k.orders.skipWait))
    }

    /// When the next order arrives (for the board's countdown), if one is on its way.
    func nextOrderAt(_ s: GameState, after now: Date) -> Date? {
        orders(s, at: now).map(\.availableAt).filter { $0 > now }.min()
    }

    private func openOrders(_ s: inout GameState, at now: Date) throws {
        guard isOrderBoardOpen(s) else { throw KitchenError.locked }
        let board = orders(s, at: now)
        if board.count > s.orders.count {
            s.orderCounter = board.map(\.id).max() ?? s.orderCounter
            s.orders = board
        }
    }

    /// Seconds of the farmer's work one of `item` stands for: the action that makes it plus, for dishes,
    /// the work behind its ingredients.
    func effort(_ item: String, depth: Int = 0) -> Double {
        guard depth < 6, let a = content.producers[item]?.first(where: { $0.primaryOutput == item }) else { return 0 }
        let made = Double(max(1, a.outputs.first?.qty ?? 1))
        let inputs = a.inputs.reduce(0.0) { $0 + Double($1.qty) * effort($1.item, depth: depth + 1) }
        return (a.duration + inputs) / made
    }

    /// Draws order `id`: deterministic for a given save, seed and id.
    internal func makeOrder(id: UInt64, _ s: GameState, availableAt: Date) -> Order {
        guard let k = kitchen?.orders else { return Order(id: id, villager: "", items: [], coins: 0, xp: [], renown: 0, friendship: 0, availableAt: availableAt) }
        var draw: UInt64 = 0
        func rand() -> Double {
            draw &+= 1
            return DeterministicRNG.value(seed: s.seed ^ 0x3C6E_F372_FE94_F82B, counter: id &* 16 &+ draw)
        }
        func pick<T>(_ xs: [T]) -> T { xs[min(xs.count - 1, Int(rand() * Double(xs.count)))] }

        let dishes = (content.activitiesBySkill["cooking"] ?? [])
            .filter { lockReason($0, s) == nil && effort($0.primaryOutput) > 0 }.map(\.primaryOutput)
        let crops = isGardenOpen(s) ? gardenCrops().filter { cropLock($0.activity.id, s) == nil }.map(\.activity.primaryOutput) : []
        let villagers = content.villagers.filter { isVillagerPresent($0, s) }.map(\.id)
        let who = villagers.isEmpty ? (content.villagers.first?.id ?? "") : pick(villagers)

        var chosen: [String] = []
        let lines = 1 + Int(rand() * Double(max(1, k.maxLines)))
        for n in 0..<lines {
            let pool = (n > 0 && !crops.isEmpty && rand() < k.cropChance ? crops : dishes).filter { !chosen.contains($0) }
            guard !pool.isEmpty else { break }
            chosen.append(pick(pool))
        }
        if chosen.isEmpty, let c = crops.first { chosen = [c] }

        let grow = 1 + k.effortPerLevel * Double(level("cooking", s) - 1)
        let total = (k.minEffort + rand() * (k.maxEffort - k.minEffort)) * grow
        var items: [ItemQty] = [], work = 0.0, worth = 0.0
        var xp: [String: Double] = [:]
        for item in chosen {
            let e = effort(item)
            // A dish line asks for one to three pots' worth at most.
            let pots = 1 + Int(rand() * 3)
            let cap = content.producers[item]?.first(where: { $0.primaryOutput == item }).flatMap { kitchen?.dish($0.id) }.map { $0.portions * pots } ?? 40
            let qty = max(1, min(cap, Int((total / Double(chosen.count) / e).rounded())))
            items.append(ItemQty(item: item, qty: qty))
            work += e * Double(qty)
            worth += Double((content.itemByID[item]?.value ?? 0) * qty)
            if let a = content.producers[item]?.first(where: { $0.primaryOutput == item }) {
                xp[a.skill, default: 0] += Double(a.xp * qty) * k.xpFraction
            }
        }
        let rewards = xp.sorted { $0.key < $1.key }.map { XPReward(skill: $0.key, amount: Int($0.value.rounded())) }.filter { $0.amount > 0 }
        return Order(id: id, villager: who, items: items, coins: max(5, Int(max(work * k.coinsPerSecond, worth * k.valueMultiplier).rounded())),
                     xp: rewards, renown: k.renown, friendship: k.friendship, availableAt: availableAt)
    }
}
