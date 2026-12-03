import Foundation

/// Villager stories: each villager has an arc, and each of their requests is a chapter of it, with a short
/// scene when it's asked (intro) and one when it's delivered (outro). Other villagers can speak in a scene.
public struct StoriesDef: Codable, Sendable {
    public struct Arc: Codable, Sendable {
        public var title: LocalizedText
        public var goal: LocalizedText
    }
    public struct Line: Codable, Sendable, Hashable {
        /// A villager id.
        public var who: String
        public var text: LocalizedText
    }
    public struct Chapter: Codable, Sendable {
        public var title: LocalizedText
        public var intro: [Line]
        public var outro: [Line]
    }
    public var arcs: [String: Arc]
    public var chapters: [String: Chapter]
}

public extension Engine {
    func chapter(_ requestID: String) -> StoriesDef.Chapter? { content.stories?.chapters[requestID] }
    func arc(_ villager: String) -> StoriesDef.Arc? { content.stories?.arcs[villager] }

    /// Chapters done and total for a villager's story.
    func storyProgress(_ villager: String, _ s: GameState) -> (done: Int, total: Int) {
        let all = content.requestsByVillager[villager] ?? []
        return (all.filter { s.completedRequests.contains($0.id) }.count, all.count)
    }

    /// The chapters a villager has finished, in order (for re-reading).
    func finishedChapters(_ villager: String, _ s: GameState) -> [RequestDef] {
        (content.requestsByVillager[villager] ?? []).filter { s.completedRequests.contains($0.id) }
    }
}
