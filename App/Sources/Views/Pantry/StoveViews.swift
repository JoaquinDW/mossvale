import SwiftUI
import MossvaleEngine

/// The stoves at the top of the Table tab: pick a dish, stir when it boils, take it out while it's just right.
struct StovesCard: View {
    @Environment(GameStore.self) private var store
    let state: GameState
    @State private var picking: StovePick?
    @State private var pops: [Int: [Pop]] = [:]

    struct StovePick: Identifiable { let id: Int }
    struct Pop: Identifiable, Equatable { let id = UUID(); let result: PotResult }

    private let columns = Array(repeating: GridItem(.flexible(), spacing: 8), count: 3)

    var body: some View {
        let stoves = store.engine.stoves(state)
        TimelineView(.animation(minimumInterval: 1.0 / 20)) { ctx in
            let now = ctx.date
            let done = stoves.filter { store.engine.phase($0, at: now).isDone }.count
            let again = store.recookable(state)
            VStack(alignment: .leading, spacing: 10) {
                header(done: done, again: again)
                LazyVGrid(columns: columns, spacing: 8) {
                    ForEach(stoves.indices, id: \.self) { i in
                        StoveTile(stove: stoves[i], index: i, now: now, pops: pops[i] ?? []) { tap(i, stoves[i], now) }
                            .contextMenu { upgradeButton(i, stoves[i]) }
                    }
                    if let price = store.engine.nextStovePrice(state) { NewStoveTile(price: price, coins: state.coins) }
                }
                if state.potsCooked < 4 {
                    Label(L("stove.tip"), systemImage: "sparkles")
                        .font(.caption).foregroundStyle(Brand.Palette.creamText.opacity(0.85))
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .padding(10)
        .background(RoundedRectangle(cornerRadius: Brand.Metrics.corner, style: .continuous).fill(.black.opacity(0.22)))
        .overlay(RoundedRectangle(cornerRadius: Brand.Metrics.corner, style: .continuous).strokeBorder(Brand.Palette.gold.opacity(0.55), lineWidth: 1.5))
        .sheet(item: $picking) { p in DishPicker(stoveIndex: p.id).presentationDetents([.medium, .large]) }
    }

    private func header(done: Int, again: Int) -> some View {
        HStack(spacing: 8) {
            GameIcon(name: "skill_cooking", fallback: "flame.fill", size: 30)
            VStack(alignment: .leading, spacing: 0) {
                Text(L("stove.title")).font(Brand.Typeface.title(.headline)).foregroundStyle(Brand.Palette.creamText)
                Text(L("stove.sub")).font(.caption2.weight(.semibold)).foregroundStyle(Brand.Palette.creamText.opacity(0.7))
            }
            Spacer(minLength: 4)
            if again > 0 {
                Button(L("stove.again", again)) { store.cookAgainAll() }
                    .buttonStyle(SoftButtonStyle(color: Brand.Palette.woodLight))
            }
            if done > 0 {
                Button(L("stove.takeAll", done)) {
                    for (i, p) in store.takeOutAll() { addPop(i, p) }
                }
                .buttonStyle(SoftButtonStyle(color: Brand.Palette.moss))
            }
        }
    }

    @ViewBuilder private func upgradeButton(_ i: Int, _ stove: Stove) -> some View {
        if let cost = store.engine.upgradeCost(stove) {
            Button { store.upgradeStove(i) } label: {
                Label(L("stove.upgrade", stove.level + 1, upgradePercent, cost.formatted()), systemImage: "arrow.up.circle")
            }
            .disabled(state.coins < cost)
        }
    }

    private var upgradePercent: Int { Int(((store.engine.kitchen?.portionsPerLevel ?? 0) * 100).rounded()) }

    private func tap(_ i: Int, _ stove: Stove, _ now: Date) {
        switch store.engine.phase(stove, at: now) {
        case .empty:
            picking = StovePick(id: i)
            store.feedback.play(.tap)
        case .cooking(_, _, let boiling):
            if boiling { store.stir(stove: i) } else { store.feedback.play(.tap) }
        case .done:
            if let p = store.takeOut(stove: i) { addPop(i, p) }
        }
    }

    private func addPop(_ i: Int, _ p: PotResult) {
        let pop = Pop(result: p)
        pops[i, default: []].append(pop)
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.3) { pops[i]?.removeAll { $0 == pop } }
    }
}

/// One stove: the hearth and its pot, the dish on it, its timer and what it needs.
struct StoveTile: View {
    @Environment(GameStore.self) private var store
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let stove: Stove
    let index: Int
    let now: Date
    let pops: [StovesCard.Pop]
    let action: () -> Void

    var body: some View {
        let phase = store.engine.phase(stove, at: now)
        let item = (stove.dish ?? stove.lastDish).flatMap { store.content.activityByID[$0] }.flatMap { store.content.itemByID[$0.primaryOutput] }
        let t = reduceMotion ? 0 : now.timeIntervalSinceReferenceDate
        let shape = RoundedRectangle(cornerRadius: 14, style: .continuous)
        Button(action: action) {
            VStack(spacing: 4) {
                ZStack {
                    ArtImage(name: Self.art(phase), fallback: .symbol("flame.fill", Brand.Palette.terracotta))
                        .shadow(color: phase.isPerfect ? Brand.Palette.goldLight.opacity(0.75) : .black.opacity(0.4),
                                radius: phase.isPerfect ? 8 : 3, y: phase.isPerfect ? 0 : 3)
                        .offset(x: boilingShake(phase, t))
                    onTop(phase, item: item, t: t)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                footer(phase)
            }
            .padding(6)
            .background(shape.fill(.black.opacity(0.2)))
            .overlay(shape.strokeBorder(phase.isPerfect ? Brand.Palette.goldLight : Brand.Palette.gold.opacity(0.25), lineWidth: phase.isPerfect ? 2 : 1))
            .overlay(alignment: .topLeading) {
                if stove.level > 1 {
                    Text(L("garden.level", stove.level))
                        .font(.system(size: 10, weight: .heavy, design: .rounded)).foregroundStyle(Brand.Palette.ink)
                        .padding(.horizontal, 5).padding(.vertical, 1)
                        .background(Capsule().fill(Brand.Palette.goldLight))
                        .padding(5)
                }
            }
            .overlay { ForEach(pops) { p in PotPop(result: p.result) } }
            .aspectRatio(0.86, contentMode: .fit)
        }
        .buttonStyle(BedPress())
        .accessibilityLabel(a11y(phase, item: item))
    }

    /// The painted hearth for each moment: cold, simmering, cooking, boiling over, just right, keeping warm.
    static func art(_ phase: PotPhase) -> String {
        switch phase {
        case .empty: return "stove_cold"
        case .done(let perfectLeft): return perfectLeft > 0 ? "stove_perfect" : "stove_warm"
        case .cooking(let p, _, let boiling):
            if boiling { return "stove_boiling" }
            return p < 0.3 ? "stove_simmer" : "stove_cooking"
        }
    }

    private func boilingShake(_ phase: PotPhase, _ t: Double) -> CGFloat {
        if case .cooking(_, _, true) = phase { return CGFloat(1.2 * sin(t * 28)) }
        return 0
    }

    @ViewBuilder private func onTop(_ phase: PotPhase, item: ItemDef?, t: Double) -> some View {
        switch phase {
        case .empty:
            EmptyView()
        case .cooking(_, _, let boiling):
            if boiling {
                GameIcon(name: "ui_spoon", fallback: "fork.knife", size: 40, tint: Brand.Palette.amber)
                    .rotationEffect(.degrees(-20 + 22 * sin(t * 5)), anchor: .bottom)
                    .shadow(color: .black.opacity(0.45), radius: 2, y: 2)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
                    .offset(x: 2, y: -6)
                    .accessibilityHidden(true)
            } else {
                ItemIcon(item: item, size: 24)
                    .padding(3)
                    .background(Circle().fill(.black.opacity(0.35)))
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
                    .accessibilityHidden(true)
            }
        case .done(let perfectLeft):
            ItemIcon(item: item, size: 46)
                .shadow(color: perfectLeft > 0 ? Brand.Palette.goldLight.opacity(0.9) : .black.opacity(0.5), radius: perfectLeft > 0 ? 6 : 2, y: perfectLeft > 0 ? 0 : 2)
                .offset(y: -18 - 4 * abs(sin(t * 2.6 + Double(index))))
                .overlay(alignment: .topTrailing) {
                    if perfectLeft > 0 {
                        Image(systemName: "sparkle").font(.system(size: 13, weight: .bold)).foregroundStyle(Brand.Palette.goldLight)
                            .opacity(0.5 + 0.5 * sin(t * 4)).offset(x: 6, y: -22)
                    }
                }
        }
    }

    @ViewBuilder private func footer(_ phase: PotPhase) -> some View {
        switch phase {
        case .empty:
            pill(L("stove.cook"), fill: Brand.Palette.goldLight, text: Brand.Palette.ink)
        case .cooking(let p, let remaining, let boiling):
            if boiling {
                pill(L("stove.stir"), fill: Brand.Palette.amber, text: Brand.Palette.ink)
            } else {
                ZStack(alignment: .leading) {
                    Capsule().fill(Brand.Palette.woodDark.opacity(0.9))
                    Capsule().fill(Brand.Palette.terracotta.opacity(0.85))
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .scaleEffect(x: max(0.08, p), anchor: .leading)
                    Text(clock(remaining)).font(.system(size: 12, weight: .heavy, design: .rounded)).monospacedDigit()
                        .foregroundStyle(Brand.Palette.creamText).shadow(color: .black.opacity(0.6), radius: 1)
                        .frame(maxWidth: .infinity)
                }
                .frame(height: 18)
                .overlay(Capsule().strokeBorder(Brand.Palette.gold.opacity(0.5), lineWidth: 1))
            }
        case .done(let perfectLeft):
            if perfectLeft > 0 {
                pill(L("stove.perfect", clock(perfectLeft)), fill: Brand.Palette.goldLight, text: Brand.Palette.ink)
            } else {
                pill(L("garden.ready"), fill: Brand.Palette.moss, text: Brand.Palette.creamText)
            }
        }
    }

    private func pill(_ s: String, fill: Color, text: Color) -> some View {
        Text(s).font(.system(size: 12, weight: .heavy, design: .rounded)).monospacedDigit()
            .foregroundStyle(text).lineLimit(1).minimumScaleFactor(0.7)
            .frame(maxWidth: .infinity).frame(height: 18)
            .background(Capsule().fill(fill))
    }

    private func a11y(_ phase: PotPhase, item: ItemDef?) -> String {
        let name = item.map { store.itemName($0.id) } ?? ""
        switch phase {
        case .empty: return L("stove.a11y.empty") + ". " + L("stove.cook")
        case .cooking(_, let r, let boiling): return boiling ? L("stove.a11y.boiling", name) : L("stove.a11y.cooking", name, formatDuration(r))
        case .done: return L("stove.a11y.done", name)
        }
    }
}

/// "+6" with the dish, rising out of the pot (gold when it came out just right).
private struct PotPop: View {
    @Environment(GameStore.self) private var store
    let result: PotResult
    @State private var up = false
    var body: some View {
        HStack(spacing: 3) {
            Text("+\(result.qty)").font(.system(size: 20, weight: .heavy, design: .rounded))
                .foregroundStyle(result.perfect ? Brand.Palette.goldLight : Brand.Palette.creamText)
            ItemIcon(item: store.content.itemByID[result.item], size: 22)
        }
        .shadow(color: .black.opacity(0.8), radius: 2, y: 1)
        .scaleEffect(up ? 1.15 : 0.6)
        .offset(y: up ? -44 : 0)
        .opacity(up ? 0 : 1)
        .onAppear { withAnimation(.easeOut(duration: 1.2)) { up = true } }
        .allowsHitTesting(false)
    }
}

/// The next stove to buy.
private struct NewStoveTile: View {
    @Environment(GameStore.self) private var store
    let price: Int
    let coins: Int
    var body: some View {
        Button { store.buyStove() } label: {
            VStack(spacing: 4) {
                ZStack {
                    ArtImage(name: "stove_cold", fallback: .symbol("flame", Brand.Palette.wood))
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
            .accessibilityLabel(L("stove.new"))
            .opacity(coins >= price ? 1 : 0.6)
        }
        .buttonStyle(BedPress())
        .disabled(coins < price)
    }
}

/// Pick what to cook: every dish a stove can make, how long it takes, how many portions, and the ingredients.
struct DishPicker: View {
    @Environment(GameStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    let stoveIndex: Int

    var body: some View {
        NavigationStack {
            if let s = store.state {
                let stove = store.engine.stoves(s)[safeIndex: stoveIndex] ?? Stove()
                let dishes = store.engine.stoveDishes()
                    .filter { store.engine.lockReason($0.activity, s) == nil || $0.activity.level <= store.engine.level("cooking", s) + 10 }
                    .sorted { a, b in rank(a.activity, s) < rank(b.activity, s) }
                ScrollView {
                    VStack(alignment: .leading, spacing: 10) {
                        Text(L("stove.pick.title")).font(Brand.Typeface.display(.title2)).foregroundStyle(Brand.Palette.ink)
                        Text(L("stove.pick.how")).font(.subheadline).foregroundStyle(Brand.Palette.inkSoft)
                        if let cost = store.engine.upgradeCost(stove) {
                            let pct = Int(((store.engine.kitchen?.portionsPerLevel ?? 0) * 100).rounded())
                            Button { store.upgradeStove(stoveIndex) } label: {
                                Label(L("stove.upgrade", stove.level + 1, pct, cost.formatted()), systemImage: "arrow.up.circle.fill")
                                    .frame(maxWidth: .infinity)
                            }
                            .buttonStyle(SoftButtonStyle(color: Brand.Palette.amber))
                            .disabled(s.coins < cost)
                        }
                        ForEach(dishes, id: \.dish.activity) { d in row(d.dish, d.activity, stove: stove, s) }
                    }
                    .padding(14)
                }
                .background(Brand.Palette.paper)
                .toolbar(.hidden, for: .navigationBar)
            }
        }
    }

    /// Ready to cook first, then missing something, then locked.
    private func rank(_ a: ActivityDef, _ s: GameState) -> (Int, Int) {
        if store.engine.lockReason(a, s) != nil { return (2, a.level) }
        return (store.engine.canFillPot(a.id, s) ? 0 : 1, -a.level)
    }

    @ViewBuilder private func row(_ dish: KitchenDef.Dish, _ a: ActivityDef, stove: Stove, _ s: GameState) -> some View {
        let item = a.primaryOutput
        let lock = store.engine.lockReason(a, s)
        let ok = store.engine.canFillPot(a.id, s)
        PaperCard(padding: 10) {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 10) {
                    ItemIcon(item: store.content.itemByID[item], size: 42, silhouette: lock != nil)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(store.itemName(item)).font(Brand.Typeface.title(.headline)).foregroundStyle(Brand.Palette.ink)
                        Text(L("stove.pick.time", formatDuration(dish.seconds))).font(.caption.weight(.semibold)).foregroundStyle(Brand.Palette.inkSoft)
                        if let lock {
                            Label(store.lockText(lock), systemImage: "lock.fill").font(.caption.weight(.bold)).foregroundStyle(Brand.Palette.amber)
                        } else {
                            Text(L("stove.pick.yield", store.engine.potPortions(a.id, stoveLevel: stove.level), store.engine.perfectPortions(a.id, stoveLevel: stove.level)))
                                .font(.caption.weight(.bold)).foregroundStyle(Brand.Palette.moss)
                        }
                    }
                    Spacer(minLength: 4)
                    if lock == nil {
                        Button(L("stove.cook")) {
                            store.startPot(a.id, stove: stoveIndex)
                            dismiss()
                        }
                        .buttonStyle(SoftButtonStyle(color: Brand.Palette.moss))
                        .disabled(!ok)
                    }
                }
                if lock == nil {
                    HStack(spacing: 6) {
                        ForEach(store.engine.potInputs(a.id), id: \.item) { i in
                            NeedChip(item: i.item, need: i.qty, have: s.count(i.item))
                        }
                    }
                }
            }
        }
    }
}

/// "🥕 12/8": an ingredient or an order line, green when there's enough.
struct NeedChip: View {
    @Environment(GameStore.self) private var store
    let item: String
    let need: Int
    let have: Int
    var body: some View {
        let ok = have >= need
        HStack(spacing: 4) {
            ItemIcon(item: store.content.itemByID[item], size: 22)
            Text("\(min(have, 9999).formatted())/\(need)").font(Brand.Typeface.number(.caption)).monospacedDigit()
                .foregroundStyle(ok ? Brand.Palette.moss : Brand.Palette.terracotta)
        }
        .padding(.horizontal, 6).padding(.vertical, 3)
        .background(Capsule().fill((ok ? Brand.Palette.moss : Brand.Palette.terracotta).opacity(0.1)))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(store.itemName(item)) \(have) / \(need)")
    }
}

// MARK: - Order board

/// Villagers' orders pinned to a board: fill one for far more than selling would give; a new one comes after.
struct OrderBoardCard: View {
    @Environment(GameStore.self) private var store
    let state: GameState
    @State private var swapping: Int?

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { ctx in
            let now = ctx.date
            let orders = store.engine.orders(state, at: now)
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 8) {
                    GameIcon(name: "ui_order_board", fallback: "list.clipboard.fill", size: 34)
                    VStack(alignment: .leading, spacing: 0) {
                        Text(L("orders.title")).font(Brand.Typeface.title(.headline)).foregroundStyle(Brand.Palette.creamText)
                        Text(L("orders.sub")).font(.caption2.weight(.semibold)).foregroundStyle(Brand.Palette.creamText.opacity(0.7))
                    }
                    Spacer()
                }
                ForEach(Array(orders.enumerated()), id: \.element.id) { i, o in
                    if now >= o.availableAt {
                        OrderNote(order: o, state: state, onFill: { store.fillOrder(i) }, onSwap: { swapping = i })
                            .transition(.scale(scale: 0.9).combined(with: .opacity))
                    } else {
                        waiting(o.availableAt.timeIntervalSince(now))
                    }
                }
            }
            .animation(.spring(response: 0.35, dampingFraction: 0.8), value: orders.map(\.id))
        }
        .padding(10)
        .background(RoundedRectangle(cornerRadius: Brand.Metrics.corner, style: .continuous).fill(.black.opacity(0.22)))
        .overlay(RoundedRectangle(cornerRadius: Brand.Metrics.corner, style: .continuous).strokeBorder(Brand.Palette.gold.opacity(0.55), lineWidth: 1.5))
        .alert(L("orders.swap.title"), isPresented: Binding(get: { swapping != nil }, set: { if !$0 { swapping = nil } })) {
            Button(L("orders.swap.confirm")) { if let i = swapping { store.swapOrder(i) }; swapping = nil }
            Button(L("cancel"), role: .cancel) { swapping = nil }
        } message: {
            Text(L("orders.swap.body", formatDuration(store.engine.kitchen?.orders.skipWait ?? 0)))
        }
    }

    private func waiting(_ left: Double) -> some View {
        HStack(spacing: 8) {
            GameIcon(name: "ui_order_note", fallback: "envelope.fill", size: 26).opacity(0.6)
            Text(L("orders.next", clock(left))).font(.caption.weight(.bold)).monospacedDigit()
                .foregroundStyle(Brand.Palette.creamText.opacity(0.8))
            Spacer()
        }
        .padding(.horizontal, 10).padding(.vertical, 8)
        .background(RoundedRectangle(cornerRadius: 12, style: .continuous)
            .strokeBorder(style: StrokeStyle(lineWidth: 1.2, dash: [5, 4])).foregroundStyle(Brand.Palette.gold.opacity(0.5)))
    }
}

/// One pinned order: who asks, what for, what it pays.
private struct OrderNote: View {
    @Environment(GameStore.self) private var store
    let order: Order
    let state: GameState
    let onFill: () -> Void
    let onSwap: () -> Void

    var body: some View {
        let ok = store.engine.canFill(order, state)
        PaperCard(padding: 10) {
            HStack(alignment: .top, spacing: 10) {
                ArtImage(name: "villager_\(order.villager)", contentMode: .fill)
                    .frame(width: 44, height: 44).clipShape(Circle())
                    .overlay(Circle().strokeBorder(Brand.Palette.gold, lineWidth: 1.5))
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 6) {
                        Text(store.villagerName(order.villager)).font(.subheadline.weight(.bold)).foregroundStyle(Brand.Palette.ink)
                        Spacer(minLength: 4)
                        CoinLabel(amount: order.coins)
                    }
                    FlowChips(items: order.items, state: state)
                    HStack(spacing: 8) {
                        if let xp = order.xp.first {
                            Text(L("xp", xp.amount.formatted()) + (order.xp.count > 1 ? " +" : ""))
                                .font(.caption2.weight(.bold)).foregroundStyle(Brand.Palette.inkSoft)
                        }
                        Spacer(minLength: 0)
                        Button(action: onSwap) {
                            Image(systemName: "arrow.triangle.2.circlepath").font(.subheadline.weight(.bold))
                                .foregroundStyle(Brand.Palette.inkSoft).frame(width: 34, height: 30)
                        }
                        .accessibilityLabel(L("orders.swap"))
                        Button(L("orders.fill"), action: onFill)
                            .buttonStyle(SoftButtonStyle(color: ok ? Brand.Palette.moss : Brand.Palette.inkSoft))
                            .disabled(!ok)
                    }
                }
            }
        }
    }
}

/// Order lines as chips that wrap onto a second row when needed.
private struct FlowChips: View {
    let items: [ItemQty]
    let state: GameState
    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 6) { chips }
            VStack(alignment: .leading, spacing: 6) { chips }
        }
    }
    @ViewBuilder private var chips: some View {
        ForEach(items, id: \.item) { i in NeedChip(item: i.item, need: i.qty, have: state.count(i.item)) }
    }
}
