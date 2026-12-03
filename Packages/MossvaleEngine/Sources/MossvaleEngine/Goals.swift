import Foundation

public struct SkillUnlockGoal: Equatable, Sendable {
    public var skill: String
    public var activity: String
    public var level: Int
    public var xpRemaining: Int
}

/// One concrete thing the player could do next. The UI turns it into words and a button.
public enum Suggestion: Equatable, Sendable {
    case deliver(request: String)
    case restore(building: String)
    case upgrade(building: String)
    case gatherFor(building: String, item: String, missing: Int, activity: String)
    case gatherForRequest(request: String, item: String, missing: Int, activity: String)
    case craftFor(request: String?, building: String?, item: String, missing: Int, activity: String)
    case train(skill: String, activity: String, nextUnlock: String?)
    /// Plant this crop in the garden / cook this dish on a stove (they aren't the farmer's job).
    case grow(item: String, missing: Int, activity: String)
    case cook(item: String, missing: Int, activity: String)
    case pickActivity
}

public extension Engine {
    /// Next activity unlock in a skill.
    func nextUnlock(_ skill: String, _ s: GameState) -> SkillUnlockGoal? {
        let lv = level(skill, s)
        guard let a = (content.activitiesBySkill[skill] ?? []).first(where: { $0.level > lv }) else { return nil }
        let need = content.xpTable.xp(forLevel: a.level) - (s.skillXP[skill] ?? 0)
        return SkillUnlockGoal(skill: skill, activity: a.id, level: a.level, xpRemaining: max(0, need))
    }

    /// The building the player should be working toward.
    func nextBuilding(_ s: GameState) -> BuildingDef? {
        content.buildings.first { !s.isRestored($0.id) }
    }

    /// An undiscovered collection entry the player can find right now, and how.
    func nextDiscovery(_ s: GameState) -> (item: String, activity: String)? {
        for a in content.activities where a.kind == .gather && isUnlocked(a, s) {
            if let o = a.outputs.first, !s.discovered.contains(o.item) { return (o.item, a.id) }
        }
        for a in content.activities where a.kind == .craft && isUnlocked(a, s) {
            if let o = a.outputs.first, !s.discovered.contains(o.item), content.itemByID[o.item]?.collection != nil { return (o.item, a.id) }
        }
        return nil
    }

    /// Best unlocked activity that produces `item`, preferring the fastest.
    func bestProducer(of item: String, _ s: GameState) -> ActivityDef? {
        (content.producers[item] ?? [])
            .filter { isUnlocked($0, s) && $0.outputs.first?.item == item }
            .min { actionDuration($0, s) < actionDuration($1, s) }
            ?? (content.producers[item] ?? []).first { isUnlocked($0, s) }
    }

    /// What to do to gain XP in a skill right now (for crafting skills: a recipe you can afford,
    /// or else the gathering activity that feeds the cheapest recipe).
    func trainingActivity(_ skill: String, _ s: GameState) -> ActivityDef? {
        let acts = (content.activitiesBySkill[skill] ?? []).filter { isUnlocked($0, s) && $0.isWorkerActivity }
        let ready = acts.filter { missingInput($0, s) == nil && content.itemByID[$0.primaryOutput]?.tool == nil }
        if let best = ready.max(by: { Double($0.xp) / actionDuration($0, s) < Double($1.xp) / actionDuration($1, s) }) { return best }
        for a in acts.sorted(by: { $0.level > $1.level }) {
            if let m = missingInput(a, s), let p = bestProducer(of: m, s), p.kind == .gather, p.isWorkerActivity, missingInput(p, s) == nil { return p }
        }
        return nil
    }

    func newlyDeliverableRequest(_ s: GameState, afterCollecting items: [String: Int]) -> RequestDef? {
        guard !items.isEmpty else { return nil }
        return activeRequests(s).first { request in
            canDeliver(request, s) && request.items.contains { item in
                s.count(item.item) - items[item.item, default: 0] < item.qty
            }
        }
    }

    /// The single most useful next step, used by the away summary and the home screen.
    func suggestion(_ s: GameState) -> Suggestion {
        let active = activeRequests(s)
        if let r = active.first(where: { canDeliver($0, s) }) { return .deliver(request: r.id) }
        if let b = content.buildings.first(where: { canRestore($0, s) }) { return .restore(building: b.id) }
        if let b = affordableUpgrade(s) { return .upgrade(building: b.id) }

        func plan(for needs: [ItemQty], request: String?, building: String?) -> Suggestion? {
            for need in needs {
                let missing = need.qty - s.count(need.item)
                guard missing > 0 else { continue }
                guard let p = bestProducer(of: need.item, s) else {
                    // Nothing can make it yet: if a skill level is the blocker, suggest training toward it.
                    let locked = (content.producers[need.item] ?? []).compactMap { a -> (ActivityDef, String, Int)? in
                        if case .level(let sk, let lv)? = lockReason(a, s) { return (a, sk, lv) }
                        return nil
                    }.min { $0.2 < $1.2 }
                    if let (a, sk, _) = locked {
                        if let t = trainingActivity(sk, s) { return .train(skill: sk, activity: t.id, nextUnlock: a.id) }
                        if let station = stationTraining(sk, s) { return station }
                    }
                    continue
                }
                if p.station == "garden" { return .grow(item: need.item, missing: missing, activity: p.id) }
                if p.station == "stove" {
                    if canFillPot(p.id, s) { return .cook(item: need.item, missing: missing, activity: p.id) }
                    if let inner = plan(for: p.inputs.map { ItemQty(item: $0.item, qty: $0.qty * missing) }, request: request, building: building) { return inner }
                    continue
                }
                if p.kind == .gather, let feed = missingInput(p, s), let refill = refillActivity(for: feed, s) {
                    let needFeed = (p.inputs.first { $0.item == feed }?.qty ?? 1) * missing
                    if let request { return .gatherForRequest(request: request, item: feed, missing: needFeed, activity: refill.id) }
                    if let building { return .gatherFor(building: building, item: feed, missing: needFeed, activity: refill.id) }
                } else if p.kind == .gather {
                    if let request { return .gatherForRequest(request: request, item: need.item, missing: missing, activity: p.id) }
                    if let building { return .gatherFor(building: building, item: need.item, missing: missing, activity: p.id) }
                } else if maxCrafts(p, s) > 0 {
                    return .craftFor(request: request, building: building, item: need.item, missing: missing, activity: p.id)
                } else if let inner = plan(for: p.inputs.map { ItemQty(item: $0.item, qty: $0.qty * missing) }, request: request, building: building) {
                    return inner
                }
            }
            return nil
        }
        if let b = nextBuilding(s), isBuildingAvailable(b, s), let p = plan(for: remainingCost(b, s).items, request: nil, building: b.id) { return p }
        for r in active { if let p = plan(for: r.items, request: r.id, building: nil) { return p } }

        // Otherwise: train whatever is closest to its next unlock.
        let goals = content.skills.compactMap { nextUnlock($0.id, s) }
            .filter { g in (content.activitiesBySkill[g.skill] ?? []).contains { $0.kind == .gather && $0.isWorkerActivity && isUnlocked($0, s) } }
        if let g = goals.min(by: { $0.xpRemaining < $1.xpRemaining }),
           let a = (content.activitiesBySkill[g.skill] ?? []).last(where: { $0.kind == .gather && $0.isWorkerActivity && isUnlocked($0, s) }) {
            return .train(skill: g.skill, activity: a.id, nextUnlock: g.activity)
        }
        return .pickActivity
    }

    /// Levelling a skill whose work happens at a station: plant the best crop / cook the best affordable dish.
    func stationTraining(_ skill: String, _ s: GameState) -> Suggestion? {
        let acts = (content.activitiesBySkill[skill] ?? []).filter { isUnlocked($0, s) && !$0.isWorkerActivity }
        if let crop = acts.last(where: { $0.station == "garden" && s.count($0.primaryOutput) > 0 }) {
            return .grow(item: crop.primaryOutput, missing: 0, activity: crop.id)
        }
        if let dish = acts.last(where: { $0.station == "stove" && canFillPot($0.id, s) }) {
            return .cook(item: dish.primaryOutput, missing: 0, activity: dish.id)
        }
        return nil
    }
}

// MARK: - Away summary

public struct LevelChange: Equatable, Sendable { public var skill: String; public var from: Int; public var to: Int }

/// The data behind the "While you were away" sheet.
public struct AwaySummary: Sendable {
    public var awaySeconds: Double
    public var simulatedSeconds: Double
    public var cappedSeconds: Double
    public var clockAdjusted: Bool
    public var gained: [ItemQty]           // sorted: rare first, then by quantity
    public var consumed: [ItemQty]
    public var xp: [String: Int]
    public var levels: [LevelChange]
    public var rareFinds: [String]
    public var discoveries: [String]
    public var unlockedActivities: [String]
    public var masteryUps: [GameEvent]
    public var finishedCrafts: [String]
    public var ranOut: [(activity: String, missing: String)]
    public var switched: [(from: String, to: String)]
    public var pagesCompleted: [String]
    public var renown: Int
    public var valleyLevels: [Int]
    /// Villagers who left a gift while you were away.
    public var gifts: [String]
    /// Equipment found while you were away (piece ids still in the bag).
    public var gear: [String]
    public var nextUnlock: SkillUnlockGoal?
    public var suggestion: Suggestion

    public var hasContent: Bool { !gained.isEmpty || !levels.isEmpty || !ranOut.isEmpty || !gifts.isEmpty || !gear.isEmpty || clockAdjusted }
}

public extension Engine {
    func summary(of r: ProgressReport, levelsBefore: [String: Int], _ s: GameState) -> AwaySummary {
        var levels: [LevelChange] = []
        for sk in content.skills {
            let b = levelsBefore[sk.id] ?? 1, a = level(sk.id, s)
            if a > b { levels.append(LevelChange(skill: sk.id, from: b, to: a)) }
        }
        let gained = r.gained.map { ItemQty(item: $0.key, qty: $0.value) }.sorted {
            let ra = content.itemByID[$0.item]?.isRare ?? false, rb = content.itemByID[$1.item]?.isRare ?? false
            return ra != rb ? ra : ($0.qty, $0.item) > ($1.qty, $1.item)
        }
        var rare: [String] = [], disc: [String] = [], unl: [String] = [], mast: [GameEvent] = [], fin: [String] = [], pages: [String] = []
        var ran: [(String, String)] = []
        var sw: [(String, String)] = []
        var vls: [Int] = []
        var gifts: [String] = []
        var gear: [String] = []
        for e in r.events {
            switch e.event {
            case .rareFind(let i): if !rare.contains(i) { rare.append(i) }
            case .discovered(let i): disc.append(i)
            case .activityUnlocked(let a): if !unl.contains(a) { unl.append(a) }
            case .masteryUp: mast.append(e.event)
            case .queueItemFinished(let a): fin.append(a)
            case .ranOut(let a, let m): ran.append((a, m))
            case .pageCompleted(let p): pages.append(p)
            case .switchedActivity(let a, let b): sw.append((a, b))
            case .valleyLevelUp(let l): vls.append(l)
            case .giftLeft(let v): if !gifts.contains(v) { gifts.append(v) }
            case .gearFound(let p, _): gear.append(p)
            default: break
            }
        }
        let currentSkill = s.slots.first?.currentActivity.flatMap { content.activityByID[$0]?.skill }
        let next = currentSkill.flatMap { nextUnlock($0, s) }
            ?? content.skills.compactMap { nextUnlock($0.id, s) }.min { $0.xpRemaining < $1.xpRemaining }
        return AwaySummary(
            awaySeconds: r.to.timeIntervalSince(r.from), simulatedSeconds: r.simulatedSeconds, cappedSeconds: r.cappedSeconds,
            clockAdjusted: r.clockWentBackward || r.debtPaidSeconds > 0,
            gained: gained, consumed: r.consumed.map { ItemQty(item: $0.key, qty: $0.value) }.sorted { $0.qty > $1.qty },
            xp: r.xp, levels: levels, rareFinds: rare, discoveries: disc, unlockedActivities: unl, masteryUps: mast,
            finishedCrafts: fin, ranOut: ran, switched: sw, pagesCompleted: pages, renown: r.renown, valleyLevels: vls, gifts: gifts, gear: gear, nextUnlock: next, suggestion: suggestion(s))
    }

    /// Snapshot of levels, taken before advancing, so the summary can show "Fishing 11 → 13".
    func levelSnapshot(_ s: GameState) -> [String: Int] {
        Dictionary(uniqueKeysWithValues: content.skills.map { ($0.id, level($0.id, s)) })
    }
}

// MARK: - Projections (widgets, notifications)

public struct Projection: Sendable {
    /// When the offline cap will be reached if the player doesn't open the app.
    public var offlineCapAt: Date
    /// When the craft queue in slot 0 will be empty (nil if no queue).
    public var queueDoneAt: Date?
    /// When the current activity will stop for lack of ingredients (nil if it won't before the cap).
    public var stopsAt: Date?
}

public extension Engine {
    /// Simulates a copy forward to predict upcoming moments. Never mutates the real save.
    func project(_ s: GameState) -> Projection {
        let capAt = s.lastSimulatedAt.addingTimeInterval(offlineCap(s))
        var queueDone: Date?, stops: Date?
        if !s.slots[0].queue.isEmpty || !(content.activityByID[s.slots[0].currentActivity ?? ""]?.inputs.isEmpty ?? true) {
            var copy = s
            var t = s.lastSimulatedAt
            let step = 600.0
            while t < capAt {
                let next = min(capAt, t.addingTimeInterval(step))
                var r = ProgressReport(from: t, to: next)
                run(&copy, seconds: next.timeIntervalSince(t), start: t, report: &r)
                if queueDone == nil, !s.slots[0].queue.isEmpty, copy.slots[0].queue.isEmpty {
                    queueDone = r.events.last(where: { if case .queueItemFinished = $0.event { return true }; if case .ranOut = $0.event { return true }; return false })?.at ?? next
                }
                if stops == nil, copy.slots[0].isIdle {
                    stops = r.events.last(where: { if case .ranOut = $0.event { return true }; return false })?.at ?? next
                    break
                }
                if queueDone != nil && copy.slots[0].queue.isEmpty && copy.slots[0].fallback != nil { break }
                t = next
            }
        }
        return Projection(offlineCapAt: capAt, queueDoneAt: queueDone, stopsAt: stops)
    }
}

// MARK: - Valley board

public extension Engine {
    /// Whether a board cell is visible yet. The board starts with a handful of tiles and grows:
    /// buildings show once they're the next goal (or restored), zones once open or about to open,
    /// decorative tiles after a number of restorations.
    func isRevealed(_ cell: BoardDef.Cell, _ s: GameState) -> Bool {
        switch cell.kind {
        case .building(let id):
            guard let b = content.buildingByID[id] else { return false }
            return s.isRestored(id) || requirementsMet(b.requires, s) == nil
        case .zone(let z):
            guard let by = content.zoneByID[z]?.unlockedBy else { return true }
            guard let b = content.buildingByID[by] else { return false }
            return s.isRestored(by) || requirementsMet(b.requires, s) == nil
        case .decor:
            return content.buildings.filter { s.isRestored($0.id) }.count >= (cell.reveal ?? 0)
        case .empty:
            return false
        }
    }

    func revealedCells(_ s: GameState) -> [BoardDef.Cell] { content.board.cells.filter { isRevealed($0, s) } }
}
