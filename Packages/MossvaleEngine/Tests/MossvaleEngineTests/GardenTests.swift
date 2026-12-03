import XCTest
@testable import MossvaleEngine

final class GardenTests: XCTestCase {
    static let content = try! GameContent.bundled()
    var engine: Engine { Engine(content: Self.content) }
    let t0 = Date(timeIntervalSince1970: 1_800_000_000)

    func openGame(seed: UInt64 = 42) -> GameState {
        var s = GameState(content: Self.content, farmerName: "Test", now: t0, seed: seed)
        s.buildings["garden_plots"] = BuildingProgress(restored: true)
        s.inventory["turnip"] = 10
        return s
    }

    func testContentCropsExistAndGrowLonger() throws {
        let g = try XCTUnwrap(Self.content.garden)
        var last = 0.0
        for c in g.crops {
            let a = try XCTUnwrap(Self.content.activityByID[c.activity], c.activity)
            XCTAssertEqual(a.skill, "farming")
            XCTAssertGreaterThan(c.seconds, last)
            last = c.seconds
            XCTAssertGreaterThanOrEqual(engine.baseYield(c.activity, bedLevel: 1, openGame()), 2)
            XCTAssertEqual(a.station, "garden")
        }
        XCTAssertEqual(g.upgradeCosts.count, 4)
    }

    func testOpenFromTheStartAndBuildingsAddBeds() throws {
        var s = GameState(content: Self.content, farmerName: "Test", now: t0, seed: 1)
        let g = try XCTUnwrap(Self.content.garden)
        XCTAssertEqual(engine.beds(s).count, g.startBeds)
        XCTAssertNoThrow(try engine.plant("grow_turnip", bed: 0, &s, at: t0))
        s.buildings["garden_plots"] = BuildingProgress(restored: true)
        XCTAssertEqual(engine.beds(s).count, g.startBeds + (g.buildingBeds?["garden_plots"] ?? 0))
        // A bed bought before a building adds free ones stays bought.
        var t = GameState(content: Self.content, farmerName: "Test", now: t0, seed: 1)
        t.coins = 10_000
        try engine.buyBed(&t)
        t.buildings["garden_plots"] = BuildingProgress(restored: true)
        XCTAssertEqual(engine.beds(t).count, g.startBeds + (g.buildingBeds?["garden_plots"] ?? 0) + 1)
        XCTAssertEqual(engine.nextBedPrice(t), g.bedPrices[1])
    }

    func testPlantUsesASeedAndRipensOnTime() throws {
        var s = openGame()
        try engine.plant("grow_turnip", bed: 0, &s, at: t0)
        XCTAssertEqual(s.count("turnip"), 9)
        XCTAssertThrowsError(try engine.plant("grow_turnip", bed: 0, &s, at: t0)) { XCTAssertEqual($0 as? GardenError, .busy) }
        XCTAssertFalse(engine.phase(s.beds[0], at: t0.addingTimeInterval(29)).isRipe)
        XCTAssertThrowsError(try engine.harvest(bed: 0, &s, at: t0.addingTimeInterval(29))) { XCTAssertEqual($0 as? GardenError, .notRipe) }
        XCTAssertTrue(engine.phase(s.beds[0], at: t0.addingTimeInterval(30)).isFresh)
    }

    func testTheFirstCropIsFreeWhenYouHaveNone() throws {
        var s = openGame()
        s.inventory["turnip"] = 0
        XCTAssertTrue(engine.isFreeSeed("grow_turnip", s))
        try engine.plant("grow_turnip", bed: 0, &s, at: t0)
        XCTAssertEqual(s.count("turnip"), 0)
        XCTAssertFalse(engine.isFreeSeed("grow_turnip", s), "one free bed at a time")
        XCTAssertThrowsError(try engine.plant("grow_turnip", bed: 1, &s, at: t0)) { XCTAssertEqual($0 as? GardenError, .noSeed) }
    }

    func testNeedsASeedAndTheLevel() {
        var s = openGame()
        XCTAssertThrowsError(try engine.plant("grow_carrot", bed: 0, &s, at: t0)) { XCTAssertEqual($0 as? GardenError, .locked) }   // farming 4
        s.skillXP["farming"] = Self.content.xpTable.xp(forLevel: 4)
        XCTAssertNoThrow(try engine.plant("grow_carrot", bed: 0, &s, at: t0), "the first carrot seed is free")
        XCTAssertThrowsError(try engine.plant("grow_carrot", bed: 1, &s, at: t0)) { XCTAssertEqual($0 as? GardenError, .noSeed) }
        s.inventory["carrot"] = 1
        XCTAssertNoThrow(try engine.plant("grow_carrot", bed: 1, &s, at: t0))
    }

    func testWateringOnlyWhenThirstyAndSkipsAQuarter() throws {
        var s = openGame()
        s.skillXP["farming"] = Self.content.xpTable.xp(forLevel: 12)
        s.inventory["wheat"] = 1
        try engine.plant("grow_wheat", bed: 1, &s, at: t0)   // 300 s
        XCTAssertThrowsError(try engine.water(bed: 1, &s, at: t0.addingTimeInterval(100))) { XCTAssertEqual($0 as? GardenError, .notThirsty) }
        guard case .growing(_, _, let thirsty) = engine.phase(s.beds[1], at: t0.addingTimeInterval(150)) else { return XCTFail() }
        XCTAssertTrue(thirsty)
        try engine.water(bed: 1, &s, at: t0.addingTimeInterval(150))
        XCTAssertThrowsError(try engine.water(bed: 1, &s, at: t0.addingTimeInterval(160)))
        XCTAssertEqual(engine.ripeAt(s.beds[1]), t0.addingTimeInterval(225))
    }

    func testFreshHarvestGivesMoreThanALateOne() throws {
        var a = openGame(), b = openGame()
        try engine.plant("grow_turnip", bed: 0, &a, at: t0)
        try engine.plant("grow_turnip", bed: 0, &b, at: t0)
        let (fresh, _) = try engine.harvest(bed: 0, &a, at: t0.addingTimeInterval(31))
        let (late, _) = try engine.harvest(bed: 0, &b, at: t0.addingTimeInterval(3600))
        XCTAssertTrue(fresh.fresh)
        XCTAssertFalse(late.fresh)
        XCTAssertFalse(late.golden)
        XCTAssertEqual(late.qty, engine.baseYield("grow_turnip", bedLevel: 1, openGame()))
        XCTAssertGreaterThan(fresh.qty, late.qty)
        XCTAssertGreaterThan(a.skillXP["farming"] ?? 0, 0)
        XCTAssertNil(a.beds[0].crop)
        XCTAssertEqual(a.beds[0].lastCrop, "grow_turnip")
    }

    func testCropsNeverWither() throws {
        var s = openGame()
        try engine.plant("grow_turnip", bed: 0, &s, at: t0)
        let (r, _) = try engine.harvest(bed: 0, &s, at: t0.addingTimeInterval(30 * 86400))
        XCTAssertEqual(r.qty, engine.baseYield("grow_turnip", bedLevel: 1, openGame()))
        XCTAssertEqual(s.actionCounts["grow_turnip"], r.qty, "harvests build mastery")
    }

    func testGoldenHarvestsAreDeterministicAndRoughlyAtTheirRate() throws {
        func run(seed: UInt64) throws -> [Bool] {
            var s = openGame(seed: seed)
            s.inventory["turnip"] = 1000
            var out: [Bool] = []
            var now = t0
            for _ in 0..<400 {
                try engine.plant("grow_turnip", bed: 0, &s, at: now)
                now = now.addingTimeInterval(31)
                out.append(try engine.harvest(bed: 0, &s, at: now).0.golden)
            }
            return out
        }
        let a = try run(seed: 7), b = try run(seed: 7)
        XCTAssertEqual(a, b)
        let rate = Double(a.filter { $0 }.count) / Double(a.count)
        XCTAssertEqual(rate, Self.content.garden?.goldenChance ?? 0, accuracy: 0.05)
    }

    func testGoldenHarvestDoesNotShiftActionRandomness() throws {
        var s = openGame()
        let before = s.rngCounter
        try engine.plant("grow_turnip", bed: 0, &s, at: t0)
        _ = try engine.harvest(bed: 0, &s, at: t0.addingTimeInterval(31))
        XCTAssertEqual(s.rngCounter, before)
    }

    func testBuyingAndUpgradingBeds() throws {
        var s = openGame()
        let g = try XCTUnwrap(Self.content.garden)
        XCTAssertThrowsError(try engine.buyBed(&s)) { XCTAssertEqual($0 as? GardenError, .notEnoughCoins) }
        s.coins = 1_000_000
        try engine.buyBed(&s)
        XCTAssertEqual(s.beds.count, engine.freeBeds(s) + 1)
        XCTAssertEqual(s.coins, 1_000_000 - g.bedPrices[0])
        for _ in 1..<g.bedPrices.count { try engine.buyBed(&s) }
        XCTAssertNil(engine.nextBedPrice(s))
        XCTAssertThrowsError(try engine.buyBed(&s)) { XCTAssertEqual($0 as? GardenError, .maxed) }

        let base = engine.baseYield("grow_turnip", bedLevel: 1, s)
        for _ in g.upgradeCosts { try engine.upgradeBed(0, &s) }
        XCTAssertEqual(s.beds[0].level, 5)
        XCTAssertThrowsError(try engine.upgradeBed(0, &s)) { XCTAssertEqual($0 as? GardenError, .maxed) }
        XCTAssertGreaterThan(engine.baseYield("grow_turnip", bedLevel: 5, s), base)
    }

    func testLongerCropsGiveMoreButLessPerMinute() {
        let short = engine.baseYield("grow_turnip", bedLevel: 1, openGame())
        let long = engine.baseYield("grow_honeyberry", bedLevel: 1, openGame())
        XCTAssertGreaterThan(long, short)
        XCTAssertLessThan(Double(long) / 43200, Double(short) / 30)
    }

    func testOldSavesLoadWithoutBeds() throws {
        let s = openGame()
        var json = try JSONSerialization.jsonObject(with: JSONEncoder().encode(s)) as! [String: Any]
        json.removeValue(forKey: "beds"); json.removeValue(forKey: "bedCounter"); json.removeValue(forKey: "gardenHarvests")
        let back = try JSONDecoder().decode(GameState.self, from: JSONSerialization.data(withJSONObject: json))
        XCTAssertTrue(back.beds.isEmpty)
        XCTAssertEqual(engine.beds(back).count, engine.freeBeds(back))
    }
}
