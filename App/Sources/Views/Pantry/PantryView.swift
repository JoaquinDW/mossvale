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
            .environment(\.onDark, true)
            .background(BoardBackground())
            .navigationTitle(L("pantry.store"))
            .toolbar {
                ToolbarItem(placement: .topBarLeading) { if let s = store.state { CoinLabel(amount: s.coins) } }
                ToolbarItem(placement: .topBarTrailing) { Button(L("done")) { dismiss() }.foregroundStyle(Brand.Palette.goldLight) }
            }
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
