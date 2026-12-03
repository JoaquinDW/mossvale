import SwiftUI
import MossvaleEngine

/// The garden beds on the home screen: tap to plant, water when a drop shows up, harvest when it shines.
struct GardenCard: View {
    @Environment(GameStore.self) private var store
    let state: GameState
    @State private var picking: BedPick?
    @State private var pops: [Int: [Pop]] = [:]

    struct BedPick: Identifiable { let id: Int }
    struct Pop: Identifiable, Equatable { let id = UUID(); let result: HarvestResult }

    private let columns = Array(repeating: GridItem(.flexible(), spacing: 8), count: 3)

    var body: some View {
        let beds = store.engine.beds(state)
        TimelineView(.animation(minimumInterval: 1.0 / 20)) { ctx in
            let now = ctx.date
            let ripe = beds.filter { store.engine.phase($0, at: now).isRipe }.count
            let replant = store.replantable(state)
            VStack(alignment: .leading, spacing: 10) {
                header(ripe: ripe, replant: replant)
                LazyVGrid(columns: columns, spacing: 8) {
                    ForEach(beds.indices, id: \.self) { i in
                        BedTile(bed: beds[i], index: i, now: now, pops: pops[i] ?? []) { tap(i, beds[i], now) }
                            .contextMenu { upgradeButton(i, beds[i]) }
                    }
                    if let price = store.engine.nextBedPrice(state) { NewBedTile(price: price, coins: state.coins) }
                }
                if state.gardenHarvests < 6 {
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
            GameIcon(name: "skill_farming", fallback: "leaf.fill", size: 30)
            VStack(alignment: .leading, spacing: 0) {
                Text(L("garden.title")).font(Brand.Typeface.title(.headline)).foregroundStyle(Brand.Palette.creamText)
                Text(L("garden.sub")).font(.caption2.weight(.semibold)).foregroundStyle(Brand.Palette.creamText.opacity(0.7))
            }
            Spacer(minLength: 4)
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
            GameIcon(name: "ui_seed_packet", fallback: "plus.circle.fill", size: 40, tint: Brand.Palette.goldLight)
                .rotationEffect(.degrees(-8 + 4 * sin(t * 2 + Double(index))))
                .offset(y: -6 - 2 * abs(sin(t * 2 + Double(index))))
                .shadow(color: .black.opacity(0.45), radius: 2, y: 2)
        case .growing(_, _, let thirsty):
            if thirsty {
                GameIcon(name: "ui_watering_can", fallback: "drop.fill", size: 40, tint: Brand.Palette.creek)
                    .rotationEffect(.degrees(-14 + 8 * sin(t * 3.2)), anchor: .bottomLeading)
                    .shadow(color: .black.opacity(0.45), radius: 2, y: 2)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
                    .offset(x: 4, y: -6)
                    .accessibilityHidden(true)
            }
        case .ripe(let freshLeft):
            ItemIcon(item: item, size: 48)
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
            .foregroundStyle(text).lineLimit(1).minimumScaleFactor(0.7)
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
            .scaleEffect(configuration.isPressed ? 0.94 : 1)
            .animation(.spring(response: 0.25, dampingFraction: 0.6), value: configuration.isPressed)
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
                        Text(L("garden.pick.title")).font(Brand.Typeface.display(.title2)).foregroundStyle(Brand.Palette.ink)
                        Text(L("garden.pick.how")).font(.subheadline).foregroundStyle(Brand.Palette.inkSoft)
                        if let cost = store.engine.upgradeCost(bed) {
                            let pct = Int(((store.engine.garden?.yieldPerLevel ?? 0) * 100).rounded())
                            Button { store.upgradeBed(bedIndex) } label: {
                                Label(L("garden.upgrade", bed.level + 1, pct, cost.formatted()), systemImage: "arrow.up.circle.fill")
                                    .frame(maxWidth: .infinity)
                            }
                            .buttonStyle(SoftButtonStyle(color: Brand.Palette.amber))
                            .disabled(s.coins < cost)
                        }
                        ForEach(store.engine.gardenCrops(), id: \.crop.activity) { c in
                            row(c.crop, c.activity, bed: bed, s)
                        }
                    }
                    .padding(14)
                }
                .background(Brand.Palette.paper)
                .toolbar(.hidden, for: .navigationBar)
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
                            Text(L("garden.pick.yield", store.engine.baseYield(a.id, bedLevel: bed.level), store.engine.freshYield(a.id, bedLevel: bed.level)))
                                .font(.caption.weight(.bold)).foregroundStyle(Brand.Palette.moss)
                            Text(seeds > 0 ? L("garden.pick.seeds", seeds.formatted()) : L("garden.pick.noseed", store.skillName(a.skill)))
                                .font(.caption).foregroundStyle(seeds > 0 ? Brand.Palette.inkSoft : Brand.Palette.terracotta)
                        }
                    }
                    Spacer(minLength: 4)
                    if lock == nil {
                        Button(L("garden.plant")) {
                            store.plant(a.id, bed: bedIndex)
                            dismiss()
                        }
                        .buttonStyle(SoftButtonStyle(color: Brand.Palette.moss))
                        .disabled(seeds < 1)
                    }
                }
            }
        }
    }
}
