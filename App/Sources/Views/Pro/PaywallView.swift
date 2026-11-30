import SwiftUI
import MossvaleEngine

/// Soft and honest: shown from the helper slot or Settings, never as a launch popup.
struct PaywallView: View {
    @Environment(GameStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        let p = store.purchases
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    ZStack {
                        RadialGradient(colors: [Color(hex: 0x2B5653), Brand.Palette.backdropDeep], center: .center, startRadius: 10, endRadius: 220)
                        HStack(alignment: .bottom, spacing: -10) {
                            ArtImage(name: "char_farmer_idle").frame(width: 80, height: 130)
                            ArtImage(name: "building_festival_square").frame(width: 170, height: 170)
                            ArtImage(name: "char_helper_idle").frame(width: 80, height: 130)
                        }
                    }
                    .frame(height: 200)
                    .clipShape(RoundedRectangle(cornerRadius: Brand.Metrics.corner, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: Brand.Metrics.corner, style: .continuous).strokeBorder(Brand.Palette.woodLight, lineWidth: 2))
                    .accessibilityHidden(true)
                    Text(L("pro.name")).font(Brand.Typeface.display(.title)).foregroundStyle(Brand.Palette.ink)
                    Text(L("pro.tagline")).font(.body).foregroundStyle(Brand.Palette.inkSoft)
                    PaperCard {
                        VStack(alignment: .leading, spacing: 12) {
                            benefit("skill_helper", "person.2.fill", L("pro.helper"))
                            benefit("ui_hourglass", "basket.fill", L("pro.cap"))
                            benefit("ui_chest", "lamp.desk.fill", L("pro.cosmetic"))
                        }
                    }
                    Label(L("pro.honest"), systemImage: "heart").font(.footnote).foregroundStyle(Brand.Palette.inkSoft)

                    if p.ownsPro {
                        Label(L("pro.owned"), systemImage: "checkmark.seal.fill").font(.headline).foregroundStyle(Brand.Palette.moss)
                    } else {
                        Button {
                            Task { if await p.buy(Brand.Product.pro) { store.feedback.play(.unlock); dismiss() } }
                        } label: {
                            Text(L("pro.buy", p.price(Brand.Product.pro, fallback: Brand.Product.proFallbackPrice)))
                        }
                        .buttonStyle(PrimaryButtonStyle())
                        .disabled(p.busy || p.products[Brand.Product.pro] == nil)
                        if p.storeUnavailable { Text(L("pro.unavailable")).font(.caption).foregroundStyle(Brand.Palette.inkSoft) }
                    }
                    HStack {
                        Button(L("pro.restore")) { Task { await p.restore() } }.buttonStyle(SoftButtonStyle(color: Brand.Palette.inkSoft))
                        Spacer()
                        Button(L("pro.notnow")) { dismiss() }.buttonStyle(SoftButtonStyle(color: Brand.Palette.inkSoft))
                    }

                    SectionTitle(text: L("pro.extras"))
                    ForEach(store.content.cosmetics.filter { $0.source == "purchase" }) { c in
                        let id = "\(Brand.bundleID).\(c.product ?? "")"
                        PaperCard(padding: 12) {
                            HStack {
                                GameIcon(name: "ui_gift", fallback: "tshirt.fill", size: 30)
                                Text(store.t(c.name)).font(.subheadline.weight(.semibold))
                                Spacer()
                                if p.ownedCosmetics.contains(c.id) {
                                    Image(systemName: "checkmark").foregroundStyle(Brand.Palette.moss)
                                } else {
                                    Button(p.price(id, fallback: "—")) { Task { await p.buy(id) } }
                                        .buttonStyle(SoftButtonStyle()).disabled(p.products[id] == nil)
                                }
                            }
                        }
                    }
                    PaperCard(padding: 12) {
                        VStack(alignment: .leading, spacing: 8) {
                            Text(L("pro.tips")).font(.subheadline.weight(.semibold))
                            Text(L("pro.tips.sub")).font(.caption).foregroundStyle(Brand.Palette.inkSoft)
                            HStack {
                                ForEach(Brand.Product.tips, id: \.self) { id in
                                    Button(p.price(id, fallback: "—")) {
                                        Task { if await p.buy(id) { store.toast(L("pro.tip.thanks"), symbol: "heart.fill", style: .celebrate) } }
                                    }
                                    .buttonStyle(SoftButtonStyle(color: Brand.Palette.honey))
                                    .disabled(p.products[id] == nil)
                                }
                            }
                        }
                    }
                }
                .padding(20)
            }
            .background(PaperBackground())
            .toolbar { ToolbarItem(placement: .topBarTrailing) { Button(L("close")) { dismiss() } } }
        }
    }

    private func benefit(_ icon: String, _ symbol: String, _ text: String) -> some View {
        HStack(alignment: .center, spacing: 12) {
            GameIcon(name: icon, fallback: symbol, size: 34)
            Text(text).font(.subheadline.weight(.semibold)).foregroundStyle(Brand.Palette.ink)
        }
    }
}
