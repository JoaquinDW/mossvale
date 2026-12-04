import Foundation

public enum GameEvent: Equatable, Hashable, Sendable {
    case levelUp(skill: String, level: Int)
    case activityUnlocked(String)
    case discovered(String)
    case rareFind(String)
    case masteryUp(activity: String, level: Int)
    case queueItemFinished(activity: String)
    case ranOut(activity: String, missing: String)
    case switchedActivity(from: String, to: String)
    case pageCompleted(String)
    case collectionStar(item: String, star: Int)
    case requestCompleted(String)
    case friendshipUp(villager: String, level: Int)
    case buildingRestored(String)
    case buildingStage(building: String, stage: Int)
    case buildingUpgraded(building: String, level: Int)
    case valleyLevelUp(level: Int)
    case toolUpgraded(skill: String, item: String)
    case cosmeticUnlocked(String)
    case petUnlocked(String)
    case giftLeft(villager: String)
    case gearFound(piece: String, rarity: Int)
    case gearSalvaged(piece: String, rarity: Int)
    case gemsEarned(Int)

    /// Events that count as a "meaningful unlock" for pacing analysis.
    public var isMeaningfulUnlock: Bool {
        switch self {
        case .activityUnlocked, .discovered, .masteryUp, .pageCompleted, .collectionStar, .requestCompleted, .friendshipUp,
             .buildingRestored, .buildingStage, .buildingUpgraded, .valleyLevelUp, .toolUpgraded, .cosmeticUnlocked, .petUnlocked: return true
        case .levelUp, .rareFind, .queueItemFinished, .ranOut, .switchedActivity, .giftLeft, .gearFound, .gearSalvaged, .gemsEarned: return false
        }
    }
}

public struct TimedEvent: Equatable, Sendable {
    public var at: Date
    public var event: GameEvent
}

/// Everything that happened during one `advance` call.
public struct ProgressReport: Sendable {
    public var from: Date
    public var to: Date
    public var simulatedSeconds: Double = 0
    public var cappedSeconds: Double = 0
    public var debtPaidSeconds: Double = 0
    public var clockWentBackward = false
    public var actions = 0
    /// Valley renown earned.
    public var renown: Int = 0
    /// Seconds the farmer (slot 0) spent with nothing to do.
    public var idleSeconds: Double = 0
    public var gained: [String: Int] = [:]
    public var consumed: [String: Int] = [:]
    public var xp: [String: Int] = [:]
    public var events: [TimedEvent] = []

    public init(from: Date, to: Date) { self.from = from; self.to = to }
    public var isEmpty: Bool { actions == 0 && events.isEmpty }
    mutating func add(_ e: GameEvent, at: Date) { events.append(TimedEvent(at: at, event: e)) }

    /// Merges a later report into this one (used to build the "while you were away" sheet across several advances).
    public mutating func merge(_ o: ProgressReport) {
        to = max(to, o.to)
        simulatedSeconds += o.simulatedSeconds; cappedSeconds += o.cappedSeconds; debtPaidSeconds += o.debtPaidSeconds
        clockWentBackward = clockWentBackward || o.clockWentBackward
        actions += o.actions
        idleSeconds += o.idleSeconds
        renown += o.renown
        for (k, v) in o.gained { gained[k, default: 0] += v }
        for (k, v) in o.consumed { consumed[k, default: 0] += v }
        for (k, v) in o.xp { xp[k, default: 0] += v }
        events += o.events
    }
}

public enum LockReason: Equatable, Hashable, Sendable {
    case level(skill: String, level: Int)
    case building(String)
    case zone(zone: String, building: String)
    case friendship(villager: String, level: Int)
}

public enum CommandError: Error, Equatable {
    case locked(LockReason)
    case wrongKind
    case queueFull
    case notEnoughItems
    case unknown
    case notAvailable
}

/// Cached multipliers; recomputed only when something that affects them happens.
struct Modifiers {
    var speedBonus: [String: Double] = [:]
    var xpBonus: [String: Double] = [:]
    var toolSpeed: [String: Double] = [:]
    var sellBonus: Double = 0
    var extraRequestSlots = 0
    /// From equipment: extra chance to double an action's main output, and a multiplier on rare-find chances.
    var doubleChance: [String: Double] = [:]
    var rareFind: Double = 0
    /// From talents: more equipment drops (+0.1 = 10% more often).
    var gearDrop: Double = 0
}

/// Pure game rules. Holds only immutable content; all state is passed in.
public struct Engine: Sendable {
    public let content: GameContent
    public static let maxQueue = 5

    public init(content: GameContent) { self.content = content }

    // MARK: - Queries

    public func level(_ skill: String, _ s: GameState) -> Int { content.xpTable.level(forXP: s.skillXP[skill] ?? 0) }
    public func totalLevel(_ s: GameState) -> Int { content.skills.reduce(0) { $0 + level($1.id, s) } }

    public func masteryLevel(_ activity: String, _ s: GameState) -> Int {
        let n = s.actionCounts[activity] ?? 0
        return content.balance.masteryThresholds.lastIndex(where: { n >= $0 }).map { $0 + 1 } ?? 0
    }
    public func collectionStars(_ item: String, _ s: GameState) -> Int {
        let n = s.lifetime[item] ?? 0
        return (content.balance.collectionStars ?? []).filter { n >= $0 }.count
    }
    public func masteryProgress(_ activity: String, _ s: GameState) -> (count: Int, next: Int?) {
        let n = s.actionCounts[activity] ?? 0
        return (n, content.balance.masteryThresholds.first(where: { $0 > n }))
    }

    public func friendshipLevel(_ villager: String, _ s: GameState) -> Int {
        let p = s.friendship[villager] ?? 0
        return content.balance.friendshipThresholds.filter { p >= $0 }.count
    }

    public func requirementsMet(_ r: Requirements?, _ s: GameState) -> LockReason? {
        guard let r else { return nil }
        if let b = r.building, !s.isRestored(b) { return .building(b) }
        if let l = r.level, level(l.skill, s) < l.level { return .level(skill: l.skill, level: l.level) }
        if let f = r.friendship, friendshipLevel(f.villager, s) < f.level { return .friendship(villager: f.villager, level: f.level) }
        return nil
    }

    public func zoneLock(_ zone: String, _ s: GameState) -> LockReason? {
        guard let b = content.zoneByID[zone]?.unlockedBy, !s.isRestored(b) else { return nil }
        return .zone(zone: zone, building: b)
    }

    /// Why an activity can't be started, or nil if it can.
    public func lockReason(_ a: ActivityDef, _ s: GameState) -> LockReason? {
        if let z = zoneLock(a.zone, s) { return z }
        if let r = requirementsMet(a.requires, s) { return r }
        if level(a.skill, s) < a.level { return .level(skill: a.skill, level: a.level) }
        return nil
    }
    public func isUnlocked(_ a: ActivityDef, _ s: GameState) -> Bool { lockReason(a, s) == nil }

    func modifiers(_ s: GameState) -> Modifiers {
        var m = Modifiers()
        func apply(_ u: Unlock) {
            switch u.type {
            case "speedBonus": m.speedBonus[u.skill ?? "all", default: 0] += u.value ?? 0
            case "xpBonus": m.xpBonus[u.skill ?? "all", default: 0] += u.value ?? 0
            case "sellBonus": m.sellBonus += u.value ?? 0
            case "requestSlots": m.extraRequestSlots += Int(u.value ?? 0)
            default: break
            }
        }
        for b in content.buildings where s.isRestored(b.id) {
            b.unlocks.forEach(apply)
            let lvl = s.buildings[b.id]?.level ?? 1
            for u in b.upgrades ?? [] where u.level <= lvl { u.effects.forEach(apply) }
        }
        if let v = content.valley {
            let vl = valleyLevel(s)
            for r in v.rewards where r.level <= vl { if let e = r.effect { apply(e) } }
        }
        for c in content.collections where s.completedPages.contains(c.id) { apply(c.bonus) }
        for (_, e) in learnedTalentEffects(s) {
            switch e.type {
            case "doubleChance": m.doubleChance[e.skill ?? "all", default: 0] += e.value ?? 0
            case "rareFind": m.rareFind += e.value ?? 0
            case "gearDrop": m.gearDrop += e.value ?? 0
            default: apply(e)
            }
        }
        for slot in equippedSlots {
            guard let p = equippedPiece(slot, s) else { continue }
            for st in p.stats {
                switch st.type {
                case "speed": m.speedBonus[st.skill, default: 0] += st.value
                case "xp": m.xpBonus[st.skill, default: 0] += st.value
                case "double": m.doubleChance[st.skill, default: 0] += st.value
                case "rare": m.rareFind += st.value
                default: break
                }
            }
        }
        for i in content.items {
            guard let t = i.tool, s.count(i.id) > 0 else { continue }
            m.toolSpeed[t.skill] = min(m.toolSpeed[t.skill] ?? 1, t.speed)
        }
        return m
    }

    public func bestTool(_ skill: String, _ s: GameState) -> ItemDef? {
        content.items.filter { $0.tool?.skill == skill && s.count($0.id) > 0 }.max { $0.tool!.tier < $1.tool!.tier }
    }

    func duration(_ a: ActivityDef, _ s: GameState, _ m: Modifiers) -> Double {
        var d = a.duration
        if a.kind == .gather { d *= m.toolSpeed[a.skill] ?? 1 }
        d *= 1 - Double(masteryLevel(a.id, s)) * content.balance.masterySpeedPerLevel
        d /= 1 + (m.speedBonus[a.skill] ?? 0) + (m.speedBonus["all"] ?? 0)
        return max(0.5, d)
    }
    /// Seconds per action with every current bonus applied.
    public func actionDuration(_ a: ActivityDef, _ s: GameState) -> Double { duration(a, s, modifiers(s)) }

    func xpMultiplier(_ skill: String, _ m: Modifiers) -> Double { 1 + (m.xpBonus[skill] ?? 0) + (m.xpBonus["all"] ?? 0) }
    public func xpPerAction(_ a: ActivityDef, _ s: GameState) -> Int { Int((Double(a.xp) * xpMultiplier(a.skill, modifiers(s))).rounded()) }

    /// What a slot is doing right now, for progress bars: the action started at
    /// `lastSimulatedAt - elapsed` and finishes `duration` seconds after that.
    public func currentAction(slot: Int, _ s: GameState) -> (activity: ActivityDef, duration: Double, elapsed: Double)? {
        guard s.slots.indices.contains(slot), let id = s.slots[slot].currentActivity, let a = content.activityByID[id],
              lockReason(a, s) == nil, missingInput(a, s) == nil else { return nil }
        return (a, actionDuration(a, s), s.slots[slot].progress)
    }

    /// Seconds until the next action completes in any slot (nil when everyone is idle).
    public func secondsUntilNextAction(_ s: GameState) -> Double? {
        s.slots.indices.compactMap { i in currentAction(slot: i, s).map { max(0, $0.duration - $0.elapsed) } }.min()
    }

    public func offlineCap(_ s: GameState) -> Double {
        ((s.isPro ? content.balance.proOfflineCapHours : content.balance.offlineCapHours) + talentValue("offlineHours", s)) * 3600
    }

    public func missingInput(_ a: ActivityDef, _ s: GameState) -> String? {
        a.inputs.first(where: { s.count($0.item) < $0.qty })?.item
    }

    /// How many times a recipe can run with the current inventory.
    public func maxCrafts(_ a: ActivityDef, _ s: GameState) -> Int {
        guard !a.inputs.isEmpty else { return Int.max }
        return a.inputs.map { s.count($0.item) / $0.qty }.min() ?? 0
    }

    // MARK: - Simulation

    /// Brings the save up to `now`. Deterministic: the same state and `now` always produce the same result.
    /// Protects against clock changes: a backwards jump grants nothing and creates "time debt" that absorbs
    /// the next forward jump, so toggling the clock can't farm the offline cap.
    @discardableResult
    public func advance(_ s: inout GameState, to now: Date) -> ProgressReport {
        var r = ProgressReport(from: s.lastSimulatedAt, to: now)
        dropStationWork(&s)
        let delta = now.timeIntervalSince(s.lastSimulatedAt)
        if delta < 0 {
            if -delta > content.balance.clockBackwardToleranceSeconds {
                s.timeDebt = min(s.timeDebt - delta, content.balance.maxTimeDebtHours * 3600)
                s.lastSimulatedAt = now
                r.clockWentBackward = true
            }
            return r
        }
        var elapsed = delta
        if s.timeDebt > 0 {
            let pay = min(s.timeDebt, elapsed)
            s.timeDebt -= pay; elapsed -= pay; r.debtPaidSeconds = pay
        }
        let seconds = min(elapsed, offlineCap(s))
        r.cappedSeconds = elapsed - seconds
        r.simulatedSeconds = seconds
        run(&s, seconds: seconds, start: s.lastSimulatedAt, report: &r)
        rollGifts(&s, seconds: seconds, start: s.lastSimulatedAt, report: &r)
        s.lastSimulatedAt = now
        return r
    }

    /// Runs every slot for `seconds`, interleaving action completions in time order.
    func run(_ s: inout GameState, seconds: Double, start: Date, report r: inout ProgressReport) {
        guard seconds > 0 else { return }
        var m = modifiers(s)
        let n = s.slots.count
        var current = [ActivityDef?](repeating: nil, count: n)
        var startT = [Double](repeating: 0, count: n)
        var dur = [Double](repeating: 0, count: n)
        var idleSince0 = 0.0
        for i in 0..<n {
            current[i] = resolve(&s, slot: i, report: &r, at: start)
            if let a = current[i] { dur[i] = duration(a, s, m); startT[i] = -s.slots[i].progress }
        }
        while true {
            var best = -1
            var bestT = Double.infinity
            for i in 0..<n where current[i] != nil {
                let f = startT[i] + dur[i]
                if f < bestT { bestT = f; best = i }
            }
            guard best >= 0, bestT <= seconds else { break }
            let at = start.addingTimeInterval(max(0, bestT))
            let changed = complete(&s, slot: best, activity: current[best]!, at: at, mods: m, report: &r)
            if changed { m = modifiers(s) }
            let next = resolve(&s, slot: best, report: &r, at: at)
            if best == 0, next == nil { idleSince0 = max(0, bestT) }
            if next?.id != current[best]?.id { s.slots[best].progress = 0 }
            current[best] = next
            startT[best] = max(0, bestT)
            if let a = next { dur[best] = duration(a, s, m) }
            // A modifier change (tool, building, page) speeds up the other slot's *next* action, not the running one.
        }
        for i in 0..<n { s.slots[i].progress = current[i] != nil ? max(0, seconds - startT[i]) : 0 }
        if current[0] == nil { r.idleSeconds += max(0, seconds - idleSince0) }
    }

    /// Picks what a slot should be doing now, dropping finished or impossible queue entries.
    func resolve(_ s: inout GameState, slot i: Int, report r: inout ProgressReport, at: Date) -> ActivityDef? {
        while let entry = s.slots[i].queue.first {
            guard let a = content.activityByID[entry.activity], lockReason(a, s) == nil, (entry.remaining ?? 1) > 0 else {
                s.slots[i].queue.removeFirst(); continue
            }
            if let missing = missingInput(a, s) {
                r.add(.ranOut(activity: a.id, missing: missing), at: at)
                s.slots[i].queue.removeFirst(); s.slots[i].progress = 0
                continue
            }
            return a
        }
        guard let f = s.slots[i].fallback, let a = content.activityByID[f], lockReason(a, s) == nil else { return nil }
        if let missing = missingInput(a, s) {
            r.add(.ranOut(activity: a.id, missing: missing), at: at)
            s.slots[i].progress = 0
            // Don't waste offline time: go and make the missing ingredient if a simple gathering activity can.
            if let p = refillActivity(for: missing, s) {
                s.slots[i].fallback = p.id
                r.add(.switchedActivity(from: a.id, to: p.id), at: at)
                return p
            }
            s.slots[i].fallback = nil
            return nil
        }
        return a
    }

    /// Finishes one action. Returns true if modifiers may have changed.
    /// Fastest unlocked gathering activity with no inputs that produces `item`.
    public func refillActivity(for item: String, _ s: GameState) -> ActivityDef? {
        (content.producers[item] ?? [])
            .filter { $0.kind == .gather && $0.isWorkerActivity && $0.inputs.isEmpty && $0.primaryOutput == item && isUnlocked($0, s) }
            .min { actionDuration($0, s) < actionDuration($1, s) }
    }

    func complete(_ s: inout GameState, slot i: Int, activity a: ActivityDef, at: Date, mods: Modifiers, report r: inout ProgressReport) -> Bool {
        let fromQueue = s.slots[i].queue.first?.activity == a.id
        if let missing = missingInput(a, s) {   // the other slot used the last of something
            r.add(.ranOut(activity: a.id, missing: missing), at: at)
            if fromQueue { s.slots[i].queue.removeFirst() } else { s.slots[i].fallback = nil }
            return false
        }
        var changed = false
        for inp in a.inputs {
            s.inventory[inp.item, default: 0] -= inp.qty
            r.consumed[inp.item, default: 0] += inp.qty
        }
        let mastery = masteryLevel(a.id, s)
        let doubleChance = Double(mastery) * content.balance.masteryDoublePerLevel + (mods.doubleChance[a.skill] ?? 0) + (mods.doubleChance["all"] ?? 0)
        for (idx, o) in a.outputs.enumerated() {
            if let c = o.chance {
                let boosted = (content.itemByID[o.item]?.isRare ?? false) ? c * (1 + mods.rareFind) : c
                if s.nextRandom() >= boosted { continue }
            }
            var qty = o.qty
            if idx == 0, doubleChance > 0, s.nextRandom() < doubleChance { qty *= 2 }
            if let boost = s.boostUntil, at < boost, idx == 0 { qty *= 2 }
            changed = gain(&s, item: o.item, qty: qty, at: at, report: &r) || changed
        }
        let xp = Int((Double(a.xp) * xpMultiplier(a.skill, mods)).rounded())
        addXP(&s, skill: a.skill, amount: xp, at: at, report: &r)
        maybeDropGear(&s, activity: a, duration: duration(a, s, mods), dropBonus: mods.gearDrop, at: at, report: &r)
        let before = mastery
        s.actionCounts[a.id, default: 0] += 1
        s.totalActions += 1
        r.actions += 1
        let after = masteryLevel(a.id, s)
        if after > before { r.add(.masteryUp(activity: a.id, level: after), at: at) }
        if fromQueue, let rem = s.slots[i].queue[0].remaining {
            if rem <= 1 {
                s.slots[i].queue.removeFirst()
                r.add(.queueItemFinished(activity: a.id), at: at)
            } else {
                s.slots[i].queue[0].remaining = rem - 1
            }
        }
        return changed
    }

    /// Adds items, tracking discoveries, rare finds, collection pages and tool upgrades. Returns true if modifiers changed.
    @discardableResult
    func gain(_ s: inout GameState, item: String, qty: Int, at: Date, report r: inout ProgressReport) -> Bool {
        guard qty > 0, let def = content.itemByID[item] else { return false }
        var changed = false
        if let t = def.tool, s.count(item) == 0 {
            let prev = content.items.filter { $0.tool?.skill == t.skill && s.count($0.id) > 0 }.compactMap { $0.tool?.tier }.max() ?? -1
            if t.tier > prev { r.add(.toolUpgraded(skill: t.skill, item: item), at: at); changed = true }
        }
        s.inventory[item, default: 0] += qty
        r.gained[item, default: 0] += qty
        if def.collection != nil, let stars = content.balance.collectionStars {
            let before = s.lifetime[item] ?? 0
            s.lifetime[item] = before + qty
            for (k, t) in stars.enumerated() where before < t && before + qty >= t {
                r.add(.collectionStar(item: item, star: k + 1), at: at)
                addRenown(&s, content.valley?.points.star ?? 0, at: at, report: &r)
            }
        }
        if def.isRare { r.add(.rareFind(item), at: at) }
        if !s.discovered.contains(item) {
            s.discovered.insert(item)
            if def.collection != nil {
                r.add(.discovered(item), at: at)
                addRenown(&s, content.valley?.points.discovery ?? 0, at: at, report: &r)
            }
            if let c = def.collection, !s.completedPages.contains(c),
               (content.collectionItems[c] ?? []).allSatisfy({ s.discovered.contains($0.id) }) {
                s.completedPages.insert(c)
                r.add(.pageCompleted(c), at: at)
                earnGems(&s, gemsDef?.earn.pageCompleted ?? 0, at: at, report: &r)
                addRenown(&s, content.valley?.points.page ?? 0, at: at, report: &r)
                changed = true
            }
        }
        return changed
    }

    func addXP(_ s: inout GameState, skill: String, amount: Int, at: Date, report r: inout ProgressReport) {
        guard amount > 0 else { return }
        let before = level(skill, s)
        s.skillXP[skill, default: 0] += amount
        r.xp[skill, default: 0] += amount
        let after = level(skill, s)
        guard after > before else { return }
        r.add(.levelUp(skill: skill, level: after), at: at)
        addRenown(&s, (after - before) * (content.valley?.points.skillLevel ?? 0), at: at, report: &r)
        for a in content.activitiesBySkill[skill] ?? [] where a.level > before && a.level <= after && lockReason(a, s) == nil {
            r.add(.activityUnlocked(a.id), at: at)
        }
    }

    // MARK: - Commands (call `advance` to now first)

    /// Crops grow in beds and dishes cook on stoves now: a save whose farmer was still growing or cooking
    /// (from before that change) simply stops doing it.
    func dropStationWork(_ s: inout GameState) {
        for i in s.slots.indices {
            s.slots[i].queue.removeAll { content.activityByID[$0.activity]?.isWorkerActivity == false }
            if let f = s.slots[i].fallback, content.activityByID[f]?.isWorkerActivity == false { s.slots[i].fallback = nil }
        }
    }

    public func startGathering(_ activityID: String, slot: Int = 0, _ s: inout GameState) throws {
        guard let a = content.activityByID[activityID] else { throw CommandError.unknown }
        guard a.kind == .gather, a.isWorkerActivity else { throw CommandError.wrongKind }
        if let l = lockReason(a, s) { throw CommandError.locked(l) }
        if missingInput(a, s) != nil { throw CommandError.notEnoughItems }
        ensureSlot(slot, &s)
        s.slots[slot].fallback = a.id
        s.slots[slot].queue = []
        s.slots[slot].progress = 0
    }

    /// Queues a recipe. `count == nil` means "until ingredients run out".
    public func enqueue(_ activityID: String, count: Int?, slot: Int = 0, _ s: inout GameState) throws {
        guard let a = content.activityByID[activityID] else { throw CommandError.unknown }
        guard a.kind == .craft, a.isWorkerActivity else { throw CommandError.wrongKind }
        if let l = lockReason(a, s) { throw CommandError.locked(l) }
        if missingInput(a, s) != nil { throw CommandError.notEnoughItems }
        ensureSlot(slot, &s)
        guard s.slots[slot].queue.count < Engine.maxQueue else { throw CommandError.queueFull }
        if s.slots[slot].queue.isEmpty { s.slots[slot].progress = 0 }
        s.slots[slot].queue.append(TaskEntry(activity: a.id, remaining: count))
    }

    public func removeQueued(at index: Int, slot: Int = 0, _ s: inout GameState) {
        guard s.slots.indices.contains(slot), s.slots[slot].queue.indices.contains(index) else { return }
        s.slots[slot].queue.remove(at: index)
        if index == 0 { s.slots[slot].progress = 0 }
    }

    public func stop(slot: Int, _ s: inout GameState) {
        guard s.slots.indices.contains(slot) else { return }
        s.slots[slot] = Slot()
    }

    func ensureSlot(_ slot: Int, _ s: inout GameState) {
        precondition(slot == 0 || (slot == 1 && s.isPro), "Helper slot requires Pro")
        while s.slots.count <= slot { s.slots.append(Slot()) }
    }

    public func setPro(_ pro: Bool, _ s: inout GameState) {
        s.isPro = pro
        if pro {
            while s.slots.count < 2 { s.slots.append(Slot()) }
            if let c = content.cosmetics.first(where: { $0.source == "pro" }) { s.cosmetics.insert(c.id) }
        } else if s.slots.count > 1 {
            s.slots = [s.slots[0]]
        }
    }

    public func sellValue(_ item: String, _ s: GameState) -> Int {
        guard let d = content.itemByID[item] else { return 0 }
        return Int((Double(d.value) * (1 + modifiers(s).sellBonus)).rounded())
    }

    @discardableResult
    public func sell(_ item: String, qty: Int, _ s: inout GameState) -> Int {
        guard let d = content.itemByID[item], d.category != .tool, qty > 0, s.count(item) >= qty else { return 0 }
        let coins = sellValue(item, s) * qty
        s.inventory[item, default: 0] -= qty
        s.coins += coins
        return coins
    }

    // MARK: Requests

    public func requestSlots(_ s: GameState) -> Int { content.balance.baseRequestSlots + modifiers(s).extraRequestSlots }

    public func isVillagerPresent(_ v: VillagerDef, _ s: GameState) -> Bool { requirementsMet(v.requires, s) == nil }

    /// The villager's next unfinished request, and why it's locked (if it is).
    public func nextRequest(_ villager: String, _ s: GameState) -> (RequestDef, LockReason?)? {
        guard let r = content.requestsByVillager[villager]?.first(where: { !s.completedRequests.contains($0.id) }) else { return nil }
        return (r, requirementsMet(r.requires, s))
    }

    public func activeRequests(_ s: GameState) -> [RequestDef] {
        let open = content.villagers.filter { isVillagerPresent($0, s) }.compactMap { v -> RequestDef? in
            guard let (r, lock) = nextRequest(v.id, s), lock == nil else { return nil }
            return r
        }
        return Array(open.sorted { ($0.order, $0.villager) < ($1.order, $1.villager) }.prefix(requestSlots(s)))
    }

    public func canDeliver(_ r: RequestDef, _ s: GameState) -> Bool { r.items.allSatisfy { s.count($0.item) >= $0.qty } }

    @discardableResult
    public func deliver(_ requestID: String, _ s: inout GameState, at now: Date) throws -> ProgressReport {
        guard let r = content.requestByID[requestID] else { throw CommandError.unknown }
        guard activeRequests(s).contains(where: { $0.id == r.id }) else { throw CommandError.notAvailable }
        guard canDeliver(r, s) else { throw CommandError.notEnoughItems }
        var rep = ProgressReport(from: now, to: now)
        for i in r.items { s.inventory[i.item, default: 0] -= i.qty; rep.consumed[i.item, default: 0] += i.qty }
        s.completedRequests.insert(r.id)
        s.coins += r.rewards.coins
        rep.add(.requestCompleted(r.id), at: now)
        addRenown(&s, renownFor(r), at: now, report: &rep)
        for x in r.rewards.xp { addXP(&s, skill: x.skill, amount: x.amount, at: now, report: &rep) }
        addFriendship(&s, villager: r.villager, points: r.rewards.friendship, at: now, report: &rep)
        return rep
    }

    func addFriendship(_ s: inout GameState, villager: String, points: Int, at: Date, report r: inout ProgressReport) {
        let before = friendshipLevel(villager, s)
        s.friendship[villager, default: 0] += points
        let after = friendshipLevel(villager, s)
        guard after > before, let v = content.villagerByID[villager] else { return }
        for lvl in (before + 1)...after {
            r.add(.friendshipUp(villager: villager, level: lvl), at: at)
            addRenown(&s, content.valley?.points.friendship ?? 0, at: at, report: &r)
            let key = "\(villager):\(lvl)"
            guard !s.claimedFriendshipLevels.contains(key) else { continue }
            s.claimedFriendshipLevels.insert(key)
            guard let reward = v.friendship.first(where: { $0.level == lvl })?.reward else { continue }
            switch reward.type {
            case "coins": s.coins += reward.amount ?? 0
            case "item": if let id = reward.id { gain(&s, item: id, qty: reward.amount ?? 1, at: at, report: &r) }
            case "cosmetic": if let id = reward.id { s.cosmetics.insert(id); r.add(.cosmeticUnlocked(id), at: at) }
            case "pet": if let id = reward.id { s.pets.insert(id); r.add(.petUnlocked(id), at: at); if s.activePet == nil { s.activePet = id } }
            case "recipe": if let id = reward.id { r.add(.activityUnlocked(id), at: at) }
            default: break
            }
        }
    }

    // MARK: Buildings

    public func isBuildingAvailable(_ b: BuildingDef, _ s: GameState) -> Bool {
        !s.isRestored(b.id) && requirementsMet(b.requires, s) == nil
    }

    /// What's still needed after deposits (not counting inventory).
    public func remainingCost(_ b: BuildingDef, _ s: GameState) -> (coins: Int, items: [ItemQty]) {
        let p = s.buildings[b.id] ?? BuildingProgress()
        let items = b.cost.items.compactMap { c -> ItemQty? in
            let left = c.qty - (p.deposited[c.item] ?? 0)
            return left > 0 ? ItemQty(item: c.item, qty: left) : nil
        }
        return (max(0, b.cost.coins - p.coinsDeposited), items)
    }

    /// 0...1 overall progress counting deposits *and* what's in the inventory right now.
    public func buildingProgress(_ b: BuildingDef, _ s: GameState) -> Double {
        let p = s.buildings[b.id] ?? BuildingProgress()
        var have = 0.0, need = 0.0
        for c in b.cost.items {
            need += Double(c.qty)
            have += Double(min(c.qty, (p.deposited[c.item] ?? 0) + s.count(c.item)))
        }
        // coins weighted like one item stack
        if b.cost.coins > 0 {
            need += 1
            have += min(1, Double(p.coinsDeposited + s.coins) / Double(b.cost.coins))
        }
        return need == 0 ? 1 : have / need
    }

    public func canRestore(_ b: BuildingDef, _ s: GameState) -> Bool {
        guard isBuildingAvailable(b, s) else { return false }
        let rem = remainingCost(b, s)
        return s.coins >= rem.coins && rem.items.allSatisfy { s.count($0.item) >= $0.qty }
    }

    /// Deposits whatever the player has toward a building; restores it when complete.
    @discardableResult
    public func contribute(_ buildingID: String, _ s: inout GameState, at now: Date) throws -> ProgressReport {
        guard let b = content.buildingByID[buildingID] else { throw CommandError.unknown }
        guard isBuildingAvailable(b, s) else {
            if let l = requirementsMet(b.requires, s) { throw CommandError.locked(l) }
            throw CommandError.notAvailable
        }
        var rep = ProgressReport(from: now, to: now)
        let stageBefore = depositStage(b, s)
        var p = s.buildings[b.id] ?? BuildingProgress()
        for c in b.cost.items {
            let need = c.qty - (p.deposited[c.item] ?? 0)
            let give = min(need, s.count(c.item))
            if give > 0 {
                s.inventory[c.item, default: 0] -= give
                p.deposited[c.item, default: 0] += give
                rep.consumed[c.item, default: 0] += give
            }
        }
        let coinGive = min(b.cost.coins - p.coinsDeposited, s.coins)
        if coinGive > 0 { s.coins -= coinGive; p.coinsDeposited += coinGive }
        s.buildings[b.id] = p
        if remainingCost(b, s).items.isEmpty && remainingCost(b, s).coins == 0 {
            restore(b, &s, at: now, report: &rep)
        } else {
            let after = depositStage(b, s)
            if after > stageBefore { for st in (stageBefore + 1)...after { rep.add(.buildingStage(building: b.id, stage: st), at: now) } }
        }
        return rep
    }

    /// Fraction of the cost already deposited (items and coins, weighted equally per stack).
    public func depositedFraction(_ b: BuildingDef, _ s: GameState) -> Double {
        let p = s.buildings[b.id] ?? BuildingProgress()
        var have = 0.0, need = 0.0
        for c in b.cost.items { need += 1; have += min(1, Double(p.deposited[c.item] ?? 0) / Double(c.qty)) }
        if b.cost.coins > 0 { need += 1; have += min(1, Double(p.coinsDeposited) / Double(b.cost.coins)) }
        return need == 0 ? 1 : have / need
    }

    /// Restoration stage reached by deposits (0 = untouched; each stage visibly tidies the ruin).
    public func depositStage(_ b: BuildingDef, _ s: GameState) -> Int {
        if s.isRestored(b.id) { return (content.balance.buildingStages?.count ?? 0) + 1 }
        let f = depositedFraction(b, s)
        return (content.balance.buildingStages ?? []).filter { f >= $0 }.count
    }

    func restore(_ b: BuildingDef, _ s: inout GameState, at now: Date, report r: inout ProgressReport) {
        s.buildings[b.id, default: BuildingProgress()].restored = true
        let currentLevel = s.buildings[b.id]?.level ?? 1
        s.buildings[b.id]?.level = max(1, currentLevel)
        addRenown(&s, b.order * (content.valley?.points.restorePerOrder ?? 0), at: now, report: &r)
        s.buildings[b.id]?.restoredAt = now
        r.add(.buildingRestored(b.id), at: now)
        earnGems(&s, gemsDef?.earn.buildingRestored ?? 0, at: now, report: &r)
        for u in b.unlocks where u.type == "cosmetic" {
            if let id = u.id { s.cosmetics.insert(id); r.add(.cosmeticUnlocked(id), at: now) }
        }
        // anything that just became possible
        for a in content.activities where lockReason(a, s) == nil {
            let zoneGate = content.zoneByID[a.zone]?.unlockedBy == b.id
            if zoneGate || a.requires?.building == b.id { r.add(.activityUnlocked(a.id), at: now) }
        }
    }
}
