import XCTest
@testable import MossvaleEngine

final class SaveVaultTests: XCTestCase {
    static let content = try! GameContent.bundled()
    var engine: Engine { Engine(content: Self.content) }
    let t0 = Date(timeIntervalSince1970: 1_800_000_000)
    var dir: URL!

    override func setUpWithError() throws {
        dir = FileManager.default.temporaryDirectory.appendingPathComponent("vault-\(UUID().uuidString)", isDirectory: true)
    }
    override func tearDownWithError() throws { try? FileManager.default.removeItem(at: dir) }

    func game(actions: Int, savedAt: Date? = nil) -> GameState {
        var s = GameState(content: Self.content, farmerName: "Test", now: t0, seed: 7)
        s.totalActions = actions
        s.savedAt = savedAt
        return s
    }
    func data(_ s: GameState) throws -> Data { try JSONEncoder().encode(s) }

    func testBackupsAreSpacedOutAndCapped() throws {
        let vault = SaveVault(directory: dir, keep: 3, backupEvery: 600)
        for i in 0..<20 { try vault.write(data(game(actions: i)), at: t0.addingTimeInterval(Double(i) * 120)) }
        // 20 writes two minutes apart (0…38 min): a backup every ten minutes (0, 10, 20, 30), only the newest three kept.
        let b = vault.backups()
        XCTAssertEqual(b.count, 3)
        XCTAssertEqual(b.map(\.date), [t0.addingTimeInterval(1800), t0.addingTimeInterval(1200), t0.addingTimeInterval(600)])
        let copies = vault.copies()
        XCTAssertEqual(copies.first?.source, .file)
        XCTAssertEqual(try JSONDecoder().decode(GameState.self, from: copies[0].data).totalActions, 19)
    }

    func testPicksTheCopyWithTheMostProgress() throws {
        let (load, bad) = SaveVault.choose([
            (try data(game(actions: 5)), .database),
            (try data(game(actions: 9)), .file),
            (try data(game(actions: 7)), .backup(t0)),
        ])
        guard case .loaded(let s, let from, let recovered) = load else { return XCTFail("\(load)") }
        XCTAssertEqual(s.totalActions, 9)
        XCTAssertEqual(from, .file)
        XCTAssertFalse(recovered)
        XCTAssertTrue(bad.isEmpty)
    }

    func testTiesPreferTheDatabase() throws {
        let (load, _) = SaveVault.choose([(try data(game(actions: 3)), .database), (try data(game(actions: 3)), .file)])
        guard case .loaded(_, let from, _) = load else { return XCTFail() }
        XCTAssertEqual(from, .database)
    }

    func testABrokenNewestCopyFallsBackToABackup() throws {
        let broken = Data("{\"createdAt\": tr".utf8)
        let (load, bad) = SaveVault.choose([(broken, .database), (broken, .file), (try data(game(actions: 4)), .backup(t0))])
        guard case .loaded(let s, let from, let recovered) = load else { return XCTFail("\(load)") }
        XCTAssertEqual(s.totalActions, 4)
        XCTAssertEqual(from, .backup(t0))
        XCTAssertTrue(recovered)
        XCTAssertEqual(bad.count, 2)
    }

    func testABrokenOldBackupIsNotARecovery() throws {
        let (load, _) = SaveVault.choose([(try data(game(actions: 4)), .file), (Data("x".utf8), .backup(t0))])
        guard case .loaded(_, _, let recovered) = load else { return XCTFail() }
        XCTAssertFalse(recovered)
    }

    func testNothingReadableIsReportedAndKeptAside() throws {
        let vault = SaveVault(directory: dir)
        let broken = Data("not a save".utf8)
        let (load, bad) = SaveVault.choose([(broken, .database)])
        guard case .unreadable = load else { return XCTFail("\(load)") }
        let folder = try XCTUnwrap(vault.quarantine(bad, at: t0))
        XCTAssertEqual(try Data(contentsOf: folder.appendingPathComponent("copy-0.json")), broken)
        vault.wipe()
        XCTAssertTrue(FileManager.default.fileExists(atPath: folder.path), "starting over never deletes what was kept aside")
    }

    func testASaveFromANewerAppIsNotLoaded() throws {
        var s = game(actions: 2)
        s.version = GameState.currentVersion + 1
        guard case .tooNew = SaveVault.choose([(try data(s), .database)]).0 else { return XCTFail() }
    }

    func testEmpty() {
        guard case .empty = SaveVault.choose([]).0 else { return XCTFail() }
    }

    func testOldSavesGetAPlayerIDThatThenStays() throws {
        var json = try JSONSerialization.jsonObject(with: data(game(actions: 1))) as! [String: Any]
        json.removeValue(forKey: "playerID")
        json.removeValue(forKey: "savedAt")
        let back = try JSONDecoder().decode(GameState.self, from: JSONSerialization.data(withJSONObject: json))
        XCTAssertTrue(back.playerID.hasPrefix("mv-"))
        let again = try JSONDecoder().decode(GameState.self, from: data(back))
        XCTAssertEqual(again.playerID, back.playerID)
    }

    /// Saves written by released versions live in Fixtures/. Every one of them must keep loading and playing.
    func testEveryShippedSaveStillLoads() throws {
        let urls = try XCTUnwrap(Bundle.module.urls(forResourcesWithExtension: "json", subdirectory: "Fixtures"))
        XCTAssertFalse(urls.isEmpty)
        for url in urls {
            var s = try JSONDecoder().decode(GameState.self, from: Data(contentsOf: url))
            XCTAssertFalse(s.farmerName.isEmpty, url.lastPathComponent)
            XCTAssertLessThanOrEqual(s.version, GameState.currentVersion)
            engine.advance(&s, to: s.lastSimulatedAt.addingTimeInterval(3600))
            _ = engine.farmWork(s)
            XCTAssertNoThrow(try JSONEncoder().encode(s))
        }
    }

    /// Writes a mid-game save into Fixtures/ (run with MV_WRITE_FIXTURE=<name> before a release).
    func testWriteFixture() throws {
        guard let name = ProcessInfo.processInfo.environment["MV_WRITE_FIXTURE"] else { throw XCTSkip("set MV_WRITE_FIXTURE to write one") }
        var s = GameState(content: Self.content, farmerName: "Fixture", now: t0, seed: 11)
        s.coins = 4000
        s.buildings["garden_plots"] = BuildingProgress(restored: true)
        s.buildings["footbridge"] = BuildingProgress(restored: true)
        for sk in Self.content.skills { s.skillXP[sk.id] = Self.content.xpTable.xp(forLevel: 6) }
        try engine.startJob("fish_minnow", length: 300, structure: "creek", post: 0, &s, at: t0)
        engine.advance(&s, to: t0.addingTimeInterval(120))
        s.totalActions = 42
        s.savedAt = t0.addingTimeInterval(120)
        let enc = JSONEncoder(); enc.outputFormatting = [.prettyPrinted, .sortedKeys]
        let here = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("Fixtures/\(name).json")
        try enc.encode(s).write(to: here)
    }
}
