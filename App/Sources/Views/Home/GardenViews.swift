import SwiftUI
import MossvaleEngine

/// The garden beds on the home screen: tap to plant, water when a drop shows up, harvest when it shines.
struct GardenCard: View {
    @Environment(GameStore.self) private var store
    let state: GameState
    @State private var picking: BedPick?
    @State private var pops: [Int: [Pop]] = [:]
    /// Where each bed sits, for sweeping a finger across them.
    @State private var bedFrames: [Int: CGRect] = [:]
    @State private var sweep: Sweep?

    /// One finger dragged across the beds: harvest what's ripe, water what's thirsty, sow what's empty.
    struct Sweep { var at: CGPoint; var tool: String; var visited: Set<Int> = []; var notes = 0 }

    struct BedPick: Identifiable { let id: Int }
    struct Pop: Identifiable, Equatable { let id = UUID(); let result: HarvestResult }

    private let columns = Array(repeating: GridItem(.flexible(), spacing: 6), count: 4)

    var body: some View {
        let beds = store.engine.beds(state)
        TimelineView(.animation(minimumInterval: 1.0 / 20)) { ctx in
            let now = ctx.date
            let ripe = beds.filter { store.engine.phase($0, at: now).isRipe }.count
            let replant = store.replantable(state)
            VStack(alignment: .leading, spacing: 10) {
                // Always the same height, so the beds don't jump while you sweep across them.
                header(ripe: ripe, replant: replant).frame(height: 38)
                let sweepable = beds.indices.contains { action(for: $0, beds[$0], now) != nil }
                LazyVGrid(columns: columns, spacing: 6) {
                    ForEach(beds.indices, id: \.self) { i in
                        BedTile(bed: beds[i], index: i, now: now, pops: pops[i] ?? []) { tap(i, beds[i], now) }
                            .contextMenu { upgradeButton(i, beds[i]) }
                            .onGeometryChange(for: CGRect.self) { $0.frame(in: .named("beds")) } action: { bedFrames[i] = $0 }
                            .scaleEffect(sweep?.visited.contains(i) == true ? 0.94 : 1)
                            .animation(.spring(response: 0.25, dampingFraction: 0.45), value: sweep?.visited.contains(i) == true)
                    }
                    if let price = store.engine.nextBedPrice(state) { NewBedTile(price: price, coins: state.coins) }
                }
                .coordinateSpace(.named("beds"))
                .overlay(alignment: .topLeading) {
                    if let sw = sweep {
                        // The tool follows the finger, tipped over as if it's working.
                        GameIcon(name: sw.tool, fallback: "hand.point.up.left.fill", size: 54)
                            .rotationEffect(.degrees(-28))
                            .shadow(color: .black.opacity(0.45), radius: 4, y: 3)
                            .position(x: sw.at.x + 18, y: sw.at.y - 30)
                            .allowsHitTesting(false)
                            .transition(.scale.combined(with: .opacity))
                    }
                }
                .highPriorityGesture(sweepGesture(beds, now), including: sweepable ? .all : .subviews)
                if ripe + replant >= 2 && state.gardenHarvests < 40 {
                    Label(L("garden.swipe"), systemImage: "hand.draw.fill")
                        .font(.caption.weight(.bold)).foregroundStyle(Brand.Palette.goldLight)
                } else if state.gardenHarvests < 6 {
                    Label(L("garden.tip"), systemImage: "sparkles")
                        .font(.caption).foregroundStyle(Brand.Palette.creamText.opacity(0.85))
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .padding(10)
        .background(RoundedRectangle(cornerRadius: Brand.Metrics.corner, style: .continuous).fill(.black.opacity(0.22)))
        .overlay(RoundedRectangle(cornerRadius: Brand.Metrics.corner, style: .continuous).strokeBorder(Brand.Palette.gold.opacity(0.55), lineWidth: 1.5))
        .sheet(item: $picking) { p in SeedPicker(bedIndex: p.id).presentationDetents([.medium, .large]) }
    }

    private func header(ripe: Int, replant: Int) -> some View {
        HStack(spacing: 8) {
            Spacer(minLength: 0)
            if replant > 0 {
                Button(L("garden.replant", replant)) { store.replantAll() }
                    .buttonStyle(SoftButtonStyle(color: Brand.Palette.woodLight))
            }
            if ripe > 0 {
                Button(L("garden.harvestAll", ripe)) {
                    for (i, h) in store.harvestAll() { addPop(i, h) }
                }
                .buttonStyle(SoftButtonStyle(color: Brand.Palette.moss))
            }
        }
    }

    @ViewBuilder private func upgradeButton(_ i: Int, _ bed: Bed) -> some View {
        if let cost = store.engine.upgradeCost(bed) {
            let pct = Int(((store.engine.garden?.yieldPerLevel ?? 0) * 100).rounded())
            Button { store.upgradeBed(i) } label: {
                Label(L("garden.upgrade", bed.level + 1, pct, cost.formatted()), systemImage: "arrow.up.circle")
            }
            .disabled(state.coins < cost)
        }
    }

    private func tap(_ i: Int, _ bed: Bed, _ now: Date) {
        switch store.engine.phase(bed, at: now) {
        case .empty:
            picking = BedPick(id: i)
            store.feedback.play(.tap)
        case .growing(_, _, let thirsty):
            if thirsty { store.water(bed: i) } else { store.feedback.play(.tap) }
        case .ripe:
            if let h = store.harvest(bed: i) { addPop(i, h) }
        }
    }

    /// What a sweep does to this bed right now, and the tool it shows; nil when there's nothing to do.
    private func action(for i: Int, _ bed: Bed, _ now: Date) -> String? {
        switch store.engine.phase(bed, at: now) {
        case .ripe: return "ui_basket"
        case .growing(_, _, let thirsty): return thirsty ? "ui_watering_can" : nil
        case .empty:
            guard let c = bed.lastCrop, store.engine.cropLock(c, state) == nil, let item = store.engine.cropItem(c),
                  state.count(item) > 0 || store.engine.isFreeSeed(c, state) else { return nil }
            return "ui_seed_packet"
        }
    }

    private func sweepGesture(_ beds: [Bed], _ now: Date) -> some Gesture {
        DragGesture(minimumDistance: 8, coordinateSpace: .named("beds"))
            .onChanged { g in
                if sweep == nil {
                    // The tool comes from the first bed with something to do along the way.
                    let first = bedFrames.first { $0.value.contains(g.startLocation) }?.key
                    let tool = first.flatMap { i in beds[safeIndex: i].flatMap { action(for: i, $0, now) } } ?? "ui_basket"
                    withAnimation(.spring(response: 0.25, dampingFraction: 0.7)) { sweep = Sweep(at: g.location, tool: tool) }
                }
                sweep?.at = g.location
                guard let i = bedFrames.first(where: { $0.value.insetBy(dx: 4, dy: 4).contains(g.location) })?.key,
                      sweep?.visited.contains(i) == false else { return }
                sweep?.visited.insert(i)
                let fresh = store.engine.beds(state)
                guard let bed = fresh[safeIndex: i] else { return }
                switch store.engine.phase(bed, at: .now) {
                case .ripe:
                    if let h = store.harvest(bed: i, quiet: true) {
                        addPop(i, h)
                        store.feedback.harvestNote(sweep?.notes ?? 0)
                        sweep?.notes += 1
                    }
                case .growing(_, _, let thirsty):
                    if thirsty { store.water(bed: i) }
                case .empty:
                    if action(for: i, bed, .now) != nil, let c = bed.lastCrop { store.plant(c, bed: i) }
                }
            }
            .onEnded { _ in withAnimation(.easeOut(duration: 0.2)) { sweep = nil } }
    }

    private func addPop(_ i: Int, _ h: HarvestResult) {
        let p = Pop(result: h)
        pops[i, default: []].append(p)
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.3) { pops[i]?.removeAll { $0 == p } }
    }
}

/// One bed: a patch of soil with what's growing, its timer, and what it needs.
struct BedTile: View {
    @Environment(GameStore.self) private var store
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let bed: Bed
    let index: Int
    let now: Date
    let pops: [GardenCard.Pop]
    let action: () -> Void

    var body: some View {
        let phase = store.engine.phase(bed, at: now)
        let item = bed.crop.flatMap(store.engine.cropItem).flatMap { store.content.itemByID[$0] }
        let t = reduceMotion ? 0 : now.timeIntervalSinceReferenceDate
        let shape = RoundedRectangle(cornerRadius: 14, style: .continuous)
        Button(action: action) {
            VStack(spacing: 4) {
                ZStack {
                    ArtImage(name: Self.art(phase), fallback: .symbol("square.fill", Brand.Palette.wood))
                        .shadow(color: phase.isFresh ? Brand.Palette.goldLight.opacity(0.75) : .black.opacity(0.4),
                                radius: phase.isFresh ? 8 : 3, y: phase.isFresh ? 0 : 3)
                    onTop(phase, item: item, t: t)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                footer(phase)
            }
            .padding(6)
            .background(shape.fill(.black.opacity(0.2)))
            .overlay(shape.strokeBorder(phase.isFresh ? Brand.Palette.goldLight : Brand.Palette.gold.opacity(0.25), lineWidth: phase.isFresh ? 2 : 1))
            .overlay(alignment: .topLeading) {
                if bed.level > 1 {
                    Text(L("garden.level", bed.level))
                        .font(.system(size: 10, weight: .heavy, design: .rounded)).foregroundStyle(Brand.Palette.ink)
                        .padding(.horizontal, 5).padding(.vertical, 1)
                        .background(Capsule().fill(Brand.Palette.goldLight))
                        .padding(5)
                }
            }
            .overlay { ForEach(pops) { p in HarvestPop(result: p.result) } }
            .aspectRatio(0.86, contentMode: .fit)
        }
        .buttonStyle(BedPress())
        .accessibilityLabel(a11y(phase, item: item))
    }

    /// The painted bed for each moment: tilled, sown, sprouting, leafy, grown; dry when it asks for water.
    static func art(_ phase: BedPhase) -> String {
        switch phase {
        case .empty: return "bed_empty"
        case .ripe: return "bed_grown"
        case .growing(let p, _, let thirsty):
            if thirsty { return "bed_dry" }
            return p < 0.2 ? "bed_seeded" : p < 0.45 ? "bed_sprout" : p < 0.75 ? "bed_young" : "bed_grown"
        }
    }

    @ViewBuilder private func onTop(_ phase: BedPhase, item: ItemDef?, t: Double) -> some View {
        switch phase {
        case .empty:
            GameIcon(name: "ui_seed_packet", fallback: "plus.circle.fill", size: 32, tint: Brand.Palette.goldLight)
                .rotationEffect(.degrees(-8 + 4 * sin(t * 2 + Double(index))))
                .offset(y: -6 - 2 * abs(sin(t * 2 + Double(index))))
                .shadow(color: .black.opacity(0.45), radius: 2, y: 2)
        case .growing(_, _, let thirsty):
            if thirsty {
                GameIcon(name: "ui_watering_can", fallback: "drop.fill", size: 32, tint: Brand.Palette.creek)
                    .rotationEffect(.degrees(-14 + 8 * sin(t * 3.2)), anchor: .bottomLeading)
                    .shadow(color: .black.opacity(0.45), radius: 2, y: 2)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
                    .offset(x: 4, y: -6)
                    .accessibilityHidden(true)
            }
        case .ripe(let freshLeft):
            ItemIcon(item: item, size: 38)
                .shadow(color: freshLeft > 0 ? Brand.Palette.goldLight.opacity(0.9) : .black.opacity(0.5), radius: freshLeft > 0 ? 6 : 2, y: freshLeft > 0 ? 0 : 2)
                .offset(y: -14 - 4 * abs(sin(t * 2.6 + Double(index))))
                .overlay(alignment: .topTrailing) {
                    if freshLeft > 0 {
                        Image(systemName: "sparkle").font(.system(size: 13, weight: .bold)).foregroundStyle(Brand.Palette.goldLight)
                            .opacity(0.5 + 0.5 * sin(t * 4)).offset(x: 6, y: -18)
                    }
                }
        }
    }

    @ViewBuilder private func footer(_ phase: BedPhase) -> some View {
        switch phase {
        case .empty:
            timerPill(L("garden.plant"), fill: Brand.Palette.goldLight, text: Brand.Palette.ink)
        case .growing(let p, let remaining, let thirsty):
            if thirsty {
                timerPill(L("garden.water"), fill: Brand.Palette.creek, text: Brand.Palette.creamText)
            } else {
                ZStack(alignment: .leading) {
                    Capsule().fill(Brand.Palette.woodDark.opacity(0.9))
                    Capsule().fill(Brand.Palette.sage.opacity(0.85))
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .scaleEffect(x: max(0.08, p), anchor: .leading)
                    Text(clock(remaining)).font(.system(size: 12, weight: .heavy, design: .rounded)).monospacedDigit()
                        .foregroundStyle(Brand.Palette.creamText).shadow(color: .black.opacity(0.6), radius: 1)
                        .frame(maxWidth: .infinity)
                }
                .frame(height: 18)
                .overlay(Capsule().strokeBorder(Brand.Palette.gold.opacity(0.5), lineWidth: 1))
            }
        case .ripe(let freshLeft):
            if freshLeft > 0 {
                timerPill(L("garden.fresh", clock(freshLeft)), fill: Brand.Palette.goldLight, text: Brand.Palette.ink)
            } else {
                timerPill(L("garden.ready"), fill: Brand.Palette.moss, text: Brand.Palette.creamText)
            }
        }
    }

    private func timerPill(_ s: String, fill: Color, text: Color) -> some View {
        Text(s).font(.system(size: 12, weight: .heavy, design: .rounded)).monospacedDigit()
            .foregroundStyle(text).lineLimit(1).minimumScaleFactor(0.55)
            .frame(maxWidth: .infinity).frame(height: 18)
            .background(Capsule().fill(fill))
    }

    private func a11y(_ phase: BedPhase, item: ItemDef?) -> String {
        let name = item.map { store.itemName($0.id) } ?? ""
        switch phase {
        case .empty: return L("garden.a11y.empty") + ". " + L("garden.plant")
        case .growing(_, let r, let thirsty): return thirsty ? L("garden.a11y.thirsty", name) : L("garden.a11y.growing", name, formatDuration(r))
        case .ripe: return L("garden.a11y.ripe", name)
        }
    }
}

/// "0:45", "12:03", "1:05:00".
func clock(_ seconds: Double) -> String {
    let s = Int(seconds.rounded(.up))
    if s >= 3600 { return String(format: "%d:%02d:%02d", s / 3600, s % 3600 / 60, s % 60) }
    return String(format: "%d:%02d", s / 60, s % 60)
}

struct BedPress: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(x: configuration.isPressed ? 0.97 : 1, y: configuration.isPressed ? 0.91 : 1, anchor: .bottom)
            .animation(configuration.isPressed ? .easeOut(duration: 0.07) : .spring(response: 0.32, dampingFraction: 0.42), value: configuration.isPressed)
    }
}

/// "+12" with the crop, rising out of the bed (gold when the harvest was golden).
private struct HarvestPop: View {
    @Environment(GameStore.self) private var store
    let result: HarvestResult
    @State private var up = false
    var body: some View {
        HStack(spacing: 3) {
            Text("+\(result.qty)").font(.system(size: 20, weight: .heavy, design: .rounded))
                .foregroundStyle(result.golden ? Brand.Palette.goldLight : Brand.Palette.creamText)
            ItemIcon(item: store.content.itemByID[result.item], size: 22)
            if result.golden { Image(systemName: "sparkles").foregroundStyle(Brand.Palette.goldLight) }
        }
        .shadow(color: .black.opacity(0.8), radius: 2, y: 1)
        .scaleEffect(up ? 1.15 : 0.6)
        .offset(y: up ? -44 : 0)
        .opacity(up ? 0 : 1)
        .onAppear { withAnimation(.easeOut(duration: 1.2)) { up = true } }
        .allowsHitTesting(false)
    }
}

/// The next bed to buy.
private struct NewBedTile: View {
    @Environment(GameStore.self) private var store
    let price: Int
    let coins: Int
    var body: some View {
        Button { store.buyBed() } label: {
            VStack(spacing: 4) {
                ZStack {
                    ArtImage(name: "bed_empty", fallback: .symbol("square.fill", Brand.Palette.wood))
                        .saturation(0.2).brightness(-0.25).opacity(0.7)
                    GameIcon(name: "ui_lock", fallback: "lock.fill", size: 30, tint: Brand.Palette.goldLight)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                CoinLabel(amount: price).environment(\.onDark, true).frame(height: 18)
            }
            .padding(6)
            .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(.black.opacity(0.18)))
            .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(style: StrokeStyle(lineWidth: 1.5, dash: [6, 4])).foregroundStyle(Brand.Palette.gold.opacity(0.7)))
            .aspectRatio(0.86, contentMode: .fit)
            .accessibilityLabel(L("garden.newBed"))
            .opacity(coins >= price ? 1 : 0.6)
        }
        .buttonStyle(BedPress())
        .disabled(coins < price)
    }
}

/// Pick what to plant in a bed: every crop you can grow, how long it takes, what it gives, and your seeds.
struct SeedPicker: View {
    @Environment(GameStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    let bedIndex: Int

    var body: some View {
        NavigationStack {
            if let s = store.state {
                let bed = store.engine.beds(s)[safeIndex: bedIndex] ?? Bed()
                ScrollView {
                    VStack(alignment: .leading, spacing: 10) {
                        if let cost = store.engine.upgradeCost(bed) {
                            let pct = Int(((store.engine.garden?.yieldPerLevel ?? 0) * 100).rounded())
                            Button { store.upgradeBed(bedIndex) } label: {
                                Label(L("garden.upgrade", bed.level + 1, pct, cost.formatted()), systemImage: "arrow.up.circle.fill")
                                    .frame(maxWidth: .infinity)
                            }
                            .buttonStyle(SoftButtonStyle(color: Brand.Palette.amber))
                            .disabled(s.coins < cost)
                        }
                        ForEach(Array(store.engine.gardenCrops().enumerated()), id: \.element.crop.activity) { n, c in
                            row(c.crop, c.activity, bed: bed, s).cascade(n)
                        }
                    }
                    .padding(14)
                }
                .gameSheet(L("garden.pick.title"), subtitle: L("garden.pick.how"), icon: "ui_seed_packet", symbol: "leaf.fill")
            }
        }
    }

    @ViewBuilder private func row(_ crop: GardenDef.Crop, _ a: ActivityDef, bed: Bed, _ s: GameState) -> some View {
        let item = a.primaryOutput
        let lock = store.engine.cropLock(a.id, s)
        let seeds = s.count(item)
        if let lock, a.level > store.engine.level(a.skill, s) + 10 {
            EmptyView()   // far away: keep the list short
        } else {
            PaperCard(padding: 10) {
                HStack(spacing: 10) {
                    ItemIcon(item: store.content.itemByID[item], size: 42, silhouette: lock != nil)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(store.itemName(item)).font(Brand.Typeface.title(.headline)).foregroundStyle(Brand.Palette.ink)
                        Text(L("garden.pick.time", formatDuration(crop.seconds))).font(.caption.weight(.semibold)).foregroundStyle(Brand.Palette.inkSoft)
                        if let lock {
                            Label(store.lockText(lock), systemImage: "lock.fill").font(.caption.weight(.bold)).foregroundStyle(Brand.Palette.amber)
                        } else {
                            Text(L("garden.pick.yield", store.engine.baseYield(a.id, bedLevel: bed.level, s), store.engine.freshYield(a.id, bedLevel: bed.level, s)))
                                .font(.caption.weight(.bold)).foregroundStyle(Brand.Palette.moss)
                            let free = store.engine.isFreeSeed(a.id, s)
                            Text(seeds > 0 ? L("garden.pick.seeds", seeds.formatted()) : free ? L("garden.pick.free") : L("garden.pick.noseed", store.skillName(a.skill)))
                                .font(.caption).foregroundStyle(seeds > 0 || free ? Brand.Palette.inkSoft : Brand.Palette.terracotta)
                        }
                    }
                    Spacer(minLength: 4)
                    if lock == nil {
                        Button(L("garden.plant")) {
                            store.plant(a.id, bed: bedIndex)
                            dismiss()
                        }
                        .buttonStyle(SoftButtonStyle(color: Brand.Palette.moss))
                        .disabled(seeds < 1 && !store.engine.isFreeSeed(a.id, s))
                    }
                }
            }
        }
    }
}
