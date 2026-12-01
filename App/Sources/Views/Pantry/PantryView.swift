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
                        // Cooking & crafting first: it's what this tab is for. The pantry (what you own) is the second tab.
                        HStack(spacing: 8) {
                            modeButton(0, L("pantry.kitchen"), "skill_cooking", "flame.fill")
                            modeButton(1, L("pantry.items"), "ui_tab_pantry", "basket.fill")
                        }
                        if mode == 0 { KitchenView(state: s) } else { items(s) }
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

    private func modeButton(_ m: Int, _ title: String, _ icon: String, _ symbol: String) -> some View {
        let on = mode == m
        return Button { mode = m; store.feedback.play(.tap) } label: {
            HStack(spacing: 8) {
                GameIcon(name: icon, fallback: symbol, size: 28)
                Text(title).font(.subheadline.weight(.bold)).lineLimit(1).minimumScaleFactor(0.8)
            }
            .foregroundStyle(on ? Brand.Palette.ink : Brand.Palette.creamText)
            .frame(maxWidth: .infinity).padding(.vertical, 10)
            .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(on ? Brand.Palette.goldLight : Color.black.opacity(0.25)))
            .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(Brand.Palette.goldLight.opacity(on ? 1 : 0.5), lineWidth: 1.5))
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(on ? .isSelected : [])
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
