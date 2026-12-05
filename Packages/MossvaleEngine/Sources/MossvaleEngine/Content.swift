import Foundation

/// Bilingual text stored in content JSON. Add a language by adding a key; missing keys fall back to English.
public struct LocalizedText: Codable, Hashable, Sendable {
    public var values: [String: String]
    public init(en: String, es: String? = nil) {
        values = ["en": en]
        if let es { values["es"] = es }
    }
    public init(from decoder: Decoder) throws {
        values = try decoder.singleValueContainer().decode([String: String].self)
    }
    public func encode(to encoder: Encoder) throws {
        var c = encoder.singleValueContainer()
        try c.encode(values)
    }
    public func resolve(_ language: String) -> String {
        values[language] ?? values["en"] ?? values.values.first ?? ""
    }
}

public struct ItemQty: Codable, Hashable, Sendable {
    public var item: String
    public var qty: Int
    public init(item: String, qty: Int) { self.item = item; self.qty = qty }
}

public struct Balance: Codable, Sendable {
    public var offlineCapHours: Double
    public var proOfflineCapHours: Double
    public var clockBackwardToleranceSeconds: Double
    public var maxTimeDebtHours: Double
    public var masteryThresholds: [Int]
    public var masterySpeedPerLevel: Double
    public var masteryDoublePerLevel: Double
    public var baseRequestSlots: Int
    public var startingCoins: Int
    public var friendshipThresholds: [Int]
    public var proHelperEnabled: Bool
    public var buildingStages: [Double]?
    public var collectionStars: [Int]?
}

public struct SkillDef: Codable, Identifiable, Sendable {
    public var id: String
    public var name: LocalizedText
    public var zone: String
    public var symbol: String
    public var art: String
}

public struct ZoneDef: Codable, Identifiable, Sendable {
    public var id: String
    public var name: LocalizedText
    public var description: LocalizedText
    public var art: String
    public var ambient: String
    public var unlockedBy: String?
}

public struct ToolInfo: Codable, Sendable {
    public var skill: String
    public var tier: Int
    public var speed: Double
}

public enum ItemCategory: String, Codable, CaseIterable, Sendable {
    case crop, fish, forage, log, ore, animal, rare, dish, material, tool
}

public struct ItemDef: Codable, Identifiable, Sendable {
    public var id: String
    public var name: LocalizedText
    public var category: ItemCategory
    public var value: Int
    public var art: String
    public var collection: String?
    public var rare: Bool?
    public var tool: ToolInfo?
    public var description: LocalizedText?
    public var isRare: Bool { rare ?? false }
}

public struct Output: Codable, Sendable {
    public var item: String
    public var qty: Int
    public var chance: Double?
    public var probability: Double { chance ?? 1 }
}

public struct FriendshipReq: Codable, Hashable, Sendable {
    public var villager: String
    public var level: Int
}

public struct LevelReq: Codable, Hashable, Sendable {
    public var skill: String
    public var level: Int
}

public struct Requirements: Codable, Hashable, Sendable {
    public var building: String?
    public var friendship: FriendshipReq?
    public var level: LevelReq?
    public init(building: String? = nil, friendship: FriendshipReq? = nil, level: LevelReq? = nil) {
        self.building = building; self.friendship = friendship; self.level = level
    }
}

public enum ActivityKind: String, Codable, Sendable { case gather, craft }

public struct ActivityDef: Codable, Identifiable, Sendable {
    public var id: String
    public var skill: String
    public var zone: String
    public var name: LocalizedText
    public var level: Int
    public var duration: Double
    public var xp: Int
    public var inputs: [ItemQty]
    public var outputs: [Output]
    public var kind: ActivityKind
    public var art: String
    public var requires: Requirements?
    /// Where it's made when it isn't the farmer's job: "garden" (crops grow in beds) or "stove" (dishes cook
    /// on stoves). The farmer never runs these; they're here for their item, level, XP and lock.
    public var station: String?
    /// The main (guaranteed) output.
    public var primaryOutput: String { outputs.first?.item ?? "" }
    /// The farmer can run it (not made in beds or on stoves).
    public var isWorkerActivity: Bool { station == nil }
}

public struct XPTable: Codable, Sendable {
    public var maxLevel: Int
    /// index 0 = XP needed to be level 1 (always 0)
    public var cumulativeXP: [Int]
}

public struct Unlock: Codable, Sendable {
    public var type: String          // zone | speedBonus | xpBonus | requestSlots | sellBonus | cosmetic | text
    public var zone: String?
    public var skill: String?
    public var value: Double?
    public var id: String?
    public var text: LocalizedText?
}

public struct BuildingCost: Codable, Sendable {
    public var coins: Int
    public var items: [ItemQty]
}

public struct MapPoint: Codable, Sendable {
    public var x: Double
    public var y: Double
    public init(x: Double, y: Double) { self.x = x; self.y = y }
}

/// One upgrade level of a restored building (levels 2…5).
public struct UpgradeDef: Codable, Sendable {
    public var level: Int
    public var cost: BuildingCost
    public var effects: [Unlock]
}

/// Valley level: renown thresholds, how renown is earned, and what each level gives.
public struct ValleyDef: Codable, Sendable {
    public struct Points: Codable, Sendable {
        public var skillLevel: Int, discovery: Int, star: Int, page: Int, friendship: Int
        public var requestBase: Int, requestPerOrder: Int, restorePerOrder: Int, upgradePerLevel: Int
    }
    public struct LevelReward: Codable, Sendable {
        public var level: Int
        public var reward: Reward?
        public var effect: Unlock?
    }
    /// thresholds[i] = renown needed for level i + 1 (thresholds[0] == 0).
    public var thresholds: [Int]
    public var points: Points
    public var rewards: [LevelReward]
}

public struct BuildingDef: Codable, Identifiable, Sendable {
    public var id: String
    public var name: LocalizedText
    public var cost: BuildingCost
    public var requires: Requirements
    public var unlocks: [Unlock]
    public var story: LocalizedText
    public var order: Int
    public var art: String
    /// Normalized position of the building's pin on the valley key art.
    public var map: MapPoint?
    public var upgrades: [UpgradeDef]?
}

public struct Reward: Codable, Sendable {
    public var type: String   // coins | item | recipe | cosmetic | pet
    public var id: String?
    public var amount: Int?
}

public struct FriendshipLevelDef: Codable, Sendable {
    public var level: Int
    public var line: LocalizedText?
    public var reward: Reward?
}

public struct VillagerDef: Codable, Identifiable, Sendable {
    public var id: String
    public var name: String
    public var requires: Requirements
    public var role: LocalizedText
    public var personality: LocalizedText
    public var art: String
    public var friendship: [FriendshipLevelDef]
}

public struct XPReward: Codable, Sendable {
    public var skill: String
    public var amount: Int
}

public struct RequestRewards: Codable, Sendable {
    public var coins: Int
    public var xp: [XPReward]
    public var friendship: Int
}

public struct RequestDef: Codable, Identifiable, Sendable {
    public var id: String
    public var villager: String
    public var order: Int
    public var items: [ItemQty]
    public var rewards: RequestRewards
    public var line: LocalizedText
    public var requires: Requirements?
}

public struct CollectionDef: Codable, Identifiable, Sendable {
    public var id: String
    public var name: LocalizedText
    public var bonus: Unlock
}

/// Villager gifts: how often they come (per friendship level) and what each villager can leave.
public struct GiftsDef: Codable, Sendable {
    /// Chance per simulated hour, indexed by friendship level (0 = no gifts).
    public var chancePerHour: [Double]
    /// Minimum hours between two gifts from the same villager.
    public var cooldownHours: Double
    public var entries: [GiftEntry]
}

public struct GiftEntry: Codable, Identifiable, Sendable {
    public var id: String
    public var villager: String
    public var minLevel: Int
    public var weight: Int
    public var line: LocalizedText
    public var item: String?
    /// Inclusive [min, max] quantity of `item`.
    public var qty: [Int]?
    /// Inclusive [min, max] coins.
    public var coins: [Int]?
    /// A keepsake cosmetic: given once, then the entry is skipped.
    public var cosmetic: String?
}

public struct CosmeticDef: Codable, Identifiable, Sendable {
    public var id: String
    public var name: LocalizedText
    public var source: String
    public var product: String?
}

public struct PetDef: Codable, Identifiable, Sendable {
    public var id: String
    public var name: LocalizedText
}

/// The valley board: cells on offset hex rows (odd rows shifted half a tile). It starts small and grows
/// as buildings are restored; see `Engine.isRevealed`.
public struct BoardDef: Codable, Sendable {
    public struct Cell: Codable, Sendable {
        public var at: [Int]           // [row, col]
        public var cell: String        // building:<id> | zone:<id> | tile:<art>
        public var reveal: Int?        // decorative tiles: restored buildings needed to appear
        public var row: Int { at.first ?? 0 }
        public var col: Int { at.count > 1 ? at[1] : 0 }
        public var kind: Kind { BoardDef.parse(cell) }
    }
    public enum Kind: Equatable, Sendable { case building(String), zone(String), decor(String), empty }
    public var cells: [Cell]
    public init(cells: [Cell]) { self.cells = cells }

    public static func parse(_ raw: String) -> Kind {
        let parts = raw.split(separator: ":", maxSplits: 1).map(String.init)
        guard parts.count == 2 else { return .empty }
        switch parts[0] {
        case "building": return .building(parts[1])
        case "zone": return .zone(parts[1])
        case "tile": return .decor(parts[1])
        default: return .empty
        }
    }

    /// Hex neighbours in odd-row offset coordinates.
    public static func neighbors(row r: Int, col c: Int) -> [(Int, Int)] {
        let d = r % 2 == 0 ? [(-1, -1), (-1, 0), (1, -1), (1, 0)] : [(-1, 0), (-1, 1), (1, 0), (1, 1)]
        return [(r, c - 1), (r, c + 1)] + d.map { (r + $0.0, c + $0.1) }
    }
}

struct CosmeticsFile: Codable { var cosmetics: [CosmeticDef]; var pets: [PetDef] }
struct Manifest: Codable { var contentVersion: Int; var schemaVersion: Int; var files: [String] }

public enum ContentError: Error, CustomStringConvertible {
    case missingFile(String)
    case invalid(String)
    public var description: String {
        switch self {
        case .missingFile(let f): return "Missing content file \(f)"
        case .invalid(let m): return "Invalid content: \(m)"
        }
    }
}

/// All game data, loaded from versioned JSON. Nothing gameplay-specific is hard-coded.
public final class GameContent: @unchecked Sendable {
    public let contentVersion: Int
    public let balance: Balance
    public let skills: [SkillDef]
    public let zones: [ZoneDef]
    public let items: [ItemDef]
    public let activities: [ActivityDef]
    public let xpTable: XPTable
    public let buildings: [BuildingDef]
    public let villagers: [VillagerDef]
    public let requests: [RequestDef]
    public let collections: [CollectionDef]
    public let cosmetics: [CosmeticDef]
    public let pets: [PetDef]
    public let board: BoardDef
    public let valley: ValleyDef?
    public let gifts: GiftsDef?
    public let gear: GearDef?
    public let talents: TalentsDef?
    public let garden: GardenDef?
    public let kitchen: KitchenDef?
    public let stations: StationsDef?
    public let stories: StoriesDef?
    public let fishing: FishingCastDef?
    public let gems: GemsDef?
    public let moments: MomentsDef?

    public let itemByID: [String: ItemDef]
    public let activityByID: [String: ActivityDef]
    public let skillByID: [String: SkillDef]
    public let zoneByID: [String: ZoneDef]
    public let buildingByID: [String: BuildingDef]
    public let villagerByID: [String: VillagerDef]
    public let requestByID: [String: RequestDef]
    public let activitiesBySkill: [String: [ActivityDef]]
    /// Activities that produce a given item as an output.
    public let producers: [String: [ActivityDef]]
    public let collectionItems: [String: [ItemDef]]
    public let requestsByVillager: [String: [RequestDef]]

    /// Loads the content bundled with the engine.
    public static func bundled() throws -> GameContent {
        guard let url = Bundle.module.url(forResource: "Content", withExtension: nil) else {
            throw ContentError.missingFile("Content folder")
        }
        return try GameContent(directory: url)
    }

    public convenience init(directory: URL) throws {
        func data(_ name: String) throws -> Data {
            let u = directory.appendingPathComponent("\(name).json")
            guard let d = try? Data(contentsOf: u) else { throw ContentError.missingFile(name) }
            return d
        }
        let dec = JSONDecoder()
        let manifest = try dec.decode(Manifest.self, from: data("manifest"))
        let cos = try dec.decode(CosmeticsFile.self, from: data("cosmetics"))
        try self.init(
            contentVersion: manifest.contentVersion,
            balance: dec.decode(Balance.self, from: data("balance")),
            skills: dec.decode([SkillDef].self, from: data("skills")),
            zones: dec.decode([ZoneDef].self, from: data("zones")),
            items: dec.decode([ItemDef].self, from: data("items")),
            activities: dec.decode([ActivityDef].self, from: data("activities")),
            xpTable: dec.decode(XPTable.self, from: data("xp_table")),
            buildings: dec.decode([BuildingDef].self, from: data("buildings")),
            villagers: dec.decode([VillagerDef].self, from: data("villagers")),
            requests: dec.decode([RequestDef].self, from: data("requests")),
            collections: dec.decode([CollectionDef].self, from: data("collections")),
            cosmetics: cos.cosmetics, pets: cos.pets,
            board: (try? dec.decode(BoardDef.self, from: data("board"))) ?? BoardDef(cells: []),
            valley: try? dec.decode(ValleyDef.self, from: data("valley")),
            gifts: try? dec.decode(GiftsDef.self, from: data("gifts")),
            gear: try? dec.decode(GearDef.self, from: data("gear")),
            talents: try? dec.decode(TalentsDef.self, from: data("talents")),
            garden: try? dec.decode(GardenDef.self, from: data("garden")),
            kitchen: try? dec.decode(KitchenDef.self, from: data("kitchen")),
            stories: try? dec.decode(StoriesDef.self, from: data("stories")),
            fishing: try? dec.decode(FishingCastDef.self, from: data("fishing")),
            stations: try? dec.decode(StationsDef.self, from: data("stations")),
            gems: try? dec.decode(GemsDef.self, from: data("gems")),
            moments: try? dec.decode(MomentsDef.self, from: data("moments")))
    }

    public init(contentVersion: Int, balance: Balance, skills: [SkillDef], zones: [ZoneDef], items: [ItemDef],
                activities: [ActivityDef], xpTable: XPTable, buildings: [BuildingDef], villagers: [VillagerDef],
                requests: [RequestDef], collections: [CollectionDef], cosmetics: [CosmeticDef], pets: [PetDef],
                board: BoardDef = BoardDef(cells: []), valley: ValleyDef? = nil, gifts: GiftsDef? = nil, gear: GearDef? = nil, talents: TalentsDef? = nil, garden: GardenDef? = nil, kitchen: KitchenDef? = nil, stories: StoriesDef? = nil, fishing: FishingCastDef? = nil, stations: StationsDef? = nil, gems: GemsDef? = nil, moments: MomentsDef? = nil) throws {
        self.board = board
        self.valley = valley
        self.gifts = gifts
        self.gear = gear
        self.talents = talents
        self.garden = garden
        self.kitchen = kitchen
        self.stations = stations
        self.gems = gems
        self.moments = moments
        self.stories = stories
        self.fishing = fishing
        self.contentVersion = contentVersion
        self.balance = balance; self.skills = skills; self.zones = zones; self.items = items
        self.activities = activities; self.xpTable = xpTable
        self.buildings = buildings.sorted { $0.order < $1.order }
        self.villagers = villagers; self.requests = requests; self.collections = collections
        self.cosmetics = cosmetics; self.pets = pets
        itemByID = Dictionary(uniqueKeysWithValues: items.map { ($0.id, $0) })
        activityByID = Dictionary(uniqueKeysWithValues: activities.map { ($0.id, $0) })
        skillByID = Dictionary(uniqueKeysWithValues: skills.map { ($0.id, $0) })
        zoneByID = Dictionary(uniqueKeysWithValues: zones.map { ($0.id, $0) })
        buildingByID = Dictionary(uniqueKeysWithValues: buildings.map { ($0.id, $0) })
        villagerByID = Dictionary(uniqueKeysWithValues: villagers.map { ($0.id, $0) })
        requestByID = Dictionary(uniqueKeysWithValues: requests.map { ($0.id, $0) })
        activitiesBySkill = Dictionary(grouping: activities, by: \.skill).mapValues { $0.sorted { $0.level < $1.level } }
        var prod: [String: [ActivityDef]] = [:]
        for a in activities { for o in a.outputs { prod[o.item, default: []].append(a) } }
        producers = prod
        collectionItems = Dictionary(grouping: items.filter { $0.collection != nil }, by: { $0.collection! })
        requestsByVillager = Dictionary(grouping: requests, by: \.villager).mapValues { $0.sorted { $0.order < $1.order } }
        try validate()
    }

    /// Referential integrity checks so a bad content drop fails loudly in tests, not in players' hands.
    public func validate() throws {
        func item(_ id: String, _ ctx: String) throws {
            if itemByID[id] == nil { throw ContentError.invalid("\(ctx) references unknown item \(id)") }
        }
        func building(_ id: String?, _ ctx: String) throws {
            if let id, buildingByID[id] == nil { throw ContentError.invalid("\(ctx) references unknown building \(id)") }
        }
        guard xpTable.cumulativeXP.count == xpTable.maxLevel else { throw ContentError.invalid("xp table length") }
        for (a, b) in zip(xpTable.cumulativeXP, xpTable.cumulativeXP.dropFirst()) where b <= a {
            throw ContentError.invalid("xp table not increasing")
        }
        for a in activities {
            if skillByID[a.skill] == nil { throw ContentError.invalid("\(a.id) unknown skill") }
            if zoneByID[a.zone] == nil { throw ContentError.invalid("\(a.id) unknown zone") }
            if a.duration <= 0 { throw ContentError.invalid("\(a.id) duration") }
            for i in a.inputs { try item(i.item, a.id) }
            for o in a.outputs { try item(o.item, a.id) }
            try building(a.requires?.building, a.id)
        }
        for b in buildings {
            for i in b.cost.items { try item(i.item, b.id) }
            for u in b.upgrades ?? [] { for i in u.cost.items { try item(i.item, "\(b.id) upgrade \(u.level)") } }
            try building(b.requires.building, b.id)
        }
        for r in requests {
            if villagerByID[r.villager] == nil { throw ContentError.invalid("\(r.id) unknown villager") }
            for i in r.items { try item(i.item, r.id) }
            try building(r.requires?.building, r.id)
        }
        for z in zones { try building(z.unlockedBy, z.id) }
        for c in board.cells {
            switch c.kind {
            case .building(let b): try building(b, "board")
            case .zone(let z): if zoneByID[z] == nil { throw ContentError.invalid("board references unknown zone \(z)") }
            case .decor: break
            case .empty: throw ContentError.invalid("bad board cell \(c.cell)")
            }
        }
        for i in items where i.collection != nil {
            if !collections.contains(where: { $0.id == i.collection }) { throw ContentError.invalid("\(i.id) unknown collection") }
        }
        if let t = talents {
            let known: Set<String> = ["speedBonus", "xpBonus", "sellBonus", "doubleChance", "rareFind", "gearDrop", "dropLuck",
                                      "craftLuck", "craftIlvl", "giftChance", "bagSize", "offlineHours"]
            var ids = Set<String>()
            for b in t.branches {
                for n in b.nodes {
                    if !ids.insert(n.id).inserted { throw ContentError.invalid("talent \(n.id) duplicated") }
                    if !t.tiers.indices.contains(n.tier) || n.maxRank < 1 { throw ContentError.invalid("talent \(n.id) tier/rank") }
                    for e in n.effects where !known.contains(e.type) { throw ContentError.invalid("talent \(n.id) effect \(e.type)") }
                    for e in n.effects { if let sk = e.skill, sk != "all", skillByID[sk] == nil { throw ContentError.invalid("talent \(n.id) skill \(sk)") } }
                }
            }
        }
        if let g = gear {
            for b in g.bases {
                if !g.slots.contains(b.slot) { throw ContentError.invalid("gear \(b.id) unknown slot") }
                if g.stat(b.main) == nil { throw ContentError.invalid("gear \(b.id) unknown stat") }
                for sk in b.skills where sk != "all" && skillByID[sk] == nil { throw ContentError.invalid("gear \(b.id) unknown skill \(sk)") }
                for i in b.craft.items { try item(i.item, "gear \(b.id)") }
            }
            try building(g.craftRequires, "gear")
            if g.rarities.isEmpty || g.slots.isEmpty { throw ContentError.invalid("gear tables empty") }
        }
        for g in gifts?.entries ?? [] {
            if villagerByID[g.villager] == nil { throw ContentError.invalid("gift \(g.id) unknown villager") }
            if let i = g.item { try item(i, "gift \(g.id)") }
            if let c = g.cosmetic, !cosmetics.contains(where: { $0.id == c }) { throw ContentError.invalid("gift \(g.id) unknown cosmetic \(c)") }
            if g.item == nil && g.coins == nil && g.cosmetic == nil { throw ContentError.invalid("gift \(g.id) gives nothing") }
            if g.weight <= 0 { throw ContentError.invalid("gift \(g.id) weight") }
            for r in [g.qty, g.coins].compactMap({ $0 }) where r.count != 2 || r[0] < 1 || r[1] < r[0] {
                throw ContentError.invalid("gift \(g.id) range")
            }
        }
    }

    public func itemName(_ id: String, _ lang: String) -> String { itemByID[id]?.name.resolve(lang) ?? id }
}

/// Hand-authored scenes around milestones (moments.json): who comes by when a building is restored.
public struct MomentsDef: Codable, Sendable {
    public struct Reaction: Codable, Sendable {
        public var villager: String
        public var line: LocalizedText
    }
    public var restorations: [String: Reaction]
}
