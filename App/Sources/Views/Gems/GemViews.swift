import SwiftUI
import StoreKit
import MossvaleEngine

/// The gem count, styled like the coin count.
struct GemLabel: View {
    @Environment(\.onDark) private var onDark
    let amount: Int
    var size: CGFloat = 20
    var body: some View {
        HStack(spacing: 5) {
            GemIcon(size: size).pop(on: amount)
            Text(amount.formatted()).font(Brand.Typeface.number(.subheadline)).foregroundStyle(Color.text(onDark))
                .contentTransition(.numericText(value: Double(amount)))
                .animation(.snappy(duration: 0.35), value: amount)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(L("gems.count", amount.formatted()))
    }
}

/// The gem itself: art when the asset exists, an emerald diamond otherwise.
struct GemIcon: View {
    var size: CGFloat = 20
    var body: some View {
        GameIcon(name: "ui_gem", fallback: "diamond.fill", size: size, tint: Brand.Palette.gem)
            .shadow(color: Brand.Palette.gemDeep.opacity(0.5), radius: 1, y: 1)
    }
}

/// A price in gems on a button.
struct GemPrice: View {
    let amount: Int
    var body: some View {
        HStack(spacing: 4) {
            GemIcon(size: 16)
            Text(amount.formatted()).font(Brand.Typeface.number(.subheadline))
        }
    }
}

// MARK: - Finish now

/// Shown when a running timer is tapped: finish it now for gems, or keep waiting.
struct FinishNowSheet: View {
    @Environment(GameStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    let offer: FinishOffer
    @State private var confirmBig = false

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { ctx in
            let s = store.state
            let cost = s.flatMap { store.engine.finishNowCost(offer.source, $0, at: ctx.date) }
            let left = s.flatMap { st in store.engine.farmWork(st).first { $0.source == offer.source } }.map { $0.readyAt.timeIntervalSince(ctx.date) } ?? 0
            VStack(spacing: 14) {
                HStack(spacing: 14) {
                    ZStack(alignment: .bottomTrailing) {
                        ArtImage(name: offer.art ?? "ui_hourglass").frame(width: 56, height: 56)
                        GameIcon(name: "ui_finish_now", fallback: "hourglass", size: 26).offset(x: 8, y: 6)
                    }
                    VStack(alignment: .leading, spacing: 4) {
                        Text(offer.name).font(Brand.Typeface.title(.title3)).foregroundStyle(Brand.Palette.ink).lineLimit(2)
                        Label(L("gems.finish.left", formatDuration(max(0, left))), systemImage: "hourglass")
                            .font(.subheadline).foregroundStyle(Brand.Palette.inkSoft)
                    }
                    Spacer(minLength: 0)
                }
                if let cost {
                    let have = s?.gems ?? 0
                    Button {
                        if have >= cost, cost > (store.engine.gemsDef?.finishNow.confirmAbove ?? .max) { confirmBig = true } else { store.finishNow(offer) }
                    } label: {
                        HStack(spacing: 8) {
                            Text(L("gems.finish.now"))
                            GemPrice(amount: cost)
                        }
                        .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(PrimaryButtonStyle())
                    .accessibilityLabel(L("gems.finish.a11y", cost))
                    HStack {
                        Text(L("gems.have", have.formatted())).font(.footnote).foregroundStyle(Brand.Palette.inkSoft)
                        Spacer()
                        if have < cost {
                            Button(L("gems.get")) { store.finishOffer = nil; store.openGemShop(notice: L("gems.err.need", cost - have)) }
                                .buttonStyle(SoftButtonStyle())
                        }
                    }
                } else {
                    Label(L("gems.finish.done"), systemImage: "checkmark.circle.fill").foregroundStyle(Brand.Palette.moss)
                }
                Button(L("gems.finish.wait")) { dismiss() }
                    .buttonStyle(SoftButtonStyle(color: Brand.Palette.inkSoft))
            }
            .padding(20)
            .confirmationDialog(L("gems.finish.confirm", cost ?? 0), isPresented: $confirmBig, titleVisibility: .visible) {
                Button(L("gems.finish.now")) { store.finishNow(offer) }
                Button(L("cancel"), role: .cancel) {}
            }
        }
        .gameSheetPlain()
    }
}

// MARK: - Shop

/// Everything gems do in one place: buy packs, trade for coins, exclusive workshop gear, and how to earn them free.
struct GemShopView: View {
    @Environment(GameStore.self) private var store
    @State private var status: PurchaseOutcome?
    @State private var chestRarity = 0
    @State private var pendingChest: (GemsDef.GearChest, GearDef.Base)?
    @State private var revealed: GearPiece?

    var body: some View {
        let s = store.state
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    balance(s?.gems ?? 0)
                    if let n = store.gemShopNotice {
                        Label(n, systemImage: "info.circle.fill")
                            .font(.subheadline.weight(.semibold)).foregroundStyle(Brand.Palette.ink)
                            .padding(10).frame(maxWidth: .infinity, alignment: .leading)
                            .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(Brand.Palette.gem.opacity(0.15)))
                    }
                    packs
                    if let s { exchange(s) }
                    if let s { chests(s) }
                    freeGems
                }
                .padding(20)
            }
            .gameSheet(L("gems.shop"), icon: "ui_gem", symbol: "diamond.fill")
        }
        .onDisappear { store.gemShopNotice = nil }
        .sheet(item: $revealed) { p in GearRevealView(piece: p).presentationDetents([.medium, .large]) }
        .confirmationDialog(pendingChest.map { L("gems.chest.confirm", store.t($0.1.name), store.rarityName($0.0.rarity), $0.0.gems) } ?? "",
                            isPresented: Binding(get: { pendingChest != nil }, set: { if !$0 { pendingChest = nil } }), titleVisibility: .visible) {
            Button(L("gems.chest.buy")) {
                if let (chest, base) = pendingChest, let p = store.buyGearChest(chest, base: base.id) { revealed = p }
                pendingChest = nil
            }
            Button(L("cancel"), role: .cancel) { pendingChest = nil }
        } message: { Text(L("gems.chest.note")) }
    }

    private func balance(_ n: Int) -> some View {
        HStack(spacing: 14) {
            GemIcon(size: 48)
            VStack(alignment: .leading, spacing: 2) {
                Text(n.formatted()).font(Brand.Typeface.number(.largeTitle)).foregroundStyle(Brand.Palette.ink)
                    .contentTransition(.numericText(value: Double(n))).animation(.snappy, value: n)
                Text(L("gems.name")).font(.subheadline).foregroundStyle(Brand.Palette.inkSoft)
            }
            Spacer()
        }
        .accessibilityElement(children: .combine)
    }

    // MARK: Packs

    private var packs: some View {
        let p = store.purchases
        let list = store.engine.gemsDef?.packs ?? []
        return VStack(alignment: .leading, spacing: 10) {
            SectionTitle(text: L("gems.buy"))
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
                ForEach(Array(list.enumerated()), id: \.1.id) { i, pack in
                    let id = Brand.Product.gems(pack.product)
                    Button { buy(id) } label: {
                        VStack(spacing: 6) {
                            if let badge = pack.badge {
                                Text(L("gems.badge.\(badge)")).font(.caption2.weight(.heavy)).textCase(.uppercase)
                                    .padding(.horizontal, 8).padding(.vertical, 2)
                                    .background(Capsule().fill(Brand.Palette.gemDeep)).foregroundStyle(Brand.Palette.creamText)
                            } else {
                                Color.clear.frame(height: 16)
                            }
                            if let art = pack.art {
                                ArtImage(name: art).frame(width: 64, height: 64)
                            } else {
                                HStack(spacing: -10) { ForEach(0..<min(4, i + 1), id: \.self) { _ in GemIcon(size: 30) } }
                            }
                            Text(pack.gems.formatted()).font(Brand.Typeface.number(.title2)).foregroundStyle(Brand.Palette.ink)
                            Text(p.price(id, fallback: "—"))
                                .font(.subheadline.weight(.bold)).foregroundStyle(Brand.Palette.creamText)
                                .frame(maxWidth: .infinity).padding(.vertical, 7)
                                .background(Capsule().fill(Brand.Palette.moss))
                        }
                        .padding(10)
                        .frame(maxWidth: .infinity)
                        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Brand.Palette.card))
                        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .strokeBorder(pack.badge != nil ? Brand.Palette.gem : Brand.Palette.line, lineWidth: pack.badge != nil ? 2 : 1))
                    }
                    .buttonStyle(SquishButtonStyle())
                    .disabled(p.busy || p.products[id] == nil)
                    .opacity(p.products[id] == nil ? 0.6 : 1)
                    .accessibilityLabel(L("gems.pack.a11y", pack.gems.formatted(), p.price(id, fallback: "")))
                }
            }
            storeState
        }
    }

    private func buy(_ id: String) {
        status = nil
        Task {
            let o = await store.purchases.buy(id)
            status = o == .cancelled || o == .success ? nil : o
            if case .failed = o { store.feedback.play(.error) }
        }
    }

    @ViewBuilder private var storeState: some View {
        let p = store.purchases
        if p.busy {
            HStack(spacing: 8) { ProgressView(); Text(L("buy.working")) }.font(.caption).foregroundStyle(Brand.Palette.inkSoft)
        } else if p.loading {
            HStack(spacing: 8) { ProgressView(); Text(L("buy.loading")) }.font(.caption).foregroundStyle(Brand.Palette.inkSoft)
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

    // MARK: Coins

    private func exchange(_ s: GameState) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionTitle(text: L("gems.exchange"))
            ForEach(store.engine.gemsDef?.exchange ?? []) { offer in
                PaperCard(padding: 12) {
                    HStack(spacing: 10) {
                        GameIcon(name: offer.art ?? "ui_coin", fallback: "circle.circle.fill", size: 40)
                        Text(L("gems.exchange.coins", store.engine.exchangeCoins(offer, s).formatted()))
                            .font(.subheadline.weight(.semibold)).foregroundStyle(Brand.Palette.ink)
                        Spacer()
                        Button { store.exchangeGems(offer) } label: { GemPrice(amount: offer.gems) }
                            .buttonStyle(SoftButtonStyle())
                    }
                }
            }
        }
    }

    // MARK: Exclusive gear

    private func chests(_ s: GameState) -> some View {
        let list = store.engine.gemsDef?.gearChests ?? []
        let bases = store.content.gear?.bases ?? []
        let chest = list[safeIndex: chestRarity]
        return VStack(alignment: .leading, spacing: 10) {
            SectionTitle(text: L("gems.chest"))
            Text(L("gems.chest.sub")).font(.footnote).foregroundStyle(Brand.Palette.inkSoft).fixedSize(horizontal: false, vertical: true)
            if list.count > 1 {
                Picker(L("gems.chest"), selection: $chestRarity) {
                    ForEach(Array(list.enumerated()), id: \.offset) { i, c in
                        Text("\(store.rarityName(c.rarity)) · \(c.gems)").tag(i)
                    }
                }
                .pickerStyle(.segmented)
            }
            if let chest {
                HStack(spacing: 12) {
                    GameIcon(name: chest.art ?? "ui_chest", fallback: "shippingbox.fill", size: 56)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(L("gems.chest.kind", store.rarityName(chest.rarity))).font(.subheadline.weight(.bold)).foregroundStyle(Brand.Palette.rarity(chest.rarity))
                        GemPrice(amount: chest.gems).foregroundStyle(Brand.Palette.ink)
                    }
                }
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 4), spacing: 8) {
                    ForEach(bases) { base in
                        Button { pendingChest = (chest, base) } label: {
                            VStack(spacing: 3) {
                                ArtImage(name: base.art).frame(width: 44, height: 44)
                                Text(store.t(base.name)).font(.caption2.weight(.semibold)).foregroundStyle(Brand.Palette.ink)
                                    .lineLimit(2).multilineTextAlignment(.center).minimumScaleFactor(0.8)
                                Text(L("gems.chest.ilvl", store.engine.chestItemLevel(base, s))).font(.caption2).foregroundStyle(Brand.Palette.inkSoft)
                            }
                            .padding(6).frame(maxWidth: .infinity, minHeight: 104)
                            .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Brand.Palette.card))
                            .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(Brand.Palette.rarity(chest.rarity), lineWidth: 2))
                        }
                        .buttonStyle(SquishButtonStyle())
                        .accessibilityLabel(L("gems.chest.a11y", store.t(base.name), store.rarityName(chest.rarity), chest.gems))
                    }
                }
            }
        }
    }

    // MARK: Free gems

    private var freeGems: some View {
        let e = store.engine.gemsDef?.earn
        return VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                GameIcon(name: "ui_gems_gift", fallback: "gift.fill", size: 30)
                SectionTitle(text: L("gems.free"))
            }
            PaperCard(padding: 12) {
                VStack(alignment: .leading, spacing: 10) {
                    freeRow("ui_tab_valley", "map.fill", L("gems.free.valley"), e?.valleyLevel ?? 0)
                    freeRow("ui_hammer", "hammer.fill", L("gems.free.building"), e?.buildingRestored ?? 0)
                    freeRow("ui_book", "book.closed.fill", L("gems.free.page"), e?.pageCompleted ?? 0)
                }
            }
        }
    }

    private func freeRow(_ icon: String, _ symbol: String, _ text: String, _ n: Int) -> some View {
        HStack(spacing: 10) {
            GameIcon(name: icon, fallback: symbol, size: 26)
            Text(text).font(.subheadline).foregroundStyle(Brand.Palette.ink)
            Spacer()
            Text("+\(n)").font(Brand.Typeface.number(.subheadline)).foregroundStyle(Brand.Palette.gemDeep)
            GemIcon(size: 16)
        }
        .accessibilityElement(children: .combine)
    }
}
