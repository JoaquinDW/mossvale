import XCTest
@testable import MossvaleEngine

final class FishingCastTests: XCTestCase {
    static let content = try! GameContent.bundled()
    var engine: Engine { Engine(content: Self.content) }
    let t0 = Date(timeIntervalSince1970: 1_800_000_000)

    func testOnlyFishingStartsWithACast() throws {
        XCTAssertTrue(engine.startsWithCast(try XCTUnwrap(Self.content.activityByID["fish_minnow"])))
        XCTAssertFalse(engine.startsWithCast(try XCTUnwrap(Self.content.activityByID["grow_turnip"])))
        var s = GameState(content: Self.content, farmerName: "T", now: t0, seed: 1)
        XCTAssertThrowsError(try engine.cast("grow_turnip", .perfect, &s, at: t0)) { XCTAssertEqual($0 as? CastError, .notACast) }
        XCTAssertThrowsError(try engine.cast("fish_salmon", .perfect, &s, at: t0)) { XCTAssertEqual($0 as? CastError, .locked) }
    }

    func testBetterCastsLandMoreAndHarderFishAreHarder() throws {
        let s = GameState(content: Self.content, farmerName: "T", now: t0, seed: 1)
        let minnow = try XCTUnwrap(Self.content.activityByID["fish_minnow"])
        let w = engine.castYield(minnow, .weak, s), g = engine.castYield(minnow, .good, s), p = engine.castYield(minnow, .perfect, s)
        XCTAssertLessThan(w, g); XCTAssertLessThan(g, p)
        let lantern = try XCTUnwrap(Self.content.activityByID["fish_lanternfish"])
        let easy = engine.castTarget(minnow), hard = engine.castTarget(lantern)
        XCTAssertLessThan(hard.good, easy.good)
        XCTAssertLessThan(hard.perfect, easy.perfect)
        XCTAssertLessThan(hard.period, easy.period)
        XCTAssertGreaterThan(hard.perfect, 0)
        XCTAssertEqual(engine.castQuality(distance: 0, minnow), .perfect)
        XCTAssertEqual(engine.castQuality(distance: 0.5, minnow), .weak)
    }

    func testCastLandsACatchThenCoolsDown() throws {
        var s = GameState(content: Self.content, farmerName: "T", now: t0, seed: 1)
        let before = s.count("minnow"), rng = s.rngCounter
        let (r, _) = try engine.cast("fish_minnow", .perfect, &s, at: t0)
        XCTAssertEqual(s.count("minnow"), before + r.qty)
        XCTAssertGreaterThan(s.skillXP["fishing"] ?? 0, 0)
        XCTAssertEqual(s.rngCounter, rng)
        XCTAssertEqual(s.perfectCasts, 1)
        XCTAssertNotNil(engine.castReadyAt(s, now: t0.addingTimeInterval(10)))
        XCTAssertThrowsError(try engine.cast("fish_minnow", .good, &s, at: t0.addingTimeInterval(10))) { XCTAssertEqual($0 as? CastError, .cooling) }
        let later = t0.addingTimeInterval(Self.content.fishing!.cooldownSeconds)
        XCTAssertNil(engine.castReadyAt(s, now: later))
        XCTAssertNoThrow(try engine.cast("fish_minnow", .weak, &s, at: later))
    }

    func testCastStartsChosenPostAndCanBeCollectedNormally() throws {
        var s = GameState(content: Self.content, farmerName: "T", now: t0, seed: 1)
        let creek = try XCTUnwrap(engine.structure("creek"))
        s.coins = 10_000
        try engine.buyPost(creek.id, &s)

        let report = try engine.startFishingTrip("fish_minnow", length: 1800, structure: creek.id,
                                                post: 1, quality: .good, &s, at: t0)
        XCTAssertGreaterThan(report?.gained["minnow"] ?? 0, 0)
        XCTAssertNil(engine.posts(creek, s)[0].job)
        let job = engine.posts(creek, s)[1]
        XCTAssertEqual(job.job, "fish_minnow")
        XCTAssertEqual(engine.readyAt(job), t0.addingTimeInterval(1800))
        XCTAssertTrue(s.slots[0].isIdle)
        let before = s.count("minnow")
        let (catchResult, _) = try engine.collectJob(structure: creek.id, post: 1, &s, at: t0.addingTimeInterval(1800))
        XCTAssertEqual(s.count("minnow"), before + catchResult.qty)
    }

    func testFishingStartsWhenBonusIsCoolingOrCastIsSkipped() throws {
        var s = GameState(content: Self.content, farmerName: "T", now: t0, seed: 1)
        let creek = try XCTUnwrap(engine.structure("creek"))
        s.coins = 10_000
        try engine.buyPost(creek.id, &s)
        XCTAssertNil(try engine.startFishingTrip("fish_minnow", length: 300, structure: creek.id,
                                               post: 0, quality: nil, &s, at: t0))
        XCTAssertNil(s.lastCastAt)

        s.lastCastAt = t0
        XCTAssertNil(try engine.startFishingTrip("fish_minnow", length: 300, structure: creek.id,
                                               post: 1, quality: .perfect, &s, at: t0.addingTimeInterval(10)))
        XCTAssertEqual(engine.posts(creek, s).compactMap(\.job), ["fish_minnow", "fish_minnow"])
        XCTAssertEqual(s.count("minnow"), 0)
        XCTAssertEqual(s.lastCastAt, t0)
    }

    func testBusyPostDoesNotPayCastBonus() throws {
        var s = GameState(content: Self.content, farmerName: "T", now: t0, seed: 1)
        try engine.startJob("fish_minnow", length: 300, structure: "creek", post: 0, &s, at: t0)
        XCTAssertThrowsError(try engine.startFishingTrip("fish_minnow", length: 300, structure: "creek",
                                                        post: 0, quality: .perfect, &s, at: t0)) {
            XCTAssertEqual($0 as? StationError, .busy)
        }
        XCTAssertNil(s.lastCastAt)
        XCTAssertEqual(s.count("minnow"), 0)
    }

    func testOldSavesLoadWithoutCasts() throws {
        var s = GameState(content: Self.content, farmerName: "T", now: t0, seed: 1)
        s.lastCastAt = t0
        var json = try JSONSerialization.jsonObject(with: JSONEncoder().encode(s)) as! [String: Any]
        for k in ["lastCastAt", "casts", "perfectCasts"] { json.removeValue(forKey: k) }
        let back = try JSONDecoder().decode(GameState.self, from: JSONSerialization.data(withJSONObject: json))
        XCTAssertNil(back.lastCastAt)
        XCTAssertEqual(back.casts, 0)
    }
}
