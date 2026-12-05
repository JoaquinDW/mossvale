import XCTest
@testable import MossvaleEngine

final class GemTests: XCTestCase {
    static let content = try! GameContent.bundled()
    var engine: Engine { Engine(content: Self.content) }
    let t0 = Date(timeIntervalSince1970: 1_800_000_000)
    var g: GemsDef { Self.content.gems! }

    func openGame(seed: UInt64 = 42) -> GameState {
        var s = GameState(content: Self.content, farmerName: "Test", now: t0, seed: seed)
        s.buildings["garden_plots"] = BuildingProgress(restored: true)
        s.buildings["footbridge"] = BuildingProgress(restored: true)
        s.inventory["turnip"] = 40
        return s
    }

    func testContentIsThereAndSane() throws {
        let g = try XCTUnwrap(Self.content.gems, "gems.json must decode")
        XCTAssertGreaterThan(g.welcome, 0)
        XCTAssertFalse(g.packs.isEmpty)
        XCTAssertEqual(Set(g.packs.map(\.product)).count, g.packs.count)
        XCTAssertEqual(g.packs.map(\.gems), g.packs.map(\.gems).sorted(), "packs go from small to big")
        let rarities = try XCTUnwrap(Self.content.gear).rarities
        for c in g.gearChests { XCTAssertTrue(rarities.indices.contains(c.rarity), c.id) }
        // Bigger exchanges give more coins per gem.
        let perGem = g.exchange.map { Double($0.multiplier) / Double($0.gems) }
        XCTAssertEqual(perGem, perGem.sorted())
    }

    func testNewFarmsStartWithTheWelcomeGiftAndOldSavesGetItOnce() throws {
        var s = GameState(content: Self.content, farmerName: "New", now: t0, seed: 1)
        XCTAssertEqual(s.gems, g.welcome)
        XCTAssertEqual(engine.grantWelcomeGems(&s), 0, "a new farm already has it")

        var json = try JSONSerialization.jsonObject(with: JSONEncoder().encode(s)) as! [String: Any]
        for k in ["gems", "gemsEarned", "gemsBought", "gemsSpent", "gemPurchases", "welcomeGemsGiven"] { json.removeValue(forKey: k) }
        var old = try JSONDecoder().decode(GameState.self, from: JSONSerialization.data(withJSONObject: json))
        XCTAssertEqual(old.gems, 0)
        XCTAssertEqual(engine.grantWelcomeGems(&old), g.welcome)
        XCTAssertEqual(engine.grantWelcomeGems(&old), 0)
        XCTAssertEqual(old.gems, g.welcome)
    }

    func testFinishNowCostGrowsWithTimeLeftButLessThanLinearly() {
        XCTAssertEqual(engine.finishNowCost(remaining: 0), 0)
        XCTAssertEqual(engine.finishNowCost(remaining: 10), g.finishNow.minimum)
        let c = [300.0, 1800, 7200, 28800].map { engine.finishNowCost(remaining: $0) }
        XCTAssertEqual(c, c.sorted())
        XCTAssertLessThan(Double(c[3]) / Double(c[1]), 28800 / 1800, "8 h costs less than 16× half an hour")
    }

    func testFinishingAPostMakesItReadyAndFresh() throws {
        var s = openGame()
        try engine.startJob("fish_minnow", length: 1800, structure: "creek", post: 0, &s, at: t0)
        let now = t0.addingTimeInterval(600)
        let cost = try XCTUnwrap(engine.finishNowCost(.post(structure: "creek", index: 0), s, at: now))
        XCTAssertEqual(cost, engine.finishNowCost(remaining: 1200))
        let before = s.gems
        XCTAssertEqual(try engine.finishNow(.post(structure: "creek", index: 0), &s, at: now), cost)
        XCTAssertEqual(s.gems, before - cost)
        XCTAssertEqual(s.gemsSpent, cost)
        let creek = try XCTUnwrap(engine.structure("creek"))
        XCTAssertTrue(engine.phase(engine.posts(creek, s)[0], at: now).isReady)
        let (res, _) = try engine.collectJob(structure: "creek", post: 0, &s, at: now)
        XCTAssertTrue(res.fresh, "finished with gems counts as collected on time")
        XCTAssertNil(engine.finishNowCost(.post(structure: "creek", index: 0), s, at: now), "nothing left to finish")
        XCTAssertThrowsError(try engine.finishNow(.post(structure: "creek", index: 0), &s, at: now)) {
            XCTAssertEqual($0 as? GemError, .nothingToFinish)
        }
    }

    func testFinishingABedAndAStove() throws {
        var s = openGame()
        s.gems = 500
        try engine.plant("grow_turnip", bed: 0, &s, at: t0)
        try engine.startPot("cook_turnip_soup", stove: 0, &s, at: t0)
        let now = t0.addingTimeInterval(1)
        try engine.finishNow(.bed(0), &s, at: now)
        try engine.finishNow(.stove(0), &s, at: now)
        let ready = engine.farmWork(s).filter { $0.readyAt <= now }.map(\.source)
        XCTAssertTrue(ready.contains(.bed(0)))
        XCTAssertTrue(ready.contains(.stove(0)))
    }

    func testCannotSpendGemsYouDoNotHave() throws {
        var s = openGame()
        try engine.startJob("fish_minnow", length: 28800, structure: "creek", post: 0, &s, at: t0)
        s.gems = 0
        let snapshot = s
        XCTAssertThrowsError(try engine.finishNow(.post(structure: "creek", index: 0), &s, at: t0)) {
            guard case .notEnough(let need, let have)? = $0 as? GemError else { return XCTFail("\($0)") }
            XCTAssertGreaterThan(need, 0); XCTAssertEqual(have, 0)
        }
        XCTAssertEqual(s, snapshot, "a refused spend changes nothing")
        XCTAssertThrowsError(try engine.exchangeGems(g.exchange[0].id, &s))
        XCTAssertEqual(s.coins, snapshot.coins)
    }

    func testExchangeGivesCoinsScaledByTheValley() throws {
        var s = openGame()
        s.gems = 1000
        let offer = g.exchange[0]
        let low = engine.exchangeCoins(offer, s)
        s.renown += 100_000
        XCTAssertGreaterThan(engine.exchangeCoins(offer, s), low)
        let coins = s.coins
        let got = try engine.exchangeGems(offer.id, &s)
        XCTAssertEqual(s.coins, coins + got)
        XCTAssertEqual(s.gems, 1000 - offer.gems)
    }

    func testGearChestsGuaranteeTheRarityAndRespectTheBag() throws {
        var s = openGame()
        s.gems = 10_000
        for chest in g.gearChests {
            for base in try XCTUnwrap(Self.content.gear).bases.prefix(4) {
                let (piece, _) = try engine.buyGearChest(chest.id, base: base.id, &s, at: t0)
                XCTAssertEqual(piece.rarity, chest.rarity)
                XCTAssertEqual(piece.base, base.id)
                XCTAssertTrue(s.gearBag.contains(piece))
            }
        }
        // A piece for every skill comes at the player's best skill level, not level 1.
        s.skillXP["fishing"] = Self.content.xpTable.xp(forLevel: 20)
        let charm = try XCTUnwrap(Self.content.gear?.bases.first { $0.skills.contains("all") })
        XCTAssertEqual(engine.chestItemLevel(charm, s), 20)
        while s.gearBag.count < engine.gearBagSize(s) { s.gearBag.append(s.gearBag[0]) }
        let gems = s.gems
        XCTAssertThrowsError(try engine.buyGearChest(g.gearChests[0].id, base: "straw_hat", &s, at: t0)) {
            XCTAssertEqual($0 as? GemError, .bagFull)
        }
        XCTAssertEqual(s.gems, gems, "no gems taken when the bag is full")
    }

    func testAPurchaseIsCreditedOnceEvenIfTheAppSeesItTwice() throws {
        var s = openGame()
        let pack = g.packs[1]
        let before = s.gems
        XCTAssertEqual(try engine.creditGemPack(product: pack.product, transaction: "2000000123", &s), pack.gems)
        XCTAssertEqual(try engine.creditGemPack(product: pack.product, transaction: "2000000123", &s), 0)
        XCTAssertEqual(s.gems, before + pack.gems)
        XCTAssertEqual(s.gemsBought, pack.gems)
        XCTAssertThrowsError(try engine.creditGemPack(product: "gems.999999", transaction: "x", &s)) {
            XCTAssertEqual($0 as? GemError, .unknownProduct)
        }
        // The record survives a save round trip, so a restored cloud copy can't be credited again either.
        var back = try JSONDecoder().decode(GameState.self, from: JSONEncoder().encode(s))
        XCTAssertEqual(try engine.creditGemPack(product: pack.product, transaction: "2000000123", &back), 0)
    }

    func testPlayEarnsAFewGems() throws {
        var s = openGame()
        let v = try XCTUnwrap(Self.content.valley)
        var r = ProgressReport(from: t0, to: t0)
        let start = s.gems
        engine.addRenown(&s, v.thresholds[1] - s.renown, at: t0, report: &r)
        XCTAssertEqual(s.gems, start + g.earn.valleyLevel)
        XCTAssertTrue(r.events.contains { $0.event == .gemsEarned(g.earn.valleyLevel) })
    }

    func testDevFinishAllIsFreeAndFinishesEverything() throws {
        var s = openGame()
        try engine.plant("grow_turnip", bed: 0, &s, at: t0)
        try engine.startPot("cook_turnip_soup", stove: 0, &s, at: t0)
        try engine.startJob("fish_minnow", length: 28800, structure: "creek", post: 0, &s, at: t0)
        let gems = s.gems
        XCTAssertEqual(engine.devFinishAll(&s, at: t0), 3)
        XCTAssertTrue(engine.farmWork(s).allSatisfy { $0.readyAt <= t0 })
        XCTAssertEqual(s.gems, gems)
    }
}
