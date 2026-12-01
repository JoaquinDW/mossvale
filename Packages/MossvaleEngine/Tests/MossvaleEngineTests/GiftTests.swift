import XCTest
@testable import MossvaleEngine

final class GiftTests: XCTestCase {
    static let content = try! GameContent.bundled()
    var engine: Engine { Engine(content: Self.content) }
    let t0 = Date(timeIntervalSince1970: 1_800_000_000)

    func newGame(seed: UInt64 = 42) -> GameState { GameState(content: Self.content, farmerName: "Test", now: t0, seed: seed) }

    /// Plays `days` of 12-hour check-ins, opening every gift; returns how many gifts each villager left.
    func play(_ s: inout GameState, days: Int, open: Bool = true) -> [String: Int] {
        var count: [String: Int] = [:]
        var now = s.lastSimulatedAt
        for _ in 0..<(days * 2) {
            now = now.addingTimeInterval(12 * 3600)
            let r = engine.advance(&s, to: now)
            for e in r.events { if case .giftLeft(let v) = e.event { count[v, default: 0] += 1 } }
            if open { for g in s.gifts { _ = try? engine.openGift(g.id, &s, at: now) } }
        }
        return count
    }

    func testEveryVillagerHasGiftsAtEveryHeartLevel() {
        let c = Self.content
        XCTAssertNotNil(c.gifts)
        for v in c.villagers {
            for lvl in 1...5 {
                let options = (c.gifts?.entries ?? []).filter { $0.villager == v.id && $0.minLevel <= lvl }
                XCTAssertFalse(options.isEmpty, "\(v.id) has nothing to give at \(lvl) hearts")
            }
            let keepsakes = (c.gifts?.entries ?? []).filter { $0.villager == v.id && $0.cosmetic != nil }
            XCTAssertEqual(keepsakes.count, 1, "\(v.id) keepsake")
            for e in (c.gifts?.entries ?? []) where e.villager == v.id {
                for l in ["en", "es"] { XCTAssertFalse((e.line.values[l] ?? "").isEmpty, "\(e.id) [\(l)]") }
            }
        }
    }

    func testNoGiftsWithoutFriendship() {
        var s = newGame()
        XCTAssertEqual(play(&s, days: 10).values.reduce(0, +), 0)
        XCTAssertTrue(s.gifts.isEmpty)
    }

    func testGiftsGrowWithFriendshipAndStayAroundOneADayAtFiveHearts() {
        var low = newGame(), high = newGame()
        low.friendship["tomas"] = 10      // 1 heart
        high.friendship["tomas"] = 150    // 5 hearts
        let lowN = play(&low, days: 60)["tomas"] ?? 0
        let highN = play(&high, days: 60)["tomas"] ?? 0
        XCTAssertGreaterThan(highN, lowN)
        // about one a day at most, never more than the cooldown allows
        XCTAssertLessThanOrEqual(highN, 60 * 24 / 16)
        XCTAssertGreaterThanOrEqual(highN, 30, "five hearts should mean a gift most days (got \(highN) in 60 days)")
        XCTAssertGreaterThanOrEqual(lowN, 5, "one heart should still bring the odd gift (got \(lowN) in 60 days)")
        // the keepsake shows up eventually and only once
        XCTAssertTrue(high.cosmetics.contains("tomas_weathervane"))
    }

    func testAbsentVillagersDontGiveAndOnlyOneGiftWaitsPerVillager() {
        var s = newGame()
        s.friendship["wren"] = 150        // Wren isn't in the valley until the footbridge is restored
        s.friendship["marisol"] = 150
        _ = play(&s, days: 20, open: false)
        XCTAssertFalse(s.gifts.contains { $0.villager == "wren" })
        XCTAssertEqual(s.gifts.filter { $0.villager == "marisol" }.count, 1)
    }

    func testGiftsRespectCooldown() {
        var s = newGame()
        s.friendship["odile"] = 150
        s.buildings["mill"] = BuildingProgress(restored: true)
        var times: [Date] = []
        var now = t0
        for _ in 0..<80 {
            now = now.addingTimeInterval(12 * 3600)
            let r = engine.advance(&s, to: now)
            for e in r.events { if case .giftLeft("odile") = e.event { times.append(e.at) } }
            for g in s.gifts { _ = try? engine.openGift(g.id, &s, at: now) }
        }
        XCTAssertGreaterThan(times.count, 5)
        for (a, b) in zip(times, times.dropFirst()) { XCTAssertGreaterThanOrEqual(b.timeIntervalSince(a), 16 * 3600 - 1) }
    }

    func testOpeningAGiftGivesItsContents() throws {
        var s = newGame()
        s.friendship["tomas"] = 150
        var now = t0
        while s.gifts.isEmpty { now = now.addingTimeInterval(12 * 3600); engine.advance(&s, to: now) }
        let g = s.gifts[0]
        let coins = s.coins
        let before = g.items.map { s.count($0.item) }
        try engine.openGift(g.id, &s, at: now)
        XCTAssertTrue(s.gifts.isEmpty)
        XCTAssertEqual(s.coins, coins + g.coins)
        for (i, it) in g.items.enumerated() { XCTAssertEqual(s.count(it.item), before[i] + it.qty) }
        XCTAssertNotNil(engine.giftEntry(g.entry))
        XCTAssertThrowsError(try engine.openGift(g.id, &s, at: now))
    }

    func testGiftsDontChangeActionResultsAndChunkingMatches() throws {
        var plain = newGame(), friendly = newGame(), chunked = newGame()
        friendly.friendship["tomas"] = 150; friendly.friendship["marisol"] = 150
        chunked.friendship = friendly.friendship
        for i in [0, 1, 2] {
            var s = [plain, friendly, chunked][i]
            try engine.startGathering("fish_minnow", &s)
            if i == 0 { plain = s } else if i == 1 { friendly = s } else { chunked = s }
        }
        let end = t0.addingTimeInterval(12 * 3600)
        engine.advance(&plain, to: end)
        engine.advance(&friendly, to: end)
        for m in 1...144 { engine.advance(&chunked, to: t0.addingTimeInterval(Double(m) * 300)) }
        // gifts use their own random stream: the fishing is identical with or without them
        XCTAssertEqual(plain.inventory, friendly.inventory)
        XCTAssertEqual(plain.rngCounter, friendly.rngCounter)
        XCTAssertFalse(friendly.gifts.isEmpty)
        // advancing in 5-minute chunks leaves the very same gifts
        XCTAssertEqual(friendly.gifts, chunked.gifts)
        XCTAssertEqual(friendly.giftCounter, chunked.giftCounter)
        XCTAssertEqual(friendly.giftClock, chunked.giftClock, accuracy: 0.001)
    }

    func testGiftStateSurvivesSaveAndOldSavesLoad() throws {
        var s = newGame()
        s.friendship["tomas"] = 150
        _ = play(&s, days: 3, open: false)
        let data = try JSONEncoder().encode(s)
        XCTAssertEqual(try JSONDecoder().decode(GameState.self, from: data), s)
        // a save from before gifts existed
        var json = try JSONSerialization.jsonObject(with: data) as! [String: Any]
        for k in ["gifts", "lastGiftAt", "giftClock", "giftCounter"] { json.removeValue(forKey: k) }
        let old = try JSONDecoder().decode(GameState.self, from: JSONSerialization.data(withJSONObject: json))
        XCTAssertTrue(old.gifts.isEmpty)
        XCTAssertEqual(old.giftClock, 0)
    }
}

final class RestorationPreviewTests: XCTestCase {
    static let content = try! GameContent.bundled()
    var engine: Engine { Engine(content: Self.content) }

    func testFootbridgePreviewNamesTheWoodsItsCraftsWrenAndTheWorkshop() {
        let p = engine.restorationPreview(Self.content.buildingByID["footbridge"]!)
        XCTAssertEqual(p.places.map(\.zone), ["old_woods"])
        XCTAssertEqual(Set(p.places[0].skills), ["foraging", "woodcutting"])
        XCTAssertEqual(p.places[0].activities, 19)
        XCTAssertEqual(p.activities.count, 19)
        XCTAssertEqual(p.villagers, ["wren"])
        XCTAssertEqual(p.nextBuildings, ["workshop"])
        XCTAssertTrue(p.bonuses.isEmpty)
    }

    func testEveryBuildingExplainsSomething() {
        for b in Self.content.buildings {
            let p = engine.restorationPreview(b)
            XCTAssertFalse(p.isEmpty, b.id)
            XCTAssertFalse(p.bonuses.contains { $0.type == "zone" }, b.id)
        }
        // the workshop opens the quarry and every tool recipe
        let w = engine.restorationPreview(Self.content.buildingByID["workshop"]!)
        XCTAssertTrue(w.activities.contains { $0.id == "craft_copper_hoe" })
        XCTAssertTrue(w.activities.contains { $0.zone == "quarry" })
    }
}
