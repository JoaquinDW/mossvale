import Foundation

/// "Roots of the valley": a talent tree. Points come from progress (Valley levels and every 10 skill levels),
/// so they're never stored; only how you spent them is. Tiers open as you spend points in a branch.
public struct TalentsDef: Codable, Sendable {
    public struct Node: Codable, Identifiable, Sendable {
        public var id: String
        public var tier: Int
        public var name: LocalizedText
        public var maxRank: Int
        /// Applied once per rank.
        public var effects: [Unlock]
        public var keystone: Bool?
        public var isKeystone: Bool { keystone ?? false }
    }
    public struct Branch: Codable, Identifiable, Sendable {
        public var id: String
        public var name: LocalizedText
        public var description: LocalizedText
        public var art: String
        public var nodes: [Node]
    }
    /// Points that must already be spent in a branch to open each tier.
    public var tiers: [Int]
    public var respecCoinsPerPoint: Int
    public var pointsPerValleyLevel: Int
    public var pointsEverySkillLevels: Int
    public var branches: [Branch]

    public func node(_ id: String) -> (Branch, Node)? {
        for b in branches { if let n = b.nodes.first(where: { $0.id == id }) { return (b, n) } }
        return nil
    }
}

public enum TalentError: Error, Equatable { case noPoints, maxed, tierLocked, unknown }

public extension Engine {
    /// Points earned so far: Valley levels above 1, plus one per 10 levels in every skill.
    func talentPointsEarned(_ s: GameState) -> Int {
        guard let t = content.talents else { return 0 }
        let valley = (valleyLevel(s) - 1) * t.pointsPerValleyLevel
        let skills = content.skills.reduce(0) { $0 + level($1.id, s) / max(1, t.pointsEverySkillLevels) }
        return valley + skills
    }
    func talentPointsSpent(_ s: GameState) -> Int { s.talents.values.reduce(0, +) }
    func talentPointsAvailable(_ s: GameState) -> Int { max(0, talentPointsEarned(s) - talentPointsSpent(s)) }

    func talentRank(_ id: String, _ s: GameState) -> Int { s.talents[id] ?? 0 }

    func pointsSpent(inBranch b: TalentsDef.Branch, _ s: GameState) -> Int {
        b.nodes.reduce(0) { $0 + talentRank($1.id, s) }
    }

    /// Points that must be in the branch before this node's tier opens (0 = open).
    func tierRequirement(_ n: TalentsDef.Node) -> Int {
        guard let t = content.talents, t.tiers.indices.contains(n.tier) else { return 0 }
        return t.tiers[n.tier]
    }

    func isTierOpen(_ n: TalentsDef.Node, in b: TalentsDef.Branch, _ s: GameState) -> Bool {
        pointsSpent(inBranch: b, s) >= tierRequirement(n)
    }

    func canLearn(_ id: String, _ s: GameState) -> Bool { (try? checkLearn(id, s)) != nil }

    private func checkLearn(_ id: String, _ s: GameState) throws -> (TalentsDef.Branch, TalentsDef.Node) {
        guard let (b, n) = content.talents?.node(id) else { throw TalentError.unknown }
        guard talentPointsAvailable(s) > 0 else { throw TalentError.noPoints }
        guard talentRank(id, s) < n.maxRank else { throw TalentError.maxed }
        guard pointsSpent(inBranch: b, s) >= tierRequirement(n) else { throw TalentError.tierLocked }
        return (b, n)
    }

    /// Spends one point on a node.
    func learnTalent(_ id: String, _ s: inout GameState) throws {
        _ = try checkLearn(id, s)
        s.talents[id, default: 0] += 1
    }

    func respecCost(_ s: GameState) -> Int { talentPointsSpent(s) * (content.talents?.respecCoinsPerPoint ?? 0) }

    /// Gives every point back, for coins.
    func respecTalents(_ s: inout GameState) throws {
        let cost = respecCost(s)
        guard cost > 0 else { return }
        guard s.coins >= cost else { throw CommandError.notEnoughItems }
        s.coins -= cost
        s.talents = [:]
    }

    /// Sum of one effect type over every learned rank (optionally for one skill, "all" included).
    func talentValue(_ type: String, skill: String? = nil, _ s: GameState) -> Double {
        guard let t = content.talents else { return 0 }
        var v = 0.0
        for b in t.branches {
            for n in b.nodes {
                let r = talentRank(n.id, s)
                guard r > 0 else { continue }
                for e in n.effects where e.type == type && (skill == nil || e.skill == nil || e.skill == skill || e.skill == "all") {
                    v += (e.value ?? 0) * Double(r)
                }
            }
        }
        return v
    }

    /// Every learned rank's effects, rank-multiplied, with the node it comes from.
    func learnedTalentEffects(_ s: GameState) -> [(node: String, effect: Unlock)] {
        guard let t = content.talents else { return [] }
        var out: [(String, Unlock)] = []
        for b in t.branches {
            for n in b.nodes {
                let r = talentRank(n.id, s)
                guard r > 0 else { continue }
                for e in n.effects {
                    var scaled = e
                    scaled.value = (e.value ?? 0) * Double(r)
                    out.append((n.id, scaled))
                }
            }
        }
        return out
    }
}
