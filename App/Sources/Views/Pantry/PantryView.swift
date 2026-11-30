import SwiftUI
import MossvaleEngine

struct PantryView: View {
    @Environment(GameStore.self) private var store
    @State private var mode = 0
    @State private var selling: String?

    var body: some View {
        NavigationStack {
            ScrollView {
                if let s = store.state {
                    VStack(alignment: .leading, spacing: 14) {
                        Picker("", selection: $mode) {
                            Text(L("pantry.items")).tag(0)
                            Text(L("pantry.kitchen")).tag(1)
                        }
                        .pickerStyle(.segmented)
                        .padding(3)
                        .background(RoundedRectangle(cornerRadius: 10).fill(Brand.Palette.card))
                        if mode == 0 { items(s) } else { kitchen(s) }
                    }
                    .padding()
                }
            }
            .environment(\.onDark, true)
            .background(BoardBackground())
            .navigationTitle(L("pantry.title"))
            .toolbar { ToolbarItem(placement: .topBarTrailing) { if let s = store.state { CoinLabel(amount: s.coins) } } }
            .sheet(item: Binding(get: { selling.map(IDWrap.init) }, set: { selling = $0?.id })) { w in
                SellSheet(itemID: w.id).presentationDetents([.medium])
            }
        }
    }

    @ViewBuilder private func items(_ s: GameState) -> some View {
        let owned = store.content.items.filter { s.count($0.id) > 0 }
        if owned.isEmpty {
            Text(L("pantry.empty")).font(.subheadline).foregroundStyle(Brand.Palette.creamText.opacity(0.8)).padding(.top, 40)
        }
        ForEach(ItemCategory.allCases, id: \.self) { cat in
            let list = owned.filter { $0.category == cat }
            if !list.isEmpty {
                SectionTitle(text: L("cat.\(cat.rawValue)"))
                PaperCard(padding: 4) {
                    VStack(spacing: 0) {
                        ForEach(list) { i in
                            Button { if cat != .tool { selling = i.id } } label: {
                                HStack(spacing: 12) {
                                    ItemIcon(item: i, size: 34)
                                    Text(store.t(i.name)).font(.subheadline.weight(.semibold)).foregroundStyle(Brand.Palette.ink)
                                    Spacer()
                                    if cat == .tool {
                                        Text(L("pantry.tool.owned")).font(.caption).foregroundStyle(Brand.Palette.moss)
                                    } else {
                                        Text(s.count(i.id).formatted()).font(Brand.Typeface.number(.subheadline)).foregroundStyle(Brand.Palette.ink)
                                    }
                                }
                                .padding(.horizontal, 10).padding(.vertical, 6)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .accessibilityElement(children: .combine)
                        }
                    }
                }
            }
        }
    }

    @ViewBuilder private func kitchen(_ s: GameState) -> some View {
        let q = s.slots[0].queue
        PaperCard {
            VStack(alignment: .leading, spacing: 8) {
                SectionTitle(text: L("pantry.queue"), trailing: L("pantry.queue.count", q.count, Engine.maxQueue))
                if q.isEmpty {
                    Text(L("pantry.queue.empty", s.slots[0].fallback.map(store.activityName) ?? L("home.idle")))
                        .font(.footnote).foregroundStyle(Brand.Palette.inkSoft)
                }
                ForEach(Array(q.enumerated()), id: \.offset) { idx, e in
                    HStack {
                        ItemIcon(item: store.content.activityByID[e.activity].flatMap { store.content.itemByID[$0.primaryOutput] }, size: 28)
                        Text(store.activityName(e.activity)).font(.subheadline)
                        Spacer()
                        Text(e.remaining.map { "× \($0)" } ?? "∞").font(Brand.Typeface.number(.subheadline))
                        Button { store.removeQueued(idx) } label: { Image(systemName: "xmark.circle.fill").foregroundStyle(Brand.Palette.inkSoft) }
                            .accessibilityLabel(L("cancel"))
                    }
                }
            }
        }
        ForEach(["cooking", "crafting"], id: \.self) { sk in
            SectionTitle(text: store.skillName(sk), trailing: L("lv", store.engine.level(sk, s)))
            ForEach(store.content.activitiesBySkill[sk] ?? []) { a in RecipeRow(activity: a, state: s) }
        }
    }
}

struct RecipeRow: View {
    @Environment(GameStore.self) private var store
    let activity: ActivityDef
    let state: GameState
    var body: some View {
        let lock = store.engine.lockReason(activity, state)
        let out = store.content.itemByID[activity.primaryOutput]
        let max = store.engine.maxCrafts(activity, state)
        PaperCard(padding: 10) {
            HStack(alignment: .top, spacing: 12) {
                ItemIcon(item: out, size: 40, silhouette: lock != nil)
                VStack(alignment: .leading, spacing: 6) {
                    Text(store.t(out?.name)).font(.subheadline.weight(.semibold)).foregroundStyle(lock == nil ? Brand.Palette.ink : Brand.Palette.inkSoft)
                    if let lock {
                        Label(store.lockText(lock), systemImage: "lock.fill").font(.caption).foregroundStyle(Brand.Palette.inkSoft)
                    } else {
                        HStack(spacing: 6) {
                            ForEach(activity.inputs, id: \.item) { i in
                                ItemChip(item: i.item, qty: i.qty)
                                    .opacity(state.count(i.item) >= i.qty ? 1 : 0.5)
                            }
                        }
                        if out?.tool != nil && state.count(activity.primaryOutput) > 0 {
                            Text(L("pantry.tool.owned")).font(.caption).foregroundStyle(Brand.Palette.moss)
                        }
                    }
                }
                Spacer()
                if lock == nil {
                    Menu {
                        ForEach([1, 10, 50, 100].filter { $0 <= max }, id: \.self) { n in Button("× \(n)") { store.enqueue(activity, count: n) } }
                        Button(L("pantry.untilout")) { store.enqueue(activity, count: nil) }
                    } label: {
                        Image(systemName: "plus.circle.fill").font(.title2).foregroundStyle(max > 0 ? Brand.Palette.moss : Brand.Palette.line)
                            .frame(width: 44, height: 44)
                    }
                    .disabled(max == 0 || state.slots[0].queue.count >= Engine.maxQueue)
                    .accessibilityLabel(L("pantry.add"))
                }
            }
        }
    }
}

struct SellSheet: View {
    @Environment(GameStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    let itemID: String
    @State private var qty: Double = 1

    var body: some View {
        if let s = store.state, let i = store.content.itemByID[itemID] {
            let have = s.count(itemID)
            let price = store.engine.sellValue(itemID, s)
            VStack(spacing: 16) {
                HStack(spacing: 14) {
                    ItemIcon(item: i, size: 56)
                    VStack(alignment: .leading) {
                        Text(store.t(i.name)).font(Brand.Typeface.title(.title3))
                        Text(L("you.have", have)).font(.subheadline).foregroundStyle(Brand.Palette.inkSoft)
                        Text(L("pantry.sell.value", L("coins", price.formatted()))).font(.caption).foregroundStyle(Brand.Palette.inkSoft)
                    }
                    Spacer()
                }
                if have > 1 {
                    Slider(value: $qty, in: 1...Double(have), step: 1)
                        .accessibilityValue("\(Int(qty))")
                }
                Button(L("pantry.sell.n", Int(qty)) + " · " + L("coins", (price * Int(qty)).formatted())) {
                    store.sell(itemID, qty: Int(qty)); dismiss()
                }
                .buttonStyle(PrimaryButtonStyle(color: Brand.Palette.honey))
                .disabled(have == 0)
                Button(L("pantry.sell.all")) { store.sell(itemID, qty: have); dismiss() }
                    .buttonStyle(SoftButtonStyle(color: Brand.Palette.inkSoft))
                    .disabled(have == 0)
            }
            .padding(24)
            .background(PaperBackground())
        }
    }
}
