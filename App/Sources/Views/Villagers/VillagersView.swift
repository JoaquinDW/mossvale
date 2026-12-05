import SwiftUI
import MossvaleEngine

struct VillagersView: View {
    @Environment(GameStore.self) private var store

    var body: some View {
        NavigationStack {
            ScrollView {
                if let s = store.state {
                    VStack(spacing: 14) {
                        ForEach(Array(store.content.villagers.enumerated()), id: \.element.id) { i, v in
                            VillagerCard(villager: v, state: s)
                                .cascade(i)
                                .coachTarget(i == 0 ? "villager.first" : "villager.\(v.id)")
                        }
                    }
                    .padding()
                }
            }
            .onAppear { store.coach.start(.villagers) }
            .environment(\.onDark, true)
            .background(BoardBackground())
            .navigationTitle(L("vill.title"))
            .sheet(item: Binding(get: { store.farmSheetOpen ? nil : store.selectedVillager.map(IDWrap.init) }, set: { store.selectedVillager = $0?.id })) { w in
                VillagerSheet(villagerID: w.id)
            }
        }
    }
}

struct FriendshipHearts: View {
    let level: Int
    var max = 5
    var body: some View {
        HStack(spacing: 2) {
            ForEach(0..<max, id: \.self) { i in
                Image(systemName: i < level ? "heart.fill" : "heart").font(.caption).foregroundStyle(i < level ? Color(hex: 0xC8463A) : Brand.Palette.inkSoft.opacity(0.6))
            }
        }
        .accessibilityElement()
        .accessibilityLabel("\(L("vill.friendship")) \(level)/\(max)")
    }
}

struct VillagerCard: View {
    @Environment(GameStore.self) private var store
    let villager: VillagerDef
    let state: GameState

    var body: some View {
        let present = store.engine.isVillagerPresent(villager, state)
        let active = store.engine.activeRequests(state)
        let next = store.engine.nextRequest(villager.id, state)
        PaperCard(padding: 12) {
            VStack(alignment: .leading, spacing: 10) {
                Button { store.selectedVillager = villager.id } label: {
                    HStack(spacing: 12) {
                        ArtImage(name: villager.art, contentMode: .fill).frame(width: 60, height: 60).clipShape(Circle())
                            .overlay(Circle().strokeBorder(Brand.Palette.gold, lineWidth: 2))
                            .saturation(present ? 1 : 0).opacity(present ? 1 : 0.5)
                            .accessibilityHidden(true)
                        VStack(alignment: .leading, spacing: 3) {
                            Text(villager.name).font(Brand.Typeface.title(.headline)).foregroundStyle(Brand.Palette.ink)
                            Text(store.t(villager.role)).font(.caption).foregroundStyle(Brand.Palette.inkSoft)
                            FriendshipHearts(level: store.engine.friendshipLevel(villager.id, state))
                        }
                        Spacer()
                        Image(systemName: "chevron.right").foregroundStyle(Brand.Palette.inkSoft)
                    }
                }
                .buttonStyle(.plain)
                if let g = state.gifts.first(where: { $0.villager == villager.id }) { VillagerGiftRow(gift: g) }
                if !present {
                    if let lock = store.engine.requirementsMet(villager.requires, state) {
                        Label(L("vill.arrives", store.lockText(lock).lowercased()), systemImage: "clock").font(.footnote).foregroundStyle(Brand.Palette.inkSoft)
                    }
                } else if let (r, lock) = next {
                    if let lock {
                        VStack(alignment: .leading, spacing: 4) {
                            ChapterHeader(request: r, state: state).opacity(0.7)
                            Label(L("story.locked", store.lockText(lock)), systemImage: "lock").font(.footnote).foregroundStyle(Brand.Palette.inkSoft)
                        }
                    } else if active.contains(where: { $0.id == r.id }) {
                        RequestBlock(request: r, state: state, compact: true)
                    } else {
                        Label(L("vill.waiting"), systemImage: "hourglass").font(.footnote).foregroundStyle(Brand.Palette.inkSoft)
                    }
                } else {
                    Label(L("vill.done"), systemImage: "heart.circle").font(.footnote).foregroundStyle(Brand.Palette.moss)
                }
            }
        }
    }
}

struct RequestBlock: View {
    @Environment(GameStore.self) private var store
    let request: RequestDef
    let state: GameState
    /// On the villager list: only the last line of the scene (the ask). The sheet shows it all.
    var compact = false
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            ChapterHeader(request: request, state: state)
            if let ch = store.engine.chapter(request.id) {
                DialogueScene(lines: compact ? Array(ch.intro.suffix(1)) : ch.intro)
            } else {
                Text("“\(store.t(request.line))”").font(.subheadline).italic().foregroundStyle(Brand.Palette.ink)
            }
            ForEach(request.items, id: \.item) { i in ItemQtyRow(item: i.item, need: i.qty, have: state.count(i.item)) }
            ForEach(request.items.filter { state.count($0.item) < $0.qty }, id: \.item) { i in
                if let src = store.source(of: i.item) {
                    Button {
                        store.fetch(i.item, missing: i.qty - state.count(i.item))
                    } label: {
                        Label(store.fetchLabel(i.item, src).text, systemImage: store.fetchLabel(i.item, src).symbol)
                    }
                    .buttonStyle(SoftButtonStyle(color: Brand.Palette.amber))
                }
            }
            FlowLayout(spacing: 10) {
                Text(L("vill.rewards")).font(.caption.weight(.semibold)).foregroundStyle(Brand.Palette.inkSoft)
                CoinLabel(amount: request.rewards.coins).font(.caption)
                ForEach(request.rewards.xp, id: \.skill) { x in
                    Text("\(L("xp", x.amount.formatted())) \(store.skillName(x.skill))").font(.caption)
                }
                Text(L("reward.friendship", request.rewards.friendship)).font(.caption).foregroundStyle(Brand.Palette.terracotta)
                Text(L("reward.renown", store.engine.renownFor(request))).font(.caption.weight(.semibold)).foregroundStyle(Brand.Palette.amber)
            }
            let can = store.engine.canDeliver(request, state)
            Button(can ? L("vill.deliver") : L("vill.notyet")) { store.deliver(request) }
                .buttonStyle(PrimaryButtonStyle(color: can ? Brand.Palette.terracotta : Brand.Palette.line))
                .disabled(!can)
            if !can { HStack { Spacer(); PinGoalButton(goal: .request(request.id)) } }
        }
    }
}

struct VillagerSheet: View {
    @Environment(GameStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    let villagerID: String
    var body: some View {
        if let v = store.content.villagerByID[villagerID], let s = store.state {
            let fl = store.engine.friendshipLevel(v.id, s)
            NavigationStack {
                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        HStack(spacing: 16) {
                            ArtImage(name: v.art, contentMode: .fill).frame(width: 120, height: 120).clipShape(RoundedRectangle(cornerRadius: 18))
                                .overlay(RoundedRectangle(cornerRadius: 18).strokeBorder(Brand.Palette.gold, lineWidth: 2.5))
                                .accessibilityHidden(true)
                            VStack(alignment: .leading, spacing: 6) {
                                Text(v.name).font(Brand.Typeface.display(.title))
                                Text(store.t(v.role)).font(.subheadline).foregroundStyle(Brand.Palette.inkSoft)
                                FriendshipHearts(level: fl)
                            }
                        }
                        Text(store.t(v.personality)).font(.body).foregroundStyle(Brand.Palette.ink)
                        if let g = s.gifts.first(where: { $0.villager == v.id }) { VillagerGiftRow(gift: g) }
                        if let (r, lock) = store.engine.nextRequest(v.id, s) {
                            if lock == nil, store.engine.activeRequests(s).contains(where: { $0.id == r.id }) {
                                PaperCard { RequestBlock(request: r, state: s) }
                            } else if let lock {
                                PaperCard(padding: 12) {
                                    VStack(alignment: .leading, spacing: 6) {
                                        ChapterHeader(request: r, state: s).opacity(0.7)
                                        Label(L("story.locked", store.lockText(lock)), systemImage: "lock").font(.footnote).foregroundStyle(Brand.Palette.inkSoft)
                                    }
                                }
                            }
                        }
                        StoryArcCard(villager: v, state: s)
                        if store.engine.isVillagerPresent(v, s) { VillagerGiftsInfo(villager: v, state: s) }
                        SectionTitle(text: L("vill.beats"))
                        ForEach(v.friendship, id: \.level) { f in
                            let reached = fl >= f.level
                            PaperCard(padding: 12) {
                                VStack(alignment: .leading, spacing: 6) {
                                    HStack { FriendshipHearts(level: f.level); Spacer(); if !reached { Image(systemName: "lock.fill").foregroundStyle(Brand.Palette.inkSoft) } }
                                    if let line = f.line { Text(reached ? "“\(store.t(line))”" : "…").font(.subheadline).italic() }
                                    if let r = f.reward { Text(rewardText(r)).font(.caption.weight(.semibold)).foregroundStyle(reached ? Brand.Palette.moss : Brand.Palette.inkSoft) }
                                }
                            }
                            .opacity(reached ? 1 : 0.6)
                        }
                    }
                    .padding(20)
                }
                .gameSheetPlain()
            }
        }
    }

    private func rewardText(_ r: Reward) -> String {
        switch r.type {
        case "coins": return L("reward.coins", (r.amount ?? 0).formatted())
        case "recipe": return L("reward.recipe", store.activityName(r.id ?? ""))
        case "pet": return L("reward.pet", store.t(store.content.pets.first { $0.id == r.id }?.name))
        case "cosmetic": return L("reward.cosmetic", store.t(store.content.cosmetics.first { $0.id == r.id }?.name))
        case "item": return L("reward.item", r.amount ?? 1, store.itemName(r.id ?? ""))
        default: return ""
        }
    }
}
