import Foundation

/// The farm's other stations, built the same way as the garden and the stoves: structures (a workbench, the
/// hen house, the creek…) each with puestos ("posts") that run one job at a time. Pick a job and a length, wait
/// in real time (the app can be closed), collect. A job yields what the farmer would have made working that long,
/// a little less per minute for long ones, and a bit more if it's collected fresh. Crafting jobs use their
/// materials when they start. Tools are made one at a time.
public struct StationsDef: Codable, Sendable {
    public struct Family: Codable, Sendable, Identifiable {
        public var id: String
        public var name: LocalizedText
        public var icon: String
        public var symbol: String
        public var sub: LocalizedText
        /// Share of the old farmer's pace a post in this family works at (overrides the global `pace`).
        public var pace: Double?
    }
    public struct Structure: Codable, Sendable, Identifiable {
        public var id: String
        public var family: String
        public var name: LocalizedText
        public var desc: LocalizedText
        public var art: String
        /// The craft it trains (for its colour and to describe it).
        public var skill: String
        /// The valley place it belongs to; while that place is still closed, so is the structure.
        public var zone: String?
        public var requires: Requirements?
        /// Coins to build it; 0 = it's simply there once unlocked.
        public var price: Int
        /// Activities it can run.
        public var jobs: [String]
    }
    /// Share of the old farmer's pace one post works at (there are many posts working side by side).
    public var pace: Double?
    /// Job lengths on offer, in seconds, and how much of the farmer's pace each keeps.
    public var lengths: [Double]
    public var efficiency: [Double]
    public var freshFraction: Double
    public var freshMin: Double
    public var freshMax: Double
    /// Extra share of the main output when a job is collected fresh.
    public var freshBonus: Double
    /// Extra output per post level above 1.
    public var yieldPerLevel: Double
    /// Price of the 2nd, 3rd… post of a structure.
    public var postPrices: [Int]
    /// Price to take a post from level n+1 to n+2.
    public var upgradeCosts: [Int]
    public var families: [Family]
    public var structures: [Structure]
}

/// One post in the save.
public struct Post: Codable, Equatable, Sendable {
    public var job: String?
    public var startedAt: Date?
    /// Length of the running job in seconds.
    public var length: Double?
    /// How many of the farmer's actions the job stands for (fixed when it starts).
    public var actions: Int?
    public var level: Int = 1
    /// What ran last, for "do it again".
    public var lastJob: String?
    public var lastLength: Double?
    public init(job: String? = nil, startedAt: Date? = nil, length: Double? = nil, actions: Int? = nil, level: Int = 1, lastJob: String? = nil, lastLength: Double? = nil) {
        self.job = job; self.startedAt = startedAt; self.length = length; self.actions = actions; self.level = level
        self.lastJob = lastJob; self.lastLength = lastLength
    }
}

public enum PostPhase: Equatable, Sendable {
    case empty
    case working(progress: Double, remaining: Double)
    /// `freshLeft`: seconds left to collect it fresh (0 = no longer fresh).
    case ready(freshLeft: Double)

    public var isReady: Bool { if case .ready = self { return true }; return false }
    public var isFresh: Bool { if case .ready(let f) = self { return f > 0 }; return false }
}

public struct PostResult: Equatable, Sendable {
    public var item: String
    public var qty: Int
    public var fresh: Bool
    /// Rare and secondary finds that came with it.
    public var extras: [String: Int]
}

public enum StationError: Error, Equatable { case locked, notOwned, alreadyOwned, busy, notReady, missingMaterials, notEnoughCoins, maxed, unknown }

public extension Engine {
    var stations: StationsDef? { content.stations }

    func structure(_ id: String) -> StationsDef.Structure? { stations?.structures.first { $0.id == id } }
    func structures(in family: String) -> [StationsDef.Structure] { stations?.structures.filter { $0.family == family } ?? [] }

    /// The structure running `activity`, if any.
    func structure(for activity: String) -> StationsDef.Structure? { stations?.structures.first { $0.jobs.contains(activity) } }

    /// Why a structure can't be built (or used) yet.
    func structureLock(_ st: StationsDef.Structure, _ s: GameState) -> LockReason? {
        if let z = st.zone, let l = zoneLock(z, s) { return l }
        return requirementsMet(st.requires, s)
    }

    func isOwned(_ st: StationsDef.Structure, _ s: GameState) -> Bool {
        s.posts[st.id] != nil || (st.price == 0 && structureLock(st, s) == nil)
    }

    /// The posts of a structure as they stand (one free post once it's owned).
    func posts(_ st: StationsDef.Structure, _ s: GameState) -> [Post] {
        if let p = s.posts[st.id], !p.isEmpty { return p }
        return isOwned(st, s) ? [Post()] : []
    }

    func buyStructure(_ id: String, _ s: inout GameState) throws {
        guard let st = structure(id) else { throw StationError.unknown }
        if isOwned(st, s) && s.posts[id] != nil { throw StationError.alreadyOwned }
        if structureLock(st, s) != nil { throw StationError.locked }
        guard s.coins >= st.price else { throw StationError.notEnoughCoins }
        s.coins -= st.price
        s.posts[id] = [Post()]
    }

    func nextPostPrice(_ st: StationsDef.Structure, _ s: GameState) -> Int? {
        guard isOwned(st, s) else { return nil }
        return stations?.postPrices[safe: posts(st, s).count - 1]
    }

    func buyPost(_ id: String, _ s: inout GameState) throws {
        guard let st = structure(id), isOwned(st, s) else { throw StationError.notOwned }
        guard let price = nextPostPrice(st, s) else { throw StationError.maxed }
        guard s.coins >= price else { throw StationError.notEnoughCoins }
        s.coins -= price
        s.posts[id] = posts(st, s) + [Post()]
    }

    func upgradeCost(_ post: Post) -> Int? { stations?.upgradeCosts[safe: post.level - 1] }

    func upgradePost(_ id: String, post i: Int, _ s: inout GameState) throws {
        guard let st = structure(id), isOwned(st, s) else { throw StationError.notOwned }
        var ps = posts(st, s)
        guard ps.indices.contains(i) else { throw StationError.unknown }
        guard let cost = upgradeCost(ps[i]) else { throw StationError.maxed }
        guard s.coins >= cost else { throw StationError.notEnoughCoins }
        s.coins -= cost
        ps[i].level += 1
        s.posts[id] = ps
    }

    // MARK: Jobs

    /// Tools are made one at a time; everything else runs for the chosen length.
    func isSingleJob(_ a: ActivityDef) -> Bool { content.itemByID[a.primaryOutput]?.tool != nil }

    /// Lengths on offer for a job (a tool is just the time it takes to make one).
    func jobLengths(_ a: ActivityDef, _ s: GameState) -> [Double] {
        isSingleJob(a) ? [actionDuration(a, s)] : (stations?.lengths ?? [300])
    }

    /// How many of the farmer's actions a job of this length stands for.
    func jobActions(_ a: ActivityDef, length: Double, _ s: GameState) -> Int {
        if isSingleJob(a) { return 1 }
        guard let st = stations else { return 1 }
        let i = st.lengths.firstIndex(of: length) ?? 0
        let familyPace = structure(for: a.id).flatMap { x in st.families.first { $0.id == x.family }?.pace }
        let eff = (st.efficiency[safe: i] ?? 1) * (familyPace ?? st.pace ?? 1)
        return max(1, Int((length * eff / max(1, actionDuration(a, s))).rounded(.down)))
    }

    /// Materials a job takes up front.
    func jobInputs(_ a: ActivityDef, length: Double, _ s: GameState) -> [ItemQty] {
        let n = jobActions(a, length: length, s)
        return a.inputs.map { ItemQty(item: $0.item, qty: $0.qty * n) }
    }

    func canAffordJob(_ a: ActivityDef, length: Double, _ s: GameState) -> Bool {
        jobInputs(a, length: length, s).allSatisfy { s.count($0.item) >= $0.qty }
    }

    /// The main output a job gives on a post of `level` (before the fresh bonus).
    func jobYield(_ a: ActivityDef, length: Double, level: Int, _ s: GameState) -> Int {
        let n = Double(jobActions(a, length: length, s) * (a.outputs.first?.qty ?? 1))
        return max(1, Int((n * (1 + (stations?.yieldPerLevel ?? 0) * Double(level - 1))).rounded()))
    }

    func freshYield(_ a: ActivityDef, length: Double, level: Int, _ s: GameState) -> Int {
        Int((Double(jobYield(a, length: length, level: level, s)) * (1 + (stations?.freshBonus ?? 0))).rounded())
    }

    func postFreshWindow(_ length: Double) -> Double {
        guard let st = stations else { return 0 }
        return min(st.freshMax, max(st.freshMin, length * st.freshFraction))
    }

    func readyAt(_ p: Post) -> Date? {
        guard let t = p.startedAt, let l = p.length, p.job != nil else { return nil }
        return t.addingTimeInterval(l)
    }

    func phase(_ p: Post, at now: Date) -> PostPhase {
        guard let start = p.startedAt, let length = p.length, let done = readyAt(p) else { return .empty }
        if now >= done { return .ready(freshLeft: max(0, postFreshWindow(length) - now.timeIntervalSince(done))) }
        return .working(progress: min(1, max(0, now.timeIntervalSince(start)) / max(1, length)), remaining: done.timeIntervalSince(now))
    }

    /// Why this job can't run here right now.
    func jobLock(_ a: ActivityDef, in st: StationsDef.Structure, _ s: GameState) -> LockReason? {
        if let l = structureLock(st, s) { return l }
        return lockReason(a, s)
    }

    /// How many of a crafting job's actions the materials on hand cover.
    func affordableActions(_ a: ActivityDef, _ s: GameState) -> Int {
        guard !a.inputs.isEmpty else { return Int.max }
        return a.inputs.map { s.count($0.item) / max(1, $0.qty) }.min() ?? 0
    }

    /// Seconds a post takes for `n` actions at its family's pace.
    func secondsFor(actions n: Int, _ a: ActivityDef, _ s: GameState) -> Double {
        guard let st = stations else { return actionDuration(a, s) * Double(n) }
        let pace = structure(for: a.id).flatMap { x in st.families.first { $0.id == x.family }?.pace } ?? st.pace ?? 1
        return (actionDuration(a, s) * Double(n) / max(0.05, pace)).rounded(.up)
    }

    /// Starts a crafting job sized to a number of items rather than a length ("as many as the materials allow").
    func startJob(_ activity: String, actions n: Int, structure id: String, post i: Int, _ s: inout GameState, at now: Date) throws {
        guard let st = structure(id), st.jobs.contains(activity), let a = content.activityByID[activity], n > 0 else { throw StationError.unknown }
        guard isOwned(st, s) else { throw StationError.notOwned }
        var ps = posts(st, s)
        guard ps.indices.contains(i) else { throw StationError.unknown }
        guard ps[i].job == nil else { throw StationError.busy }
        if jobLock(a, in: st, s) != nil { throw StationError.locked }
        guard affordableActions(a, s) >= n else { throw StationError.missingMaterials }
        for inp in a.inputs { s.inventory[inp.item, default: 0] -= inp.qty * n }
        let len = secondsFor(actions: n, a, s)
        ps[i].job = activity; ps[i].startedAt = now; ps[i].length = len; ps[i].actions = n
        ps[i].lastJob = activity; ps[i].lastLength = nil
        s.posts[id] = ps
    }

    func startJob(_ activity: String, length: Double, structure id: String, post i: Int, _ s: inout GameState, at now: Date) throws {
        guard let st = structure(id), st.jobs.contains(activity), let a = content.activityByID[activity] else { throw StationError.unknown }
        guard isOwned(st, s) else { throw StationError.notOwned }
        var ps = posts(st, s)
        guard ps.indices.contains(i) else { throw StationError.unknown }
        guard ps[i].job == nil else { throw StationError.busy }
        if jobLock(a, in: st, s) != nil { throw StationError.locked }
        let len = isSingleJob(a) ? actionDuration(a, s) : length
        guard canAffordJob(a, length: len, s) else { throw StationError.missingMaterials }
        for inp in jobInputs(a, length: len, s) { s.inventory[inp.item, default: 0] -= inp.qty }
        ps[i].job = activity
        ps[i].startedAt = now
        ps[i].length = len
        ps[i].actions = jobActions(a, length: len, s)
        ps[i].lastJob = activity
        ps[i].lastLength = len
        s.posts[id] = ps
    }

    /// Takes a finished job off its post: the items (main one boosted by the post's level and freshness, plus
    /// whatever rare finds came up along the way), the XP and mastery of every action, and any gear found.
    func collectJob(structure id: String, post i: Int, _ s: inout GameState, at now: Date) throws -> (PostResult, ProgressReport) {
        guard let st = structure(id) else { throw StationError.unknown }
        var ps = posts(st, s)
        guard ps.indices.contains(i), let activity = ps[i].job, let a = content.activityByID[activity],
              let length = ps[i].length else { throw StationError.unknown }
        let ph = phase(ps[i], at: now)
        guard ph.isReady else { throw StationError.notReady }
        var r = ProgressReport(from: now, to: now)
        let mods = modifiers(s)
        let n = ps[i].actions ?? jobActions(a, length: length, s)
        let mastery0 = masteryLevel(a.id, s)
        let doubleChance = Double(mastery0) * content.balance.masteryDoublePerLevel + (mods.doubleChance[a.skill] ?? 0) + (mods.doubleChance["all"] ?? 0)
        // Main output: one per action, a lucky double now and then, then the post's level and the fresh bonus.
        var main = 0
        var extras: [String: Int] = [:]
        for _ in 0..<n {
            for (idx, o) in a.outputs.enumerated() {
                if idx == 0 {
                    main += (doubleChance > 0 && s.nextRandom() < doubleChance) ? o.qty * 2 : o.qty
                } else if let c = o.chance {
                    let boosted = (content.itemByID[o.item]?.isRare ?? false) ? c * (1 + mods.rareFind) : c
                    if s.nextRandom() < boosted { extras[o.item, default: 0] += o.qty }
                } else {
                    extras[o.item, default: 0] += o.qty
                }
            }
            maybeDropGear(&s, activity: a, duration: actionDuration(a, s), dropBonus: mods.gearDrop, at: now, report: &r)
        }
        let levelMult = 1 + (stations?.yieldPerLevel ?? 0) * Double(ps[i].level - 1)
        let freshMult = ph.isFresh ? 1 + (stations?.freshBonus ?? 0) : 1
        let qty = max(1, Int((Double(main) * levelMult * freshMult).rounded()))
        gain(&s, item: a.primaryOutput, qty: qty, at: now, report: &r)
        for (item, q) in extras.sorted(by: { $0.key < $1.key }) { gain(&s, item: item, qty: q, at: now, report: &r) }
        let xp = Int((Double(a.xp * n) * xpMultiplier(a.skill, mods)).rounded())
        addXP(&s, skill: a.skill, amount: xp, at: now, report: &r)
        s.actionCounts[a.id, default: 0] += n
        s.totalActions += n
        r.actions += n
        let mastery1 = masteryLevel(a.id, s)
        if mastery1 > mastery0 { r.add(.masteryUp(activity: a.id, level: mastery1), at: now) }
        ps[i].job = nil
        ps[i].startedAt = nil
        ps[i].length = nil
        ps[i].actions = nil
        s.posts[id] = ps
        return (PostResult(item: a.primaryOutput, qty: qty, fresh: ph.isFresh, extras: extras), r)
    }

    /// When the next job anywhere is done (for a notification).
    func nextPostReadyAt(_ s: GameState, after now: Date) -> Date? {
        s.posts.values.flatMap { $0 }.compactMap(readyAt).filter { $0 > now }.min()
    }

    /// Posts with a job ready to collect, across a family (or everything).
    func readyPosts(_ s: GameState, family: String? = nil, at now: Date) -> Int {
        (stations?.structures ?? []).filter { family == nil || $0.family == family }.reduce(0) { n, st in
            n + posts(st, s).filter { phase($0, at: now).isReady }.count
        }
    }
}
