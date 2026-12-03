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
                        if store.engine.isGardenOpen(s) { GardenCard(state: s) }
                        if let step = store.guideStep {
                            // First session: only the board, Tomás's guide and the current activity.
                            GuideCard(step: step, state: s)
                            ActivityPanel(slot: 0)
                        } else {
                            if !s.gifts.isEmpty { GiftBanner(gifts: s.gifts) }
                            ActivityPanel(slot: 0)
                            SuggestionCard(suggestion: store.engine.suggestion(s))
                            helperSlot(s)
                            NextGoalCard(state: s)
                            RequestsPreview(state: s)
                        }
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
                Spacer(minLength: 8)
                Button { store.showValley = true } label: { ValleyBadge(state: state) }
                    .buttonStyle(.plain)
                Spacer(minLength: 8)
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

/// Valley level shield + renown bar; the one progress bar that always moves.
struct ValleyBadge: View {
    @Environment(GameStore.self) private var store
    let state: GameState
    var body: some View {
        let lvl = store.engine.valleyLevel(state)
        let p = store.engine.valleyProgress(state)
        HStack(spacing: 8) {
            ZStack {
                Image(systemName: "shield.fill").font(.system(size: 34))
                    .foregroundStyle(LinearGradient(colors: [Color(hex: 0x2F5F7A), Color(hex: 0x1C3E52)], startPoint: .top, endPoint: .bottom))
                Image(systemName: "shield").font(.system(size: 34)).foregroundStyle(Brand.Palette.goldLight)
                Text("\(lvl)").font(Brand.Typeface.number(.headline)).foregroundStyle(Brand.Palette.creamText).offset(y: -1)
            }
            VStack(alignment: .leading, spacing: 3) {
                Text(state.farmerName).font(Brand.Typeface.title(.subheadline)).foregroundStyle(Brand.Palette.creamText).lineLimit(1)
                LevelBar(progress: p.span.map { Double(p.into) / Double(max(1, $0)) } ?? 1, tint: Brand.Palette.goldLight, height: 7,
                         label: L("valley.level", lvl))
                    .frame(width: 110)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(L("valley.level", lvl))
        .accessibilityAddTraits(.isButton)
    }
}

/// Everything about the Valley level: how renown is earned and what the next levels give.
struct ValleySheet: View {
    @Environment(GameStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        if let s = store.state, let v = store.content.valley {
            let lvl = store.engine.valleyLevel(s)
            let p = store.engine.valleyProgress(s)
            NavigationStack {
                ScrollView {
                    VStack(alignment: .leading, spacing: 14) {
                        HStack(spacing: 14) {
                            ZStack {
                                Image(systemName: "shield.fill").font(.system(size: 70))
                                    .foregroundStyle(LinearGradient(colors: [Color(hex: 0x2F5F7A), Color(hex: 0x1C3E52)], startPoint: .top, endPoint: .bottom))
                                Image(systemName: "shield").font(.system(size: 70)).foregroundStyle(Brand.Palette.gold)
                                Text("\(lvl)").font(Brand.Typeface.number(.title)).foregroundStyle(Brand.Palette.creamText)
                            }
                            VStack(alignment: .leading, spacing: 6) {
                                Text(L("valley.title")).font(Brand.Typeface.display(.title2)).foregroundStyle(Brand.Palette.ink)
                                if let span = p.span {
                                    LevelBar(progress: Double(p.into) / Double(max(1, span)), tint: Brand.Palette.gold, height: 10, label: L("valley.title"))
                                    Text(L("valley.renown", p.into.formatted(), span.formatted())).font(.caption.weight(.semibold)).foregroundStyle(Brand.Palette.inkSoft)
                                } else {
                                    Text(L("valley.max")).font(.caption.weight(.bold)).foregroundStyle(Brand.Palette.moss)
                                }
                            }
                        }
                        Text(L("valley.how")).font(.subheadline).foregroundStyle(Brand.Palette.inkSoft)
                        SectionTitle(text: L("valley.next"))
                        ForEach(Array((lvl + 1)...min(v.thresholds.count, lvl + 8)), id: \.self) { n in
                            PaperCard(padding: 10) {
                                HStack(spacing: 12) {
                                    Text("\(n)").font(Brand.Typeface.number(.title3)).foregroundStyle(Brand.Palette.ink).frame(width: 34)
                                    VStack(alignment: .leading, spacing: 3) {
                                        ForEach(Array(v.rewards.filter { $0.level == n }.enumerated()), id: \.offset) { _, r in
                                            if let rw = r.reward, rw.type == "coins" {
                                                HStack(spacing: 6) {
                                                    GameIcon(name: "ui_coin", fallback: "circle.circle.fill", size: 20)
                                                    Text(L("reward.coins", (rw.amount ?? 0).formatted())).font(.subheadline.weight(.semibold)).foregroundStyle(Brand.Palette.ink)
                                                }
                                            }
                                            if let e = r.effect {
                                                HStack(spacing: 6) {
                                                    GameIcon(name: "ui_chest", fallback: "gift.fill", size: 20)
                                                    Text(store.unlockText(e)).font(.subheadline.weight(.bold)).foregroundStyle(Brand.Palette.moss)
                                                }
                                            }
                                        }
                                    }
                                    Spacer()
                                }
                            }
                        }
                    }
                    .padding(16)
                }
                .background(PaperBackground())
                .toolbar { ToolbarItem(placement: .topBarTrailing) { Button(L("close")) { dismiss() }.tint(Brand.Palette.wood) } }
            }
        }
    }
}

// MARK: - The valley board

/// Shared geometry for the offset-hex board: unit positions, then scaled to fit what's visible.
struct BoardLayout {
    static func unit(_ c: BoardDef.Cell) -> CGPoint {
        CGPoint(x: CGFloat(c.col) * 0.9 + (c.row % 2 != 0 ? 0.45 : 0), y: CGFloat(c.row) * 0.5)
    }
    /// Bounding box (in tile units) of a set of cells, including the full tile at each position.
    static func bounds(_ cells: [BoardDef.Cell]) -> CGRect {
        let pts = cells.map(unit)
        guard let minX = pts.map(\.x).min(), let maxX = pts.map(\.x).max(),
              let minY = pts.map(\.y).min(), let maxY = pts.map(\.y).max() else { return CGRect(x: 0, y: 0, width: 1, height: 1) }
        return CGRect(x: minX, y: minY, width: maxX - minX + 1, height: maxY - minY + 1)
    }
}

/// The valley as a board of painted tiles. It starts with a few large tiles and grows (and zooms out)
/// as buildings are restored. Buildings show their ruined or restored state; the farmer stands on the
/// tile of the zone they're working in. Layout and reveal rules come from board.json.
struct ValleyBoard: View {
    @Environment(GameStore.self) private var store
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let state: GameState
    /// Largest a tile may get, so a tiny early board doesn't look blown up.
    private let maxTile: CGFloat = 150

    var body: some View {
        let cells = store.engine.revealedCells(state)
        let box = BoardLayout.bounds(cells)
        let restored = store.content.buildings.filter { state.isRestored($0.id) }.count
        VStack(spacing: 6) {
            GeometryReader { g in
                let w = min(maxTile, g.size.width / box.width)
                let originX = (g.size.width - box.width * w) / 2
                ZStack(alignment: .topLeading) {
                    ForEach(cells, id: \.at) { c in
                        let p = BoardLayout.unit(c)
                        tile(c, size: w)
                            .frame(width: w, height: w)
                            .offset(x: originX + (p.x - box.minX) * w, y: (p.y - box.minY) * w)
                            .zIndex(Double(c.row))
                            .transition(reduceMotion ? .opacity : .scale(scale: 0.5, anchor: .bottom).combined(with: .opacity))
                    }
                    // Workers sit above every tile so nothing painted in front can hide them.
                    ForEach(MapWorker.placements(state, cells: cells, store: store), id: \.slot) { m in
                        let p = BoardLayout.unit(m.cell)
                        let size = MapWorker.size(tile: w)
                        MapWorker(placement: m, tile: w, state: state)
                            .frame(width: size.width, height: size.height)
                            .offset(x: originX + (p.x - box.minX) * w + m.x * w - size.width / 2,
                                    y: (p.y - box.minY) * w + 0.64 * w - size.height)
                            .zIndex(1000)
                    }
                }
                .animation(reduceMotion ? nil : .spring(response: 0.6, dampingFraction: 0.75), value: cells.count)
            }
            .frame(height: boardHeight(box))
            Text(L("home.restored.count", restored, store.content.buildings.count))
                .font(.footnote.weight(.semibold)).foregroundStyle(Brand.Palette.creamText.opacity(0.8))
        }
    }

    private func boardHeight(_ box: CGRect) -> CGFloat {
        let width = UIScreen.main.bounds.width - 24
        return box.height * min(maxTile, width / box.width)
    }

    @ViewBuilder private func tile(_ cell: BoardDef.Cell, size w: CGFloat) -> some View {
        let highlighted = store.guideHighlight == cell.cell
        ZStack {
            if highlighted {
                Ellipse()
                    .fill(RadialGradient(colors: [Brand.Palette.goldLight.opacity(0.75), .clear], center: .center, startRadius: 2, endRadius: w * 0.55))
                    .frame(width: w * 1.1, height: w * 0.75)
                    .offset(y: -w * 0.08)
            }
            tileContent(cell.kind, size: w)
        }
    }

    @ViewBuilder private func tileContent(_ kind: BoardDef.Kind, size w: CGFloat) -> some View {
        switch kind {
        case .building(let id):
            let b = store.content.buildingByID[id]
            let restored = state.isRestored(id)
            let available = b.map { store.engine.isBuildingAvailable($0, state) } ?? false
            let art = store.buildingTileArt(id, restored: restored)
            let hasRuinedArt = art.hasSuffix("_ruined")
            Button { store.selectedBuilding = id } label: {
                ZStack(alignment: .top) {
                    ArtImage(name: art).ruined(!restored && !hasRuinedArt)
                    if available { badge("ui_hammer", "hammer.fill", w).offset(y: -w * 0.06) }
                    if restored, let b {
                        let lvl = store.engine.buildingLevel(id, state)
                        VStack(spacing: 2) {
                            if store.engine.canUpgrade(b, state) { badge("ui_xp", "arrow.up.circle.fill", w).scaleEffect(0.8) }
                            Spacer()
                            if lvl >= 2 {
                                LevelStars(level: lvl, max: store.engine.maxBuildingLevel(b), size: max(7, w * 0.07))
                                    .padding(.horizontal, 5).padding(.vertical, 2)
                                    .background(Capsule().fill(Brand.Palette.woodDark.opacity(0.85)))
                                    .overlay(Capsule().strokeBorder(Brand.Palette.gold.opacity(0.8), lineWidth: 1))
                                    .padding(.bottom, w * 0.12)
                            }
                        }
                    }
                }
                .contentShape(TileShape())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(L(restored ? "a11y.restored" : "a11y.ruined", b.map { store.t($0.name) } ?? id))
        case .zone(let z):
            let lock = store.engine.zoneLock(z, state)
            Button {
                if let sk = store.content.skills.first(where: { $0.zone == z }) { store.skillPath = [sk.id]; store.tab = .skills }
            } label: {
                ZStack(alignment: .top) {
                    ArtImage(name: "zone_\(z)")
                        .saturation(lock == nil ? 1 : 0.25)
                        .brightness(lock == nil ? 0 : -0.15)
                    if lock != nil { badge("ui_lock", "lock.fill", w).offset(y: -w * 0.04) }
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
        GameIcon(name: icon, fallback: symbol, size: max(22, w * 0.22), tint: Brand.Palette.creamText)
            .padding(w * 0.045)
            .background(Circle().fill(LinearGradient(colors: [Brand.Palette.woodLight, Brand.Palette.woodDark], startPoint: .top, endPoint: .bottom)))
            .overlay(Circle().strokeBorder(Brand.Palette.goldLight, lineWidth: 1.5))
            .shadow(color: .black.opacity(0.5), radius: 2, y: 1)
    }
}

// MARK: - First-session guide

struct GuideCard: View {
    @Environment(GameStore.self) private var store
    let step: GuideStep
    let state: GameState

    var body: some View {
        PaperCard(padding: 12) {
            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .top, spacing: 12) {
                    ArtImage(name: "villager_tomas", contentMode: .fill)
                        .frame(width: 58, height: 58).clipShape(Circle())
                        .overlay(Circle().strokeBorder(Brand.Palette.gold, lineWidth: 2))
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 4) {
                        HStack {
                            Text("Tomás").font(Brand.Typeface.title(.subheadline)).foregroundStyle(Brand.Palette.ink)
                            Spacer()
                            Text(L("guide.step", step.index)).font(.caption.weight(.bold)).foregroundStyle(Brand.Palette.inkSoft)
                        }
                        Text(text).font(.subheadline).foregroundStyle(Brand.Palette.ink).fixedSize(horizontal: false, vertical: true)
                    }
                }
                HStack(spacing: 4) {
                    ForEach(GuideStep.allCases, id: \.self) { s in
                        Capsule().fill(s.rawValue <= step.rawValue ? Brand.Palette.gold : Brand.Palette.paperDeep).frame(height: 5)
                    }
                }
                .accessibilityHidden(true)
                if let progress { Text(progress).font(Brand.Typeface.number(.footnote)).foregroundStyle(Brand.Palette.inkSoft) }
                if let cta {
                    Button(cta) { store.performGuide() }.buttonStyle(PrimaryButtonStyle(color: step == .deliver || step == .restore ? Brand.Palette.terracotta : Brand.Palette.moss))
                }
            }
        }
        .accessibilityElement(children: .contain)
    }

    private var text: String {
        switch step {
        case .watch: return L("guide.watch")
        case .deliver: return L("guide.deliver")
        case .restore: return L("guide.restore")
        case .fish: return L("guide.fish")
        case .away: return L("guide.away")
        }
    }
    private var progress: String? {
        switch step {
        case .watch: return L("guide.watch.progress", min(5, state.count("turnip")))
        case .restore:
            let dep = state.buildings["garden_plots"]
            return L("guide.restore.progress", min(20, state.count("turnip") + (dep?.deposited["turnip"] ?? 0)), min(10, state.coins + (dep?.coinsDeposited ?? 0)))
        default: return nil
        }
    }
    private var cta: String? {
        switch step {
        case .watch: return nil
        case .deliver: return L("guide.deliver.cta")
        case .restore:
            let can = store.content.buildingByID["garden_plots"].map { store.engine.canRestore($0, state) } ?? false
            return can ? L("guide.restore.cta") : L("guide.restore.see")
        case .fish: return L("guide.fish.cta")
        case .away: return L("guide.away.cta")
        }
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

    /// Rates stay short enough for one line: 1.369 stays as is, 13.014 becomes "13k", 1.250.000 becomes "1.3M".
    static func compact(_ v: Double) -> String {
        let n = Int(v)
        if n >= 1_000_000 { return (v / 1_000_000).formatted(.number.precision(.fractionLength(0...1))) + "M" }
        if n >= 10_000 { return Int((v / 1000).rounded()).formatted() + "k" }
        return n.formatted()
    }

    var body: some View {
        if let s = store.state {
            let cur = store.engine.currentAction(slot: slot, s)
            PaperCard(padding: 12) {
                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 12) {
                        ZStack(alignment: .bottomTrailing) {
                            if let cur {
                                let start = s.lastSimulatedAt.addingTimeInterval(-cur.elapsed)
                                // the farmer stands in front of the frame's right edge, so leave room for him
                                ActionAnimator(activity: cur.activity, start: start, duration: cur.duration,
                                               completed: s.actionCounts[cur.activity.id] ?? 0, slot: slot)
                                    .id(cur.activity.id)
                                    .padding(.trailing, 16)
                            } else {
                                ItemIcon(item: nil, size: 58).frame(width: 76, height: 76)
                                ArtImage(name: slot == 0 ? "char_farmer_idle" : "char_helper_idle")
                                    .frame(width: 26, height: 34).offset(x: 6, y: 4)
                            }
                        }
                        .accessibilityHidden(true)
                        VStack(alignment: .leading, spacing: 4) {
                            Text(cur.map { store.t($0.activity.name) } ?? L("home.idle"))
                                .font(Brand.Typeface.title(.headline)).foregroundStyle(Brand.Palette.ink).lineLimit(2)
                            if let cur {
                                Text("\(store.zoneName(cur.activity.zone)) · \(L("lv", store.engine.level(cur.activity.skill, s)))")
                                    .font(.caption.weight(.semibold)).foregroundStyle(Brand.Palette.inkSoft)
                                    .lineLimit(1).minimumScaleFactor(0.8)
                                HStack(spacing: 8) {
                                    HStack(spacing: 3) {
                                        ItemIcon(item: store.activityIcon(cur.activity), size: 16)
                                        Text(L("rate.hour", Self.compact(store.engine.itemsPerHour(cur.activity, s))))
                                    }
                                    HStack(spacing: 3) {
                                        GameIcon(name: "ui_xp", fallback: "arrow.up.circle", size: 14)
                                        Text(L("rate.xp", Self.compact(store.engine.xpPerHour(cur.activity, s))))
                                    }
                                }
                                .font(Brand.Typeface.number(.caption)).foregroundStyle(Brand.Palette.mossDeep)
                                .lineLimit(1).minimumScaleFactor(0.75)
                                let start = s.lastSimulatedAt.addingTimeInterval(-cur.elapsed)
                                ActionProgress(start: start, end: start.addingTimeInterval(cur.duration), tint: Brand.Palette.skill(cur.activity.skill))
                                    .accessibilityLabel(store.t(cur.activity.name))
                            }
                        }
                        Spacer(minLength: 0)
                        if store.guideStep == nil {
                            Button(cur == nil ? L("start") : L("home.change")) {
                                if let sk = cur?.activity.skill { store.skillPath = [sk] }
                                store.tab = .skills
                            }
                            .buttonStyle(SoftButtonStyle())
                            .accessibilityHint(L("home.pick"))
                        }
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
