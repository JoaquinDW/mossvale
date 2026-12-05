import Foundation

/// Something the player chose to work toward: a building to restore or a villager's request.
public enum PinnedGoal: Codable, Equatable, Hashable, Sendable {
    case building(String)
    case request(String)
}

/// One line of a goal: a material (or coins) with how much is there and how much is asked.
public struct GoalNeed: Equatable, Sendable {
    /// nil for coins.
    public let item: String?
    public let need: Int
    public let have: Int
    /// What makes it, when something unlocked can (an activity id).
    public let producer: String?
    public var missing: Int { max(0, need - have) }
    public var isMet: Bool { have >= need }
}

public struct GoalStatus: Equatable, Sendable {
    public let goal: PinnedGoal
    public let needs: [GoalNeed]
    /// Everything is there: it can be restored / delivered right now.
    public let ready: Bool
    /// Why it can't be worked on yet (a level, a building, a villager not here yet).
    public let lock: LockReason?
    public let done: Bool
    /// 0...1, counting what's already deposited and what's in the pantry. Each material (and coins) weighs the same,
    /// so 875 coins don't drown out 30 planks.
    public var progress: Double {
        let parts = needs.filter { $0.need > 0 }
        guard !parts.isEmpty else { return ready ? 1 : 0 }
        return parts.reduce(0.0) { $0 + min(1, Double($1.have) / Double($1.need)) } / Double(parts.count)
    }
}

/// Where a material helps: a request, a building, or a recipe that uses it.
public enum ItemUse: Equatable, Sendable {
    case request(String, need: Int, have: Int)
    case building(String, need: Int, have: Int)
    case recipe(String)
}

/// Goals the player pins, what each needs, where a material is useful, and when the farm will have enough.
public extension Engine {
    // MARK: Pinning

    /// The pinned goal while it's still open; nil once it's done (or if it no longer exists).
    func pinnedGoal(_ s: GameState) -> PinnedGoal? {
        guard let g = s.pinnedGoal, let st = goalStatus(g, s), !st.done else { return nil }
        return g
    }

    /// The goal the farm screen follows: the pinned one, or else the next building.
    func followedGoal(_ s: GameState) -> PinnedGoal? {
        pinnedGoal(s) ?? nextBuilding(s).map { .building($0.id) }
    }

    func pin(_ goal: PinnedGoal?, _ s: inout GameState) { s.pinnedGoal = goal }

    // MARK: Status

    func goalStatus(_ goal: PinnedGoal, _ s: GameState) -> GoalStatus? {
        switch goal {
        case .building(let id):
            guard let b = content.buildingByID[id] else { return nil }
            if s.isRestored(id) { return GoalStatus(goal: goal, needs: [], ready: false, lock: nil, done: true) }
            let p = s.buildings[id] ?? BuildingProgress()
            var needs = b.cost.items.map { c in
                GoalNeed(item: c.item, need: c.qty, have: (p.deposited[c.item] ?? 0) + s.count(c.item), producer: bestProducer(of: c.item, s)?.id)
            }
            if b.cost.coins > 0 { needs.append(GoalNeed(item: nil, need: b.cost.coins, have: p.coinsDeposited + s.coins, producer: nil)) }
            return GoalStatus(goal: goal, needs: needs, ready: canRestore(b, s), lock: requirementsMet(b.requires, s), done: false)
        case .request(let id):
            guard let r = content.requestByID[id] else { return nil }
            if s.completedRequests.contains(id) { return GoalStatus(goal: goal, needs: [], ready: false, lock: nil, done: true) }
            let needs = r.items.map { GoalNeed(item: $0.item, need: $0.qty, have: s.count($0.item), producer: bestProducer(of: $0.item, s)?.id) }
            let active = activeRequests(s).contains { $0.id == id }
            var lock: LockReason?
            if !active, let (next, l) = nextRequest(r.villager, s), next.id == id { lock = l }
            return GoalStatus(goal: goal, needs: needs, ready: active && canDeliver(r, s), lock: lock, done: false)
        }
    }

    /// The first thing still missing for a goal, with what makes it.
    func firstMissing(_ goal: PinnedGoal, _ s: GameState) -> GoalNeed? {
        goalStatus(goal, s)?.needs.first { !$0.isMet && $0.item != nil }
    }

    // MARK: Uses of a material

    /// Where an item helps right now: open requests, buildings that can be worked on, and recipes that use it.
    /// The pinned goal comes first.
    func uses(of item: String, _ s: GameState, recipes limit: Int = 3) -> [ItemUse] {
        var out: [ItemUse] = []
        for r in activeRequests(s) {
            if let n = r.items.first(where: { $0.item == item }) { out.append(.request(r.id, need: n.qty, have: s.count(item))) }
        }
        for b in content.buildings where isBuildingAvailable(b, s) {
            guard let c = b.cost.items.first(where: { $0.item == item }) else { continue }
            let deposited = s.buildings[b.id]?.deposited[item] ?? 0
            guard deposited < c.qty else { continue }
            out.append(.building(b.id, need: c.qty, have: deposited + s.count(item)))
        }
        let recipes = content.activities.filter { a in a.inputs.contains { $0.item == item } && isUnlocked(a, s) }
        out += recipes.prefix(limit).map { .recipe($0.id) }
        if let pinned = pinnedGoal(s) {
            out.sort { a, b in usesGoal(a, pinned) && !usesGoal(b, pinned) }
        }
        return out
    }

    private func usesGoal(_ u: ItemUse, _ g: PinnedGoal) -> Bool {
        switch (u, g) {
        case (.request(let a, _, _), .request(let b)): return a == b
        case (.building(let a, _, _), .building(let b)): return a == b
        default: return false
        }
    }

    // MARK: When will it be enough

    /// What a running timer will hand over when collected (on time, before any fresh bonus). Side finds that only
    /// turn up by chance (pebbles and driftwood from the creek) count at their expected amount, rounded down.
    func expectedYields(_ w: FarmWork, _ s: GameState) -> [ItemQty] {
        guard let a = content.activityByID[w.activity] else { return [] }
        switch w.source {
        case .bed(let i):
            guard s.beds.indices.contains(i) else { return [] }
            return [ItemQty(item: a.primaryOutput, qty: baseYield(w.activity, bedLevel: s.beds[i].level, s))]
        case .stove(let i):
            guard s.stoves.indices.contains(i) else { return [] }
            return [ItemQty(item: a.primaryOutput, qty: potPortions(w.activity, stoveLevel: s.stoves[i].level, s))]
        case .post(let id, let i):
            guard let p = s.posts[id]?[safe: i], let len = p.length else { return [] }
            let actions = p.actions ?? jobActions(a, length: len, s)
            var out = [ItemQty(item: a.primaryOutput, qty: jobYield(a, length: len, level: p.level, s))]
            for o in a.outputs.dropFirst() {
                let n = Int(Double(actions * o.qty) * (o.chance ?? 1))
                if n > 0 { out.append(ItemQty(item: o.item, qty: n)) }
            }
            return out
        }
    }

    /// When the goal will have every material, counting what's growing, cooking and working now (coins aside).
    /// Now if it already does; nil when what's running isn't enough.
    func goalItemsReadyAt(_ goal: PinnedGoal, _ s: GameState, now: Date) -> Date? {
        guard let st = goalStatus(goal, s), !st.done else { return nil }
        var missing: [String: Int] = [:]
        for n in st.needs where n.item != nil && !n.isMet { missing[n.item!] = n.missing }
        if missing.isEmpty { return now }
        for w in farmWork(s).sorted(by: { $0.readyAt < $1.readyAt }) {
            for y in expectedYields(w, s) {
                guard let left = missing[y.item] else { continue }
                missing[y.item] = left - y.qty > 0 ? left - y.qty : nil
            }
            if missing.isEmpty { return max(now, w.readyAt) }
        }
        return nil
    }

    /// Which goal needs became complete by collecting these items (to say "now you can…").
    func goalJustReady(_ s: GameState, before: GameState) -> PinnedGoal? {
        guard let g = followedGoal(s), let now = goalStatus(g, s), now.ready,
              let was = goalStatus(g, before), !was.ready else { return nil }
        return g
    }
}
