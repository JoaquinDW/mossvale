import XCTest
@testable import MossvaleEngine

final class StoryTests: XCTestCase {
    static let content = try! GameContent.bundled()

    func testEveryRequestIsABilingualChapter() throws {
        let stories = try XCTUnwrap(Self.content.stories)
        for r in Self.content.requests {
            let c = try XCTUnwrap(stories.chapters[r.id], "no chapter for \(r.id)")
            XCTAssertFalse(c.intro.isEmpty, r.id)
            XCTAssertFalse(c.outro.isEmpty, r.id)
            for text in [c.title] + (c.intro + c.outro).map(\.text) {
                XCTAssertFalse((text.values["en"] ?? "").isEmpty, r.id)
                XCTAssertFalse((text.values["es"] ?? "").isEmpty, r.id)
            }
            for line in c.intro + c.outro {
                XCTAssertNotNil(Self.content.villagerByID[line.who], "\(r.id): unknown speaker \(line.who)")
            }
        }
        XCTAssertEqual(Set(stories.chapters.keys), Set(Self.content.requests.map(\.id)), "chapters without a request")
        for v in Self.content.villagers {
            let a = try XCTUnwrap(stories.arcs[v.id], v.id)
            XCTAssertFalse((a.title.values["es"] ?? "").isEmpty)
            XCTAssertTrue(v.friendship.allSatisfy { $0.line != nil }, "\(v.id) has a friendship level with nothing to say")
        }
    }

    /// A guest speaker must already live in the valley when the chapter can be asked.
    func testGuestSpeakersAreAlreadyInTheValley() throws {
        let c = Self.content
        let order = Dictionary(uniqueKeysWithValues: c.buildings.map { ($0.id, $0.order) })
        func arrival(_ v: String) -> Int { c.villagerByID[v]?.requires.building.flatMap { order[$0] } ?? 0 }
        for r in c.requests {
            guard let ch = c.stories?.chapters[r.id] else { continue }
            // The chapter is reachable no earlier than its own villager and its own building requirement.
            let earliest = max(arrival(r.villager), r.requires?.building.flatMap { order[$0] } ?? 0)
            for line in ch.intro + ch.outro where line.who != r.villager {
                // Level-gated chapters come late; only building-gated or ungated ones need the strict check.
                if r.requires?.level == nil {
                    XCTAssertLessThanOrEqual(arrival(line.who), earliest, "\(r.id): \(line.who) may not have arrived yet")
                }
            }
        }
    }

    func testProgressCountsFinishedChapters() {
        var s = GameState(content: Self.content, farmerName: "T", now: .now, seed: 1)
        let e = Engine(content: Self.content)
        XCTAssertEqual(e.storyProgress("tomas", s).done, 0)
        s.completedRequests.insert("tomas_1")
        XCTAssertEqual(e.storyProgress("tomas", s).done, 1)
        XCTAssertEqual(e.finishedChapters("tomas", s).map(\.id), ["tomas_1"])
    }
}
