import SwiftUI
import MossvaleEngine

struct BuildingSheet: View {
    @Environment(GameStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    let buildingID: String

    var body: some View {
        if let b = store.content.buildingByID[buildingID], let s = store.state {
            let restored = s.isRestored(b.id)
            let deposits = s.buildings[b.id] ?? BuildingProgress()
            NavigationStack {
                ScrollView {
                    VStack(alignment: .leading, spacing: 14) {
                        ZStack {
                            RadialGradient(colors: [Color(hex: 0x2B5653), Brand.Palette.backdropDeep], center: .center, startRadius: 10, endRadius: 220)
                            ArtImage(name: store.buildingTileArt(b.id, restored: restored))
                                .ruined(!restored && !store.buildingTileArt(b.id, restored: false).hasSuffix("_ruined"))
                                .padding(12)
                                .shadow(color: .black.opacity(0.5), radius: 10, y: 6)
                        }
                        .frame(height: restored ? 210 : 280)
                        .clipShape(RoundedRectangle(cornerRadius: Brand.Metrics.corner, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: Brand.Metrics.corner, style: .continuous).strokeBorder(Brand.Palette.woodLight, lineWidth: 2))
                        .accessibilityLabel(L(restored ? "a11y.restored" : "a11y.ruined", store.t(b.name)))
                        HStack {
                            Text(store.t(b.name)).font(Brand.Typeface.display(.title)).foregroundStyle(Brand.Palette.ink)
                            Spacer()
                            Text(restored ? L("bld.restored") : L("bld.ruined")).font(.caption.weight(.bold)).foregroundStyle(Brand.Palette.creamText)
                                .padding(.horizontal, 10).padding(.vertical, 4)
                                .background(Capsule().fill(restored ? Brand.Palette.moss : Brand.Palette.woodLight))
                        }
                        // Restored: the next upgrade is the actionable part, so it comes first.
                        if restored { UpgradePanel(building: b, state: s) }
                        if restored {
                            Text(store.t(b.story)).font(.body).italic().foregroundStyle(Brand.Palette.inkSoft)
                        }
                        PaperCard {
                            VStack(alignment: .leading, spacing: 10) {
                                SectionTitle(text: restored ? L("bld.unlocked") : L("bld.unlocks"))
                                RestorationPreviewList(building: b)
                            }
                        }
                        if !restored {
                            HStack { Spacer(); PinGoalButton(goal: .building(b.id)) }
                            if let lock = store.engine.requirementsMet(b.requires, s) {
                                HStack(spacing: 8) {
                                    GameIcon(name: "ui_lock", fallback: "lock.fill", size: 22)
                                    Text(store.lockText(lock)).font(.subheadline.weight(.semibold)).foregroundStyle(Brand.Palette.inkSoft)
                                }
                            }
                            PaperCard {
                                VStack(alignment: .leading, spacing: 10) {
                                    SectionTitle(text: L("bld.materials"),
                                                 trailing: L("bld.progress", "\(Int(store.engine.buildingProgress(b, s) * 100))%"))
                                    ForEach(b.cost.items, id: \.item) { c in
                                        let dep = deposits.deposited[c.item] ?? 0
                                        VStack(alignment: .leading, spacing: 4) {
                                            ItemQtyRow(item: c.item, need: c.qty, have: dep + s.count(c.item))
                                            LevelBar(progress: Double(dep) / Double(c.qty), tint: Brand.Palette.gold, height: 6, label: L("bld.brought"))
                                        }
                                    }
                                    HStack(spacing: 10) {
                                        GameIcon(name: "ui_coin", fallback: "circle.circle.fill", size: 34)
                                        Text(L("bld.coins")).font(.subheadline.weight(.semibold)).foregroundStyle(Brand.Palette.ink)
                                        Spacer()
                                        Text("\(min(b.cost.coins, deposits.coinsDeposited + s.coins).formatted()) / \(b.cost.coins.formatted())")
                                            .font(Brand.Typeface.number(.subheadline)).foregroundStyle(Brand.Palette.ink)
                                    }
                                }
                            }
                            if store.engine.isBuildingAvailable(b, s) {
                                Button(store.engine.canRestore(b, s) ? L("bld.restore") : L("bld.contribute")) {
                                    store.contribute(b)
                                    if store.state?.isRestored(b.id) == true { dismiss() }
                                }
                                .buttonStyle(PrimaryButtonStyle(color: store.engine.canRestore(b, s) ? Brand.Palette.terracotta : Brand.Palette.moss))
                            }
                        }
                    }
                    .padding(16)
                }
                .gameSheetPlain()
            }
        }
    }
}

/// Levels 2–5 of a restored building: stars, active bonuses, what the next level gives and costs.
struct UpgradePanel: View {
    @Environment(GameStore.self) private var store
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let building: BuildingDef
    let state: GameState
    @State private var burst = 0
    @State private var pop = false

    var body: some View {
        let lvl = store.engine.buildingLevel(building.id, state)
        let maxLvl = store.engine.maxBuildingLevel(building)
        PaperCard {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    SectionTitle(text: L("bld.upgrade"))
                    LevelStars(level: lvl, max: maxLvl, size: 18)
                        .scaleEffect(pop ? 1.25 : 1)
                        .overlay { if burst > 0 && !reduceMotion { Sparkles().scaleEffect(0.35).id(burst) } }
                }
                Text(L("bld.level", lvl, maxLvl)).font(.caption.weight(.bold)).foregroundStyle(Brand.Palette.inkSoft)
                let active = Self.merged((building.upgrades ?? []).filter { $0.level <= lvl }.flatMap(\.effects))
                if !active.isEmpty {
                    Text(L("bld.bonuses")).font(.caption.weight(.bold)).foregroundStyle(Brand.Palette.inkSoft)
                    ForEach(Array(active.enumerated()), id: \.offset) { _, e in
                        Label(store.unlockText(e), systemImage: "checkmark.seal.fill").font(.subheadline).foregroundStyle(Brand.Palette.moss)
                    }
                }
                if let next = store.engine.nextUpgrade(building, state) {
                    Divider().overlay(Brand.Palette.line)
                    Text(L("bld.upgrade.gives", next.level)).font(.caption.weight(.bold)).foregroundStyle(Brand.Palette.inkSoft)
                    ForEach(Array(next.effects.enumerated()), id: \.offset) { _, e in
                        HStack(spacing: 8) {
                            GameIcon(name: "ui_xp", fallback: "arrow.up.circle.fill", size: 22)
                            Text(store.unlockText(e)).font(.subheadline.weight(.bold)).foregroundStyle(Brand.Palette.ink)
                        }
                    }
                    ForEach(next.cost.items, id: \.item) { c in ItemQtyRow(item: c.item, need: c.qty, have: state.count(c.item)) }
                    HStack(spacing: 10) {
                        GameIcon(name: "ui_coin", fallback: "circle.circle.fill", size: 34)
                        Text(L("bld.coins")).font(.subheadline.weight(.semibold)).foregroundStyle(Brand.Palette.ink)
                        Spacer()
                        Text("\(min(state.coins, next.cost.coins).formatted()) / \(next.cost.coins.formatted())")
                            .font(Brand.Typeface.number(.subheadline))
                            .foregroundStyle(state.coins >= next.cost.coins ? Brand.Palette.moss : Brand.Palette.inkSoft)
                    }
                    Button(L("bld.upgrade.to", next.level)) { store.upgrade(building) }
                        .buttonStyle(PrimaryButtonStyle(color: Brand.Palette.amber))
                        .disabled(!store.engine.canUpgrade(building, state))
                } else {
                    Label(L("bld.upgrade.max"), systemImage: "crown.fill").font(.subheadline.weight(.bold)).foregroundStyle(Brand.Palette.amber)
                }
            }
        }
        .onChange(of: lvl) { old, new in
            handleLevelChange(old: old, new: new)
        }
    }

    /// Sums numeric bonuses of the same kind and target ("+5%" twice reads as "+10%").
    static func merged(_ effects: [Unlock]) -> [Unlock] {
        var out: [Unlock] = []
        for e in effects {
            if e.value != nil,
               let i = out.firstIndex(where: { $0.type == e.type && $0.skill == e.skill && $0.zone == e.zone && $0.value != nil }) {
                out[i].value = (out[i].value ?? 0) + (e.value ?? 0)
            } else {
                out.append(e)
            }
        }
        return out
    }

    private func handleLevelChange(old: Int, new: Int) {
        guard new > old else { return }
        burst += 1
        if reduceMotion { return }
        withAnimation(.spring(response: 0.25, dampingFraction: 0.5)) { pop = true }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { withAnimation(.easeOut(duration: 0.3)) { pop = false } }
    }
}

/// Row of small gold stars for a building's level.
struct LevelStars: View {
    let level: Int
    let max: Int
    var size: CGFloat = 12
    var body: some View {
        HStack(spacing: 1) {
            ForEach(1...Swift.max(1, max), id: \.self) { i in
                Image(systemName: i <= level ? "star.fill" : "star")
                    .font(.system(size: size, weight: .bold))
                    .foregroundStyle(i <= level ? Brand.Palette.goldLight : Brand.Palette.inkSoft.opacity(0.5))
            }
        }
        .accessibilityElement()
        .accessibilityLabel(L("bld.level", level, max))
    }
}

/// The big emotional moment: the ruined tile dissolves into the restored one, a warm glow, the story is told.
struct RestorationMomentView: View {
    @Environment(GameStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let buildingID: String
    @State private var progress: Double = 0
    @State private var showText = false

    var body: some View {
        if let b = store.content.buildingByID[buildingID] {
            // Scrolls, so the story and everything that opened always fit; the button stays at the bottom.
            ScrollView {
                VStack(spacing: 16) {
                    ZStack {
                        Circle().fill(RadialGradient(colors: [Brand.Palette.goldLight.opacity(0.55 * progress), .clear], center: .center, startRadius: 10, endRadius: 170))
                            .frame(width: 340, height: 340)
                        ArtImage(name: store.buildingTileArt(b.id, restored: false))
                            .ruined(!store.buildingTileArt(b.id, restored: false).hasSuffix("_ruined"))
                            .opacity(1 - progress)
                        ArtImage(name: "building_\(b.id)")
                            .opacity(progress)
                            .scaleEffect(0.96 + 0.04 * progress)
                        if !reduceMotion && progress >= 1 { Sparkles() }
                    }
                    .frame(height: 250)
                    .padding(.horizontal)
                    .padding(.top, 24)
                    .accessibilityHidden(true)
                    VStack(spacing: 10) {
                        Text(L("bld.moment", store.t(b.name))).font(Brand.Typeface.display(.title)).foregroundStyle(Brand.Palette.goldLight)
                            .multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
                        Text(store.t(b.story)).font(.body).italic().multilineTextAlignment(.center).foregroundStyle(Brand.Palette.creamText)
                            .fixedSize(horizontal: false, vertical: true)
                        if let r = store.content.moments?.restorations[b.id], let v = store.content.villagerByID[r.villager] {
                            HStack(alignment: .top, spacing: 12) {
                                ArtImage(name: v.art, contentMode: .fill).frame(width: 56, height: 56).clipShape(Circle())
                                    .overlay(Circle().strokeBorder(Brand.Palette.goldLight, lineWidth: 2))
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(v.name).font(Brand.Typeface.title(.headline)).foregroundStyle(Brand.Palette.goldLight)
                                    Text("«\(store.t(r.line))»").font(.callout).foregroundStyle(Brand.Palette.creamText)
                                        .fixedSize(horizontal: false, vertical: true)
                                }
                                Spacer(minLength: 0)
                            }
                            .padding(14)
                            .background(RoundedRectangle(cornerRadius: 16).fill(.black.opacity(0.25)))
                            .accessibilityElement(children: .combine)
                        }
                        VStack(alignment: .leading, spacing: 8) {
                            Text(L("bld.now")).font(Brand.Typeface.title(.headline)).foregroundStyle(Brand.Palette.goldLight)
                            RestorationPreviewList(building: b, onDark: true)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(14)
                        .background(RoundedRectangle(cornerRadius: 16).fill(.black.opacity(0.25)))
                        .padding(.top, 4)
                    }
                    .padding(.horizontal, 22)
                    .opacity(showText ? 1 : 0)
                }
                .padding(.bottom, 16)
            }
            .scrollIndicators(.hidden)
            .background(BoardBackground())
            .safeAreaInset(edge: .bottom) {
                VStack(spacing: 8) {
                    // What this opens, one tap away: the first outing to a new place.
                    if let zone = b.unlocks.first(where: { $0.type == "zone" })?.zone, let space = store.space(forZone: zone) {
                        Button {
                            dismiss()
                            DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { store.openFarm(space) }
                        } label: { Text(L("moment.chain.zone", store.zoneName(zone))).frame(maxWidth: .infinity) }
                        .buttonStyle(PrimaryButtonStyle())
                        Button(L("continue")) { dismiss() }
                            .font(.headline).foregroundStyle(Brand.Palette.creamText)
                            .padding(.vertical, 6)
                    } else {
                        Button(L("continue")) { dismiss() }.buttonStyle(PrimaryButtonStyle())
                    }
                }
                .padding(.horizontal, 24).padding(.top, 18).padding(.bottom, 8)
                .frame(maxWidth: .infinity)
                .background(LinearGradient(colors: [Brand.Palette.backdropDeep.opacity(0), Brand.Palette.backdropDeep.opacity(0.95), Brand.Palette.backdropDeep],
                                           startPoint: .top, endPoint: .bottom).ignoresSafeArea())
                .opacity(showText ? 1 : 0)
            }
            .onAppear {
                if reduceMotion { progress = 1; showText = true; return }
                withAnimation(.easeInOut(duration: 2.0).delay(0.4)) { progress = 1 }
                withAnimation(.easeOut(duration: 0.8).delay(1.8)) { showText = true }
            }
        }
    }
}

/// A short burst of warm sparkles (finite: no idle animation left running).
struct Sparkles: View {
    @State private var go = false
    var body: some View {
        ZStack {
            ForEach(0..<16, id: \.self) { i in
                let angle = Double(i) / 16 * 2 * .pi
                Image(systemName: i % 3 == 0 ? "sparkle" : "star.fill")
                    .font(.system(size: CGFloat(10 + (i % 4) * 4)))
                    .foregroundStyle(i % 2 == 0 ? Brand.Palette.goldLight : Brand.Palette.creamText)
                    .offset(x: go ? cos(angle) * 170 : 0, y: go ? sin(angle) * 130 : 0)
                    .opacity(go ? 0 : 1)
            }
        }
        .onAppear { withAnimation(.easeOut(duration: 1.6)) { go = true } }
        .allowsHitTesting(false)
    }
}

/// What restoring a building opens, in plain words: new places and their crafts, who moves in,
/// new activities and recipes (as pictures), what can be restored next, and the bonuses.
struct RestorationPreviewList: View {
    @Environment(GameStore.self) private var store
    let building: BuildingDef
    var onDark = false

    private var text: Color { onDark ? Brand.Palette.creamText : Brand.Palette.ink }
    private var soft: Color { onDark ? Brand.Palette.creamText.opacity(0.75) : Brand.Palette.inkSoft }

    var body: some View {
        let p = store.engine.restorationPreview(building)
        VStack(alignment: .leading, spacing: 12) {
            ForEach(p.places, id: \.zone) { place in
                row(art: "zone_\(place.zone)", round: false,
                    title: L("prev.place", store.zoneName(place.zone)),
                    sub: L("prev.place.sub", store.joined(place.skills.map(store.skillName)), place.activities))
            }
            ForEach(p.villagers, id: \.self) { v in
                row(art: "villager_\(v)", round: true,
                    title: L("prev.villager", store.villagerName(v)),
                    sub: store.t(store.content.villagerByID[v]?.role))
            }
            if !p.activities.isEmpty {
                let outs = uniqueOutputs(p.activities)
                VStack(alignment: .leading, spacing: 6) {
                    Text(L("prev.acts", p.activities.count)).font(.subheadline.weight(.bold)).foregroundStyle(text)
                    HStack(spacing: 6) {
                        ForEach(outs.prefix(6), id: \.self) { i in
                            ItemIcon(item: store.content.itemByID[i], size: 34)
                                .accessibilityLabel(store.itemName(i))
                        }
                        if outs.count > 6 {
                            Text(L("prev.more", outs.count - 6)).font(.caption.weight(.bold)).foregroundStyle(soft).lineLimit(1).fixedSize()
                        }
                    }
                }
            }
            ForEach(p.bonuses.indices, id: \.self) { i in
                HStack(spacing: 10) {
                    GameIcon(name: "ui_star", fallback: "sparkle", size: 22)
                    Text(store.unlockText(p.bonuses[i])).font(.subheadline.weight(.semibold)).foregroundStyle(text)
                }
            }
            ForEach(p.nextBuildings, id: \.self) { nb in
                row(art: store.buildingTileArt(nb, restored: false), round: false,
                    title: L("prev.next", store.buildingName(nb)), sub: nil)
            }
        }
    }

    private func row(art: String, round: Bool, title: String, sub: String?) -> some View {
        HStack(spacing: 10) {
            Group {
                if round {
                    ArtImage(name: art, contentMode: .fill).frame(width: 44, height: 44).clipShape(Circle())
                        .overlay(Circle().strokeBorder(Brand.Palette.gold, lineWidth: 1.5))
                } else {
                    ArtImage(name: art).frame(width: 48, height: 48)
                }
            }
            .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.subheadline.weight(.bold)).foregroundStyle(text)
                if let sub, !sub.isEmpty { Text(sub).font(.caption).foregroundStyle(soft) }
            }
        }
        .accessibilityElement(children: .combine)
    }

    private func uniqueOutputs(_ acts: [ActivityDef]) -> [String] {
        var seen = Set<String>(), out: [String] = []
        for a in acts where seen.insert(a.primaryOutput).inserted { out.append(a.primaryOutput) }
        return out
    }
}
