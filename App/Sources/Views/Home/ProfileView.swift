import SwiftUI
import MossvaleEngine

/// You: the Valley level, and three pages: the collection book, your stats and your look. Settings and Pro
/// are at the bottom. Opened from the portrait on the farm.
struct ProfileView: View {
    @Environment(GameStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var page = Page.book
    @State private var showSettings = false
    @State private var showPaywall = false
    @State private var showValley = false

    enum Page: String, CaseIterable { case book, stats, look }

    var body: some View {
        NavigationStack {
            ScrollView {
                if let s = store.state {
                    VStack(alignment: .leading, spacing: 14) {
                        header(s)
                        // Gear and the talent tree live here now (they used to be under Crafts).
                        NavigationLink(value: GearView.route) { GearEntryCard(state: s) }.buttonStyle(.plain)
                        NavigationLink(value: TalentTreeView.route) { TalentEntryCard(state: s) }.buttonStyle(.plain)
                        picker
                        switch page {
                        case .book: CollectionBookContent(state: s)
                        case .stats: StatsPanel(state: s)
                        case .look: LookPanel(state: s)
                        }
                        HStack(spacing: 10) {
                            Button { showSettings = true } label: { Label(L("set.title"), systemImage: "gearshape.fill").frame(maxWidth: .infinity) }
                                .buttonStyle(SoftButtonStyle(color: Brand.Palette.woodLight))
                            if !s.isPro {
                                Button { showPaywall = true } label: { Label(L("pro.name"), systemImage: "crown.fill").frame(maxWidth: .infinity) }
                                    .buttonStyle(SoftButtonStyle(color: Brand.Palette.amber))
                            }
                        }
                    }
                    .padding(14)
                }
            }
            .gameSheet(L("profile.title"), icon: "ui_star", symbol: "person.crop.circle")
            .navigationDestination(for: String.self) { id in
                if id == GearView.route { GearView() } else if id == TalentTreeView.route { TalentTreeView() }
            }
            .sheet(isPresented: $showSettings) { SettingsView() }
            .sheet(isPresented: $showPaywall) { PaywallView() }
            .sheet(isPresented: $showValley) { ValleySheet() }
        }
    }

    private func header(_ s: GameState) -> some View {
        let lvl = store.engine.valleyLevel(s)
        let p = store.engine.valleyProgress(s)
        return PaperCard(padding: 12) {
            HStack(spacing: 14) {
                FarmerAvatar(state: s, size: 68)
                VStack(alignment: .leading, spacing: 6) {
                    Text(s.farmerName).font(Brand.Typeface.title(.title3)).foregroundStyle(Brand.Palette.ink)
                    Text(L("valley.level", lvl) + " · " + L("profile.renown", s.renown.formatted()))
                        .font(.caption.weight(.semibold)).foregroundStyle(Brand.Palette.inkSoft)
                    LevelBar(progress: p.span.map { Double(p.into) / Double(max(1, $0)) } ?? 1, tint: Brand.Palette.gold, height: 8, label: L("valley.level", lvl))
                    Button(L("profile.rewards")) { showValley = true }
                        .font(.caption.weight(.heavy)).foregroundStyle(Brand.Palette.moss)
                }
            }
        }
    }

    private var picker: some View {
        HStack(spacing: 8) {
            ForEach(Page.allCases, id: \.self) { p in
                let on = page == p
                Button { withAnimation(.snappy) { page = p }; store.feedback.play(.tap) } label: {
                    Text(L("profile.\(p.rawValue)")).font(.subheadline.weight(.bold))
                        .foregroundStyle(on ? Brand.Palette.creamText : Brand.Palette.ink)
                        .frame(maxWidth: .infinity).padding(.vertical, 9)
                        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(on ? Brand.Palette.moss : Brand.Palette.paperDeep.opacity(0.6)))
                        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(on ? Brand.Palette.goldLight : Brand.Palette.line.opacity(0.7), lineWidth: 1.5))
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(on ? .isSelected : [])
            }
        }
    }
}

/// Plain numbers about your valley, all read from the save.
struct StatsPanel: View {
    @Environment(GameStore.self) private var store
    let state: GameState

    var body: some View {
        let s = state
        let days = max(1, (Calendar.current.dateComponents([.day], from: s.createdAt, to: .now).day ?? 0) + 1)
        let restored = store.content.buildings.filter { s.isRestored($0.id) }.count
        let friends = store.content.villagers.filter { store.engine.friendshipLevel($0.id, s) > 0 }.count
        let tiles: [(String, String, String)] = [
            ("ui_hourglass", L("stats.days"), days.formatted()),
            ("ui_xp", L("stats.actions"), s.totalActions.formatted()),
            ("ui_hammer", L("stats.buildings"), "\(restored)/\(store.content.buildings.count)"),
            ("ui_star", L("stats.found"), "\(s.discovered.count)/\(store.content.items.count)"),
            ("ui_scroll", L("stats.requests"), "\(s.completedRequests.count)/\(store.content.requests.count)"),
            ("ui_heart", L("stats.friends"), "\(friends)/\(store.content.villagers.count)"),
            ("bed_grown", L("stats.harvests"), s.gardenHarvests.formatted()),
            ("stove_cooking", L("stats.pots"), s.potsCooked.formatted()),
            ("ui_order_board", L("stats.orders"), s.ordersFilled.formatted()),
            ("skill_fishing", L("stats.casts"), "\(s.perfectCasts)/\(s.casts)"),
            ("ui_coin", L("stats.coins"), s.coins.formatted()),
        ]
        VStack(alignment: .leading, spacing: 12) {
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)], spacing: 8) {
                ForEach(tiles, id: \.1) { icon, label, value in
                    PaperCard(padding: 10) {
                        HStack(spacing: 8) {
                            GameIcon(name: icon, fallback: "circle", size: 30)
                            VStack(alignment: .leading, spacing: 1) {
                                Text(label).font(.caption).foregroundStyle(Brand.Palette.inkSoft).lineLimit(1).minimumScaleFactor(0.8)
                                Text(value).font(Brand.Typeface.number(.headline)).foregroundStyle(Brand.Palette.ink)
                            }
                            Spacer(minLength: 0)
                        }
                    }
                    .accessibilityElement(children: .combine)
                }
            }
            SectionTitle(text: L("stats.skills"), trailing: L("skills.total", store.engine.totalLevel(s)))
            PaperCard(padding: 10) {
                VStack(spacing: 8) {
                    ForEach(store.content.skills) { sk in
                        let lv = store.engine.level(sk.id, s)
                        HStack(spacing: 8) {
                            GameIcon(name: "skill_\(sk.id)", fallback: sk.symbol, size: 24)
                            Text(store.skillName(sk.id)).font(.subheadline).foregroundStyle(Brand.Palette.ink).frame(width: 96, alignment: .leading)
                            LevelBar(progress: Double(lv) / Double(store.content.xpTable.maxLevel), tint: Brand.Palette.skill(sk.id), height: 7, label: store.skillName(sk.id))
                            Text("\(lv)").font(Brand.Typeface.number(.subheadline)).foregroundStyle(Brand.Palette.ink).frame(width: 28, alignment: .trailing)
                        }
                    }
                }
            }
        }
    }
}

/// Outfit and companion.
struct LookPanel: View {
    @Environment(GameStore.self) private var store
    let state: GameState

    var body: some View {
        let s = state
        let owned = store.content.cosmetics.filter { s.cosmetics.contains($0.id) || store.purchases.ownedCosmetics.contains($0.id) }
        let pets = store.content.pets.filter { s.pets.contains($0.id) }
        VStack(alignment: .leading, spacing: 10) {
            PaperCard(padding: 12) {
                HStack(spacing: 12) {
                    ArtImage(name: "char_farmer_idle").frame(width: 60, height: 84)
                    VStack(alignment: .leading, spacing: 4) {
                        Text(L("set.outfit")).font(.caption.weight(.bold)).foregroundStyle(Brand.Palette.inkSoft)
                        Picker(L("set.outfit"), selection: Binding(get: { s.equippedCosmetic ?? "" }, set: { store.equip(cosmetic: $0.isEmpty ? nil : $0) })) {
                            Text(L("set.none")).tag("")
                            ForEach(owned) { c in Text(store.t(c.name)).tag(c.id) }
                        }
                        .tint(Brand.Palette.moss)
                    }
                    Spacer(minLength: 0)
                }
            }
            PaperCard(padding: 12) {
                HStack(spacing: 12) {
                    ArtImage(name: s.activePet.map { "pet_\($0)" } ?? "ui_heart").frame(width: 60, height: 60)
                    VStack(alignment: .leading, spacing: 4) {
                        Text(L("set.companion")).font(.caption.weight(.bold)).foregroundStyle(Brand.Palette.inkSoft)
                        Picker(L("set.companion"), selection: Binding(get: { s.activePet ?? "" }, set: { store.choose(pet: $0.isEmpty ? nil : $0) })) {
                            Text(L("set.none")).tag("")
                            ForEach(pets) { p in Text(store.t(p.name)).tag(p.id) }
                        }
                        .tint(Brand.Palette.moss)
                    }
                    Spacer(minLength: 0)
                }
            }
        }
    }
}
