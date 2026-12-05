import SwiftUI
import MossvaleEngine

/// The goal the farm follows, in the top bar: what it is, how far along, pinned or not, ready or not.
struct GoalChip: View {
    @Environment(GameStore.self) private var store
    let goal: PinnedGoal
    let state: GameState

    var body: some View {
        let st = store.engine.goalStatus(goal, state)
        let ready = st?.ready ?? false
        let pinned = store.isPinned(goal)
        let next = store.engine.firstMissing(goal, state)
        HStack(spacing: 6) {
            goalArt
                .overlay(alignment: .topTrailing) {
                    if ready, case .building = goal { GameIcon(name: "ui_hammer", fallback: "hammer.fill", size: 18, tint: Brand.Palette.goldLight).offset(x: 4, y: -2) }
                    else if ready { Image(systemName: "checkmark.seal.fill").font(.caption).foregroundStyle(Brand.Palette.goldLight).offset(x: 3, y: -1) }
                    else if pinned { Image(systemName: "pin.fill").font(.caption2).foregroundStyle(Brand.Palette.goldLight).offset(x: 3, y: -1) }
                }
            VStack(alignment: .leading, spacing: 2) {
                Text(store.goalTitle(goal)).font(.caption.weight(.heavy)).foregroundStyle(Brand.Palette.creamText)
                    .lineLimit(1).minimumScaleFactor(0.75)
                LevelBar(progress: st?.progress ?? 0, tint: ready ? Brand.Palette.goldLight : Brand.Palette.sage, height: 6, label: store.goalTitle(goal))
                    .frame(maxWidth: 110)
                if ready {
                    Text(L("goal.chip.ready")).font(.caption2.weight(.bold)).foregroundStyle(Brand.Palette.goldLight)
                } else if let n = next, let item = n.item {
                    Text(L("goal.chip.missing", n.missing.formatted(), store.itemName(item)))
                        .font(.caption2.weight(.semibold)).foregroundStyle(Brand.Palette.creamText.opacity(0.85)).lineLimit(1)
                }
            }
        }
        .padding(.horizontal, 8).padding(.vertical, 3)
        .background(Capsule().fill(.black.opacity(0.3)))
        .overlay(Capsule().strokeBorder(ready ? Brand.Palette.goldLight : Brand.Palette.gold.opacity(pinned ? 0.8 : 0.4), lineWidth: ready || pinned ? 1.5 : 1))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(L("goal.chip.a11y", store.goalTitle(goal), Int((st?.progress ?? 0) * 100)))
        .accessibilityHint(L("goal.chip.hint"))
    }

    @ViewBuilder private var goalArt: some View {
        switch goal {
        case .building: ArtImage(name: store.goalArt(goal)).frame(width: 46, height: 46)
        case .request: ArtImage(name: store.goalArt(goal), contentMode: .fill).frame(width: 38, height: 38).clipShape(Circle())
            .overlay(Circle().strokeBorder(Brand.Palette.goldLight, lineWidth: 1.5)).padding(4)
        }
    }
}

/// The followed goal up close: every material with what's there, where to get what's missing, when the farm's
/// running work will cover it, completing it, and choosing another goal to follow.
struct GoalSheet: View {
    @Environment(GameStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                if let s = store.state, let goal = store.followedGoal, let st = store.engine.goalStatus(goal, s) {
                    VStack(alignment: .leading, spacing: 16) {
                        header(goal, st)
                        if let lock = st.lock {
                            Label(store.lockText(lock), systemImage: "lock.fill").font(.subheadline.weight(.semibold)).foregroundStyle(Brand.Palette.inkSoft)
                        }
                        needs(st, s)
                        timing(goal, st, s)
                        actions(goal, st)
                        others(goal, s)
                    }
                    .padding(20)
                } else {
                    Text(L("goal.none")).foregroundStyle(Brand.Palette.inkSoft).padding(20)
                }
            }
            .gameSheet(L("goal.title"), icon: "ui_scroll", symbol: "flag.fill")
        }
    }

    private func header(_ goal: PinnedGoal, _ st: GoalStatus) -> some View {
        HStack(spacing: 14) {
            ArtImage(name: store.goalArt(goal), contentMode: .fit).frame(width: 84, height: 84)
            VStack(alignment: .leading, spacing: 4) {
                Text(store.goalTitle(goal)).font(Brand.Typeface.display(.title2)).foregroundStyle(Brand.Palette.ink)
                Text(L(store.isPinned(goal) ? "goal.following" : "goal.next"))
                    .font(.caption.weight(.bold)).foregroundStyle(Brand.Palette.creamText)
                    .padding(.horizontal, 8).padding(.vertical, 3)
                    .background(Capsule().fill(store.isPinned(goal) ? Brand.Palette.moss : Brand.Palette.woodLight))
                LevelBar(progress: st.progress, tint: st.ready ? Brand.Palette.gold : Brand.Palette.moss, height: 8, label: store.goalTitle(goal))
            }
        }
    }

    private func needs(_ st: GoalStatus, _ s: GameState) -> some View {
        PaperCard(padding: 12) {
            VStack(alignment: .leading, spacing: 10) {
                SectionTitle(text: L("goal.needs"))
                ForEach(Array(st.needs.enumerated()), id: \.offset) { _, n in
                    HStack(spacing: 10) {
                        if let item = n.item {
                            ArtImage(name: "item_\(item)").frame(width: 32, height: 32)
                            Text(store.itemName(item)).font(.subheadline.weight(.semibold)).foregroundStyle(Brand.Palette.ink)
                        } else {
                            GameIcon(name: "ui_coin", fallback: "circle.circle.fill", size: 32)
                            Text(L("goal.coins")).font(.subheadline.weight(.semibold)).foregroundStyle(Brand.Palette.ink)
                        }
                        Spacer()
                        Text("\(min(n.have, n.need).formatted())/\(n.need.formatted())")
                            .font(Brand.Typeface.number(.subheadline)).foregroundStyle(n.isMet ? Brand.Palette.moss : Brand.Palette.ink)
                        if n.isMet {
                            Image(systemName: "checkmark.circle.fill").foregroundStyle(Brand.Palette.moss)
                        } else if let item = n.item, store.source(of: item) != nil {
                            Button(L("goal.get")) { dismiss(); store.fetch(item, missing: n.missing) }
                                .buttonStyle(SoftButtonStyle(color: Brand.Palette.amber))
                                .accessibilityLabel(L("goal.get.a11y", n.missing.formatted(), store.itemName(item)))
                        }
                    }
                    .accessibilityElement(children: .combine)
                }
            }
        }
    }

    /// "What's working now will cover it in 2 h" — or that it won't, so the player can start more.
    @ViewBuilder private func timing(_ goal: PinnedGoal, _ st: GoalStatus, _ s: GameState) -> some View {
        if !st.ready, st.needs.contains(where: { $0.item != nil && !$0.isMet }) {
            TimelineView(.periodic(from: .now, by: 30)) { ctx in
                if let at = store.engine.goalItemsReadyAt(goal, s, now: ctx.date) {
                    Label(at <= ctx.date ? L("goal.when.collect") : L("goal.when", formatDuration(at.timeIntervalSince(ctx.date))),
                          systemImage: "hourglass").font(.footnote.weight(.semibold)).foregroundStyle(Brand.Palette.moss)
                } else {
                    Label(L("goal.when.never"), systemImage: "exclamationmark.circle").font(.footnote).foregroundStyle(Brand.Palette.inkSoft)
                }
            }
        }
    }

    private func actions(_ goal: PinnedGoal, _ st: GoalStatus) -> some View {
        VStack(spacing: 10) {
            if st.ready {
                Button {
                    dismiss()
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { store.completeGoal(goal) }
                } label: { Text(L("goal.complete", store.goalAction(goal))).frame(maxWidth: .infinity) }
                .buttonStyle(PrimaryButtonStyle())
            }
            HStack {
                if store.isPinned(goal) {
                    Button(L("goal.unpin")) { store.unpin() }.buttonStyle(SoftButtonStyle(color: Brand.Palette.inkSoft))
                } else {
                    Button { store.pin(goal) } label: { Label(L("goal.pin"), systemImage: "pin.fill") }.buttonStyle(SoftButtonStyle())
                }
                Spacer()
                Button(L(goalIsBuilding(goal) ? "goal.open.building" : "goal.open.villager")) {
                    dismiss()
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) {
                        switch goal {
                        case .building(let b): store.selectedBuilding = b
                        case .request(let r): store.selectedVillager = store.content.requestByID[r]?.villager; store.tab = .villagers
                        }
                    }
                }
                .buttonStyle(SoftButtonStyle(color: Brand.Palette.wood))
            }
        }
    }

    private func goalIsBuilding(_ g: PinnedGoal) -> Bool { if case .building = g { return true }; return false }

    /// Other things worth following: buildings that can be worked on and villagers' open requests.
    private func others(_ current: PinnedGoal, _ s: GameState) -> some View {
        let buildings = store.content.buildings.filter { store.engine.isBuildingAvailable($0, s) }.map { PinnedGoal.building($0.id) }
        let requests = store.engine.activeRequests(s).map { PinnedGoal.request($0.id) }
        let options = (buildings + requests).filter { $0 != current }
        return Group {
            if !options.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    SectionTitle(text: L("goal.others"))
                    ForEach(options, id: \.self) { g in
                        let st = store.engine.goalStatus(g, s)
                        Button { store.pin(g) } label: {
                            HStack(spacing: 10) {
                                ArtImage(name: store.goalArt(g), contentMode: .fit).frame(width: 40, height: 40)
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(store.goalTitle(g)).font(.subheadline.weight(.semibold)).foregroundStyle(Brand.Palette.ink)
                                    LevelBar(progress: st?.progress ?? 0, tint: (st?.ready ?? false) ? Brand.Palette.gold : Brand.Palette.sage, height: 5, label: store.goalTitle(g))
                                        .frame(maxWidth: 160)
                                }
                                Spacer()
                                if st?.ready == true { Text(L("goal.chip.ready")).font(.caption.weight(.bold)).foregroundStyle(Brand.Palette.moss) }
                                Image(systemName: "pin").foregroundStyle(Brand.Palette.inkSoft)
                            }
                            .padding(10)
                            .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Brand.Palette.card))
                        }
                        .buttonStyle(SquishButtonStyle())
                        .accessibilityLabel(L("goal.follow.a11y", store.goalTitle(g)))
                    }
                }
            }
        }
    }
}

/// "Follow this" on a building or request.
struct PinGoalButton: View {
    @Environment(GameStore.self) private var store
    let goal: PinnedGoal
    var body: some View {
        if store.isPinned(goal) {
            Label(L("goal.following"), systemImage: "pin.fill").font(.caption.weight(.bold)).foregroundStyle(Brand.Palette.moss)
        } else {
            Button { store.pin(goal) } label: { Label(L("goal.pin"), systemImage: "pin") }
                .buttonStyle(SoftButtonStyle())
        }
    }
}
