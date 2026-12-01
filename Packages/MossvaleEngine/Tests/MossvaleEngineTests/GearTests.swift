import XCTest
@testable import MossvaleEngine

final class GearTests: XCTestCase {
    static let content = try! GameContent.bundled()
    var engine: Engine { Engine(content: Self.content) }
    let t0 = Date(timeIntervalSince1970: 1_800_000_000)
    func newGame(seed: UInt64 = 42) -> GameState { GameState(content: Self.content, farmerName: "Test", now: t0, seed: seed) }

    func testContentHasFourSlotsFiveRaritiesAndBasesForEverySlot() {
        let g = Self.content.gear!
        XCTAssertEqual(g.slots, ["hat", "gloves", "boots", "charm"])
        XCTAssertEqual(g.rarities.count, 5)
        for slot in g.slots { XCTAssertGreaterThanOrEqual(g.bases.filter { $0.slot == slot }.count, 4, slot) }
        // better rarities have more lines and stronger stats, and are rarer
        for (a, b) in zip(g.rarities, g.rarities.dropFirst()) {
            XCTAssertLessThanOrEqual(a.lines, b.lines); XCTAssertLessThan(a.mult, b.mult); XCTAssertGreaterThan(a.drop, b.drop)
        }
        for b in g.bases { for l in ["en", "es"] { XCTAssertFalse((b.name.values[l] ?? "").isEmpty, b.id) } }
    }

    func testPiecesDropWhileWorkingAboutOnceEveryFortyMinutes() throws {
        var s = newGame()
        try engine.startGathering("fish_minnow", &s)
        let r = engine.advance(&s, to: t0.addingTimeInterval(12 * 3600))
        let found = r.events.filter { if case .gearFound = $0.event { return true }; return false }.count
        XCTAssertEqual(found, s.gearBag.count)
        XCTAssertTrue((1...7).contains(found), "expected ~3 pieces in 12 h, got \(found)")
        for p in s.gearBag {
            let rar = Self.content.gear!.rarities[p.rarity]
            XCTAssertEqual(p.stats.count, rar.lines, "\(p.base) \(rar.id)")
            XCTAssertEqual(p.stats.first?.type, engine.gearBase(p)?.main)
            XCTAssertEqual(Set(p.stats.map { "\($0.type)-\($0.skill)" }).count, p.stats.count, "no duplicate lines")
        }
    }

    func testDropsUseTheirOwnRandomStreamAndChunkingMatches() throws {
        var a = newGame(), b = newGame()
        try engine.startGathering("fish_minnow", &a)
        try engine.startGathering("fish_minnow", &b)
        engine.advance(&a, to: t0.addingTimeInterval(6 * 3600))
        for m in 1...72 { engine.advance(&b, to: t0.addingTimeInterval(Double(m) * 300)) }
        XCTAssertEqual(a.gearBag, b.gearBag)
        XCTAssertEqual(a.inventory, b.inventory)
        XCTAssertEqual(a.gearCounter, b.gearCounter)
    }

    func testEquippingSpeedsUpTheSkillAndShowsInTheStatsSheet() throws {
        var s = newGame()
        let fish = Self.content.activityByID["fish_minnow"]!
        let before = engine.actionDuration(fish, s)
        s.gearBag = [GearPiece(id: "x", base: "wading_boots", rarity: 2, ilvl: 10,
                               stats: [GearStat(type: "speed", skill: "fishing", value: 0.20), GearStat(type: "double", skill: "all", value: 0.05)])]
        try engine.equip("x", &s)
        XCTAssertEqual(engine.equippedPiece("boots", s)?.id, "x")
        XCTAssertEqual(engine.actionDuration(fish, s), before / 1.2, accuracy: 0.001)
        let st = engine.skillStats("fishing", s)
        XCTAssertEqual(st.total(st.speed), 0.20, accuracy: 0.0001)
        XCTAssertEqual(st.total(st.double), 0.05, accuracy: 0.0001)
        XCTAssertEqual(engine.gearBonus("double", skill: "farming", s), 0.05, accuracy: 0.0001)
        // can't salvage what you wear; unequip, then salvage for coins
        XCTAssertThrowsError(try engine.salvage("x", &s))
        engine.unequip("boots", &s)
        let coins = s.coins
        let got = try engine.salvage("x", &s)
        XCTAssertGreaterThan(got, 0)
        XCTAssertEqual(s.coins, coins + got)
        XCTAssertTrue(s.gearBag.isEmpty)
    }

    func testCraftingNeedsTheWorkshopAndPaysTheCost() throws {
        var s = newGame()
        let hat = Self.content.gear!.base("straw_hat")!
        s.inventory["wheat"] = 100; s.coins = 1000
        XCTAssertThrowsError(try engine.craftGear("straw_hat", &s, at: t0))   // workshop not restored
        s.buildings["workshop"] = BuildingProgress(restored: true)
        let cost = engine.gearCraftCost(hat, s)
        let (piece, _) = try engine.craftGear("straw_hat", &s, at: t0)
        XCTAssertEqual(piece.base, "straw_hat")
        XCTAssertEqual(piece.ilvl, engine.level("crafting", s))
        XCTAssertEqual(s.coins, 1000 - cost.coins)
        XCTAssertEqual(s.count("wheat"), 100 - cost.items[0].qty)
        XCTAssertEqual(s.gearBag.count, 1)
    }

    func testFullBagSalvagesNewFindsAndOldSavesLoad() throws {
        var s = newGame()
        s.gearBag = (0..<Self.content.gear!.bagSize).map { GearPiece(id: "f\($0)", base: "clogs", rarity: 0, ilvl: 1, stats: []) }
        try engine.startGathering("fish_minnow", &s)
        let coins = s.coins
        let r = engine.advance(&s, to: t0.addingTimeInterval(6 * 3600))
        XCTAssertEqual(s.gearBag.count, Self.content.gear!.bagSize)
        XCTAssertTrue(r.events.contains { if case .gearSalvaged = $0.event { return true }; return false })
        XCTAssertGreaterThan(s.coins, coins)
        // a save from before equipment existed
        var json = try JSONSerialization.jsonObject(with: JSONEncoder().encode(s)) as! [String: Any]
        for k in ["gearBag", "equipped", "gearCounter"] { json.removeValue(forKey: k) }
        let old = try JSONDecoder().decode(GameState.self, from: JSONSerialization.data(withJSONObject: json))
        XCTAssertTrue(old.gearBag.isEmpty)
    }
}
