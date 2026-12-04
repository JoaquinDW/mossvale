import SwiftUI
import MossvaleEngine

/// The home screen: one painted farm, no long scroll. A top bar (you, the next building, coins), a switch
/// between the farm's work areas (beds, stoves, upgrades), icons down the sides for everything else, and
/// what the farmer is doing along the bottom. The first session keeps Tomás's guide and the valley board.
struct FarmView: View {
    @Environment(GameStore.self) private var store
    @AppStorage("mv.farmSpace") private var spaceRaw = FarmSpace.garden.rawValue
    @State private var sheet: FarmSheet?

    enum FarmSheet: String, Identifiable { case profile, goals, orders, pantry; var id: String { rawValue } }

    var body: some View {
        ZStack {
            FarmBackdrop()
            if let s = store.state {
                if let step = store.guideStep {
                    ScrollViewReader { proxy in
                        ScrollView {
                            VStack(spacing: 14) {
                                FarmHUD(state: s) { sheet = .profile }
                                GuideCard(step: step, state: s).coachTarget("guide")
                                if step == .watch || step == .deliver || step == .restore { GardenCard(state: s).coachTarget("garden") }
                                if step == .fish || step == .away, let creek = store.engine.structure("creek"), store.engine.isOwned(creek, s) {
                                    TimelineView(.periodic(from: .now, by: 1)) { ctx in StructureCard(structure: creek, state: s, now: ctx.date) }
                                        .coachTarget("creek")
                                }
                                ValleyBoard(state: s).coachTarget("valley")
                            }
                            .padding(.horizontal, 12)
                            .environment(\.onDark, true)
                        }
                        .scrollIndicators(.hidden)
                        // Bring whatever the tour is pointing at into view.
                        .onChange(of: store.coach.currentTarget) { _, t in
                            if t == "tabs" { return }
                            // When the tour ends, go back up to Tomás's first step.
                            withAnimation(.easeInOut(duration: 0.45)) { proxy.scrollTo("coach.\(t ?? "guide")", anchor: t == nil ? .top : .center) }
                        }
                    }
                    .onAppear { store.coach.start(.intro) }
                } else {
                    workspace(s)
                        .onAppear { store.coach.start(.farm, after: 1.0) }
                }
            }
        }
        .sheet(item: $sheet, onDismiss: { store.farmSheetOpen = false }) { which in
            switch which {
            case .profile: ProfileView()
            case .goals: GoalsSheet().presentationDetents([.medium, .large])
            case .orders: OrdersSheet().presentationDetents([.large])
            case .pantry: PantryView()
            }
        }
        // Something on a sheet sent the player elsewhere: close the sheet; the building or villager opens once it's gone.
        .onChange(of: sheet) { _, s in if s != nil { store.farmSheetOpen = true } }
        .onChange(of: store.tab) { sheet = nil }
        .onChange(of: store.selectedBuilding) { _, b in if b != nil { sheet = nil } }
    }

    private func workspace(_ s: GameState) -> some View {
        let open = FarmSpace.allCases.filter { $0.lock(store, s) == nil }
        let space = FarmSpace(rawValue: spaceRaw).flatMap { open.contains($0) ? $0 : nil } ?? open.first
        return VStack(spacing: 8) {
            FarmHUD(state: s) { sheet = .profile }
            SpacePicker(selection: Binding(get: { space ?? .garden }, set: { spaceRaw = $0.rawValue }), state: s)
                .coachTarget("spaces")
            ScrollView {
                Group {
                    switch space {
                    case .garden: GardenCard(state: s)
                    case .stoves: StovesCard(state: s)
                    case .upgrades: UpgradesPanel(state: s)
                    case .workshop, .corral, .outings: StationFamilyView(family: space!.rawValue, state: s)
                    case nil: NextGoalCard(state: s)
                    }
                }
                .padding(.horizontal, 12)
            }
            .scrollIndicators(.hidden)
            .contentMargins(.bottom, 8, for: .scrollContent)
            .frame(maxHeight: .infinity)
            HStack(alignment: .bottom, spacing: 0) {
                LeftRail(state: s, sheet: $sheet).coachTarget("rails")
                Spacer(minLength: 0)
                RightRail(state: s, sheet: $sheet).coachTarget("pantry")
            }
            .padding(.horizontal, 8)
        }
        .padding(.bottom, GameTabBar.height + 6)
        .environment(\.onDark, true)
    }
}

/// The painted homestead behind the farm, darkened at the top so the bar reads over the sky.
struct FarmBackdrop: View {
    var body: some View {
        GeometryReader { g in
            ArtImage(name: "scene_farm", fallback: .tile, contentMode: .fill)
                .frame(width: g.size.width, height: g.size.height)
                .clipped()
                .overlay(alignment: .top) {
                    LinearGradient(colors: [.black.opacity(0.45), .clear], startPoint: .top, endPoint: .bottom)
                        .frame(height: 170)
                }
        }
        .ignoresSafeArea()
        .accessibilityHidden(true)
    }
}

// MARK: - Top bar

/// You (with the Valley level ring), the next building to restore, and coins.
struct FarmHUD: View {
    @Environment(GameStore.self) private var store
    let state: GameState
    let onProfile: () -> Void

    var body: some View {
        HStack(spacing: 8) {
            Button(action: onProfile) { FarmerAvatar(state: state, size: 54) }
                .buttonStyle(SquishButtonStyle())
                .accessibilityLabel(L("profile.title") + ", " + L("valley.level", store.engine.valleyLevel(state)))
            if let b = store.engine.nextBuilding(state) {
                Button { store.selectedBuilding = b.id } label: { NextBuildingTeaser(building: b, state: state) }
                    .buttonStyle(SquishButtonStyle())
                    .frame(maxWidth: .infinity)
                    .coachTarget("nextBuilding")
            } else {
                Spacer()
            }
            VStack(alignment: .trailing, spacing: 4) {
                CoinLabel(amount: state.coins)
                    .padding(.horizontal, 10).padding(.vertical, 5)
                    .background(Capsule().fill(.black.opacity(0.3)))
                    .overlay(Capsule().strokeBorder(Brand.Palette.gold.opacity(0.6), lineWidth: 1))
                Button { store.openGemShop() } label: {
                    HStack(spacing: 4) {
                        GemLabel(amount: state.gems)
                        Image(systemName: "plus.circle.fill").font(.caption).foregroundStyle(Brand.Palette.goldLight)
                    }
                    .padding(.horizontal, 10).padding(.vertical, 5)
                    .background(Capsule().fill(.black.opacity(0.3)))
                    .overlay(Capsule().strokeBorder(Brand.Palette.gem.opacity(0.7), lineWidth: 1))
                }
                .buttonStyle(SquishButtonStyle())
                .accessibilityHint(L("gems.shop"))
            }
        }
        .padding(.horizontal, 12).padding(.top, 4)
    }
}

/// The farmer's portrait inside a ring that fills with Valley renown, with the Valley level on a badge.
struct FarmerAvatar: View {
    @Environment(GameStore.self) private var store
    let state: GameState
    var size: CGFloat = 54
    var body: some View {
        let lvl = store.engine.valleyLevel(state)
        let p = store.engine.valleyProgress(state)
        let progress = p.span.map { Double(p.into) / Double(max(1, $0)) } ?? 1
        ZStack {
            Circle().fill(Brand.Palette.paper)
            ArtImage(name: "char_farmer_idle", contentMode: .fill)
                .frame(width: size * 0.9, height: size * 1.6)
                .offset(y: size * 0.34)
                .frame(width: size - 8, height: size - 8)
                .clipShape(Circle())
            Circle().stroke(.black.opacity(0.35), lineWidth: 5)
            Circle().trim(from: 0, to: progress)
                .stroke(Brand.Palette.goldLight, style: StrokeStyle(lineWidth: 5, lineCap: .round))
                .rotationEffect(.degrees(-90))
        }
        .frame(width: size, height: size)
        .overlay(alignment: .bottomTrailing) {
            Text("\(lvl)").font(Brand.Typeface.number(.caption)).foregroundStyle(Brand.Palette.ink)
                .frame(minWidth: 22, minHeight: 22)
                .background(Circle().fill(Brand.Palette.goldLight))
                .overlay(Circle().strokeBorder(Brand.Palette.woodDark, lineWidth: 1.5))
                .offset(x: 4, y: 4)
        }
        .shadow(color: .black.opacity(0.35), radius: 3, y: 2)
    }
}

/// The next building in its ruined state, with how far along it is (and a hammer when it can be restored).
struct NextBuildingTeaser: View {
    @Environment(GameStore.self) private var store
    let building: BuildingDef
    let state: GameState
    var body: some View {
        let progress = store.engine.buildingProgress(building, state)
        let ready = store.engine.canRestore(building, state)
        HStack(spacing: 6) {
            ArtImage(name: store.buildingTileArt(building.id, restored: false))
                .frame(width: 46, height: 46)
                .overlay(alignment: .topTrailing) {
                    if ready { GameIcon(name: "ui_hammer", fallback: "hammer.fill", size: 18, tint: Brand.Palette.goldLight).offset(x: 4, y: -2) }
                }
            VStack(alignment: .leading, spacing: 3) {
                Text(store.t(building.name)).font(.caption.weight(.heavy)).foregroundStyle(Brand.Palette.creamText)
                    .lineLimit(1).minimumScaleFactor(0.75)
                LevelBar(progress: progress, tint: ready ? Brand.Palette.goldLight : Brand.Palette.sage, height: 6, label: store.t(building.name))
                    .frame(maxWidth: 96)
            }
        }
        .padding(.horizontal, 8).padding(.vertical, 2)
        .background(Capsule().fill(.black.opacity(0.3)))
        .overlay(Capsule().strokeBorder(ready ? Brand.Palette.goldLight : Brand.Palette.gold.opacity(0.4), lineWidth: ready ? 1.5 : 1))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(L("farm.next.a11y", store.t(building.name), Int(progress * 100)))
    }
}

// MARK: - Work areas

/// The farm's work areas. The station families (workshop, corral, outings) share their ids with stations.json.
enum FarmSpace: String, CaseIterable {
    case garden, stoves, workshop, corral, outings, upgrades

    var title: String { L("farm.space.\(rawValue)") }
    var icon: (String, String) {
        switch self {
        case .garden: return ("bed_grown", "leaf.fill")
        case .stoves: return ("stove_cooking", "flame.fill")
        case .workshop: return ("ui_hammer", "hammer.fill")
        case .corral: return ("skill_husbandry", "hare.fill")
        case .outings: return ("skill_fishing", "map.fill")
        case .upgrades: return ("ui_xp", "arrow.up.circle.fill")
        }
    }

    /// The station family behind this area, if it is one.
    var family: String? { [.workshop, .corral, .outings].contains(self) ? rawValue : nil }

    /// Why this area is closed, if it is (a family is open once any of its structures is).
    func lock(_ store: GameStore, _ s: GameState) -> LockReason? {
        switch self {
        case .garden, .upgrades:
            guard let g = store.engine.garden else { return .building("garden_plots") }
            return store.engine.requirementsMet(g.requires, s)
        case .stoves:
            guard let k = store.engine.kitchen else { return .building("footbridge") }
            return store.engine.requirementsMet(k.requires, s)
        case .workshop, .corral, .outings:
            let sts = store.engine.structures(in: rawValue)
            if sts.contains(where: { store.engine.structureLock($0, s) == nil }) { return nil }
            return sts.first.flatMap { store.engine.structureLock($0, s) }
        }
    }
}

/// Big icon buttons for the work areas, each with a count of what needs a tap; closed ones show a lock.
struct SpacePicker: View {
    @Environment(GameStore.self) private var store
    @Binding var selection: FarmSpace
    let state: GameState
    @Namespace private var ns

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { ctx in
            HStack(spacing: 6) {
                ForEach(FarmSpace.allCases, id: \.self) { sp in
                    let lock = sp.lock(store, state)
                    let on = selection == sp && lock == nil
                    Button {
                        if let lock {
                            store.toast(L("farm.locked", sp.title, store.lockText(lock)), symbol: "lock.fill")
                        } else {
                            withAnimation(.spring(response: 0.38, dampingFraction: 0.72)) { selection = sp }
                        }
                        store.feedback.play(.tap)
                    } label: {
                        VStack(spacing: 1) {
                            GameIcon(name: sp.icon.0, fallback: sp.icon.1, size: 28, tint: Brand.Palette.goldLight)
                                .saturation(lock == nil ? 1 : 0)
                                // A little hop when this space is picked.
                                .keyframeAnimator(initialValue: CGFloat(0), trigger: on) { v, y in
                                    v.offset(y: y).scaleEffect(1 - y / 60)
                                } keyframes: { _ in
                                    CubicKeyframe(on ? -9 : 0, duration: 0.14)
                                    SpringKeyframe(0, duration: 0.4, spring: .bouncy)
                                }
                            Text(sp.title).font(.caption2.weight(.heavy)).lineLimit(1).minimumScaleFactor(0.6)
                        }
                        .foregroundStyle(on ? Brand.Palette.ink : Brand.Palette.creamText)
                        .padding(.horizontal, 2).frame(maxWidth: .infinity).frame(height: 54)
                        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(.black.opacity(on ? 0 : 0.35)))
                        .background {
                            // The gold plate slides from one space to the next.
                            if on {
                                RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Brand.Palette.goldLight)
                                    .matchedGeometryEffect(id: "plate", in: ns)
                            }
                        }
                        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(Brand.Palette.goldLight.opacity(on ? 1 : 0.45), lineWidth: 1.5))
                        .overlay(alignment: .topTrailing) {
                            if lock != nil {
                                GameIcon(name: "ui_lock", fallback: "lock.fill", size: 16, tint: Brand.Palette.goldLight).offset(x: 3, y: -5)
                            } else if let n = needs(sp, ctx.date), n > 0 {
                                CountBadge(n: n).offset(x: 5, y: -6)
                            }
                        }
                        .opacity(lock == nil ? 1 : 0.7)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(sp.title)
                    .accessibilityAddTraits(on ? .isSelected : [])
                }
            }
            .padding(.horizontal, 10)
        }
    }

    /// Beds or pots waiting on the player: ripe or done.
    private func needs(_ sp: FarmSpace, _ now: Date) -> Int? {
        switch sp {
        case .garden:
            return store.engine.beds(state).filter {
                switch store.engine.phase($0, at: now) {
                case .ripe: return true
                case .growing: return false
                case .empty: return false
                }
            }.count
        case .stoves:
            return store.engine.stoves(state).filter {
                switch store.engine.phase($0, at: now) {
                case .done: return true
                case .cooking: return false
                case .empty: return false
                }
            }.count
        case .workshop, .corral, .outings:
            return store.engine.readyPosts(state, family: sp.rawValue, at: now)
        case .upgrades:
            return nil
        }
    }
}

/// Small red count on an icon.
struct CountBadge: View {
    let n: Int
    var body: some View {
        Text("\(n)").font(.caption2.weight(.heavy)).foregroundStyle(.white)
            .frame(minWidth: 18, minHeight: 18)
            .padding(.horizontal, n > 9 ? 3 : 0)
            .background(Capsule().fill(Brand.Palette.terracotta))
            .overlay(Capsule().strokeBorder(Brand.Palette.goldLight, lineWidth: 1.5))
            .accessibilityHidden(true)
    }
}

/// Buying and improving beds and stoves, all in one list.
struct UpgradesPanel: View {
    @Environment(GameStore.self) private var store
    let state: GameState

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if store.engine.isGardenOpen(state), let g = store.engine.garden {
                section(L("farm.space.garden"), new: store.engine.nextBedPrice(state).map { (L("garden.newBed"), $0, { store.buyBed() }) },
                        rows: store.engine.beds(state).enumerated().map { i, b in
                            (L("up.bed", i + 1), b.level, store.engine.upgradeCost(b), { store.upgradeBed(i) })
                        }, pct: Int((g.yieldPerLevel * 100).rounded()), art: "bed_grown")
            }
            if store.engine.areStovesOpen(state), let k = store.engine.kitchen {
                section(L("farm.space.stoves"), new: store.engine.nextStovePrice(state).map { (L("stove.new"), $0, { store.buyStove() }) },
                        rows: store.engine.stoves(state).enumerated().map { i, st in
                            (L("up.stove", i + 1), st.level, store.engine.upgradeCost(st), { store.upgradeStove(i) })
                        }, pct: Int((k.portionsPerLevel * 100).rounded()), art: "stove_cooking")
            }
            // Workbenches, pens and outings you own.
            if let st = store.engine.stations {
                ForEach(st.structures.filter { store.engine.isOwned($0, state) }) { x in
                    section(store.t(x.name), new: store.engine.nextPostPrice(x, state).map { (L("station.newPost"), $0, { store.buyPost(x.id) }) },
                            rows: store.engine.posts(x, state).enumerated().map { i, p in
                                (L("up.post", i + 1), p.level, store.engine.upgradeCost(p), { store.upgradePost(x.id, post: i) })
                            }, pct: Int((st.yieldPerLevel * 100).rounded()), art: x.art)
                }
            }
        }
    }

    private func section(_ title: String, new: (String, Int, () -> Void)?, rows: [(String, Int, Int?, () -> Void)], pct: Int, art: String) -> some View {
        PaperCard(padding: 10) {
            VStack(alignment: .leading, spacing: 8) {
                Text(title).font(Brand.Typeface.title(.headline)).foregroundStyle(Brand.Palette.ink)
                if let new {
                    row(art: art, name: new.0, sub: nil, cost: new.1, label: L("up.buy"), action: new.2, dim: true)
                }
                ForEach(Array(rows.enumerated()), id: \.offset) { _, r in
                    row(art: art, name: r.0, sub: r.2 == nil ? L("up.max", r.1) : L("up.level", r.1, pct),
                        cost: r.2, label: L("up.improve"), action: r.3, dim: false)
                }
            }
        }
    }

    private func row(art: String, name: String, sub: String?, cost: Int?, label: String, action: @escaping () -> Void, dim: Bool) -> some View {
        HStack(spacing: 10) {
            ArtImage(name: art).frame(width: 40, height: 40).saturation(dim ? 0.2 : 1).opacity(dim ? 0.7 : 1)
            VStack(alignment: .leading, spacing: 1) {
                Text(name).font(.subheadline.weight(.bold)).foregroundStyle(Brand.Palette.ink)
                if let sub { Text(sub).font(.caption).foregroundStyle(Brand.Palette.inkSoft) }
            }
            Spacer(minLength: 4)
            if let cost {
                Button(action: action) {
                    HStack(spacing: 4) {
                        Text(label)
                        GameIcon(name: "ui_coin", fallback: "circle.circle.fill", size: 16)
                        Text(cost.formatted())
                    }
                    .lineLimit(1).fixedSize()
                }
                .buttonStyle(SoftButtonStyle(color: dim ? Brand.Palette.moss : Brand.Palette.amber))
                .disabled(state.coins < cost)
            }
        }
    }
}

// MARK: - Side icons

/// One icon on the side of the farm, with a short label, a count, or a lock.
struct RailButton: View {
    let icon: String
    let fallback: String
    let label: String
    var badge: Int = 0
    var locked = false
    var art = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 2) {
                Group {
                    if art {
                        ArtImage(name: icon, contentMode: .fill).frame(width: 46, height: 46).clipShape(Circle())
                    } else {
                        GameIcon(name: icon, fallback: fallback, size: 36, tint: Brand.Palette.goldLight)
                    }
                }
                .saturation(locked ? 0 : 1)
                .frame(width: 52, height: 52)
                .background(Circle().fill(LinearGradient(colors: [Brand.Palette.woodLight, Brand.Palette.woodDark], startPoint: .top, endPoint: .bottom)))
                .overlay(Circle().strokeBorder(Brand.Palette.goldLight, lineWidth: 1.5))
                .overlay(alignment: .topTrailing) {
                    if locked {
                        GameIcon(name: "ui_lock", fallback: "lock.fill", size: 16, tint: Brand.Palette.goldLight).offset(x: 2, y: -2)
                    } else if badge > 0 {
                        CountBadge(n: badge).offset(x: 4, y: -3)
                            .pop(on: badge, scale: 1.5)
                            .transition(.scale(scale: 0.2).combined(with: .opacity))
                    }
                }
                .shadow(color: .black.opacity(0.4), radius: 3, y: 2)
                // Something waiting behind this icon: it gives a little shake every few seconds.
                .wiggle(badge > 0 && !locked, period: 3.6)
                .animation(.spring(response: 0.35, dampingFraction: 0.5), value: badge > 0)
                Text(label).font(.caption2.weight(.heavy)).foregroundStyle(Brand.Palette.creamText)
                    .shadow(color: .black.opacity(0.9), radius: 2)
                    .lineLimit(1).minimumScaleFactor(0.7)
                    .frame(width: 64)
            }
            .opacity(locked ? 0.75 : 1)
        }
        .buttonStyle(BedPress())
        .accessibilityLabel(label + (badge > 0 ? ", \(badge)" : ""))
    }
}

/// Gifts waiting, goals, the order board and the helper (left side of the row above the farmer).
struct LeftRail: View {
    @Environment(GameStore.self) private var store
    let state: GameState
    @Binding var sheet: FarmView.FarmSheet?

    var body: some View {
        let deliverable = store.engine.activeRequests(state).filter { store.engine.canDeliver($0, state) }.count
        let fillable = store.engine.orders(state, at: .now).filter { $0.availableAt <= .now && store.engine.canFill($0, state) }.count
        HStack(alignment: .bottom, spacing: 2) {
            if let first = state.gifts.first {
                RailButton(icon: "ui_gift", fallback: "gift.fill", label: L("farm.gift"), badge: state.gifts.count) { store.showGift(first) }
            }
            RailButton(icon: "ui_scroll", fallback: "list.bullet.clipboard", label: L("farm.goals"), badge: deliverable) { sheet = .goals }
            if store.engine.kitchen != nil {
                let open = store.engine.isOrderBoardOpen(state)
                RailButton(icon: "ui_order_board", fallback: "list.clipboard", label: L("farm.orders"), badge: fillable, locked: !open) {
                    if open { sheet = .orders }
                    else if let k = store.engine.kitchen, let lock = store.engine.requirementsMet(k.orders.requires, state) {
                        store.toast(L("farm.locked", L("farm.orders"), store.lockText(lock)), symbol: "lock.fill")
                    }
                }
            }
        }
    }
}

/// A villager with something for you, and the pantry crate (right side of the row).
struct RightRail: View {
    @Environment(GameStore.self) private var store
    let state: GameState
    @Binding var sheet: FarmView.FarmSheet?

    var body: some View {
        let ready = store.engine.activeRequests(state).first { store.engine.canDeliver($0, state) }
        HStack(alignment: .bottom, spacing: 2) {
            if let r = ready {
                RailButton(icon: "villager_\(r.villager)", fallback: "person.fill", label: store.villagerName(r.villager), art: true) {
                    store.selectedVillager = r.villager
                    store.tab = .villagers
                }
                .overlay(alignment: .topLeading) {
                    Image(systemName: "ellipsis.bubble.fill").font(.system(size: 18)).foregroundStyle(Brand.Palette.paper)
                        .shadow(color: .black.opacity(0.4), radius: 1).offset(x: -8, y: -6)
                        .accessibilityHidden(true)
                }
            }
            RailButton(icon: "ui_chest", fallback: "shippingbox.fill", label: L("farm.pantry")) { sheet = .pantry }
        }
    }
}

// MARK: - Farmer along the bottom

/// What the farmer (and the helper) is doing: the activity, its progress and output per hour. Tap to change it.
struct WorkerStrip: View {
    @Environment(GameStore.self) private var store
    let state: GameState

    var body: some View {
        Button { store.openFarm(.outings) } label: {
            VStack(spacing: 6) {
                row(slot: 0)
                if state.isPro, state.slots.count > 1 { row(slot: 1) }
            }
            .padding(.horizontal, 10).padding(.vertical, 8)
            .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Brand.Palette.woodDark.opacity(0.9)))
            .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(Brand.Palette.gold.opacity(0.7), lineWidth: 1.5))
        }
        .buttonStyle(.plain)
        .accessibilityHint(L("home.pick"))
    }

    @ViewBuilder private func row(slot: Int) -> some View {
        let cur = store.engine.currentAction(slot: slot, state)
        HStack(spacing: 10) {
            ArtImage(name: slot == 0 ? "char_farmer_idle" : "char_helper_idle").frame(width: 26, height: 36)
            if let cur {
                ItemIcon(item: store.activityIcon(cur.activity), size: 26)
                VStack(alignment: .leading, spacing: 3) {
                    HStack {
                        Text(store.t(cur.activity.name)).font(.subheadline.weight(.bold)).foregroundStyle(Brand.Palette.creamText).lineLimit(1)
                        Spacer(minLength: 4)
                        Text(L("rate.hour", ActivityPanel.compact(store.engine.itemsPerHour(cur.activity, state))))
                            .font(Brand.Typeface.number(.caption)).foregroundStyle(Brand.Palette.goldLight).lineLimit(1)
                    }
                    let start = state.lastSimulatedAt.addingTimeInterval(-cur.elapsed)
                    ActionProgress(start: start, end: start.addingTimeInterval(cur.duration), tint: Brand.Palette.skill(cur.activity.skill))
                        .accessibilityLabel(store.t(cur.activity.name))
                }
            } else {
                Text(L("farm.idle")).font(.subheadline.weight(.bold)).foregroundStyle(Brand.Palette.creamText)
                Spacer()
                Text(L("start")).font(.caption.weight(.heavy)).foregroundStyle(Brand.Palette.ink)
                    .padding(.horizontal, 10).padding(.vertical, 5)
                    .background(Capsule().fill(Brand.Palette.goldLight))
            }
            Image(systemName: "chevron.right").font(.caption.weight(.bold)).foregroundStyle(Brand.Palette.creamText.opacity(0.6))
        }
    }
}

// MARK: - Sheets

/// The goals in one place: the suggested next step, the next unlock and building, and villager requests.
struct GoalsSheet: View {
    @Environment(GameStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        NavigationStack {
            ScrollView {
                if let s = store.state {
                    VStack(alignment: .leading, spacing: 12) {
                        SuggestionCard(suggestion: store.engine.suggestion(s)).cascade(0)
                        NextGoalCard(state: s).cascade(1)
                        RequestsPreview(state: s).cascade(2)
                    }
                    .padding(12)
                }
            }
            .gameSheet(L("farm.goals"), icon: "ui_scroll", symbol: "list.bullet.clipboard")
        }
    }
}

/// The order board in a sheet.
struct OrdersSheet: View {
    @Environment(GameStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        NavigationStack {
            Group {
                if let s = store.state { OrderBoardView(state: s) } else { Color.clear }
            }
            .gameSheet(L("orders.title"), subtitle: L("orders.sub"), icon: "ui_order_board", symbol: "list.clipboard")
        }
    }
}
