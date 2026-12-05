import SwiftUI
import MossvaleEngine

/// The most important screen: everything gained, what's new, and one obvious next step.
struct AwaySummarySheet: View {
    @Environment(GameStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    let summary: AwaySummary
    @State private var collected: [String: Int] = [:]
    @State private var coins = 0

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                header
                if let state = store.state {
                    TimelineView(.periodic(from: .now, by: 5)) { ctx in goalCard(state, at: ctx.date) }
                    let work = store.engine.farmWork(state)
                    if !work.isEmpty {
                        TimelineView(.periodic(from: .now, by: 1)) { context in
                            farmStatus(work, state: state, at: context.date)
                        }
                    } else if collected.isEmpty && coins == 0 && summary.awaySeconds == 0 {
                        notice(L("away.farm.empty"), symbol: "leaf.fill")
                    }
                    if !collected.isEmpty || coins > 0 { receipt }
                    if !goalReady(state) { nextStep(state) }
                }
                if summary.clockAdjusted { notice(L("away.clock"), symbol: "clock.arrow.circlepath") }

                if !summary.rareFinds.isEmpty {
                    section(L("away.rare")) {
                        ForEach(summary.rareFinds, id: \.self) { i in
                            HStack(spacing: 12) {
                                ItemIcon(item: store.content.itemByID[i], size: 44)
                                Text(store.itemName(i)).font(.headline)
                                Spacer()
                                Image(systemName: "sparkles").foregroundStyle(Brand.Palette.honey)
                            }
                            .padding(10)
                            .background(RoundedRectangle(cornerRadius: 12).fill(Brand.Palette.wheat.opacity(0.45)))
                        }
                    }
                }

                if !summary.levels.isEmpty {
                    section(L("away.levels")) {
                        ForEach(summary.levels, id: \.skill) { l in
                            HStack {
                                GameIcon(name: "skill_\(l.skill)", fallback: store.content.skillByID[l.skill]?.symbol ?? "leaf", size: 34)
                                Text(store.skillName(l.skill)).font(.subheadline.weight(.semibold))
                                Spacer()
                                Text("\(l.from) → \(l.to)").font(Brand.Typeface.number(.headline)).foregroundStyle(Brand.Palette.mossDeep)
                            }
                            .accessibilityElement(children: .combine)
                        }
                    }
                }

                if summary.renown > 0 {
                    HStack(spacing: 12) {
                        GameIcon(name: "ui_tab_valley", fallback: "shield.fill", size: 40)
                        VStack(alignment: .leading, spacing: 2) {
                            if let top = summary.valleyLevels.max() {
                                Text(L("reward.valleyup", top)).font(.headline).foregroundStyle(Brand.Palette.ink)
                            }
                            Text(L("reward.renown", summary.renown)).font(.subheadline.weight(.semibold)).foregroundStyle(Brand.Palette.honey)
                        }
                        Spacer()
                    }
                    .padding(10)
                    .background(RoundedRectangle(cornerRadius: 12).fill(Brand.Palette.wheat.opacity(0.35)))
                }

                if !summary.gifts.isEmpty, let s = store.state {
                    let waiting = summary.gifts.compactMap { v in s.gifts.first { $0.villager == v } }
                    section(L("away.gifts")) {
                        ForEach(waiting) { g in VillagerGiftRow(gift: g) }
                    }
                }

                if !summary.gear.isEmpty, let s = store.state {
                    section(L("away.gear")) {
                        ForEach(summary.gear.compactMap { id in s.gearBag.first { $0.id == id } }) { p in
                            GearRow(piece: p, state: s, compact: true)
                        }
                    }
                }

                if !summary.gained.isEmpty {
                    section(L("away.gathered")) {
                        FlowLayout(spacing: 8) {
                            ForEach(Array(summary.gained.prefix(24)), id: \.item) { g in
                                ItemChip(item: g.item, qty: g.qty)
                            }
                        }
                    }
                }

                if !summary.discoveries.isEmpty || !summary.unlockedActivities.isEmpty || !summary.finishedCrafts.isEmpty || !summary.masteryUps.isEmpty {
                    section(L("away.new")) {
                        VStack(alignment: .leading, spacing: 6) {
                            ForEach(summary.discoveries, id: \.self) { i in line("item_\(i)", "book.closed.fill", store.itemName(i)) }
                            ForEach(summary.unlockedActivities, id: \.self) { a in
                                line(store.content.activityByID[a].map { "item_\($0.primaryOutput)" } ?? "ui_star", "lock.open.fill", L("toast.unlocked", store.activityName(a)))
                            }
                            if !summary.finishedCrafts.isEmpty {
                                line("ui_chest", "checkmark.circle.fill", L("toast.crafted", Set(summary.finishedCrafts).map(store.activityName).joined(separator: ", ")))
                            }
                            if !summary.masteryUps.isEmpty { line("ui_star", "star.fill", (summary.masteryUps.count == 1 ? L("away.mastery.one") : L("away.mastery", summary.masteryUps.count))) }
                        }
                    }
                }

                if !summary.switched.isEmpty {
                    ForEach(Array(summary.switched.enumerated()), id: \.offset) { _, s in
                        let missing = summary.ranOut.first { $0.activity == s.from }?.missing ?? ""
                        notice(L("away.switched", store.itemName(missing), store.activityName(s.to)), symbol: "arrow.triangle.swap")
                    }
                } else if let r = summary.ranOut.first {
                    notice(L("away.ranout", store.itemName(r.missing)), symbol: "basket")
                }

                if let n = summary.nextUnlock, let state = store.state,
                   store.engine.level(n.skill, state) < n.level {
                    section(L("away.next")) {
                        let xp = state.skillXP[n.skill] ?? 0
                        let total = store.content.xpTable.xp(forLevel: n.level)
                        VStack(alignment: .leading, spacing: 6) {
                            Text(L("away.next.detail", store.activityName(n.activity), store.skillName(n.skill), n.level, (total - xp).formatted()))
                                .font(.subheadline)
                            LevelBar(progress: Double(xp) / Double(max(1, total)), tint: Brand.Palette.skill(n.skill), label: store.activityName(n.activity))
                        }
                    }
                }

            }
            .padding(20)
        }
        .background(PaperBackground())
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
    }

    private var header: some View {
        HStack(alignment: .top, spacing: 12) {
            GameIcon(name: "ui_basket", fallback: "basket.fill", size: 38, tint: Brand.Palette.moss)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 4) {
                Text(L(summary.awaySeconds > 0 ? "away.title" : "away.farm"))
                    .font(Brand.Typeface.display(.title)).accessibilityAddTraits(.isHeader)
                if summary.awaySeconds >= 60 {
                    Text(L("away.gone", formatDuration(summary.awaySeconds)))
                        .font(.subheadline).foregroundStyle(Brand.Palette.inkSoft)
                }
            }
            Spacer(minLength: 0)
            Button { dismiss() } label: {
                Image(systemName: "xmark").font(.subheadline.weight(.bold))
                    .frame(width: 44, height: 44)
                    .background(Circle().fill(Brand.Palette.paperDeep))
            }
            .buttonStyle(.plain)
            .accessibilityLabel(L("close"))
        }
        .foregroundStyle(Brand.Palette.ink)
        .padding(.top, 6)
    }

    private func farmStatus(_ work: [FarmWork], state: GameState, at now: Date) -> some View {
        let ready = work.filter { $0.readyAt <= now }
        let next = work.filter { $0.readyAt > now }.min { $0.readyAt < $1.readyAt }
        let groups = Dictionary(grouping: ready, by: area)

        return PaperCard(padding: 14) {
            VStack(alignment: .leading, spacing: 10) {
                if !ready.isEmpty {
                    SectionTitle(text: L("away.ready"))
                    ForEach(FarmSpace.allCases.filter { groups[$0] != nil }, id: \.self) { area in
                        HStack(spacing: 10) {
                            GameIcon(name: area.icon.0, fallback: area.icon.1, size: 24, tint: Brand.Palette.moss)
                                .accessibilityHidden(true)
                            Text(L("away.ready.\(area.rawValue)")).font(.subheadline.weight(.semibold))
                            Spacer()
                            Text((groups[area]?.count ?? 0).formatted()).font(Brand.Typeface.number(.subheadline))
                        }
                        .accessibilityElement(children: .combine)
                    }
                    Button {
                        if let result = store.collectReadyProduction() {
                            collected.merge(result.items, uniquingKeysWith: +)
                            coins += result.coins
                        }
                    } label: {
                        Label(L("away.collect.all"), systemImage: "basket.fill").frame(maxWidth: .infinity)
                    }
                    .buttonStyle(PrimaryButtonStyle())
                }
                if let next, let activity = store.content.activityByID[next.activity] {
                    Label(L("away.in.progress", formatDuration(ceil(next.readyAt.timeIntervalSince(now))),
                            store.itemName(activity.primaryOutput)), systemImage: "clock")
                        .font(.footnote.weight(.semibold)).foregroundStyle(Brand.Palette.inkSoft)
                }
            }
            .foregroundStyle(Brand.Palette.ink)
        }
    }

    private func goalReady(_ s: GameState) -> Bool {
        store.engine.followedGoal(s).flatMap { store.engine.goalStatus($0, s) }?.ready ?? false
    }

    /// The first line: what the visit does for the goal the player is following.
    /// Ready → do it here. Ready once collected → say so. Short → what's missing and where to get it.
    @ViewBuilder private func goalCard(_ s: GameState, at now: Date) -> some View {
        if let goal = store.engine.followedGoal(s), let st = store.engine.goalStatus(goal, s), st.lock == nil {
            let itemsAt = store.engine.goalItemsReadyAt(goal, s, now: now)
            let coinsShort = st.needs.first { $0.item == nil && !$0.isMet }
            let missing = store.engine.firstMissing(goal, s)
            PaperCard(padding: 12) {
                VStack(alignment: .leading, spacing: 10) {
                    HStack(spacing: 12) {
                        ArtImage(name: store.goalArt(goal), contentMode: .fit).frame(width: 48, height: 48)
                        VStack(alignment: .leading, spacing: 3) {
                            Text(store.goalTitle(goal)).font(.caption.weight(.bold)).foregroundStyle(Brand.Palette.inkSoft)
                            Text(goalLine(goal, st, itemsAt: itemsAt, now: now, coinsShort: coinsShort, missing: missing))
                                .font(.subheadline.weight(.semibold)).foregroundStyle(Brand.Palette.ink)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        Spacer(minLength: 0)
                    }
                    if st.ready {
                        Button {
                            store.completeAfterSummary = goal
                            dismiss()
                        } label: { Text(L("goal.complete", store.goalAction(goal))).frame(maxWidth: .infinity) }
                        .buttonStyle(PrimaryButtonStyle())
                    } else if let n = missing, let item = n.item, itemsAt == nil, store.source(of: item) != nil {
                        Button {
                            dismiss()
                            DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { store.fetch(item, missing: n.missing) }
                        } label: { Text(L("away.goal.get", store.itemName(item))).frame(maxWidth: .infinity) }
                        .buttonStyle(SoftButtonStyle(color: Brand.Palette.amber))
                    }
                }
            }
            .overlay(RoundedRectangle(cornerRadius: Brand.Metrics.corner, style: .continuous)
                .strokeBorder(st.ready ? Brand.Palette.gold : .clear, lineWidth: 2))
        }
    }

    private func goalLine(_ goal: PinnedGoal, _ st: GoalStatus, itemsAt: Date?, now: Date, coinsShort: GoalNeed?, missing: GoalNeed?) -> String {
        if st.ready { return L("away.goal.ready", store.goalAction(goal)) }
        if let itemsAt, itemsAt <= now {
            if let c = coinsShort { return L("away.goal.coins", c.missing.formatted()) }
            return L("away.goal.collect", store.goalAction(goal))
        }
        if let itemsAt { return L("away.goal.soon", formatDuration(itemsAt.timeIntervalSince(now)), store.goalAction(goal)) }
        if let n = missing, let item = n.item { return L("away.goal.missing", n.missing.formatted(), store.itemName(item)) }
        if let c = coinsShort { return L("away.goal.coins", c.missing.formatted()) }
        return ""
    }

    private func area(_ work: FarmWork) -> FarmSpace {
        switch work.source {
        case .bed: return .garden
        case .stove: return .stoves
        case .post(let id, _):
            return store.engine.structure(id).flatMap { FarmSpace(rawValue: $0.family) } ?? .outings
        }
    }

    private var receipt: some View {
        section(L("away.gathered")) {
            FlowLayout(spacing: 8) {
                ForEach(collected.keys.sorted(), id: \.self) { item in
                    ItemChip(item: item, qty: collected[item] ?? 0)
                }
                if coins > 0 { CoinLabel(amount: coins) }
            }
        }
    }

    private func nextStep(_ state: GameState) -> some View {
        let building = store.engine.nextBuilding(state)
        let suggestion: Suggestion
        let detail: String
        if let building, store.engine.canRestore(building, state) {
            suggestion = .restore(building: building.id)
            detail = store.suggestionText(suggestion)
        } else if let request = store.engine.newlyDeliverableRequest(state, afterCollecting: collected) {
            suggestion = .deliver(request: request.id)
            detail = store.suggestionText(suggestion)
        } else if store.guideStep == nil, let building, store.engine.isBuildingAvailable(building, state),
                  store.engine.remainingCost(building, state).items.contains(where: { collected[$0.item, default: 0] > 0 }) {
            suggestion = .restore(building: building.id)
            detail = L("away.contribute", store.t(building.name))
        } else {
            suggestion = store.engine.suggestion(state)
            detail = store.suggestionText(suggestion)
        }
        return PaperCard(padding: 12) {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 10) {
                    ArtImage(name: store.suggestionArt(suggestion)).frame(width: 40, height: 40).clipShape(Circle())
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(L("home.suggested")).font(.caption.weight(.semibold)).foregroundStyle(Brand.Palette.inkSoft)
                        Text(detail).font(.subheadline.weight(.semibold)).foregroundStyle(Brand.Palette.ink)
                    }
                }
                Button(L("sug.go")) {
                    store.awayNextStep = suggestion
                    dismiss()
                }
                .buttonStyle(SoftButtonStyle())
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func section<C: View>(_ title: String, @ViewBuilder _ c: () -> C) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionTitle(text: title)
            c()
        }
    }

    private func line(_ icon: String, _ symbol: String, _ text: String) -> some View {
        HStack(spacing: 10) {
            GameIcon(name: icon, fallback: symbol, size: 28, tint: Brand.Palette.moss)
            Text(text).font(.subheadline.weight(.semibold)).foregroundStyle(Brand.Palette.ink)
        }
    }

    private func notice(_ text: String, symbol: String) -> some View {
        Label { Text(text).font(.footnote) } icon: { Image(systemName: symbol) }
            .foregroundStyle(Brand.Palette.inkSoft)
            .padding(10)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 12).fill(Brand.Palette.paperDeep.opacity(0.6)))
    }
}
