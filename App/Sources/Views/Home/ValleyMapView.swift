import SwiftUI
import MossvaleEngine

/// The Valley tab: one big painted map of the valley to scroll and pinch around. Restored buildings are in full
/// colour with their name and stars; the rest are greyed, the next one to restore with a hammer and its progress,
/// the ones further ahead with a padlock. Work areas show their craft, the farmer stands where they're working,
/// and villagers who've arrived stroll along the paths. Arriving, a bank of clouds parts and is gone.
struct ValleyMapView: View {
    @Environment(GameStore.self) private var store
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var zoom: CGFloat = 1.7
    @GestureState private var pinch: CGFloat = 1
    @State private var parted = false
    @State private var curtain = false

    private static let minZoom: CGFloat = 1.05
    private static let maxZoom: CGFloat = 3.2

    var body: some View {
        NavigationStack {
            GeometryReader { g in
                let scale = min(Self.maxZoom, max(Self.minZoom, zoom * pinch))
                let w = g.size.width * scale
                ScrollViewReader { proxy in
                    ScrollView([.horizontal, .vertical]) {
                        if let s = store.state {
                            ValleyCanvas(state: s, width: w)
                                .frame(width: w, height: w * ValleyLayout.aspect)
                        }
                    }
                    .scrollIndicators(.hidden)
                    .defaultScrollAnchor(.center)
                    .gesture(
                        MagnifyGesture()
                            .updating($pinch) { v, st, _ in st = v.magnification }
                            .onEnded { v in zoom = min(Self.maxZoom, max(Self.minZoom, zoom * v.magnification)) }
                    )
                    .onAppear {
                        // Land on what matters now: the next building to restore, or home.
                        let target = store.state.flatMap { store.engine.nextBuilding($0)?.id } ?? "farmhouse"
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) { proxy.scrollTo("map.\(target)", anchor: .center) }
                    }
                }
            }
            .safeAreaInset(edge: .top, spacing: 0) {
                if let s = store.state { header(s) }
            }
            .overlay {
                // Only while arriving: once the clouds have parted they're gone from the screen entirely.
                if curtain && !reduceMotion { CloudCurtain(parted: parted).allowsHitTesting(false) }
            }
            .onAppear {
                curtain = true
                parted = false
                store.feedback.play(.clouds)
                withAnimation(.easeInOut(duration: 1.1).delay(0.15)) { parted = true }
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.4) { curtain = false }
            }
            .background(Color(hex: 0x2C4A2A))
            .toolbar(.hidden, for: .navigationBar)
        }
    }

    private func header(_ s: GameState) -> some View {
        let restored = store.content.buildings.filter { s.isRestored($0.id) }.count
        return HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                Text(L("tab.valley")).font(Brand.Typeface.display(.title2)).foregroundStyle(Brand.Palette.creamText)
                Text(L("home.restored.count", restored, store.content.buildings.count))
                    .font(.caption.weight(.semibold)).foregroundStyle(Brand.Palette.creamText.opacity(0.85))
            }
            Spacer(minLength: 6)
            if let b = store.engine.nextBuilding(s) {
                Button { store.selectedBuilding = b.id } label: { NextBuildingTeaser(building: b, state: s) }
                    .buttonStyle(SquishButtonStyle())
            }
        }
        .padding(.horizontal, 12).padding(.vertical, 8)
        .background(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(LinearGradient(colors: [Brand.Palette.wood.opacity(0.92), Brand.Palette.woodDark.opacity(0.92)], startPoint: .top, endPoint: .bottom))
                .shadow(color: .black.opacity(0.4), radius: 6, y: 3)
        )
        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(Brand.Palette.gold.opacity(0.8), lineWidth: 1.2))
        .padding(.horizontal, 10).padding(.top, 4)
    }
}

// MARK: - Where things are on the painting

/// Positions on `map_valley` as fractions of its width and height (the painting is 2:3). Tied to the art:
/// regenerate the map and these need re-placing.
enum ValleyLayout {
    static let aspect: CGFloat = 1.5

    struct Spot { let x: CGFloat; let y: CGFloat; let r: CGFloat }

    static let buildings: [String: Spot] = [
        "garden_plots": Spot(x: 0.57, y: 0.885, r: 0.13),
        "footbridge": Spot(x: 0.41, y: 0.355, r: 0.08),
        "workshop": Spot(x: 0.675, y: 0.31, r: 0.12),
        "mill": Spot(x: 0.345, y: 0.27, r: 0.12),
        "stable": Spot(x: 0.13, y: 0.65, r: 0.14),
        "bakery": Spot(x: 0.66, y: 0.44, r: 0.12),
        "market": Spot(x: 0.825, y: 0.535, r: 0.12),
        "apiary": Spot(x: 0.895, y: 0.74, r: 0.11),
        "smokehouse": Spot(x: 0.21, y: 0.475, r: 0.1),
        "greenhouse": Spot(x: 0.845, y: 0.64, r: 0.1),
        "lighthouse_dock": Spot(x: 0.62, y: 0.095, r: 0.13),
        "festival_square": Spot(x: 0.53, y: 0.545, r: 0.13),
    ]

    static let zones: [String: Spot] = [
        "mill_creek": Spot(x: 0.56, y: 0.2, r: 0.08),
        "old_woods": Spot(x: 0.17, y: 0.14, r: 0.15),
        "quarry": Spot(x: 0.87, y: 0.16, r: 0.14),
        "meadow_corral": Spot(x: 0.15, y: 0.78, r: 0.12),
    ]

    /// Paths along the dirt roads (fractions), one per villager, walked back and forth.
    static let walks: [String: [CGPoint]] = [
        "tomas": [CGPoint(x: 0.5, y: 0.6), CGPoint(x: 0.48, y: 0.47), CGPoint(x: 0.42, y: 0.38), CGPoint(x: 0.33, y: 0.33)],
        "marisol": [CGPoint(x: 0.43, y: 0.37), CGPoint(x: 0.5, y: 0.3), CGPoint(x: 0.56, y: 0.2), CGPoint(x: 0.6, y: 0.13)],
        "wren": [CGPoint(x: 0.62, y: 0.6), CGPoint(x: 0.72, y: 0.67), CGPoint(x: 0.8, y: 0.71), CGPoint(x: 0.86, y: 0.77)],
        "bram": [CGPoint(x: 0.55, y: 0.5), CGPoint(x: 0.6, y: 0.4), CGPoint(x: 0.66, y: 0.36)],
        "odile": [CGPoint(x: 0.6, y: 0.5), CGPoint(x: 0.7, y: 0.53), CGPoint(x: 0.76, y: 0.58)],
        "hollis": [CGPoint(x: 0.42, y: 0.63), CGPoint(x: 0.3, y: 0.64), CGPoint(x: 0.22, y: 0.7), CGPoint(x: 0.2, y: 0.78)],
    ]
}

// MARK: - The painting and everything on it

private struct ValleyCanvas: View {
    @Environment(GameStore.self) private var store
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let state: GameState
    let width: CGFloat

    var body: some View {
        let h = width * ValleyLayout.aspect
        let restored = Set(store.content.buildings.filter { state.isRestored($0.id) }.map(\.id))
        let available = Set(store.content.buildings.filter { !restored.contains($0.id) && store.engine.isBuildingAvailable($0, state) }.map(\.id))
        let lockedZones = Set(ValleyLayout.zones.keys.filter { store.engine.zoneLock($0, state) != nil })
        let unrestored = Set(store.content.buildings.map(\.id)).subtracting(restored)
        ZStack(alignment: .topLeading) {
            ArtImage(name: "map_valley", fallback: .tile, contentMode: .fill)
                .frame(width: width, height: h)
            // Not yet restored: the same painting, faded and greyed, only where those buildings stand.
            ArtImage(name: "map_valley", fallback: .tile, contentMode: .fill)
                .frame(width: width, height: h)
                .saturation(0.05).brightness(-0.12).contrast(0.9)
                .mask {
                    ZStack(alignment: .topLeading) {
                        ForEach(Array(unrestored), id: \.self) { id in
                            if let p = ValleyLayout.buildings[id] { softSpot(p, w: width, h: h) }
                        }
                    }
                    .frame(width: width, height: h, alignment: .topLeading)
                }
                .allowsHitTesting(false)
                .animation(.easeInOut(duration: 1.2), value: unrestored)

            Color.clear.frame(width: 1, height: 1)
                .position(x: 0.51 * width, y: 0.775 * h)
                .id("map.farmhouse")

            Walkers(state: state, width: width, height: h)
            Farmers(state: state, width: width, height: h)

            ForEach(Array(ValleyLayout.zones.keys.sorted()), id: \.self) { z in
                if let p = ValleyLayout.zones[z] {
                    ZoneMarker(zone: z, locked: lockedZones.contains(z), highlighted: store.guideHighlight == "zone:\(z)")
                        .position(x: p.x * width, y: p.y * h)
                }
            }
            ForEach(store.content.buildings) { b in
                if let p = ValleyLayout.buildings[b.id] {
                    BuildingMarker(building: b, state: state, restored: restored.contains(b.id), locked: !restored.contains(b.id) && !available.contains(b.id),
                                   highlighted: store.guideHighlight == "building:\(b.id)")
                        .position(x: p.x * width, y: p.y * h + p.r * width * 0.35)
                        .id("map.\(b.id)")
                }
            }
        }
        .frame(width: width, height: h, alignment: .topLeading)
        .animation(reduceMotion ? nil : .spring(response: 0.8, dampingFraction: 0.8), value: restored)
    }

    private func softSpot(_ p: ValleyLayout.Spot, w: CGFloat, h: CGFloat) -> some View {
        let d = p.r * w * 2
        return Circle()
            .fill(RadialGradient(colors: [.white, .white, .white.opacity(0)], center: .center, startRadius: 0, endRadius: d / 2))
            .frame(width: d, height: d)
            .position(x: p.x * w, y: p.y * h)
    }
}

// MARK: - Markers

/// A building's sign: name and stars once restored (with a tick of gold when it can be improved); a hammer that
/// hops and how far along you are while it waits to be restored.
private struct BuildingMarker: View {
    @Environment(GameStore.self) private var store
    let building: BuildingDef
    let state: GameState
    let restored: Bool
    /// Not available yet: a padlock and the name, nothing to do there.
    let locked: Bool
    let highlighted: Bool

    var body: some View {
        let lvl = store.engine.buildingLevel(building.id, state)
        let progress = store.engine.buildingProgress(building, state)
        let ready = store.engine.canRestore(building, state)
        Button { store.selectedBuilding = building.id } label: {
            VStack(spacing: 3) {
                if locked {
                    GameIcon(name: "ui_lock", fallback: "lock.fill", size: 20, tint: Brand.Palette.creamText)
                        .padding(5)
                        .background(Circle().fill(Brand.Palette.woodDark.opacity(0.9)))
                        .overlay(Circle().strokeBorder(Brand.Palette.gold.opacity(0.7), lineWidth: 1.2))
                } else if !restored {
                    GameIcon(name: "ui_hammer", fallback: "hammer.fill", size: 30, tint: Brand.Palette.creamText)
                        .padding(7)
                        .background(Circle().fill(LinearGradient(colors: [ready ? Brand.Palette.terracotta : Brand.Palette.woodLight, Brand.Palette.woodDark], startPoint: .top, endPoint: .bottom)))
                        .overlay(Circle().strokeBorder(Brand.Palette.goldLight, lineWidth: 2))
                        .shadow(color: .black.opacity(0.45), radius: 4, y: 3)
                        .bob(4, period: 1.4)
                        .wiggle(ready, period: 2.4)
                } else if store.engine.canUpgrade(building, state) {
                    GameIcon(name: "ui_xp", fallback: "arrow.up.circle.fill", size: 22)
                        .padding(4)
                        .background(Circle().fill(Brand.Palette.moss))
                        .overlay(Circle().strokeBorder(Brand.Palette.goldLight, lineWidth: 1.5))
                        .bob(3, period: 1.8)
                }
                VStack(spacing: 3) {
                    Text(store.t(building.name)).font(.caption.weight(.heavy)).foregroundStyle(Brand.Palette.creamText)
                        .lineLimit(1).fixedSize()
                    if restored {
                        if lvl >= 2 { LevelStars(level: lvl, max: store.engine.maxBuildingLevel(building), size: 8) }
                    } else if !locked {
                        LevelBar(progress: progress, tint: ready ? Brand.Palette.goldLight : Brand.Palette.sage, height: 6, label: store.t(building.name))
                            .frame(width: 70)
                    }
                }
                .padding(.horizontal, 9).padding(.vertical, 5)
                .background(Capsule().fill(LinearGradient(colors: [Brand.Palette.wood, Brand.Palette.woodDark], startPoint: .top, endPoint: .bottom)))
                .overlay(Capsule().strokeBorder(Brand.Palette.gold.opacity(0.9), lineWidth: 1.2))
                .shadow(color: .black.opacity(0.4), radius: 3, y: 2)
            }
            .overlay {
                if highlighted {
                    Circle().strokeBorder(Brand.Palette.goldLight, lineWidth: 3).frame(width: 96, height: 96)
                        .shadow(color: Brand.Palette.goldLight, radius: 8).offset(y: -20)
                        .allowsHitTesting(false)
                }
            }
        }
        .buttonStyle(SquishButtonStyle())
        .opacity(locked ? 0.85 : 1)
        .accessibilityLabel(L(restored ? "a11y.restored" : "a11y.ruined", store.t(building.name)))
    }
}

/// A work area: its craft's icon in a round badge with the place's name; locked ones show a padlock.
private struct ZoneMarker: View {
    @Environment(GameStore.self) private var store
    let zone: String
    let locked: Bool
    let highlighted: Bool

    var body: some View {
        let skill = store.content.skills.first { $0.zone == zone }
        Button {
            guard let s = store.state else { return }
            if let lock = store.engine.zoneLock(zone, s) {
                store.toast(L("farm.locked", store.zoneName(zone), store.lockText(lock)), symbol: "lock.fill")
            } else if let sp = store.space(forZone: zone) {
                store.openFarm(sp)
            }
        } label: {
            HStack(spacing: 5) {
                GameIcon(name: locked ? "ui_lock" : "skill_\(skill?.id ?? "")", fallback: locked ? "lock.fill" : (skill?.symbol ?? "leaf"), size: 22, tint: Brand.Palette.creamText)
                Text(store.zoneName(zone)).font(.caption2.weight(.heavy)).foregroundStyle(Brand.Palette.ink).lineLimit(1).fixedSize()
            }
            .padding(.leading, 4).padding(.trailing, 9).padding(.vertical, 4)
            .background(Capsule().fill(Brand.Palette.card.opacity(0.94)))
            .overlay(Capsule().strokeBorder(highlighted ? Brand.Palette.goldLight : Brand.Palette.line, lineWidth: highlighted ? 2.5 : 1))
            .shadow(color: highlighted ? Brand.Palette.goldLight : .black.opacity(0.3), radius: highlighted ? 8 : 3, y: 2)
            .opacity(locked ? 0.8 : 1)
        }
        .buttonStyle(SquishButtonStyle())
        .accessibilityLabel(store.zoneName(zone))
    }
}

// MARK: - People

/// Villagers who live in the valley now, strolling back and forth along their own path. Tap one to visit them;
/// a speech mark floats over anyone whose request you can deliver.
private struct Walkers: View {
    @Environment(GameStore.self) private var store
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let state: GameState
    let width: CGFloat
    let height: CGFloat

    var body: some View {
        let here = store.content.villagers.filter { store.engine.isVillagerPresent($0, state) && ValleyLayout.walks[$0.id] != nil }
        let waiting = Set(store.engine.activeRequests(state).filter { store.engine.canDeliver($0, state) }.map(\.villager))
        TimelineView(.animation(minimumInterval: 1.0 / 24, paused: reduceMotion)) { ctx in
            let t = ctx.date.timeIntervalSinceReferenceDate
            ZStack(alignment: .topLeading) {
                ForEach(Array(here.enumerated()), id: \.element.id) { i, v in
                    let (p, dir, step) = Self.walk(ValleyLayout.walks[v.id]!, t: t + Double(i) * 17, speed: 0.012)
                    let size = max(40, width * 0.075)
                    Button {
                        store.selectedVillager = v.id
                        store.tab = .villagers
                    } label: {
                        ArtImage(name: "walker_\(v.id)", fallback: .symbol("figure.walk", Brand.Palette.creamText))
                            .frame(width: size, height: size)
                            .scaleEffect(x: dir, y: 1)
                            .offset(y: reduceMotion ? 0 : -abs(sin(step)) * 2.5)
                            .rotationEffect(.degrees(reduceMotion ? 0 : sin(step) * 2.5))
                            .background(alignment: .bottom) {
                                Ellipse().fill(.black.opacity(0.25)).frame(width: size * 0.4, height: size * 0.1).offset(y: -size * 0.02)
                            }
                            .overlay(alignment: .top) {
                                if waiting.contains(v.id) {
                                    Image(systemName: "exclamationmark.bubble.fill").font(.system(size: 18, weight: .bold))
                                        .foregroundStyle(Brand.Palette.terracotta, .white)
                                        .offset(y: -12).bob(3, period: 1.2)
                                }
                            }
                    }
                    .buttonStyle(SquishButtonStyle())
                    .position(x: p.x * width, y: p.y * height - size * 0.4)
                    .accessibilityLabel(store.villagerName(v.id))
                }
            }
            .frame(width: width, height: height, alignment: .topLeading)
        }
    }

    /// Where along the path a walker is at time `t`: ping-pong between the ends, facing the way they go.
    static func walk(_ pts: [CGPoint], t: Double, speed: Double) -> (CGPoint, CGFloat, Double) {
        var lens: [Double] = []
        for i in 1..<pts.count { lens.append(hypot(pts[i].x - pts[i - 1].x, pts[i].y - pts[i - 1].y)) }
        let total = lens.reduce(0, +)
        guard total > 0 else { return (pts[0], 1, 0) }
        // Walk, then rest a moment at each end.
        let pause = 2.5
        let leg = total / speed
        let cycle = 2 * (leg + pause)
        let m = t.truncatingRemainder(dividingBy: cycle)
        var d: Double; var forward = true
        if m < leg { d = m * speed }
        else if m < leg + pause { d = total }
        else if m < 2 * leg + pause { d = total - (m - leg - pause) * speed; forward = false }
        else { d = 0; forward = false }
        var i = 0
        while i < lens.count - 1 && d > lens[i] { d -= lens[i]; i += 1 }
        let f = lens[i] > 0 ? min(1, d / lens[i]) : 0
        let a = pts[i], b = pts[i + 1]
        let p = CGPoint(x: a.x + (b.x - a.x) * f, y: a.y + (b.y - a.y) * f)
        let goingRight = forward ? b.x >= a.x : a.x >= b.x
        let moving = m < leg || (m >= leg + pause && m < 2 * leg + pause)
        return (p, goingRight ? 1 : -1, moving ? t * 7 : 0)
    }
}

/// The farmer (and the helper, with Pro) standing where they're working, with what they're making above them.
private struct Farmers: View {
    @Environment(GameStore.self) private var store
    let state: GameState
    let width: CGFloat
    let height: CGFloat

    var body: some View {
        // Up to two places with a job running out in the valley (the creek, the woods, the quarry, the meadow).
        let busy: [ActivityDef] = (store.engine.stations?.structures ?? []).compactMap { st -> ActivityDef? in
            guard st.zone != nil, let j = store.engine.posts(st, state).first(where: { $0.job != nil })?.job else { return nil }
            return store.content.activityByID[j]
        }
        let spots = Array(Dictionary(grouping: busy, by: \.zone).values.compactMap(\.first).sorted { $0.zone < $1.zone }.prefix(2))
        ZStack(alignment: .topLeading) {
            ForEach(spots.indices, id: \.self) { i in
                if let a = spots[safeIndex: i], let p = ValleyLayout.zones[a.zone] {
                    let size = max(46, width * 0.085)
                    VStack(spacing: 0) {
                        ItemIcon(item: store.activityIcon(a), size: 20)
                            .padding(4).background(Circle().fill(.white.opacity(0.92)))
                            .overlay(Circle().strokeBorder(Brand.Palette.gold, lineWidth: 1))
                            .bob(3, period: 1.6)
                        ArtImage(name: i == 0 ? "char_farmer_idle" : "char_helper_idle")
                            .frame(width: size * 0.7, height: size)
                    }
                    .position(x: (p.x + (i == 0 ? 0.05 : 0.09)) * width, y: (p.y - 0.035) * height)
                    .allowsHitTesting(false)
                }
            }
        }
        .frame(width: width, height: height, alignment: .topLeading)
    }
}

// MARK: - Clouds

/// A soft bank of painted-looking cloud puffs that drifts a little. Deterministic for a given seed.
private struct CloudCluster: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let seed: Int
    let size: CGFloat
    @State private var drift = false

    var body: some View {
        let puffs = Self.puffs(seed)
        let body = ZStack {
            ForEach(Array(puffs.enumerated()), id: \.offset) { _, p in
                Circle().frame(width: size * p.z, height: size * p.z).offset(x: size * p.x, y: size * p.y)
            }
        }
        ZStack {
            // A thin blue-grey rim around the whole cloud (not around every puff), then the puffs,
            // then a cool shade on the underside so it reads as volume.
            body.foregroundStyle(Color(hex: 0xBFD2DE)).scaleEffect(1.025)
            body.foregroundStyle(.white)
            LinearGradient(colors: [.clear, Color(hex: 0xC7D9E4), Color(hex: 0xAFC6D4)], startPoint: .init(x: 0.5, y: 0.35), endPoint: .bottom)
                .mask(body)
            RadialGradient(colors: [.white.opacity(0.9), .clear], center: .init(x: 0.4, y: 0.3), startRadius: 0, endRadius: size * 0.35)
                .mask(body)
        }
        .frame(width: size * 1.4, height: size)
        .compositingGroup()
        .shadow(color: Color(hex: 0x4A6A7A).opacity(0.35), radius: 8, y: 6)
        .offset(x: drift && !reduceMotion ? size * 0.05 : -size * 0.05)
        .onAppear {
            guard !reduceMotion else { return }
            withAnimation(.easeInOut(duration: 4 + Double(abs(seed) % 3)).repeatForever(autoreverses: true)) { drift = true }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private struct Puff { let x: CGFloat; let y: CGFloat; let z: CGFloat }

    private static func puffs(_ seed: Int) -> [Puff] {
        var r = UInt64(bitPattern: Int64(seed)) | 1
        func next() -> CGFloat { r = r &* 6364136223846793005 &+ 1442695040888963407; return CGFloat(r >> 33) / CGFloat(1 << 31) }
        var out: [Puff] = []
        for i in 0..<9 {
            let a = CGFloat(i) / 9 * .pi * 2
            let rad = 0.18 + next() * 0.12
            out.append(Puff(x: cos(a) * rad, y: sin(a) * rad * 0.55, z: 0.38 + next() * 0.22))
        }
        out.append(Puff(x: 0, y: -0.04, z: 0.6))
        return out
    }
}

/// Two banks of cloud that cover the screen and slide apart: arriving in the valley.
private struct CloudCurtain: View {
    let parted: Bool
    var body: some View {
        GeometryReader { g in
            ZStack {
                CloudCluster(seed: 11, size: g.size.width * 1.3)
                    .position(x: g.size.width * 0.2, y: g.size.height * 0.35)
                    .offset(x: parted ? -g.size.width * 1.2 : 0)
                CloudCluster(seed: 29, size: g.size.width * 1.3)
                    .position(x: g.size.width * 0.8, y: g.size.height * 0.65)
                    .offset(x: parted ? g.size.width * 1.2 : 0)
                CloudCluster(seed: 47, size: g.size.width * 1.1)
                    .position(x: g.size.width * 0.5, y: g.size.height * 0.5)
                    .scaleEffect(parted ? 1.8 : 1)
                    .opacity(parted ? 0 : 1)
            }
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
    }
}
