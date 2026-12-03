import XCTest
@testable import MossvaleEngine

final class StationTests: XCTestCase {
    static let content = try! GameContent.bundled()
    var engine: Engine { Engine(content: Self.content) }
    let t0 = Date(timeIntervalSince1970: 1_800_000_000)

    func newGame(seed: UInt64 = 7) -> GameState {
        GameState(content: Self.content, farmerName: "Test", now: t0, seed: seed)
    }

    func testEveryJobIsAnActivityOfTheRightCraftAndAppearsOnce() throws {
        let st = try XCTUnwrap(Self.content.stations)
        var seen = Set<String>()
        for s in st.structures {
            XCTAssertTrue(st.families.contains { $0.id == s.family }, s.id)
            for j in s.jobs {
                let a = try XCTUnwrap(Self.content.activityByID[j], j)
                XCTAssertTrue(a.isWorkerActivity, "\(j) is grown or cooked elsewhere")
                XCTAssertFalse(seen.contains(j), "\(j) is in two structures")
                seen.insert(j)
            }
        }
        // Everything the farmer used to do now has a home.
        for a in Self.content.activities where a.isWorkerActivity { XCTAssertTrue(seen.contains(a.id), a.id) }
        XCTAssertEqual(st.lengths.count, st.efficiency.count)
    }

    func testAJobYieldsTheFarmersWorkAndMoreWhenFresh() throws {
        var s = newGame()
        let creek = try XCTUnwrap(engine.structure("creek"))
        XCTAssertTrue(engine.isOwned(creek, s), "the creek is there from the start")
        let a = try XCTUnwrap(Self.content.activityByID["fish_minnow"])
        try engine.startJob("fish_minnow", length: 300, structure: "creek", post: 0, &s, at: t0)
        guard case .working = engine.phase(engine.posts(creek, s)[0], at: t0.addingTimeInterval(100)) else { return XCTFail() }
        XCTAssertThrowsError(try engine.collectJob(structure: "creek", post: 0, &s, at: t0.addingTimeInterval(100)))
        let n = engine.jobActions(a, length: 300, s)
        let pace = Self.content.stations?.families.first { $0.id == "outings" }?.pace ?? 1
        XCTAssertEqual(n, max(1, Int(300 * pace / engine.actionDuration(a, s))))
        let (res, _) = try engine.collectJob(structure: "creek", post: 0, &s, at: t0.addingTimeInterval(301))
        XCTAssertTrue(res.fresh)
        XCTAssertGreaterThanOrEqual(res.qty, Int((Double(n) * 1.25).rounded()))
        XCTAssertEqual(s.count("minnow"), res.qty)
        XCTAssertEqual(s.actionCounts["fish_minnow"], n)
        XCTAssertGreaterThan(s.skillXP["fishing"] ?? 0, 0)
        XCTAssertEqual(engine.phase(engine.posts(creek, s)[0], at: t0.addingTimeInterval(302)), .empty)
    }

    func testLongJobsGiveMoreButALittleLessPerMinute() throws {
        let s = newGame()
        let a = try XCTUnwrap(Self.content.activityByID["mine_stone"])
        let short = engine.jobActions(a, length: 7200, s), long = engine.jobActions(a, length: 28800, s)
        XCTAssertGreaterThan(long, short * 3)
        XCTAssertLessThan(Double(long) / 28800, Double(short) / 7200)
    }

    func testCraftingTakesItsMaterialsWhenItStarts() throws {
        var s = newGame()
        let a = try XCTUnwrap(Self.content.activityByID["craft_pine_planks"])
        let need = engine.jobInputs(a, length: 300, s)
        XCTAssertThrowsError(try engine.startJob("craft_pine_planks", length: 300, structure: "carpentry", post: 0, &s, at: t0)) {
            XCTAssertEqual($0 as? StationError, .missingMaterials)
        }
        for i in need { s.inventory[i.item] = i.qty }
        try engine.startJob("craft_pine_planks", length: 300, structure: "carpentry", post: 0, &s, at: t0)
        for i in need { XCTAssertEqual(s.count(i.item), 0) }
        XCTAssertThrowsError(try engine.startJob("craft_oak_planks", length: 300, structure: "carpentry", post: 0, &s, at: t0)) {
            XCTAssertEqual($0 as? StationError, .busy)
        }
    }

    func testToolsAreMadeOneAtATime() throws {
        var s = newGame()
        s.buildings["workshop"] = BuildingProgress(restored: true)
        s.skillXP["crafting"] = Self.content.xpTable.xp(forLevel: 10)
        s.coins = 1000
        try engine.buyStructure("toolbench", &s)
        let a = try XCTUnwrap(Self.content.activityByID["craft_copper_hoe"])
        XCTAssertEqual(engine.jobActions(a, length: 28800, s), 1)
        for i in a.inputs { s.inventory[i.item] = i.qty }
        try engine.startJob("craft_copper_hoe", length: 28800, structure: "toolbench", post: 0, &s, at: t0)
        XCTAssertEqual(engine.readyAt(s.posts["toolbench"]![0]), t0.addingTimeInterval(engine.actionDuration(a, s)))
    }

    func testStructuresUnlockWithLevelsAndCoinsThenGrowWithPosts() throws {
        var s = newGame()
        let loom = try XCTUnwrap(engine.structure("loom"))
        XCTAssertFalse(engine.isOwned(loom, s))
        XCTAssertNotNil(engine.structureLock(loom, s))
        s.coins = 5000
        XCTAssertThrowsError(try engine.buyStructure("loom", &s)) { XCTAssertEqual($0 as? StationError, .locked) }
        s.skillXP["crafting"] = Self.content.xpTable.xp(forLevel: 4)
        try engine.buyStructure("loom", &s)
        XCTAssertEqual(s.coins, 5000 - loom.price)
        XCTAssertEqual(engine.posts(loom, s).count, 1)
        let price = try XCTUnwrap(engine.nextPostPrice(loom, s))
        try engine.buyPost("loom", &s)
        XCTAssertEqual(engine.posts(loom, s).count, 2)
        XCTAssertEqual(s.coins, 5000 - loom.price - price)
        try engine.upgradePost("loom", post: 1, &s)
        XCTAssertEqual(engine.posts(loom, s)[1].level, 2)
    }

    func testOldSavesLoadWithNoPosts() throws {
        var s = newGame()
        s.posts = [:]
        var json = try JSONSerialization.jsonObject(with: JSONEncoder().encode(s)) as! [String: Any]
        json.removeValue(forKey: "posts")
        let back = try JSONDecoder().decode(GameState.self, from: JSONSerialization.data(withJSONObject: json))
        XCTAssertTrue(back.posts.isEmpty)
    }
}
