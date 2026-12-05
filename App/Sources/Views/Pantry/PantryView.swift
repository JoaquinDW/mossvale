import SwiftUI
import MossvaleEngine

/// The pantry: everything you own, by category; tap an item to sell it. Opened from the crate on the farm.
struct PantryView: View {
    @Environment(GameStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var selling: String?

    var body: some View {
        NavigationStack {
            ScrollView {
                if let s = store.state {
                    VStack(alignment: .leading, spacing: 14) { items(s) }
                    .padding()
                }
            }
            .gameSheet(L("pantry.store"), icon: "ui_chest", symbol: "shippingbox.fill") {
                if let s = store.state {
                    CoinLabel(amount: s.coins)
                        .padding(.horizontal, 10).padding(.vertical, 6)
                        .background(Capsule().fill(Brand.Palette.paperDeep.opacity(0.7)))
                        .overlay(Capsule().strokeBorder(Brand.Palette.line, lineWidth: 1))
                }
            }
            .sheet(item: Binding(get: { selling.map(IDWrap.init) }, set: { selling = $0?.id })) { w in
                SellSheet(itemID: w.id).presentationDetents([.medium, .large])
            }
        }
    }

    @ViewBuilder private func items(_ s: GameState) -> some View {
        let owned = store.content.items.filter { s.count($0.id) > 0 }
        if owned.isEmpty {
            Text(L("pantry.empty")).font(.subheadline).foregroundStyle(Brand.Palette.inkSoft).padding(.top, 40)
        }
        let cats = ItemCategory.allCases.filter { cat in owned.contains { $0.category == cat } }
        ForEach(Array(cats.enumerated()), id: \.element) { n, cat in
            let list = owned.filter { $0.category == cat }
            VStack(alignment: .leading, spacing: 6) {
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
            .cascade(n)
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
                UsesList(itemID: itemID)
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
            .gameSheetPlain()
        }
    }
}

/// "What it's for": the requests and buildings that still need this, and recipes that use it. Tapping one follows it.
struct UsesList: View {
    @Environment(GameStore.self) private var store
    let itemID: String
    var body: some View {
        if let s = store.state {
            let uses = store.engine.uses(of: itemID, s)
            if !uses.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    Text(L("uses.title")).font(.caption.weight(.bold)).foregroundStyle(Brand.Palette.inkSoft)
                    ForEach(Array(uses.enumerated()), id: \.offset) { _, u in row(u) }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(10)
                .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Brand.Palette.paperDeep.opacity(0.4)))
            }
        }
    }

    @ViewBuilder private func row(_ u: ItemUse) -> some View {
        switch u {
        case .request(let r, let need, let have):
            goalRow(.request(r), need: need, have: have)
        case .building(let b, let need, let have):
            goalRow(.building(b), need: need, have: have)
        case .recipe(let a):
            Label(store.activityName(a), systemImage: "flame").font(.subheadline).foregroundStyle(Brand.Palette.ink)
        }
    }

    private func goalRow(_ g: PinnedGoal, need: Int, have: Int) -> some View {
        Button { store.pin(g) } label: {
            HStack(spacing: 8) {
                ArtImage(name: store.goalArt(g), contentMode: .fit).frame(width: 26, height: 26)
                Text(store.goalTitle(g)).font(.subheadline.weight(.semibold)).foregroundStyle(Brand.Palette.ink)
                Spacer()
                Text("\(min(have, need))/\(need)").font(Brand.Typeface.number(.subheadline)).foregroundStyle(have >= need ? Brand.Palette.moss : Brand.Palette.ink)
                Image(systemName: store.isPinned(g) ? "pin.fill" : "pin").font(.caption).foregroundStyle(Brand.Palette.inkSoft)
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(L("uses.a11y", store.goalTitle(g), min(have, need), need))
    }
}
