import XCTest
@testable import MossvaleEngine

final class TalentTests: XCTestCase {
    static let content = try! GameContent.bundled()
    var engine: Engine { Engine(content: Self.content) }
    let t0 = Date(timeIntervalSince1970: 1_800_000_000)
    func newGame() -> GameState { GameState(content: Self.content, farmerName: "Test", now: t0, seed: 7) }
    func setLevel(_ skill: String, _ lvl: Int, _ s: inout GameState) { s.skillXP[skill] = Self.content.xpTable.xp(forLevel: lvl) }

    func testEveryBranchHasAllTiersAKeystoneAndBilingualNames() {
        let t = Self.content.talents!
        XCTAssertEqual(t.branches.count, 5)
        for b in t.branches {
            for tier in t.tiers.indices { XCTAssertTrue(b.nodes.contains { $0.tier == tier }, "\(b.id) tier \(tier)") }
            XCTAssertEqual(b.nodes.filter(\.isKeystone).count, 1, b.id)
            for n in b.nodes { for l in ["en", "es"] { XCTAssertFalse((n.name.values[l] ?? "").isEmpty, n.id) } }
        }
    }

    func testPointsComeFromValleyLevelsAndEveryTenSkillLevels() {
        var s = newGame()
        XCTAssertEqual(engine.talentPointsEarned(s), 0)
        setLevel("fishing", 23, &s)    // 2 points
        setLevel("farming", 10, &s)    // 1 point
        XCTAssertEqual(engine.talentPointsEarned(s), 3 + engine.valleyLevel(s) - 1)
        s.renown = Self.content.valley!.thresholds[4]   // valley level 5 → +4
        XCTAssertEqual(engine.talentPointsEarned(s), 3 + 4)
    }

    func testLearningSpendsPointsRespectsRanksAndTiersAndSpeedsUpTheSkill() throws {
        var s = newGame()
        XCTAssertThrowsError(try engine.learnTalent("green_hands", &s))     // no points
        setLevel("farming", 60, &s); setLevel("fishing", 60, &s)          // 12 points
        let turnip = Self.content.activityByID["grow_turnip"]!
        let before = engine.actionDuration(turnip, s)
        XCTAssertThrowsError(try engine.learnTalent("double_furrow", &s))  // tier 2 needs 4 points in Harvest
        for _ in 0..<5 { try engine.learnTalent("green_hands", &s) }
        XCTAssertThrowsError(try engine.learnTalent("green_hands", &s))    // max rank
        XCTAssertEqual(engine.actionDuration(turnip, s), before / 1.10, accuracy: 0.0001)
        try engine.learnTalent("double_furrow", &s)                        // tier 2 open now
        XCTAssertEqual(engine.talentPointsSpent(s), 6)
        XCTAssertEqual(engine.talentPointsAvailable(s), 6)
        // the stats sheet shows where it comes from
        let st = engine.skillStats("farming", s)
        XCTAssertTrue(st.speed.contains { if case .talent("green_hands") = $0.kind { return abs($0.value - 0.10) < 1e-9 }; return false })
        XCTAssertEqual(st.total(st.double), 0.01, accuracy: 1e-9)
    }

    func testRespecGivesPointsBackForCoins() throws {
        var s = newGame()
        setLevel("fishing", 50, &s)
        for _ in 0..<3 { try engine.learnTalent("steady_line", &s) }
        let cost = engine.respecCost(s)
        XCTAssertEqual(cost, 3 * Self.content.talents!.respecCoinsPerPoint)
        XCTAssertThrowsError(try engine.respecTalents(&s))   // no coins
        s.coins = cost
        try engine.respecTalents(&s)
        XCTAssertEqual(s.coins, 0)
        XCTAssertTrue(s.talents.isEmpty)
        XCTAssertEqual(engine.talentPointsAvailable(s), 5)
    }

    func testHomeAndEarthKeystonesTouchOtherSystems() throws {
        var s = newGame()
        s.talents = ["long_nap": 1, "big_pantry": 2, "open_door": 5, "treasure_nose": 5]
        XCTAssertEqual(engine.offlineCap(s), (Self.content.balance.offlineCapHours + 2) * 3600, accuracy: 0.001)
        XCTAssertEqual(engine.gearBagSize(s), Self.content.gear!.bagSize + 10)
        s.friendship["tomas"] = 150
        XCTAssertEqual(engine.giftChancePerHour("tomas", s), Self.content.gifts!.chancePerHour[5] * 1.5, accuracy: 1e-9)
        XCTAssertEqual(engine.talentValue("gearDrop", s), 0.5, accuracy: 1e-9)
    }

    func testTalentsSurviveSaveAndOldSavesLoad() throws {
        var s = newGame()
        s.talents = ["steady_line": 2]
        let data = try JSONEncoder().encode(s)
        XCTAssertEqual(try JSONDecoder().decode(GameState.self, from: data).talents, ["steady_line": 2])
        var json = try JSONSerialization.jsonObject(with: data) as! [String: Any]
        json.removeValue(forKey: "talents")
        XCTAssertTrue(try JSONDecoder().decode(GameState.self, from: JSONSerialization.data(withJSONObject: json)).talents.isEmpty)
    }
}
