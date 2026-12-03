import XCTest
@testable import MossvaleEngine

final class KitchenTests: XCTestCase {
    static let content = try! GameContent.bundled()
    var engine: Engine { Engine(content: Self.content) }
    let t0 = Date(timeIntervalSince1970: 1_800_000_000)

    func openGame(seed: UInt64 = 42) -> GameState {
        var s = GameState(content: Self.content, farmerName: "Test", now: t0, seed: seed)
        s.buildings["garden_plots"] = BuildingProgress(restored: true)
        s.buildings["footbridge"] = BuildingProgress(restored: true)
        s.inventory["turnip"] = 40
        return s
    }

    // MARK: Stoves

    func testContentDishesAreCookingRecipesAndCookLonger() throws {
        let k = try XCTUnwrap(Self.content.kitchen)
        var last = 0.0
        for d in k.dishes {
            let a = try XCTUnwrap(Self.content.activityByID[d.activity], d.activity)
            XCTAssertEqual(a.skill, "cooking")
            XCTAssertGreaterThanOrEqual(d.seconds, last)
            XCTAssertGreaterThan(d.portions, 0)
            last = d.seconds
        }
        XCTAssertEqual(Set(k.dishes.map(\.activity)).count, k.dishes.count)
    }

    func testClosedUntilTheFootbridgeIsRestored() {
        var s = GameState(content: Self.content, farmerName: "Test", now: t0, seed: 1)
        s.inventory["turnip"] = 20
        XCTAssertTrue(engine.stoves(s).isEmpty)
        XCTAssertTrue(engine.orders(s, at: t0).isEmpty)
        XCTAssertThrowsError(try engine.startPot("cook_turnip_soup", stove: 0, &s, at: t0)) { XCTAssertEqual($0 as? KitchenError, .locked) }
        s.buildings["footbridge"] = BuildingProgress(restored: true)
        XCTAssertEqual(engine.stoves(s).count, Self.content.kitchen?.startStoves)
        XCTAssertEqual(engine.orders(s, at: t0).count, Self.content.kitchen?.orders.slots)
    }

    func testPotUsesItsIngredientsAndIsDoneOnTime() throws {
        var s = openGame()
        let need = engine.potInputs("cook_turnip_soup")
        XCTAssertEqual(need, [ItemQty(item: "turnip", qty: 8)])
        try engine.startPot("cook_turnip_soup", stove: 0, &s, at: t0)
        XCTAssertEqual(s.count("turnip"), 32)
        XCTAssertThrowsError(try engine.startPot("cook_turnip_soup", stove: 0, &s, at: t0)) { XCTAssertEqual($0 as? KitchenError, .busy) }
        XCTAssertThrowsError(try engine.takeOut(stove: 0, &s, at: t0.addingTimeInterval(59))) { XCTAssertEqual($0 as? KitchenError, .notDone) }
        XCTAssertTrue(engine.phase(s.stoves[0], at: t0.addingTimeInterval(60)).isPerfect)
    }

    func testNeedsEveryIngredientAndTheLevel() {
        var s = openGame()
        s.inventory["turnip"] = 7
        XCTAssertThrowsError(try engine.startPot("cook_turnip_soup", stove: 0, &s, at: t0)) { XCTAssertEqual($0 as? KitchenError, .missingIngredients) }
        XCTAssertEqual(s.count("turnip"), 7)
        s.inventory["minnow"] = 50
        XCTAssertThrowsError(try engine.startPot("cook_grilled_minnow", stove: 0, &s, at: t0)) { XCTAssertEqual($0 as? KitchenError, .locked) }   // cooking 3
    }

    func testStirringOnlyWhenBoilingAndSavesAQuarter() throws {
        var s = openGame()
        try engine.startPot("cook_turnip_soup", stove: 1, &s, at: t0)   // 60 s
        XCTAssertThrowsError(try engine.stir(stove: 1, &s, at: t0.addingTimeInterval(20))) { XCTAssertEqual($0 as? KitchenError, .notBoiling) }
        guard case .cooking(_, _, let boiling) = engine.phase(s.stoves[1], at: t0.addingTimeInterval(30)) else { return XCTFail() }
        XCTAssertTrue(boiling)
        try engine.stir(stove: 1, &s, at: t0.addingTimeInterval(30))
        XCTAssertThrowsError(try engine.stir(stove: 1, &s, at: t0.addingTimeInterval(35)))
        XCTAssertEqual(engine.doneAt(s.stoves[1]), t0.addingTimeInterval(45))
    }

    func testJustRightGivesMoreThanLateAndNothingBurns() throws {
        var a = openGame(), b = openGame()
        try engine.startPot("cook_turnip_soup", stove: 0, &a, at: t0)
        try engine.startPot("cook_turnip_soup", stove: 0, &b, at: t0)
        let (perfect, _) = try engine.takeOut(stove: 0, &a, at: t0.addingTimeInterval(61))
        let (late, _) = try engine.takeOut(stove: 0, &b, at: t0.addingTimeInterval(30 * 86400))
        XCTAssertTrue(perfect.perfect)
        XCTAssertFalse(late.perfect)
        XCTAssertEqual(late.qty, 4)
        XCTAssertEqual(perfect.qty, 6)
        XCTAssertEqual(a.count("turnip_soup"), 6)
        XCTAssertGreaterThan(a.skillXP["cooking"] ?? 0, b.skillXP["cooking"] ?? 0)
        XCTAssertNil(a.stoves[0].dish)
        XCTAssertEqual(a.stoves[0].lastDish, "cook_turnip_soup")
        XCTAssertEqual(a.potsCooked, 1)
    }

    func testBuyingAndUpgradingStoves() throws {
        var s = openGame()
        let k = try XCTUnwrap(Self.content.kitchen)
        XCTAssertThrowsError(try engine.buyStove(&s)) { XCTAssertEqual($0 as? KitchenError, .notEnoughCoins) }
        s.coins = 100_000
        for _ in k.stovePrices { try engine.buyStove(&s) }
        XCTAssertEqual(s.stoves.count, k.startStoves + k.stovePrices.count)
        XCTAssertEqual(s.coins, 100_000 - k.stovePrices.reduce(0, +))
        XCTAssertThrowsError(try engine.buyStove(&s)) { XCTAssertEqual($0 as? KitchenError, .maxed) }
        for _ in k.upgradeCosts { try engine.upgradeStove(0, &s) }
        XCTAssertEqual(s.stoves[0].level, 5)
        XCTAssertThrowsError(try engine.upgradeStove(0, &s)) { XCTAssertEqual($0 as? KitchenError, .maxed) }
        XCTAssertGreaterThan(engine.potPortions("cook_turnip_soup", stoveLevel: 5), engine.potPortions("cook_turnip_soup", stoveLevel: 1))
    }

    // MARK: Orders

    func testOrdersAreDeterministicAndOnlyAskForWhatCanBeMade() {
        let s = openGame()
        let a = engine.orders(s, at: t0), b = engine.orders(s, at: t0)
        XCTAssertEqual(a, b)
        XCTAssertNotEqual(engine.orders(openGame(seed: 7), at: t0), a)
        // At cooking 1 with the garden open: turnip soup or a crop that can be grown.
        let makeable = Set(["turnip_soup", "turnip"])
        for o in a {
            XCTAssertFalse(o.items.isEmpty)
            XCTAssertTrue(o.items.allSatisfy { makeable.contains($0.item) }, "\(o.items)")
            XCTAssertNotNil(Self.content.villagerByID[o.villager])
        }
    }

    func testOrdersPayBetterThanSelling() throws {
        let s = openGame()
        for seed in UInt64(1)...30 {
            var t = s; t.seed = seed
            for o in engine.orders(t, at: t0) {
                let sold = o.items.reduce(0) { $0 + engine.sellValue($1.item, t) * $1.qty }
                XCTAssertGreaterThan(o.coins, sold * 2, "\(o.items) pays \(o.coins), sells for \(sold)")
            }
        }
    }

    func testFillingAnOrderPaysAndTheNextArrivesLater() throws {
        var s = openGame()
        s.inventory["turnip_soup"] = 500
        s.inventory["turnip"] = 500
        let o = engine.orders(s, at: t0)[0]
        let coins = s.coins, renown = s.renown
        _ = try engine.fillOrder(0, &s, at: t0)
        XCTAssertEqual(s.coins, coins + o.coins)
        XCTAssertGreaterThanOrEqual(s.renown, renown + o.renown)   // plus any level-ups from the XP
        XCTAssertEqual(s.friendship[o.villager], o.friendship)
        for i in o.items { XCTAssertEqual(s.count(i.item), 500 - i.qty) }
        XCTAssertEqual(s.ordersFilled, 1)
        XCTAssertEqual(s.orders.count, 3)
        let next = s.orders[0]
        XCTAssertNotEqual(next.id, o.id)
        XCTAssertEqual(next.availableAt, t0.addingTimeInterval(Self.content.kitchen!.orders.deliveredWait))
        XCTAssertThrowsError(try engine.fillOrder(0, &s, at: t0.addingTimeInterval(1))) { XCTAssertEqual($0 as? KitchenError, .notArrived) }
        // The two orders that were never touched stay the same.
        XCTAssertEqual(Array(s.orders[1...]), Array(engine.orders(openGame(), at: t0)[1...]))
    }

    func testCannotFillWithoutTheItems() {
        var s = openGame()
        s.inventory["turnip"] = 0
        XCTAssertThrowsError(try engine.fillOrder(0, &s, at: t0)) { XCTAssertEqual($0 as? KitchenError, .notEnoughItems) }
    }

    func testSwappingWaitsLonger() throws {
        var s = openGame()
        let before = engine.orders(s, at: t0)[2]
        try engine.swapOrder(2, &s, at: t0)
        XCTAssertNotEqual(s.orders[2].id, before.id)
        XCTAssertEqual(s.orders[2].availableAt, t0.addingTimeInterval(Self.content.kitchen!.orders.skipWait))
        XCTAssertEqual(engine.nextOrderAt(s, after: t0), s.orders[2].availableAt)
    }

    func testKitchenDoesNotShiftActionRandomness() throws {
        var s = openGame()
        s.inventory["turnip_soup"] = 500
        let before = s.rngCounter
        try engine.startPot("cook_turnip_soup", stove: 0, &s, at: t0)
        _ = try engine.takeOut(stove: 0, &s, at: t0.addingTimeInterval(61))
        _ = try engine.fillOrder(0, &s, at: t0)
        XCTAssertEqual(s.rngCounter, before)
    }

    func testOldSavesLoadWithoutAKitchen() throws {
        let s = openGame()
        var json = try JSONSerialization.jsonObject(with: JSONEncoder().encode(s)) as! [String: Any]
        for k in ["stoves", "orders", "orderCounter", "ordersFilled", "potsCooked"] { json.removeValue(forKey: k) }
        let back = try JSONDecoder().decode(GameState.self, from: JSONSerialization.data(withJSONObject: json))
        XCTAssertTrue(back.stoves.isEmpty && back.orders.isEmpty)
        XCTAssertEqual(engine.stoves(back).count, Self.content.kitchen?.startStoves)
        XCTAssertEqual(engine.orders(back, at: t0), engine.orders(s, at: t0))
    }
}
