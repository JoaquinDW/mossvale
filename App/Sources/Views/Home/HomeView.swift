import SwiftUI
import MossvaleEngine

struct HomeView: View {
    @Environment(GameStore.self) private var store

    var body: some View {
        @Bindable var store = store
        NavigationStack {
            ScrollView {
                if let s = store.state {
                    VStack(alignment: .leading, spacing: 14) {
                        ResourceBar(state: s)
                        ValleyBoard(state: s)
                        ActivityPanel(slot: 0)
                        helperSlot(s)
                        SuggestionCard(suggestion: store.engine.suggestion(s))
                        NextGoalCard(state: s)
                        RequestsPreview(state: s)
                    }
                    .padding(.horizontal, 12)
                    .padding(.bottom, 24)
                    .environment(\.onDark, true)
                }
            }
            .scrollIndicators(.hidden)
            .background(BoardBackground())
            .toolbar(.hidden, for: .navigationBar)
            .sheet(item: Binding(get: { store.selectedBuilding.map(IDWrap.init) }, set: { store.selectedBuilding = $0?.id })) { w in
                BuildingSheet(buildingID: w.id)
            }
        }
    }

    @ViewBuilder private func helperSlot(_ s: GameState) -> some View {
        if s.isPro {
            ActivityPanel(slot: 1)
        } else {
            Button { store.showPaywall = true } label: {
                HStack(spacing: 12) {
                    ArtImage(name: "char_helper_idle").frame(width: 44, height: 52).opacity(0.85)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(L("home.helper.add")).font(.subheadline.weight(.bold)).foregroundStyle(Brand.Palette.creamText)
                        Text(L("home.helper.add.sub")).font(.caption).foregroundStyle(Brand.Palette.creamText.opacity(0.75))
                    }
                    Spacer()
                    Image(systemName: "plus.circle.fill").font(.title2).foregroundStyle(Brand.Palette.goldLight)
                }
                .padding(10)
                .background(RoundedRectangle(cornerRadius: Brand.Metrics.corner).fill(.black.opacity(0.18)))
                .overlay(RoundedRectangle(cornerRadius: Brand.Metrics.corner).strokeBorder(style: StrokeStyle(lineWidth: 1.5, dash: [6, 4])).foregroundStyle(Brand.Palette.gold.opacity(0.6)))
            }
            .buttonStyle(.plain)
        }
    }
}

// MARK: - Top bar

struct ResourceBar: View {
    @Environment(GameStore.self) private var store
    let state: GameState
    var body: some View {
        WoodBar {
            HStack {
                CoinLabel(amount: state.coins)
                    .padding(.horizontal, 10).padding(.vertical, 6)
                    .background(Capsule().fill(.black.opacity(0.25)))
                Spacer()
                VStack(spacing: 0) {
                    Text(state.farmerName).font(Brand.Typeface.title(.subheadline)).foregroundStyle(Brand.Palette.creamText).lineLimit(1)
                    Text(L("skills.total", store.engine.totalLevel(state))).font(.caption2.weight(.semibold)).foregroundStyle(Brand.Palette.goldLight)
                }
                Spacer()
                Button { store.showSettings = true } label: {
                    GameIcon(name: "ui_gear", fallback: "gearshape.fill", size: 30, tint: Brand.Palette.goldLight)
                        .frame(width: 44, height: 44)
                }
                .accessibilityLabel(L("set.title"))
            }
            .padding(.horizontal, 10).padding(.vertical, 4)
        }
        .padding(.top, 4)
    }
}

// MARK: - The valley board

/// Offset hex rows of painted tiles. Buildings show their ruined or restored state; the farmer stands
/// on the tile of the zone they're working in. Layout comes from board.json.
struct ValleyBoard: View {
    @Environment(GameStore.self) private var store
    let state: GameState

    var body: some View {
        let rows = store.content.board.rows
        let cols = CGFloat(rows.map(\.count).max() ?? 5)
        let restored = store.content.buildings.filter { state.isRestored($0.id) }.count
        VStack(spacing: 6) {
            GeometryReader { g in
                let w = g.size.width / (cols * 0.9 + 0.15)
                ZStack(alignment: .topLeading) {
                    ForEach(Array(rows.enumerated()), id: \.offset) { r, row in
                        ForEach(Array(row.enumerated()), id: \.offset) { c, raw in
                            let x = CGFloat(c) * w * 0.9 + (r % 2 == 1 ? w * 0.45 : 0)
                            let y = CGFloat(r) * w * 0.5
                            tile(BoardDef.parse(raw), size: w)
                                .frame(width: w, height: w)
                                .offset(x: x, y: y)
                                .zIndex(Double(r))
                        }
                    }
                }
            }
            .aspectRatio((cols * 0.9 + 0.15) / (CGFloat(rows.count - 1) * 0.5 + 1), contentMode: .fit)
            Text(L("home.restored.count", restored, store.content.buildings.count))
                .font(.footnote.weight(.semibold)).foregroundStyle(Brand.Palette.creamText.opacity(0.8))
        }
    }

    @ViewBuilder private func tile(_ cell: BoardDef.Cell, size w: CGFloat) -> some View {
        switch cell {
        case .building(let id):
            let b = store.content.buildingByID[id]
            let restored = state.isRestored(id)
            let available = b.map { store.engine.isBuildingAvailable($0, state) } ?? false
            let art = store.buildingTileArt(id, restored: restored)
            let hasRuinedArt = art.hasSuffix("_ruined")
            Button { store.selectedBuilding = id } label: {
                ZStack(alignment: .top) {
                    ArtImage(name: art)
                        .ruined(!restored && !hasRuinedArt)
                        .brightness(!restored && !available ? -0.08 : 0)
                    if available {
                        badge("ui_hammer", "hammer.fill", w).offset(y: -w * 0.08)
                    }
                }
                .contentShape(TileShape())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(L(restored ? "a11y.restored" : "a11y.ruined", b.map { store.t($0.name) } ?? id))
        case .zone(let z):
            let lock = store.engine.zoneLock(z, state)
            let here = state.slots.indices.filter { i in
                state.slots[i].currentActivity.flatMap { store.content.activityByID[$0]?.zone } == z
            }
            Button {
                if let sk = store.content.skills.first(where: { $0.zone == z }) { store.skillPath = [sk.id]; store.tab = .skills }
            } label: {
                ZStack(alignment: .top) {
                    ArtImage(name: "zone_\(z)")
                        .saturation(lock == nil ? 1 : 0.25)
                        .brightness(lock == nil ? 0 : -0.15)
                    if lock != nil { badge("ui_lock", "lock.fill", w).offset(y: -w * 0.05) }
                    ForEach(here, id: \.self) { i in
                        ArtImage(name: i == 0 ? "char_farmer_idle" : "char_helper_idle")
                            .frame(width: w * 0.36, height: w * 0.48)
                            .shadow(color: .black.opacity(0.5), radius: 2, y: 1)
                            .offset(x: i == 0 ? -w * 0.02 : w * 0.2, y: w * 0.12)
                    }
                }
                .contentShape(TileShape())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(store.zoneName(z) + (lock.map { ", " + store.lockText($0) } ?? ""))
        case .decor(let name):
            ArtImage(name: "tile_\(name)").allowsHitTesting(false).accessibilityHidden(true)
        case .empty:
            Color.clear
        }
    }

    private func badge(_ icon: String, _ symbol: String, _ w: CGFloat) -> some View {
        GameIcon(name: icon, fallback: symbol, size: w * 0.24, tint: Brand.Palette.creamText)
            .padding(w * 0.05)
            .background(Circle().fill(LinearGradient(colors: [Brand.Palette.woodLight, Brand.Palette.woodDark], startPoint: .top, endPoint: .bottom)))
            .overlay(Circle().strokeBorder(Brand.Palette.goldLight, lineWidth: 1.5))
            .shadow(color: .black.opacity(0.5), radius: 2, y: 1)
    }
}

/// Tap area of a painted tile: its top surface, not the transparent corners of the image.
struct TileShape: Shape {
    func path(in r: CGRect) -> Path {
        Path(ellipseIn: CGRect(x: r.minX + r.width * 0.06, y: r.minY + r.height * 0.08, width: r.width * 0.88, height: r.height * 0.62))
    }
}

// MARK: - Current activity

struct ActivityPanel: View {
    @Environment(GameStore.self) private var store
    let slot: Int

    var body: some View {
        if let s = store.state {
            let cur = store.engine.currentAction(slot: slot, s)
            PaperCard(padding: 12) {
                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 12) {
                        ZStack(alignment: .bottomTrailing) {
                            ItemIcon(item: cur.flatMap { store.activityIcon($0.activity) }, size: 58)
                                .frame(width: 64, height: 64)
                                .background(Circle().fill(Brand.Palette.paperDeep.opacity(0.7)))
                            ArtImage(name: slot == 0 ? "char_farmer_idle" : "char_helper_idle")
                                .frame(width: 26, height: 34).offset(x: 6, y: 4)
                        }
                        .accessibilityHidden(true)
                        VStack(alignment: .leading, spacing: 4) {
                            Text(cur.map { "\(store.t($0.activity.name)) · \(store.zoneName($0.activity.zone))" } ?? L("home.idle"))
                                .font(Brand.Typeface.title(.headline)).foregroundStyle(Brand.Palette.ink).lineLimit(2)
                            if let cur {
                                Text("\(store.skillName(cur.activity.skill)) · \(L("level", store.engine.level(cur.activity.skill, s))) · \(L("per.action", formatSeconds(cur.duration)))")
                                    .font(.caption.weight(.semibold)).foregroundStyle(Brand.Palette.inkSoft)
                                let start = s.lastSimulatedAt.addingTimeInterval(-cur.elapsed)
                                ActionProgress(start: start, end: start.addingTimeInterval(cur.duration), tint: Brand.Palette.skill(cur.activity.skill))
                                    .accessibilityLabel(store.t(cur.activity.name))
                            }
                        }
                        Spacer(minLength: 0)
                        Button {
                            if let sk = cur?.activity.skill { store.skillPath = [sk] }
                            store.tab = .skills
                        } label: {
                            Image(systemName: cur == nil ? "play.fill" : "arrow.triangle.2.circlepath")
                                .font(.title3.weight(.bold)).foregroundStyle(Brand.Palette.creamText)
                                .frame(width: 52, height: 52)
                                .background(Circle().fill(LinearGradient(colors: [Brand.Palette.moss.opacity(0.85), Brand.Palette.mossDeep], startPoint: .top, endPoint: .bottom)))
                                .overlay(Circle().strokeBorder(Brand.Palette.goldLight, lineWidth: 2))
                                .shadow(color: .black.opacity(0.3), radius: 2, y: 2)
                        }
                        .accessibilityLabel(L("home.pick"))
                    }
                    let queue = s.slots.indices.contains(slot) ? s.slots[slot].queue : []
                    if queue.count > 1 || (queue.count == 1 && s.slots[slot].fallback != nil) {
                        VStack(alignment: .leading, spacing: 2) {
                            ForEach(Array(queue.dropFirst().enumerated()), id: \.offset) { _, q in
                                Text(L("home.queue", "\(store.activityName(q.activity))\(q.remaining.map { " ×\($0)" } ?? "")"))
                            }
                            if let f = s.slots[slot].fallback, !queue.isEmpty { Text(L("home.fallback", store.activityName(f))) }
                        }
                        .font(.caption).foregroundStyle(Brand.Palette.inkSoft)
                    }
                    if let pet = s.activePet, slot == 0 {
                        HStack(spacing: 6) {
                            ArtImage(name: "pet_\(pet)").frame(width: 24, height: 24)
                            Text(store.t(store.content.pets.first { $0.id == pet }?.name)).font(.caption).foregroundStyle(Brand.Palette.inkSoft)
                        }
                    }
                }
            }
            .contextMenu {
                if slot == 1 { Button(L("cancel"), role: .destructive) { store.stopHelper() } }
            }
        }
    }
}

// MARK: - Suggestion & goals

struct SuggestionCard: View {
    @Environment(GameStore.self) private var store
    let suggestion: Suggestion
    var body: some View {
        PaperCard(padding: 10) {
            HStack(spacing: 12) {
                ArtImage(name: store.suggestionArt(suggestion), contentMode: .fill)
                    .frame(width: 46, height: 46).clipShape(Circle())
                    .overlay(Circle().strokeBorder(Brand.Palette.gold, lineWidth: 1.5))
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text(L("home.suggested")).font(.caption.weight(.bold)).foregroundStyle(Brand.Palette.inkSoft)
                    Text(store.suggestionText(suggestion)).font(.subheadline.weight(.bold)).foregroundStyle(Brand.Palette.ink)
                }
                Spacer()
                Button(L("sug.go")) { store.perform(suggestion) }.buttonStyle(SoftButtonStyle())
            }
        }
    }
}

struct NextGoalCard: View {
    @Environment(GameStore.self) private var store
    let state: GameState
    var body: some View {
        let skill = store.engine.currentAction(slot: 0, state)?.activity.skill ?? "farming"
        PaperCard(padding: 12) {
            VStack(alignment: .leading, spacing: 10) {
                Text(L("home.next")).font(.caption.weight(.bold)).foregroundStyle(Brand.Palette.inkSoft)
                if let g = store.engine.nextUnlock(skill, state) {
                    let xp = state.skillXP[skill] ?? 0
                    let lv = store.engine.level(skill, state)
                    let from = store.content.xpTable.xp(forLevel: lv), to = store.content.xpTable.xp(forLevel: g.level)
                    HStack(spacing: 10) {
                        ItemIcon(item: store.content.activityByID[g.activity].flatMap { store.activityIcon($0) }, size: 30)
                        VStack(alignment: .leading, spacing: 4) {
                            HStack {
                                Text(store.activityName(g.activity)).font(.subheadline.weight(.bold)).foregroundStyle(Brand.Palette.ink)
                                Spacer()
                                Text(L("lock.level", store.skillName(skill), g.level)).font(.caption).foregroundStyle(Brand.Palette.inkSoft)
                            }
                            LevelBar(progress: Double(xp - from) / Double(max(1, to - from)), tint: Brand.Palette.skill(skill), label: store.activityName(g.activity))
                        }
                    }
                }
                if let b = store.engine.nextBuilding(state) {
                    Button { store.selectedBuilding = b.id } label: {
                        HStack(spacing: 10) {
                            ArtImage(name: store.buildingTileArt(b.id, restored: false)).frame(width: 34, height: 34)
                            VStack(alignment: .leading, spacing: 4) {
                                HStack {
                                    Text(store.t(b.name)).font(.subheadline.weight(.bold)).foregroundStyle(Brand.Palette.ink)
                                    Spacer()
                                    Text(L("bld.progress", "\(Int(store.engine.buildingProgress(b, state) * 100))%"))
                                        .font(.caption).foregroundStyle(Brand.Palette.inkSoft)
                                }
                                LevelBar(progress: store.engine.buildingProgress(b, state), tint: Brand.Palette.gold, label: store.t(b.name))
                            }
                        }
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }
}

struct RequestsPreview: View {
    @Environment(GameStore.self) private var store
    let state: GameState
    var body: some View {
        let active = store.engine.activeRequests(state)
        if !active.isEmpty {
            VStack(alignment: .leading, spacing: 10) {
                SectionTitle(text: L("home.requests"), trailing: "\(active.count)/\(store.engine.requestSlots(state))")
                ForEach(active, id: \.id) { r in
                    Button { store.selectedVillager = r.villager; store.tab = .villagers } label: {
                        PaperCard(padding: 10) {
                            HStack(spacing: 10) {
                                ArtImage(name: "villager_\(r.villager)", contentMode: .fill).frame(width: 46, height: 46).clipShape(Circle())
                                    .overlay(Circle().strokeBorder(Brand.Palette.gold, lineWidth: 1.5))
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(store.villagerName(r.villager)).font(.subheadline.weight(.bold)).foregroundStyle(Brand.Palette.ink)
                                    HStack(spacing: 6) { ForEach(r.items, id: \.item) { ItemChip(item: $0.item, qty: $0.qty) } }
                                }
                                Spacer()
                                if store.engine.canDeliver(r, state) {
                                    GameIcon(name: "ui_gift", fallback: "gift.fill", size: 30, tint: Brand.Palette.terracotta)
                                        .accessibilityLabel(L("vill.deliver"))
                                }
                            }
                        }
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }
}
