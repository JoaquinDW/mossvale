import SwiftUI
import MossvaleEngine

/// Delivering a request is a moment: each reward appears in turn, the friendship bar fills,
/// and the next thing to look forward to is spelled out.
struct RewardMomentView: View {
    @Environment(GameStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let moment: RewardMoment
    @State private var step = 0
    @State private var coinsShown = 0
    @State private var friendFill: Double = 0

    var body: some View {
        let v = store.content.villagerByID[moment.request.villager]
        let thresholds = store.content.balance.friendshipThresholds
        let lvlAfter = thresholds.filter { moment.friendshipAfter >= $0 }.count
        ScrollView {
            VStack(spacing: 16) {
                ArtImage(name: "villager_\(moment.request.villager)", contentMode: .fill)
                    .frame(width: 120, height: 120).clipShape(Circle())
                    .overlay(Circle().strokeBorder(Brand.Palette.gold, lineWidth: 3))
                    .shadow(color: Brand.Palette.goldLight.opacity(0.6), radius: 16)
                    .scaleEffect(step >= 1 ? 1 : 0.7)
                    .padding(.top, 12)
                if let ch = store.engine.chapter(moment.request.id) {
                    Text(L("story.done")).font(.caption.weight(.heavy)).foregroundStyle(Brand.Palette.inkSoft)
                    Text(store.t(ch.title)).font(Brand.Typeface.display(.title)).foregroundStyle(Brand.Palette.ink)
                        .multilineTextAlignment(.center)
                    DialogueScene(lines: ch.outro).padding(.horizontal)
                        .opacity(step >= 1 ? 1 : 0)
                    if let beat = beatLine(v, level: lvlAfter) {
                        Text("“\(beat)”").font(.body.italic()).multilineTextAlignment(.center)
                            .foregroundStyle(Brand.Palette.inkSoft).padding(.horizontal)
                    }
                } else {
                    Text(L("reward.title")).font(Brand.Typeface.display(.title)).foregroundStyle(Brand.Palette.ink)
                    Text("“\(beatLine(v, level: lvlAfter) ?? L("vill.thanks"))”").font(.body.italic()).multilineTextAlignment(.center)
                        .foregroundStyle(Brand.Palette.inkSoft).padding(.horizontal)
                }

                VStack(spacing: 10) {
                    rewardRow(icon: "ui_coin", symbol: "circle.circle.fill", text: L("reward.coins", coinsShown.formatted()), shown: step >= 2)
                        .contentTransition(.numericText())
                    ForEach(moment.xp, id: \.skill) { x in
                        rewardRow(icon: "skill_\(x.skill)", symbol: "arrow.up.circle", text: "+\(L("xp", x.amount.formatted())) · \(store.skillName(x.skill))", shown: step >= 3)
                    }
                    friendshipRow(v: v, thresholds: thresholds).opacity(step >= 4 ? 1 : 0)
                    rewardRow(icon: "ui_star", symbol: "star.fill", text: L("reward.renown", moment.renown), shown: step >= 5)
                    ForEach(Array(moment.unlocked.enumerated()), id: \.offset) { _, e in
                        rewardRow(icon: "ui_chest", symbol: "gift.fill", text: unlockText(e), shown: step >= 5)
                    }
                }
                .padding(.horizontal)

                if moment.valleyAfter > moment.valleyBefore {
                    PaperCard(padding: 12) {
                        HStack(spacing: 12) {
                            GameIcon(name: "ui_tab_valley", fallback: "shield.fill", size: 44)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(L("reward.valleyup", moment.valleyAfter)).font(.headline).foregroundStyle(Brand.Palette.ink)
                                if moment.valleyCoins > 0 {
                                    Text(L("reward.coins", moment.valleyCoins.formatted())).font(.subheadline.weight(.semibold)).foregroundStyle(Brand.Palette.moss)
                                }
                            }
                        }
                    }
                    .padding(.horizontal)
                    .opacity(step >= 6 ? 1 : 0)
                    .scaleEffect(step >= 6 ? 1 : 0.8)
                }

                Button(L("reward.great")) { dismiss() }
                    .buttonStyle(PrimaryButtonStyle(color: Brand.Palette.moss))
                    .padding(.horizontal, 24).padding(.top, 6)
                    .opacity(step >= 5 ? 1 : 0)
            }
            .padding(.bottom, 24)
        }
        .background(PaperBackground())
        .onAppear(perform: play)
    }

    private func play() {
        let total = 6
        let startFill = fraction(moment.friendshipBefore)
        friendFill = startFill
        if reduceMotion {
            step = total; coinsShown = moment.coins; friendFill = fraction(moment.friendshipAfter); return
        }
        for i in 1...total {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.25 * Double(i)) {
                withAnimation(.spring(response: 0.45, dampingFraction: 0.7)) { step = i }
                if i == 2 { countCoins() }
                if i == 4 {
                    withAnimation(.easeOut(duration: 0.9)) { friendFill = fraction(moment.friendshipAfter) }
                    store.feedback.play(.collect)
                }
                if i == 6 && moment.valleyAfter > moment.valleyBefore { store.feedback.play(.levelUp) }
            }
        }
    }

    private func countCoins() {
        let steps = 12
        for k in 1...steps {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.04 * Double(k)) {
                withAnimation(.snappy) { coinsShown = moment.coins * k / steps }
            }
        }
    }

    /// Fill of the bar between the current friendship level and the next.
    private func fraction(_ points: Int) -> Double {
        let t = store.content.balance.friendshipThresholds
        let lvl = t.filter { points >= $0 }.count
        guard lvl < t.count else { return 1 }
        let lo = lvl == 0 ? 0 : t[lvl - 1], hi = t[lvl]
        return Double(points - lo) / Double(max(1, hi - lo))
    }

    private func beatLine(_ v: VillagerDef?, level: Int) -> String? {
        guard let v, level > store.content.balance.friendshipThresholds.filter({ moment.friendshipBefore >= $0 }).count else { return nil }
        return v.friendship.first { $0.level == level }?.line.map(store.t)
    }

    @ViewBuilder private func friendshipRow(v: VillagerDef?, thresholds: [Int]) -> some View {
        let lvl = thresholds.filter { moment.friendshipAfter >= $0 }.count
        PaperCard(padding: 10) {
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    FriendshipHearts(level: lvl)
                    Spacer()
                    Text(L("reward.friendship", moment.friendshipAfter - moment.friendshipBefore)).font(.caption.weight(.bold)).foregroundStyle(Brand.Palette.terracotta)
                }
                LevelBar(progress: friendFill, tint: Color(hex: 0xC8463A), height: 8, label: L("vill.friendship"))
                if let v, let next = v.friendship.first(where: { $0.level > lvl && $0.reward != nil }), next.level - 1 < thresholds.count {
                    let left = max(0, thresholds[next.level - 1] - moment.friendshipAfter)
                    Text(L("reward.next.friend", v.name, "\(rewardName(next.reward!)) · \(L("reward.next.friend.left", left))"))
                        .font(.caption).foregroundStyle(Brand.Palette.inkSoft)
                }
            }
        }
    }

    private func rewardRow(icon: String, symbol: String, text: String, shown: Bool) -> some View {
        HStack(spacing: 12) {
            GameIcon(name: icon, fallback: symbol, size: 36)
            Text(text).font(.headline).foregroundStyle(Brand.Palette.ink)
            Spacer()
        }
        .padding(.horizontal, 14).padding(.vertical, 8)
        .background(RoundedRectangle(cornerRadius: 12).fill(Brand.Palette.card))
        .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(Brand.Palette.gold.opacity(0.7), lineWidth: 1.5))
        .opacity(shown ? 1 : 0)
        .offset(x: shown ? 0 : -24)
    }

    private func rewardName(_ r: Reward) -> String {
        switch r.type {
        case "coins": return L("reward.coins", (r.amount ?? 0).formatted())
        case "recipe": return L("reward.recipe", store.activityName(r.id ?? ""))
        case "pet": return L("reward.pet", store.t(store.content.pets.first { $0.id == r.id }?.name))
        case "cosmetic": return L("reward.cosmetic", store.t(store.content.cosmetics.first { $0.id == r.id }?.name))
        case "item": return L("reward.item", r.amount ?? 1, store.itemName(r.id ?? ""))
        default: return ""
        }
    }

    private func unlockText(_ e: GameEvent) -> String {
        switch e {
        case .petUnlocked(let id): return L("reward.pet", store.t(store.content.pets.first { $0.id == id }?.name))
        case .cosmeticUnlocked(let id): return L("reward.cosmetic", store.t(store.content.cosmetics.first { $0.id == id }?.name))
        case .activityUnlocked(let a): return L("reward.recipe", store.activityName(a))
        default: return ""
        }
    }
}
