import Foundation
import MossvaleEngine

/// The goal the farm follows (pinned by the player, or the next building), and what each material is for.
extension GameStore {
    var followedGoal: PinnedGoal? { state.flatMap { engine.followedGoal($0) } }
    var pinnedGoal: PinnedGoal? { state.flatMap { engine.pinnedGoal($0) } }

    func isPinned(_ goal: PinnedGoal) -> Bool { pinnedGoal == goal }

    func pin(_ goal: PinnedGoal) {
        mutate { s in engine.pin(goal, &s); return nil }
        toast(L("goal.pinned", goalTitle(goal)), art: goalArt(goal), symbol: "pin.fill")
        feedback.play(.tap)
    }

    func unpin() {
        mutate { s in engine.pin(nil, &s); return nil }
        feedback.play(.tap)
    }

    func goalTitle(_ goal: PinnedGoal) -> String {
        switch goal {
        case .building(let b): return buildingName(b)
        case .request(let r): return L("goal.request", villagerName(content.requestByID[r]?.villager ?? ""))
        }
    }

    func goalArt(_ goal: PinnedGoal) -> String {
        switch goal {
        case .building(let b): return buildingTileArt(b, restored: false)
        case .request(let r): return "villager_\(content.requestByID[r]?.villager ?? "")"
        }
    }

    /// "repair the Footbridge" / "deliver Tomás's order", for sentences.
    func goalAction(_ goal: PinnedGoal) -> String {
        switch goal {
        case .building(let b): return L("goal.action.building", buildingName(b))
        case .request(let r): return L("goal.action.request", villagerName(content.requestByID[r]?.villager ?? ""))
        }
    }

    /// Restores the building / delivers the request.
    func completeGoal(_ goal: PinnedGoal) {
        switch goal {
        case .building(let b): if let def = content.buildingByID[b] { contribute(def) }
        case .request(let r): if let def = content.requestByID[r] { deliver(def) }
        }
    }

    /// Opens what makes a missing material (the farm area that runs its activity).
    func goTo(_ need: GoalNeed) {
        guard let a = need.producer.flatMap({ content.activityByID[$0] }) else { return }
        goalSheetOpen = false
        if let sp = space(for: a) { openFarm(sp) }
    }

    /// One short line on where an item helps, pinned goal first: "Tomás's order ✓ · Footbridge 5/8".
    func usesLine(_ item: String) -> String? {
        guard let s = state else { return nil }
        let parts = engine.uses(of: item, s, recipes: 0).prefix(2).map { u -> String in
            switch u {
            case .request(let r, let need, let have):
                let who = L("goal.request", villagerName(content.requestByID[r]?.villager ?? ""))
                return have >= need ? "\(who) ✓" : "\(who) \(min(have, need))/\(need)"
            case .building(let b, let need, let have):
                return have >= need ? "\(buildingName(b)) ✓" : "\(buildingName(b)) \(min(have, need))/\(need)"
            case .recipe(let a): return activityName(a)
            }
        }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }

    /// After collecting by hand: what came in and what it's for. Prefers what the followed goal needs.
    func noteCollected(_ gained: [String: Int]) {
        guard let s = state else { return }
        let goalItems = Set(followedGoal.flatMap { engine.goalStatus($0, s) }?.needs.compactMap(\.item) ?? [])
        let candidates = gained.filter { $0.value > 0 }.keys.sorted()
        guard let item = candidates.first(where: { goalItems.contains($0) }) ?? candidates.first(where: { usesLine($0) != nil }),
              let line = usesLine(item) else { return }
        toast("+\(gained[item] ?? 0) \(itemName(item)) · \(line)", art: "item_\(item)")
    }
}
