import Foundation

// MARK: - Content

/// Equipment: four slots, five rarities, rolled stat lines that scale with item level.
public struct GearDef: Codable, Sendable {
    public struct Rarity: Codable, Sendable {
        public var id: String
        public var name: LocalizedText
        /// Number of stat lines.
        public var lines: Int
        /// Strength multiplier for every line.
        public var mult: Double
        /// Relative weights when a piece drops while working / is made at the workshop.
        public var drop: Double
        public var craft: Double
        /// Coins for salvaging a piece of item level 1 (scaled by item level).
        public var salvage: Int
    }
    public struct Stat: Codable, Sendable {
        public var id: String   // speed | xp | double | rare
        public var min: Double
        public var max: Double
    }
    public struct Base: Codable, Identifiable, Sendable {
        public var id: String
        public var slot: String
        public var name: LocalizedText
        /// Skills it's made for ("all" = every skill). The main stat line uses one of them.
        public var skills: [String]
        /// Stat type of the guaranteed first line.
        public var main: String
        public var art: String
        public var craft: BuildingCostWithLevel
    }
    public struct BuildingCostWithLevel: Codable, Sendable {
        public var level: Int
        public var coins: Int
        public var items: [ItemQty]
    }
    public var dropEveryMinutes: Double
    public var bagSize: Int
    public var ilvlScale: Double
    public var allFactor: Double
    public var allChance: Double
    public var craftRequires: String?
    public var slots: [String]
    public var rarities: [Rarity]
    public var stats: [Stat]
    public var bases: [Base]

    public func base(_ id: String) -> Base? { bases.first { $0.id == id } }
    public func stat(_ id: String) -> Stat? { stats.first { $0.id == id } }
}

// MARK: - State

public struct GearStat: Codable, Equatable, Hashable, Sendable {
    public var type: String     // speed | xp | double | rare
    public var skill: String    // a skill id or "all" (rare find is always "all")
    public var value: Double    // fraction: 0.05 = 5%
    public init(type: String, skill: String, value: Double) { self.type = type; self.skill = skill; self.value = value }
}

public struct GearPiece: Codable, Equatable, Identifiable, Sendable {
    public var id: String
    public var base: String
    public var rarity: Int
    public var ilvl: Int
    public var stats: [GearStat]
    public init(id: String, base: String, rarity: Int, ilvl: Int, stats: [GearStat]) {
        self.id = id; self.base = base; self.rarity = rarity; self.ilvl = ilvl; self.stats = stats
    }
}

extension GameState {
    /// Separate random stream for gear: drops never shift what the actions themselves produce.
    mutating func nextGearRandom() -> Double {
        gearCounter &+= 1
        return DeterministicRNG.value(seed: seed ^ 0xBB67_AE85_84CA_A73B, counter: gearCounter)
    }
}

// MARK: - Rules

public extension Engine {
    func gearBase(_ piece: GearPiece) -> GearDef.Base? { content.gear?.base(piece.base) }
    func slot(of piece: GearPiece) -> String { gearBase(piece)?.slot ?? "" }
    func equippedPiece(_ slot: String, _ s: GameState) -> GearPiece? {
        guard let id = s.equipped[slot] else { return nil }
        return s.gearBag.first { $0.id == id }
    }
    var equippedSlots: [String] { content.gear?.slots ?? [] }

    /// How useful a piece is for one skill (or overall when `skill` is nil), for sorting and comparing.
    func gearScore(_ p: GearPiece, skill: String? = nil) -> Double {
        let weight = ["speed": 1.0, "xp": 0.8, "double": 1.5, "rare": 0.3]
        return p.stats.reduce(0) { acc, st in
            guard skill == nil || st.skill == "all" || st.skill == skill else { return acc }
            return acc + st.value * (weight[st.type] ?? 1)
        }
    }

    func gearBagSize(_ s: GameState) -> Int { (content.gear?.bagSize ?? 30) + Int(talentValue("bagSize", s)) }

    func canCraftGear(_ s: GameState) -> Bool {
        guard let g = content.gear else { return false }
        return g.craftRequires.map { s.isRestored($0) } ?? true
    }

    /// What making this piece costs at your current Crafting level (it scales with the item level you'll get).
    func gearCraftCost(_ base: GearDef.Base, _ s: GameState) -> BuildingCost {
        let lvl = level("crafting", s)
        let f = 1 + Double(max(0, lvl - base.craft.level)) / 15
        return BuildingCost(coins: Int((Double(base.craft.coins) * f).rounded()),
                            items: base.craft.items.map { ItemQty(item: $0.item, qty: Int((Double($0.qty) * f).rounded())) })
    }

    func gearCraftLock(_ base: GearDef.Base, _ s: GameState) -> LockReason? {
        if let b = content.gear?.craftRequires, !s.isRestored(b) { return .building(b) }
        if level("crafting", s) < base.craft.level { return .level(skill: "crafting", level: base.craft.level) }
        return nil
    }

    func canAffordGear(_ base: GearDef.Base, _ s: GameState) -> Bool {
        let c = gearCraftCost(base, s)
        return s.coins >= c.coins && c.items.allSatisfy { s.count($0.item) >= $0.qty }
    }

    /// Makes a piece at the workshop right away: pays the cost and rolls rarity and stats.
    @discardableResult
    func craftGear(_ baseID: String, _ s: inout GameState, at now: Date) throws -> (GearPiece, ProgressReport) {
        guard let g = content.gear, let base = g.base(baseID) else { throw CommandError.unknown }
        if let l = gearCraftLock(base, s) { throw CommandError.locked(l) }
        guard canAffordGear(base, s) else { throw CommandError.notEnoughItems }
        let cost = gearCraftCost(base, s)
        var r = ProgressReport(from: now, to: now)
        s.coins -= cost.coins
        for i in cost.items { s.inventory[i.item, default: 0] -= i.qty; r.consumed[i.item, default: 0] += i.qty }
        let piece = rollGear(&s, base: base, ilvl: level("crafting", s) + Int(talentValue("craftIlvl", s)), craft: true)
        storeGear(piece, &s, at: now, report: &r)
        return (piece, r)
    }

    func equip(_ pieceID: String, _ s: inout GameState) throws {
        guard let p = s.gearBag.first(where: { $0.id == pieceID }), let base = gearBase(p) else { throw CommandError.unknown }
        s.equipped[base.slot] = p.id
    }

    func unequip(_ slot: String, _ s: inout GameState) { s.equipped[slot] = nil }

    func salvageValue(_ p: GearPiece) -> Int {
        guard let r = content.gear?.rarities[safe: p.rarity] else { return 0 }
        return Int((Double(r.salvage) * (1 + Double(p.ilvl - 1) / 10)).rounded())
    }

    /// Breaks a piece you don't wear into coins.
    @discardableResult
    func salvage(_ pieceID: String, _ s: inout GameState) throws -> Int {
        guard let i = s.gearBag.firstIndex(where: { $0.id == pieceID }) else { throw CommandError.unknown }
        guard !s.equipped.values.contains(pieceID) else { throw CommandError.notAvailable }
        let coins = salvageValue(s.gearBag[i])
        s.gearBag.remove(at: i)
        s.coins += coins
        return coins
    }

    /// Total bonus of one kind for a skill from everything you wear.
    func gearBonus(_ type: String, skill: String, _ s: GameState) -> Double {
        equippedSlots.compactMap { equippedPiece($0, s) }.reduce(0) { acc, p in
            acc + p.stats.filter { $0.type == type && ($0.skill == skill || $0.skill == "all") }.reduce(0) { $0 + $1.value }
        }
    }
}

extension Engine {
    /// A drop while working: about one per `dropEveryMinutes` of activity, item level = that skill's level.
    func maybeDropGear(_ s: inout GameState, activity a: ActivityDef, duration: Double, dropBonus: Double, at: Date, report r: inout ProgressReport) {
        guard let g = content.gear, g.dropEveryMinutes > 0 else { return }
        guard s.nextGearRandom() < duration / (g.dropEveryMinutes * 60) * (1 + dropBonus) else { return }
        // Prefer things made for this skill: half the time the base must fit it.
        let fitting = g.bases.filter { $0.skills.contains(a.skill) || $0.skills.contains("all") }
        let pool = (!fitting.isEmpty && s.nextGearRandom() < 0.5) ? fitting : g.bases
        let base = pool[min(pool.count - 1, Int(s.nextGearRandom() * Double(pool.count)))]
        let piece = rollGear(&s, base: base, ilvl: level(a.skill, s), craft: false)
        storeGear(piece, &s, at: at, report: &r)
    }

    func rollGear(_ s: inout GameState, base: GearDef.Base, ilvl: Int, craft: Bool, rarity forced: Int? = nil) -> GearPiece {
        let g = content.gear!
        // rarity
        // Luck (from talents) makes every rarer tier more likely: weight × (1 + luck)^tier.
        let luck = talentValue(craft ? "craftLuck" : "dropLuck", s)
        let weights = g.rarities.enumerated().map { i, r in (craft ? r.craft : r.drop) * pow(1 + luck, Double(i)) }
        var x = s.nextGearRandom() * weights.reduce(0, +)
        var rarity = 0
        for (i, w) in weights.enumerated() { x -= w; if x < 0 { rarity = i; break } }
        if let forced { rarity = forced }
        let rar = g.rarities[rarity]
        let scale = rar.mult * (1 + Double(max(1, ilvl) - 1) / g.ilvlScale)
        let skills = content.skills.map(\.id)
        func value(_ type: String, all: Bool) -> Double {
            guard let st = g.stat(type) else { return 0 }
            let v = (st.min + (st.max - st.min) * s.nextGearRandom()) * scale * (all ? g.allFactor : 1)
            return (v * 1000).rounded() / 1000   // 0.1% steps
        }
        var stats: [GearStat] = []
        // main line: the base's own stat for one of its skills
        let mainSkill = base.main == "rare" ? "all" : base.skills[min(base.skills.count - 1, Int(s.nextGearRandom() * Double(base.skills.count)))]
        stats.append(GearStat(type: base.main, skill: mainSkill, value: value(base.main, all: mainSkill == "all" && base.main != "rare")))
        // extra lines: any stat, any skill (sometimes every skill), never an exact duplicate
        let types = g.stats.map(\.id)
        var guardCount = 0
        while stats.count < rar.lines && guardCount < 20 {
            guardCount += 1
            let t = types[min(types.count - 1, Int(s.nextGearRandom() * Double(types.count)))]
            let all = t == "rare" || s.nextGearRandom() < g.allChance
            let sk = all ? "all" : skills[min(skills.count - 1, Int(s.nextGearRandom() * Double(skills.count)))]
            if stats.contains(where: { $0.type == t && $0.skill == sk }) { continue }
            stats.append(GearStat(type: t, skill: sk, value: value(t, all: all && t != "rare")))
        }
        return GearPiece(id: "g\(s.gearCounter)", base: base.id, rarity: rarity, ilvl: max(1, ilvl), stats: stats)
    }

    /// Puts a new piece in the bag, or salvages it straight away when the bag is full.
    func storeGear(_ piece: GearPiece, _ s: inout GameState, at: Date, report r: inout ProgressReport) {
        let cap = gearBagSize(s)
        if s.gearBag.count >= cap {
            s.coins += salvageValue(piece)
            r.add(.gearSalvaged(piece: piece.base, rarity: piece.rarity), at: at)
        } else {
            s.gearBag.append(piece)
            r.add(.gearFound(piece: piece.id, rarity: piece.rarity), at: at)
        }
    }
}

extension Array {
    subscript(safe i: Int) -> Element? { indices.contains(i) ? self[i] : nil }
}

// MARK: - Stats sheet

/// One contribution to a stat: where it comes from and how much.
public struct StatSource: Sendable, Identifiable {
    public enum Kind: Sendable { case building(String), valley, page(String), gear(String), tool(String), talent(String) }
    public var id: String
    public var kind: Kind
    public var value: Double
}

public struct SkillStats: Sendable {
    /// What all speed sources add up to, tools included (tools shorten the action, bonuses divide it).
    public var effectiveSpeed: Double = 0
    public var speed: [StatSource] = []
    public var xp: [StatSource] = []
    public var double: [StatSource] = []
    public var rare: [StatSource] = []
    public func total(_ list: [StatSource]) -> Double { list.reduce(0) { $0 + $1.value } }
}

public extension Engine {
    /// Every bonus that applies to a skill, with where it comes from (mastery is per activity and shown there).
    func skillStats(_ skill: String, _ s: GameState) -> SkillStats {
        var st = SkillStats()
        func add(_ u: Unlock, _ kind: StatSource.Kind, _ id: String) {
            guard u.skill == skill || u.skill == "all" || u.skill == nil, let v = u.value else { return }
            switch u.type {
            case "speedBonus": st.speed.append(.init(id: id, kind: kind, value: v))
            case "xpBonus": st.xp.append(.init(id: id, kind: kind, value: v))
            default: break
            }
        }
        for b in content.buildings where s.isRestored(b.id) {
            let lvl = s.buildings[b.id]?.level ?? 1
            for (i, u) in (b.unlocks + (b.upgrades ?? []).filter { $0.level <= lvl }.flatMap(\.effects)).enumerated() {
                add(u, .building(b.id), "b-\(b.id)-\(i)")
            }
        }
        if let v = content.valley {
            let vl = valleyLevel(s)
            for r in v.rewards where r.level <= vl { if let e = r.effect { add(e, .valley, "v-\(r.level)") } }
        }
        for c in content.collections where s.completedPages.contains(c.id) { add(c.bonus, .page(c.id), "p-\(c.id)") }
        if let t = bestTool(skill, s), let speed = t.tool?.speed, speed < 1 {
            st.speed.append(.init(id: "t-\(t.id)", kind: .tool(t.id), value: 1 / speed - 1))
        }
        for (i, t) in learnedTalentEffects(s).enumerated() {
            let e = t.effect
            guard e.skill == nil || e.skill == skill || e.skill == "all", let v = e.value else { continue }
            let src = StatSource(id: "t-\(t.node)-\(i)", kind: .talent(t.node), value: v)
            switch e.type {
            case "speedBonus": st.speed.append(src)
            case "xpBonus": st.xp.append(src)
            case "doubleChance": st.double.append(src)
            case "rareFind": st.rare.append(src)
            default: break
            }
        }
        for slot in equippedSlots {
            guard let p = equippedPiece(slot, s) else { continue }
            for (i, line) in p.stats.enumerated() where line.skill == skill || line.skill == "all" {
                let src = StatSource(id: "g-\(p.id)-\(i)", kind: .gear(p.id), value: line.value)
                switch line.type {
                case "speed": st.speed.append(src)
                case "xp": st.xp.append(src)
                case "double": st.double.append(src)
                case "rare": st.rare.append(src)
                default: break
                }
            }
        }
        let tool = bestTool(skill, s)?.tool?.speed ?? 1
        let bonus = st.speed.filter { if case .tool = $0.kind { return false }; return true }.reduce(0) { $0 + $1.value }
        st.effectiveSpeed = (1 + bonus) / tool - 1
        return st
    }
}
