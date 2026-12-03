import SwiftUI
import MossvaleEngine

// The order board as a row of visitors at your gate. Pick one (or swipe) and they step forward: their portrait,
// what they say, each thing they want with how close you are, what they'll give you, and two clear buttons —
// "Not today" swaps the order, the big one delivers or takes you to get what's missing.

struct OrderBoardView: View {
    @Environment(GameStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    let state: GameState
    @State private var selected: UInt64?
    @State private var swapping: Int?
    @State private var forward = true

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { ctx in
            let now = ctx.date
            let orders = store.engine.orders(state, at: now)
            let index = orders.firstIndex { $0.id == selected } ?? orders.firstIndex { now >= $0.availableAt } ?? 0
            ScrollView {
            VStack(spacing: 14) {
                VisitorStrip(orders: orders, state: state, now: now, selected: index) { i in pick(i, from: index, orders) }
                if let o = orders[safeIndex: index] {
                    Group {
                        if now >= o.availableAt {
                            VisitorCard(order: o, state: state,
                                        onFetch: { item, missing in dismiss(); store.fetch(item, missing: missing) })
                        } else {
                            WaitingCard(left: o.availableAt.timeIntervalSince(now))
                        }
                    }
                    .id(o.id)
                    .transition(.asymmetric(
                        insertion: .move(edge: forward ? .trailing : .leading).combined(with: .opacity),
                        removal: .move(edge: forward ? .leading : .trailing).combined(with: .opacity)))
                    .gesture(DragGesture(minimumDistance: 24).onEnded { g in
                        if g.translation.width < -50, index + 1 < orders.count { pick(index + 1, from: index, orders) }
                        if g.translation.width > 50, index > 0 { pick(index - 1, from: index, orders) }
                    })
                }
            }
            .padding(.horizontal, 14).padding(.vertical, 12)
            }
            // The two choices stay pinned at the bottom, however long the order is.
            .safeAreaInset(edge: .bottom, spacing: 0) {
                if let o = orders[safeIndex: index], now >= o.availableAt {
                    OrderActions(order: o, state: state,
                                 onDeliver: { deliver(index, orders) },
                                 onNotNow: { swapping = index },
                                 onFetch: { item, missing in dismiss(); store.fetch(item, missing: missing) })
                        .padding(.horizontal, 16).padding(.top, 12).padding(.bottom, 6)
                        .background {
                            Brand.Palette.sheet.opacity(0.97)
                                .overlay(alignment: .top) { Rectangle().fill(Brand.Palette.line.opacity(0.35)).frame(height: 1) }
                                .shadow(color: Brand.Palette.wood.opacity(0.12), radius: 8, y: -3)
                                .ignoresSafeArea(edges: .bottom)
                        }
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                }
            }
        }
        .alert(L("orders.swap.title"), isPresented: Binding(get: { swapping != nil }, set: { if !$0 { swapping = nil } })) {
            Button(L("orders.swap.confirm")) {
                if let i = swapping { withAnimation(.spring(response: 0.45, dampingFraction: 0.85)) { store.swapOrder(i) } }
                swapping = nil
            }
            Button(L("cancel"), role: .cancel) { swapping = nil }
        } message: {
            Text(L("orders.swap.body", formatDuration(store.engine.kitchen?.orders.skipWait ?? 0)))
        }
    }

    private func pick(_ i: Int, from current: Int, _ orders: [Order]) {
        guard let o = orders[safeIndex: i], i != current else { return }
        forward = i > current
        withAnimation(.spring(response: 0.42, dampingFraction: 0.84)) { selected = o.id }
        store.feedback.play(.tap)
    }

    private func deliver(_ i: Int, _ orders: [Order]) {
        forward = true
        // Move on to the next visitor who's already here, so the board never feels empty after a delivery.
        let next = orders.enumerated().first { $0.offset != i && $0.element.availableAt <= .now }?.element.id
        withAnimation(.spring(response: 0.5, dampingFraction: 0.82)) {
            store.fillOrder(i)
            selected = next
        }
    }
}

// MARK: - Who's waiting

/// One round portrait per order: gold ring on the one you're looking at, a green tick when you can deliver,
/// an hourglass and a countdown for someone still on the way.
private struct VisitorStrip: View {
    @Environment(GameStore.self) private var store
    let orders: [Order]
    let state: GameState
    let now: Date
    let selected: Int
    let onPick: (Int) -> Void

    var body: some View {
        HStack(alignment: .top, spacing: 14) {
            ForEach(Array(orders.enumerated()), id: \.element.id) { i, o in
                let here = now >= o.availableAt
                let on = i == selected
                let ready = here && store.engine.canFill(o, state)
                Button { onPick(i) } label: {
                    VStack(spacing: 4) {
                        ZStack {
                            if here {
                                ArtImage(name: "villager_\(o.villager)", contentMode: .fill)
                            } else {
                                Circle().fill(Brand.Palette.paperDeep.opacity(0.7))
                                GameIcon(name: "ui_hourglass", fallback: "hourglass", size: 26).bob(2, period: 1.8)
                            }
                        }
                        .frame(width: 58, height: 58).clipShape(Circle())
                        .overlay(Circle().strokeBorder(on ? Brand.Palette.gold : Brand.Palette.line.opacity(0.6), lineWidth: on ? 3.5 : 1.5))
                        .shadow(color: Brand.Palette.wood.opacity(on ? 0.35 : 0.12), radius: on ? 6 : 2, y: on ? 4 : 1)
                        .overlay(alignment: .topTrailing) {
                            if ready {
                                Image(systemName: "checkmark.circle.fill").font(.system(size: 20, weight: .bold))
                                    .foregroundStyle(.white, Brand.Palette.moss)
                                    .background(Circle().fill(.white).padding(2))
                                    .offset(x: 4, y: -4)
                                    .transition(.scale.combined(with: .opacity))
                            }
                        }
                        .scaleEffect(on ? 1.08 : 0.94)
                        .offset(y: on ? -2 : 0)
                        .saturation(here ? 1 : 0)
                        Text(here ? store.villagerName(o.villager) : clock(o.availableAt.timeIntervalSince(now)))
                            .font(.caption.weight(on ? .heavy : .semibold)).monospacedDigit()
                            .foregroundStyle(on ? Brand.Palette.ink : Brand.Palette.inkSoft)
                            .lineLimit(1)
                    }
                }
                .buttonStyle(SquishButtonStyle())
                .accessibilityLabel(here ? store.villagerName(o.villager) : L("orders.waiting.title"))
                .accessibilityAddTraits(on ? .isSelected : [])
            }
        }
        .frame(maxWidth: .infinity)
        .animation(.spring(response: 0.35, dampingFraction: 0.65), value: selected)
    }
}

// MARK: - The visitor

private struct VisitorCard: View {
    @Environment(GameStore.self) private var store
    let order: Order
    let state: GameState
    let onFetch: (String, Int) -> Void

    private static let cream = Color(hex: 0xFFFBF3)

    var body: some View {
        let v = store.content.villagerByID[order.villager]
        let ready = store.engine.canFill(order, state)
        VStack(spacing: 0) {
            hero
            VStack(alignment: .leading, spacing: 14) {
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(store.villagerName(order.villager)).font(Brand.Typeface.title(.title2)).foregroundStyle(Brand.Palette.ink)
                        Text(store.t(v?.role)).font(.subheadline).foregroundStyle(Brand.Palette.inkSoft)
                        FriendshipHearts(level: store.engine.friendshipLevel(order.villager, state))
                    }
                    Spacer(minLength: 6)
                    if ready {
                        Label(L("orders.ready"), systemImage: "checkmark.seal.fill")
                            .font(.caption.weight(.heavy)).foregroundStyle(Brand.Palette.moss)
                            .padding(.horizontal, 10).padding(.vertical, 6)
                            .background(Capsule().fill(Brand.Palette.moss.opacity(0.12)))
                            .transition(.scale.combined(with: .opacity))
                    }
                }
                VStack(spacing: 8) {
                    ForEach(Array(order.items.enumerated()), id: \.element.item) { n, i in
                        NeedRow(item: i.item, need: i.qty, have: state.count(i.item)) { onFetch(i.item, i.qty - state.count(i.item)) }
                            .cascade(n)
                    }
                }
                rewards
            }
            .padding(.horizontal, 16).padding(.top, 34).padding(.bottom, 16)
        }
        .background(RoundedRectangle(cornerRadius: 26, style: .continuous).fill(Self.cream))
        .clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 26, style: .continuous).strokeBorder(Brand.Palette.goldLight, lineWidth: 1.5))
        .shadow(color: Brand.Palette.wood.opacity(0.25), radius: 14, y: 6)
        .animation(.spring(response: 0.4, dampingFraction: 0.75), value: ready)
        .accessibilityElement(children: .contain)
    }

    /// The villager, big, with what they say in a speech bubble that overlaps the card below.
    private var hero: some View {
        GeometryReader { g in
            ArtImage(name: "villager_\(order.villager)", contentMode: .fill)
                .frame(width: g.size.width, height: g.size.width)
                .offset(y: -g.size.width * 0.06)
                .frame(width: g.size.width, height: g.size.height, alignment: .top)
                .clipped()
        }
        .frame(height: 200)
        .overlay(alignment: .bottom) {
            LinearGradient(colors: [.clear, .black.opacity(0.25)], startPoint: .center, endPoint: .bottom)
        }
        .overlay(alignment: .bottom) {
            SpeechBubble(text: line)
                .padding(.horizontal, 14)
                .offset(y: 26)
        }
        .zIndex(1)
        .accessibilityElement(children: .combine)
    }

    /// Something in character, about the first thing they want. Fixed per order so it doesn't change on redraw.
    private var line: String {
        let n = Int(order.id % 3)
        let thing = order.items.first.map { store.itemName($0.item).lowercased() } ?? ""
        let key = "orders.line.\(order.villager).\(n)"
        return Copy.table[key] != nil ? L(key, thing) : L("orders.line.any", thing)
    }

    private var rewards: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(L("orders.rewards")).font(.caption.weight(.heavy)).foregroundStyle(Brand.Palette.inkSoft)
            FlowLayout(spacing: 6) {
                RewardChip(icon: "ui_coin", symbol: "circle.circle.fill", text: order.coins.formatted())
                ForEach(order.xp, id: \.skill) { x in
                    RewardChip(icon: "skill_\(x.skill)", symbol: "arrow.up.circle", text: L("xp", x.amount.formatted()))
                }
                if order.friendship > 0 { RewardChip(icon: "ui_heart", symbol: "heart.fill", text: "+\(order.friendship)") }
                if order.renown > 0 { RewardChip(icon: "ui_star", symbol: "star.fill", text: "+\(order.renown)") }
            }
        }
    }
}

/// "Not today" and the big button: deliver when everything's here, otherwise go and get what's missing.
private struct OrderActions: View {
    @Environment(GameStore.self) private var store
    let order: Order
    let state: GameState
    let onDeliver: () -> Void
    let onNotNow: () -> Void
    let onFetch: (String, Int) -> Void

    var body: some View {
        let ready = store.engine.canFill(order, state)
        let missing = order.items.first { state.count($0.item) < $0.qty }
        HStack(spacing: 10) {
            Button(L("orders.notnow"), action: onNotNow)
                .font(.headline.weight(.bold)).foregroundStyle(Brand.Palette.ink)
                .lineLimit(1).minimumScaleFactor(0.8)
                .frame(maxWidth: .infinity).padding(.vertical, 14)
                .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Brand.Palette.paperDeep.opacity(0.55)))
                .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(Brand.Palette.line.opacity(0.6), lineWidth: 1.5))
                .buttonStyle(SquishButtonStyle())
                .frame(maxWidth: 112)
            primary(ready: ready, missing: missing)
        }
        .animation(.spring(response: 0.4, dampingFraction: 0.75), value: ready)
    }

    /// Deliver when everything's here; otherwise go and get the first thing that's missing.
    @ViewBuilder private func primary(ready: Bool, missing: ItemQty?) -> some View {
        if ready {
            Button(action: onDeliver) {
                Label(L("orders.fill"), systemImage: "hand.raised.fill").frame(maxWidth: .infinity)
            }
            .buttonStyle(PrimaryButtonStyle(color: Brand.Palette.moss))
        } else if let m = missing, let src = store.source(of: m.item) {
            let f = store.fetchLabel(m.item, src)
            Button { onFetch(m.item, m.qty - state.count(m.item)) } label: {
                Label(f.text, systemImage: f.symbol).lineLimit(1).minimumScaleFactor(0.6).frame(maxWidth: .infinity)
            }
            .buttonStyle(PrimaryButtonStyle(color: Brand.Palette.amber))
        } else {
            Button {} label: { Text(L("orders.missing", (missing?.qty ?? 0) - state.count(missing?.item ?? ""))).frame(maxWidth: .infinity) }
                .buttonStyle(PrimaryButtonStyle())
                .disabled(true)
        }
    }
}

/// White speech bubble with a little tail pointing up at the speaker.
private struct SpeechBubble: View {
    let text: String
    var body: some View {
        Text(text)
            .font(.subheadline.weight(.medium)).foregroundStyle(Brand.Palette.ink)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, 14).padding(.vertical, 11)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Color(hex: 0xFFFDF8)))
            .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(Brand.Palette.line.opacity(0.45), lineWidth: 1))
            .overlay(alignment: .topLeading) {
                Tail().fill(Color(hex: 0xFFFDF8)).frame(width: 18, height: 10).offset(x: 34, y: -9)
            }
            .shadow(color: .black.opacity(0.18), radius: 6, y: 3)
    }

    private struct Tail: Shape {
        func path(in r: CGRect) -> Path {
            var p = Path()
            p.move(to: CGPoint(x: r.minX, y: r.maxY))
            p.addLine(to: CGPoint(x: r.midX - 2, y: r.minY))
            p.addLine(to: CGPoint(x: r.maxX, y: r.maxY))
            p.closeSubpath()
            return p
        }
    }
}

/// One thing they want: the item, "7 Potatoes", how many you have, and a bar. Tap a short one to go get it.
private struct NeedRow: View {
    @Environment(GameStore.self) private var store
    let item: String
    let need: Int
    let have: Int
    let onFetch: () -> Void

    var body: some View {
        let ok = have >= need
        let p = Double(min(have, need)) / Double(max(1, need))
        Button { if !ok { onFetch() } } label: {
            HStack(spacing: 12) {
                ItemIcon(item: store.content.itemByID[item], size: 38)
                    .frame(width: 50, height: 50)
                    .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Brand.Palette.paperDeep.opacity(0.45)))
                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 6) {
                        Text("\(need) \(store.itemName(item))").font(.headline).foregroundStyle(Brand.Palette.ink).lineLimit(1)
                        Spacer(minLength: 4)
                        Text("\(min(have, need).formatted()) / \(need)")
                            .font(Brand.Typeface.number(.subheadline)).foregroundStyle(ok ? Brand.Palette.moss : Brand.Palette.terracotta)
                            .contentTransition(.numericText())
                        Image(systemName: ok ? "checkmark.circle.fill" : "chevron.right")
                            .font(.system(size: ok ? 16 : 12, weight: .bold))
                            .foregroundStyle(ok ? Brand.Palette.moss : Brand.Palette.inkSoft)
                    }
                    GeometryReader { g in
                        ZStack(alignment: .leading) {
                            Capsule().fill(Brand.Palette.paperDeep.opacity(0.8))
                            Capsule().fill(LinearGradient(colors: ok ? [Brand.Palette.sage, Brand.Palette.moss] : [Brand.Palette.goldLight, Brand.Palette.honey],
                                                          startPoint: .leading, endPoint: .trailing))
                                .frame(width: max(8, g.size.width * p))
                        }
                    }
                    .frame(height: 8)
                    .animation(.spring(response: 0.6, dampingFraction: 0.8), value: p)
                }
            }
            .padding(10)
            .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Color(hex: 0xF8F0DE)))
            .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(ok ? Brand.Palette.moss.opacity(0.35) : Brand.Palette.line.opacity(0.35), lineWidth: 1.2))
            .contentShape(Rectangle())
        }
        .buttonStyle(SquishButtonStyle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(need) \(store.itemName(item)), \(min(have, need)) / \(need)")
    }
}

private struct RewardChip: View {
    let icon: String
    let symbol: String
    let text: String
    var body: some View {
        HStack(spacing: 5) {
            GameIcon(name: icon, fallback: symbol, size: 20)
            Text(text).font(Brand.Typeface.number(.subheadline)).foregroundStyle(Brand.Palette.ink)
        }
        .padding(.horizontal, 10).padding(.vertical, 6)
        .background(Capsule().fill(Brand.Palette.paperDeep.opacity(0.5)))
        .overlay(Capsule().strokeBorder(Brand.Palette.line.opacity(0.4), lineWidth: 1))
    }
}

/// An empty spot at the gate: someone's on the way, with the time left.
private struct WaitingCard: View {
    let left: Double
    var body: some View {
        VStack(spacing: 10) {
            GameIcon(name: "ui_order_note", fallback: "envelope.fill", size: 64).bob(4, period: 2)
            Text(L("orders.waiting.title")).font(Brand.Typeface.title(.title3)).foregroundStyle(Brand.Palette.ink)
            Text(L("orders.next", clock(left))).font(Brand.Typeface.number(.subheadline)).foregroundStyle(Brand.Palette.inkSoft)
                .contentTransition(.numericText())
        }
        .frame(maxWidth: .infinity).padding(.vertical, 40)
        .background(RoundedRectangle(cornerRadius: 26, style: .continuous).fill(Color(hex: 0xFFFBF3)))
        .overlay(RoundedRectangle(cornerRadius: 26, style: .continuous).strokeBorder(style: StrokeStyle(lineWidth: 1.5, dash: [6, 5])).foregroundStyle(Brand.Palette.line))
    }
}
