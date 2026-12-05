import XCTest
@testable import MossvaleEngine

final class PlanTests: XCTestCase {
    static let content = try! GameContent.bundled()
    var engine: Engine { Engine(content: Self.content) }
    let t0 = Date(timeIntervalSince1970: 1_800_000_000)

    /// Right after the garden: the footbridge is the next building (pebbles and driftwood from the creek, coins).
    func gardenDone() -> GameState {
        var s = GameState(content: Self.content, farmerName: "Test", now: t0, seed: 3)
        s.buildings["garden_plots"] = BuildingProgress(restored: true)
        return s
    }

    func testTheFarmFollowsTheNextBuildingUntilSomethingIsPinned() {
        var s = gardenDone()
        XCTAssertEqual(engine.followedGoal(s), .building("footbridge"))
        engine.pin(.request("tomas_1"), &s)
        XCTAssertEqual(engine.followedGoal(s), .request("tomas_1"))
    }

    func testBuildingStatusCountsDepositsAndThePantry() throws {
        var s = gardenDone()
        s.buildings["footbridge", default: BuildingProgress()].deposited["creek_pebble"] = 3
        s.inventory["creek_pebble"] = 2
        s.inventory["driftwood"] = 7
        let st = try XCTUnwrap(engine.goalStatus(.building("footbridge"), s))
        let pebbles = try XCTUnwrap(st.needs.first { $0.item == "creek_pebble" })
        XCTAssertEqual(pebbles.have, 5)
        XCTAssertEqual(pebbles.missing, pebbles.need - 5)
        XCTAssertTrue(try XCTUnwrap(st.needs.first { $0.item == "driftwood" }).isMet)
        XCTAssertNotNil(pebbles.producer, "something unlocked makes pebbles (the creek)")
        XCTAssertFalse(st.ready)
        // Every line weighs the same: pebbles 5/8, driftwood 7/7, coins 0/225.
        XCTAssertEqual(st.progress, (5.0 / 8 + 1 + 0) / 3, accuracy: 0.001)
        XCTAssertEqual(engine.firstMissing(.building("footbridge"), s)?.item, "creek_pebble")
    }

    func testAPinnedGoalLetsGoOnceItIsDone() throws {
        var s = gardenDone()
        engine.pin(.building("footbridge"), &s)
        let b = try XCTUnwrap(Self.content.buildingByID["footbridge"])
        for c in b.cost.items { s.inventory[c.item] = c.qty }
        s.coins = b.cost.coins
        XCTAssertTrue(try XCTUnwrap(engine.goalStatus(.building("footbridge"), s)).ready)
        try engine.contribute("footbridge", &s, at: t0)
        XCTAssertTrue(s.isRestored("footbridge"))
        XCTAssertNil(engine.pinnedGoal(s))
        XCTAssertNotEqual(engine.followedGoal(s), .building("footbridge"))
    }

    func testRequestGoals() throws {
        var s = gardenDone()
        engine.pin(.request("tomas_1"), &s)
        var st = try XCTUnwrap(engine.goalStatus(.request("tomas_1"), s))
        XCTAssertFalse(st.ready)
        s.inventory["turnip"] = 10
        st = try XCTUnwrap(engine.goalStatus(.request("tomas_1"), s))
        XCTAssertTrue(st.ready)
        try engine.deliver("tomas_1", &s, at: t0)
        XCTAssertTrue(try XCTUnwrap(engine.goalStatus(.request("tomas_1"), s)).done)
        XCTAssertNil(engine.pinnedGoal(s))
    }

    func testUsesListRequestsBuildingsAndRecipesWithThePinFirst() throws {
        var s = gardenDone()
        s.inventory["turnip"] = 2
        let uses = engine.uses(of: "turnip", s)
        XCTAssertTrue(uses.contains(.request("tomas_1", need: 4, have: 2)), "\(uses)")
        XCTAssertTrue(uses.contains { if case .recipe = $0 { return true }; return false }, "turnips go into soup")
        let drift = engine.uses(of: "driftwood", s)
        XCTAssertTrue(drift.contains { if case .building("footbridge", _, _) = $0 { return true }; return false })
        // Something already fully deposited isn't a use any more.
        s.buildings["footbridge", default: BuildingProgress()].deposited["driftwood"] = 99
        XCTAssertFalse(engine.uses(of: "driftwood", s).contains { if case .building("footbridge", _, _) = $0 { return true }; return false })
    }

    func testRunningWorkTellsWhenTheGoalWillHaveEverything() throws {
        var s = gardenDone()
        let b = try XCTUnwrap(Self.content.buildingByID["footbridge"])
        for c in b.cost.items { s.inventory[c.item] = c.qty }
        XCTAssertEqual(engine.goalItemsReadyAt(.building("footbridge"), s, now: t0), t0, "already there")
        s.inventory["driftwood"] = 0
        XCTAssertNil(engine.goalItemsReadyAt(.building("footbridge"), s, now: t0), "nothing running brings driftwood")
        // An 8-hour creek outing brings driftwood now and then: enough for the bridge.
        try engine.startJob("fish_minnow", length: 28800, structure: "creek", post: 0, &s, at: t0)
        let work = try XCTUnwrap(engine.farmWork(s).first)
        let yields = engine.expectedYields(work, s)
        XCTAssertGreaterThan(yields.first { $0.item == "driftwood" }?.qty ?? 0, 0)
        XCTAssertEqual(engine.goalItemsReadyAt(.building("footbridge"), s, now: t0), work.readyAt)
    }

    func testOldSavesHaveNoPin() throws {
        var s = gardenDone()
        engine.pin(.building("footbridge"), &s)
        let back = try JSONDecoder().decode(GameState.self, from: JSONEncoder().encode(s))
        XCTAssertEqual(back.pinnedGoal, .building("footbridge"))
        var json = try JSONSerialization.jsonObject(with: JSONEncoder().encode(s)) as! [String: Any]
        json.removeValue(forKey: "pinnedGoal")
        XCTAssertNil(try JSONDecoder().decode(GameState.self, from: JSONSerialization.data(withJSONObject: json)).pinnedGoal)
    }

    func testRestorationReactionsPointAtRealBuildingsAndVillagers() throws {
        let m = try XCTUnwrap(Self.content.moments, "moments.json must decode")
        XCTAssertNotNil(m.restorations["footbridge"])
        for (b, r) in m.restorations {
            XCTAssertNotNil(Self.content.buildingByID[b], b)
            XCTAssertNotNil(Self.content.villagerByID[r.villager], r.villager)
            XCTAssertFalse(r.line.resolve("en").isEmpty); XCTAssertFalse(r.line.resolve("es").isEmpty)
        }
    }
}
