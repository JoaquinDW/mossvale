import XCTest
@testable import MossvaleEngine

final class FarmWorkTests: XCTestCase {
    func testNextRequestReflectsWhatThePlayerJustCollected() throws {
        let content = try GameContent.bundled()
        let engine = Engine(content: content)
        let start = Date(timeIntervalSince1970: 1_800_000_000)
        var state = GameState(content: content, farmerName: "Test", now: start, seed: 9)
        state.completedRequests.insert("tomas_1")
        state.inventory["minnow"] = 8
        state.inventory["turnip"] = 8
        try engine.startPot("cook_turnip_soup", stove: 0, &state, at: start)
        XCTAssertEqual(engine.suggestion(state), .deliver(request: "marisol_1"))

        let receipt = try engine.collectReadyFarmWork(&state, at: start.addingTimeInterval(60))
        XCTAssertEqual(engine.newlyDeliverableRequest(state, afterCollecting: receipt.gained)?.id, "tomas_2")
    }

    func testMixedFarmWorkFinishesWhileAwayAndCanOnlyBeCollectedOnce() throws {
        let content = try GameContent.bundled()
        let engine = Engine(content: content)
        let start = Date(timeIntervalSince1970: 1_800_000_000)
        let now = start.addingTimeInterval(300)
        var state = GameState(content: content, farmerName: "Test", now: start, seed: 9)
        state.inventory["turnip"] = 20
        state.coins = 10_000
        try engine.buyPost("creek", &state)
        try engine.plant("grow_turnip", bed: 0, &state, at: start)
        try engine.startPot("cook_turnip_soup", stove: 0, &state, at: start)
        try engine.startJob("fish_minnow", length: 300, structure: "creek", post: 0, &state, at: start)
        try engine.startJob("fish_minnow", length: 1800, structure: "creek", post: 1, &state, at: start)
        let inventoryBefore = state.inventory

        let progress = engine.advance(&state, to: now)
        XCTAssertEqual(progress.actions, 0, "Station production doesn't use worker actions")
        XCTAssertEqual(state.inventory, inventoryBefore)
        let work = engine.farmWork(state)
        XCTAssertEqual(work.filter { $0.readyAt <= now }.map(\.source), [.bed(0), .stove(0), .post(structure: "creek", index: 0)])
        XCTAssertEqual(work.filter { $0.readyAt > now }.map(\.source), [.post(structure: "creek", index: 1)])

        let receipt = try engine.collectReadyFarmWork(&state, at: now)
        for item in ["turnip", "turnip_soup", "minnow"] {
            let gained = try XCTUnwrap(receipt.gained[item])
            XCTAssertGreaterThan(gained, 0)
            XCTAssertEqual(state.count(item), inventoryBefore[item, default: 0] + gained)
        }
        XCTAssertEqual(engine.farmWork(state).map(\.source), [.post(structure: "creek", index: 1)])
        XCTAssertTrue(try engine.collectReadyFarmWork(&state, at: now).gained.isEmpty)
    }
}
