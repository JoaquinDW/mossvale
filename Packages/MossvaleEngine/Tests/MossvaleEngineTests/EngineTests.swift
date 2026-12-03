import XCTest
@testable import MossvaleEngine

final class EngineTests: XCTestCase {
    static let content = try! GameContent.bundled()
    var engine: Engine { Engine(content: Self.content) }
    let t0 = Date(timeIntervalSince1970: 1_800_000_000)

    func newGame(seed: UInt64 = 42) -> GameState { GameState(content: Self.content, farmerName: "Test", now: t0, seed: seed) }

    // MARK: Content

    func testContentVolumeMatchesMVPScope() {
        let c = Self.content
        XCTAssertGreaterThanOrEqual(c.items.count, 120)
        XCTAssertGreaterThanOrEqual(c.activities.filter { $0.kind == .craft }.count, 30)
        XCTAssertEqual(c.skills.count, 8)
        XCTAssertEqual(c.zones.count, 6)
        XCTAssertEqual(c.buildings.count, 12)
        XCTAssertEqual(c.villagers.count, 6)
        XCTAssertEqual(c.requests.count, 40)
        XCTAssertEqual(c.xpTable.maxLevel, 99)
        // every building and zone appears on the valley board exactly once
        let cells = c.board.cells.map(\.kind)
        for b in c.buildings { XCTAssertEqual(cells.filter { $0 == .building(b.id) }.count, 1, b.id) }
        for z in c.zones { XCTAssertEqual(cells.filter { $0 == .zone(z.id) }.count, 1, z.id) }
    }

    func testEveryTextIsBilingual() throws {
        let dir = Bundle.module.url(forResource: "Content", withExtension: nil)
            ?? Bundle(for: Self.self).url(forResource: "Content", withExtension: nil)
        _ = dir
        var missing: [String] = []
        func check(_ t: LocalizedText?, _ ctx: String) {
            guard let t else { return }
            for l in ["en", "es"] where (t.values[l] ?? "").isEmpty { missing.append("\(ctx) [\(l)]") }
        }
        let c = Self.content
        c.items.forEach { check($0.name, $0.id) }
        c.activities.forEach { check($0.name, $0.id) }
        c.skills.forEach { check($0.name, $0.id) }
        c.zones.forEach { check($0.name, $0.id); check($0.description, $0.id) }
        c.buildings.forEach { check($0.name, $0.id); check($0.story, $0.id); $0.unlocks.forEach { check($0.text, "unlock") } }
        c.villagers.forEach { check($0.role, $0.id); check($0.personality, $0.id); $0.friendship.forEach { check($0.line, "friendship") } }
        c.requests.forEach { check($0.line, $0.id) }
        c.collections.forEach { check($0.name, $0.id) }
        XCTAssertEqual(missing, [])
    }

    func testVillagerLinesAreShort() {
        for r in Self.content.requests {
            for (_, line) in r.line.values {
                let sentences = line.split(whereSeparator: { ".!?".contains($0) }).filter { !$0.trimmingCharacters(in: .whitespaces).isEmpty }
                XCTAssertLessThanOrEqual(sentences.count, 2, "\(r.id): \(line)")
            }
        }
    }

    func testEveryNeededItemCanBeProduced() {
        let c = Self.content
        var needed = Set<String>()
        c.requests.forEach { $0.items.forEach { needed.insert($0.item) } }
        c.buildings.forEach { $0.cost.items.forEach { needed.insert($0.item) } }
        c.activities.forEach { $0.inputs.forEach { needed.insert($0.item) } }
        for i in needed { XCTAssertNotNil(c.producers[i], "nothing produces \(i)") }
    }

    func testBoardStartsSmallAndGrowsConnected() {
        let c = Self.content
        var s = newGame()
        let start = Set(engine.revealedCells(s).map(\.cell))
        XCTAssertEqual(start, ["zone:farmhouse_kitchen", "zone:garden_plots", "zone:mill_creek", "building:garden_plots", "tile:meadow"])
        var previous = start.count
        for b in c.buildings {
            let shown = engine.revealedCells(s)
            let pos = Set(shown.map { "\($0.row),\($0.col)" })
            XCTAssertEqual(pos.count, shown.count, "two tiles on one spot")
            for cell in shown where shown.count > 1 {
                let touching = BoardDef.neighbors(row: cell.row, col: cell.col).contains { pos.contains("\($0.0),\($0.1)") }
                XCTAssertTrue(touching, "\(cell.cell) floats alone after \(b.order - 1) restorations")
            }
            s.buildings[b.id] = BuildingProgress(restored: true)
            let now = engine.revealedCells(s).count
            if b.id != c.buildings.last?.id { XCTAssertGreaterThan(now, previous, "restoring \(b.id) should reveal something") }
            previous = now
        }
        XCTAssertEqual(previous, c.board.cells.count, "everything visible at the end")
    }

    func testXPTable() {
        let t = Self.content.xpTable
        XCTAssertEqual(t.level(forXP: 0), 1)
        XCTAssertEqual(t.level(forXP: t.xp(forLevel: 2) - 1), 1)
        XCTAssertEqual(t.level(forXP: t.xp(forLevel: 2)), 2)
        XCTAssertEqual(t.level(forXP: Int.max / 2), 99)
        XCTAssertEqual(t.progress(xp: t.xp(forLevel: 10)), 0, accuracy: 1e-9)
    }

    // MARK: Simulation

    func testFirstActionRunsAndGivesMinnows() throws {
        var s = newGame()
        try engine.startGathering("fish_minnow", &s)
        let r = engine.advance(&s, to: t0.addingTimeInterval(600))
        XCTAssertGreaterThanOrEqual(s.count("minnow"), 15)
        XCTAssertEqual(r.gained["minnow"], s.count("minnow"))
        XCTAssertGreaterThanOrEqual(engine.level("fishing", s), 2, "the first minutes should give a level-up")
    }

    /// Crops grow only in beds and dishes cook only on stoves; a save from before that simply stops.
    func testFarmerNeverGrowsOrCooks() throws {
        var s = newGame()
        s.inventory["turnip"] = 20
        XCTAssertThrowsError(try engine.startGathering("grow_turnip", &s)) { XCTAssertEqual($0 as? CommandError, .wrongKind) }
        XCTAssertThrowsError(try engine.enqueue("cook_turnip_soup", count: 1, &s)) { XCTAssertEqual($0 as? CommandError, .wrongKind) }
        XCTAssertNil(engine.refillActivity(for: "turnip", s))
        s.slots[0].fallback = "grow_turnip"
        s.slots[0].queue = [TaskEntry(activity: "cook_turnip_soup", remaining: 3)]
        engine.advance(&s, to: t0.addingTimeInterval(600))
        XCTAssertTrue(s.slots[0].isIdle)
        XCTAssertEqual(s.count("turnip"), 20)
        XCTAssertEqual(s.count("turnip_soup"), 0)
        XCTAssertEqual(GameState(content: Self.content, farmerName: "N", now: t0, seed: 1).count("turnip"), 3, "a new farm starts with seeds")
    }

    func testDeterministic() throws {
        var a = newGame(seed: 7), b = newGame(seed: 7)
        try engine.startGathering("fish_minnow", &a)
        try engine.startGathering("fish_minnow", &b)
        engine.advance(&a, to: t0.addingTimeInterval(5 * 3600))
        engine.advance(&b, to: t0.addingTimeInterval(5 * 3600))
        XCTAssertEqual(a, b)
    }

    func testChunkedAdvanceMatchesSingleAdvance() throws {
        var a = newGame(), b = newGame()
        try engine.startGathering("fish_minnow", &a)
        try engine.startGathering("fish_minnow", &b)
        engine.advance(&a, to: t0.addingTimeInterval(3600))
        for i in 1...60 { engine.advance(&b, to: t0.addingTimeInterval(Double(i) * 60)) }
        XCTAssertEqual(a.inventory, b.inventory)
        XCTAssertEqual(a.skillXP, b.skillXP)
        XCTAssertEqual(a.rngCounter, b.rngCounter)
    }

    func testDifferentSeedsDifferInRareDrops() throws {
        var a = newGame(seed: 1), b = newGame(seed: 2)
        try engine.startGathering("fish_minnow", &a)
        try engine.startGathering("fish_minnow", &b)
        engine.advance(&a, to: t0.addingTimeInterval(4 * 3600))
        engine.advance(&b, to: t0.addingTimeInterval(4 * 3600))
        XCTAssertNotEqual(a.count("creek_pebble"), b.count("creek_pebble"))
    }

    func testOfflineCap() throws {
        var s = newGame()
        try engine.startGathering("fish_minnow", &s)
        let r = engine.advance(&s, to: t0.addingTimeInterval(48 * 3600))
        XCTAssertEqual(r.simulatedSeconds, 12 * 3600, accuracy: 0.001)
        XCTAssertEqual(r.cappedSeconds, 36 * 3600, accuracy: 0.001)

        var p = newGame()
        engine.setPro(true, &p)
        try engine.startGathering("fish_minnow", &p)
        let rp = engine.advance(&p, to: t0.addingTimeInterval(48 * 3600))
        XCTAssertEqual(rp.simulatedSeconds, 24 * 3600, accuracy: 0.001)
    }

    func testClockGoingBackwardsGrantsNothingAndCreatesDebt() throws {
        var s = newGame()
        try engine.startGathering("fish_minnow", &s)
        engine.advance(&s, to: t0.addingTimeInterval(3600))
        let turnips = s.count("minnow")
        // Player sets the clock back 6 hours…
        let back = engine.advance(&s, to: t0.addingTimeInterval(3600 - 6 * 3600))
        XCTAssertTrue(back.clockWentBackward)
        XCTAssertEqual(s.count("minnow"), turnips)
        XCTAssertEqual(s.timeDebt, 6 * 3600, accuracy: 0.001)
        // …then forward again to the real time: nothing is credited twice.
        let fwd = engine.advance(&s, to: t0.addingTimeInterval(3600))
        XCTAssertEqual(fwd.simulatedSeconds, 0, accuracy: 0.001)
        XCTAssertEqual(s.count("minnow"), turnips)
        // Real time passing afterwards works normally.
        let later = engine.advance(&s, to: t0.addingTimeInterval(2 * 3600))
        XCTAssertEqual(later.simulatedSeconds, 3600, accuracy: 0.001)
    }

    func testSmallBackwardJitterIsIgnored() throws {
        var s = newGame()
        try engine.startGathering("fish_minnow", &s)
        engine.advance(&s, to: t0.addingTimeInterval(600))
        let r = engine.advance(&s, to: t0.addingTimeInterval(590))
        XCTAssertFalse(r.clockWentBackward)
        XCTAssertEqual(s.timeDebt, 0)
    }

    func testCraftQueueRunsThenFallsBackToGathering() throws {
        var s = newGame()
        try engine.startGathering("fish_minnow", &s)
        engine.advance(&s, to: t0.addingTimeInterval(120))
        s.inventory["pine_log"] = 6
        try engine.enqueue("craft_pine_planks", count: 3, &s)
        let r = engine.advance(&s, to: t0.addingTimeInterval(240))
        XCTAssertEqual(s.count("pine_planks"), 3)
        XCTAssertTrue(r.events.contains { $0.event == .queueItemFinished(activity: "craft_pine_planks") })
        XCTAssertTrue(s.slots[0].queue.isEmpty)
        XCTAssertEqual(s.slots[0].currentActivity, "fish_minnow")
    }

    func testUntilOutOfIngredients() throws {
        var s = newGame()
        s.inventory["pine_log"] = 7
        try engine.startGathering("fish_minnow", &s)
        try engine.enqueue("craft_pine_planks", count: nil, &s)
        let r = engine.advance(&s, to: t0.addingTimeInterval(600))
        XCTAssertEqual(s.count("pine_planks"), 3)
        XCTAssertEqual(s.count("pine_log"), 1)
        XCTAssertTrue(r.events.contains { if case .ranOut = $0.event { return true }; return false })
        XCTAssertEqual(s.slots[0].currentActivity, "fish_minnow")
    }

    func testLockedActivitiesCannotStart() {
        var s = newGame()
        XCTAssertThrowsError(try engine.startGathering("fish_trout", &s)) { e in
            XCTAssertEqual(e as? CommandError, .locked(.level(skill: "fishing", level: 10)))
        }
        XCTAssertThrowsError(try engine.startGathering("chop_pine_log", &s)) { e in
            XCTAssertEqual(e as? CommandError, .locked(.zone(zone: "old_woods", building: "footbridge")))
        }
    }

    func testRequestDelivery() throws {
        var s = newGame()
        let active = engine.activeRequests(s).map(\.id)
        XCTAssertEqual(Set(active), ["tomas_1", "marisol_1"])
        s.inventory["turnip"] = 5
        let r = try engine.deliver("tomas_1", &s, at: t0)
        // request coins, plus any Valley level reward the renown from this delivery unlocked
        let valleyCoins = Self.content.valley!.rewards.filter { $0.level <= engine.valleyLevel(s) && $0.reward?.type == "coins" }.compactMap { $0.reward?.amount }.reduce(0, +)
        XCTAssertEqual(s.coins, Self.content.requestByID["tomas_1"]!.rewards.coins + valleyCoins)
        XCTAssertGreaterThan(s.renown, 0)
        XCTAssertEqual(s.count("turnip"), 0)
        XCTAssertTrue(r.events.contains { $0.event == .requestCompleted("tomas_1") })
        XCTAssertEqual(engine.friendshipLevel("tomas", s), 1)
        XCTAssertEqual(engine.activeRequests(s).first { $0.villager == "tomas" }?.id, "tomas_2")
    }

    func testBuildingContributionAndRestoreUnlocksZone() throws {
        var s = newGame()
        let garden = Self.content.buildingByID["garden_plots"]!
        let turnips = garden.cost.items.first { $0.item == "turnip" }!.qty
        s.inventory["turnip"] = turnips / 2
        try engine.contribute("garden_plots", &s, at: t0)
        XCTAssertFalse(s.isRestored("garden_plots"))
        XCTAssertEqual(s.buildings["garden_plots"]?.deposited["turnip"], turnips / 2)
        XCTAssertGreaterThan(engine.depositStage(garden, s), 0)
        s.inventory["turnip"] = turnips; s.coins = 100
        try engine.contribute("garden_plots", &s, at: t0)
        XCTAssertTrue(s.isRestored("garden_plots"))
        XCTAssertEqual(s.count("turnip"), turnips - (turnips - turnips / 2))
        let valleyCoins = Self.content.valley!.rewards.filter { $0.level <= engine.valleyLevel(s) && $0.reward?.type == "coins" }.compactMap { $0.reward?.amount }.reduce(0, +)
        XCTAssertEqual(s.coins, 100 - garden.cost.coins + valleyCoins)
        XCTAssertEqual(engine.buildingLevel("garden_plots", s), 1)
        // Footbridge opens Old Woods
        let bridge = Self.content.buildingByID["footbridge"]!
        for c in bridge.cost.items { s.inventory[c.item] = c.qty }
        s.coins = bridge.cost.coins
        let r = try engine.contribute("footbridge", &s, at: t0)
        XCTAssertTrue(r.events.contains { $0.event == .buildingRestored("footbridge") })
        XCTAssertTrue(r.events.contains { $0.event == .activityUnlocked("chop_pine_log") })
        XCTAssertNoThrow(try engine.startGathering("chop_pine_log", &s))
    }

    func testBuildingUpgradeAddsBonusAndRenown() throws {
        var s = newGame()
        s.buildings["garden_plots"] = BuildingProgress(restored: true)
        let garden = Self.content.buildingByID["garden_plots"]!
        let a = Self.content.activityByID["grow_turnip"]!
        let before = engine.actionDuration(a, s)
        let up = engine.nextUpgrade(garden, s)!
        XCTAssertEqual(up.level, 2)
        XCTAssertFalse(engine.canUpgrade(garden, s))
        for c in up.cost.items { s.inventory[c.item] = c.qty }
        s.coins = up.cost.coins
        let r = try engine.upgrade("garden_plots", &s, at: t0)
        XCTAssertTrue(r.events.contains { $0.event == .buildingUpgraded(building: "garden_plots", level: 2) })
        XCTAssertEqual(engine.buildingLevel("garden_plots", s), 2)
        XCTAssertLessThan(engine.actionDuration(a, s), before)
        XCTAssertGreaterThan(s.renown, 0)
        XCTAssertEqual(engine.maxBuildingLevel(garden), 5)
    }

    func testValleyLevelsAndRates() {
        var s = newGame()
        XCTAssertEqual(engine.valleyLevel(s), 1)
        s.renown = Self.content.valley!.thresholds[4]
        XCTAssertEqual(engine.valleyLevel(s), 5)
        XCTAssertEqual(engine.requestSlots(s), Self.content.balance.baseRequestSlots + 1, "level 5 adds a request slot")
        let a = Self.content.activityByID["fish_minnow"]!
        XCTAssertEqual(engine.itemsPerHour(a, s), 3600 / engine.actionDuration(a, s), accuracy: 0.001)
    }

    func testBetterToolsAndMasterySpeedUpGathering() {
        var s = newGame()
        let a = Self.content.activityByID["fish_minnow"]!
        let base = engine.actionDuration(a, s)
        s.inventory["copper_rod"] = 1
        let copper = engine.actionDuration(a, s)
        XCTAssertLessThan(copper, base)
        s.actionCounts["fish_minnow"] = 1000
        XCTAssertLessThan(engine.actionDuration(a, s), copper)
        XCTAssertGreaterThan(engine.masteryLevel("fish_minnow", s), 5)
    }

    func testCollectionPageCompletionGrantsBonus() {
        var s = newGame()
        let a = Self.content.activityByID["grow_turnip"]!
        let before = engine.actionDuration(a, s)
        var r = ProgressReport(from: t0, to: t0)
        for i in Self.content.collectionItems["crops"]! { engine.gain(&s, item: i.id, qty: 1, at: t0, report: &r) }
        XCTAssertTrue(s.completedPages.contains("crops"))
        XCTAssertLessThan(engine.actionDuration(a, s), before)
    }

    func testProHelperRunsSecondActivity() throws {
        var s = newGame()
        engine.setPro(true, &s)
        s.buildings["garden_plots"] = BuildingProgress(restored: true)
        s.buildings["footbridge"] = BuildingProgress(restored: true)
        try engine.startGathering("fish_minnow", slot: 0, &s)
        try engine.startGathering("forage_wild_mint", slot: 1, &s)
        engine.advance(&s, to: t0.addingTimeInterval(600))
        XCTAssertGreaterThan(s.count("minnow"), 12)
        XCTAssertGreaterThan(s.count("wild_mint"), 12)
    }

    func testSaveRoundTrip() throws {
        var s = newGame()
        try engine.startGathering("fish_minnow", &s)
        engine.advance(&s, to: t0.addingTimeInterval(1234))
        let data = try JSONEncoder().encode(s)
        let back = try JSONDecoder().decode(GameState.self, from: data)
        XCTAssertEqual(s, back)
    }

    func testOldSaveWithMissingFieldsStillLoads() throws {
        let json = #"{"createdAt": 0, "lastSimulatedAt": 0, "seed": 9, "farmerName": "Old", "inventory": {"turnip": 3}}"#
        let s = try JSONDecoder().decode(GameState.self, from: Data(json.utf8))
        XCTAssertEqual(s.count("turnip"), 3)
        XCTAssertEqual(s.slots.count, 1)
        XCTAssertTrue(s.lifetime.isEmpty)
    }

    func testSummaryAndSuggestion() throws {
        var s = newGame()
        try engine.startGathering("fish_minnow", &s)
        let before = engine.levelSnapshot(s)
        let r = engine.advance(&s, to: t0.addingTimeInterval(3 * 3600))
        let sum = engine.summary(of: r, levelsBefore: before, s)
        XCTAssertTrue(sum.hasContent)
        XCTAssertEqual(sum.gained.first(where: { $0.item == "minnow" })?.qty, r.gained["minnow"])
        XCTAssertFalse(sum.levels.isEmpty)
        XCTAssertEqual(sum.suggestion, .deliver(request: "marisol_1"), "three hours of fishing fills Marisol's request")
        XCTAssertEqual(engine.suggestion(newGame()), .grow(item: "turnip", missing: 9, activity: "grow_turnip"), "Garden Plots need 12 turnips; the farm starts with 3")
        XCTAssertNotNil(sum.nextUnlock)
    }

    func testProjectionPredictsQueueEnd() throws {
        var s = newGame()
        try engine.startGathering("fish_minnow", &s)
        s.inventory["pine_log"] = 20
        try engine.enqueue("craft_pine_planks", count: 5, &s)
        let p = engine.project(s)
        XCTAssertNotNil(p.queueDoneAt)
        XCTAssertLessThan(p.queueDoneAt!.timeIntervalSince(t0), 200)
        XCTAssertEqual(p.offlineCapAt, t0.addingTimeInterval(12 * 3600))
    }
}
