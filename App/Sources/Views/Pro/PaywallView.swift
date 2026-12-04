import SwiftUI
import MossvaleEngine

/// Soft and honest: shown from the helper slot or Settings, never as a launch popup.
struct PaywallView: View {
    @Environment(GameStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    /// The last purchase's result, shown under the buttons (nil when there's nothing to say).
    @State private var status: PurchaseOutcome?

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
                            buy(Brand.Product.pro) { dismiss() }
                        } label: {
                            Text(L("pro.buy", p.price(Brand.Product.pro, fallback: Brand.Product.proFallbackPrice)))
                        }
                        .buttonStyle(PrimaryButtonStyle())
                        .disabled(p.busy || p.products[Brand.Product.pro] == nil)
                        storeState
                    }
                    HStack {
                        Button(L("pro.restore")) { Task { await store.restorePurchases() } }
                            .buttonStyle(SoftButtonStyle(color: Brand.Palette.inkSoft)).disabled(p.busy)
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
                                    Button(p.price(id, fallback: "—")) { buy(id) }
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
                                        buy(id) { store.toast(L("pro.tip.thanks"), symbol: "heart.fill", style: .celebrate) }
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
            .gameSheetPlain()
        }
    }

    private func buy(_ id: String, then done: (() -> Void)? = nil) {
        status = nil
        Task {
            let o = await store.purchases.buy(id)
            status = o == .cancelled || o == .success ? nil : o
            if o == .success { store.feedback.play(.unlock); done?() }
            if case .failed = o { store.feedback.play(.error) }
        }
    }

    /// Loading, store unreachable (with a retry), a purchase waiting for approval, or why one failed.
    @ViewBuilder private var storeState: some View {
        let p = store.purchases
        if p.busy {
            HStack(spacing: 8) { ProgressView(); Text(L("buy.working")) }
                .font(.caption).foregroundStyle(Brand.Palette.inkSoft)
        } else if p.loading {
            HStack(spacing: 8) { ProgressView(); Text(L("buy.loading")) }
                .font(.caption).foregroundStyle(Brand.Palette.inkSoft)
        } else if p.storeUnavailable {
            notice("wifi.exclamationmark", L("pro.unavailable"), retry: { Task { await p.load() } })
        }
        switch status {
        case .pending: notice("hourglass", L("buy.pending"))
        case .failed(let why): notice("exclamationmark.triangle.fill", why)
        default: EmptyView()
        }
    }

    private func notice(_ symbol: String, _ text: String, retry: (() -> Void)? = nil) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: symbol).foregroundStyle(Brand.Palette.amber)
            Text(text).font(.footnote).foregroundStyle(Brand.Palette.ink).fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
            if let retry { Button(L("saveprob.retry"), action: retry).buttonStyle(SoftButtonStyle()) }
        }
        .padding(10)
        .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(Brand.Palette.paperDeep.opacity(0.5)))
    }

    private func benefit(_ icon: String, _ symbol: String, _ text: String) -> some View {
        HStack(alignment: .center, spacing: 12) {
            GameIcon(name: icon, fallback: symbol, size: 34)
            Text(text).font(.subheadline.weight(.semibold)).foregroundStyle(Brand.Palette.ink)
        }
    }
}
