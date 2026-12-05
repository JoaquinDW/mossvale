import StoreKit
import MossvaleEngine

/// A running timer the player tapped: what finishing it now would cost.
struct FinishOffer: Identifiable {
    let id = UUID()
    let source: FarmWork.Source
    let name: String
    let art: String?
}

/// Gems in the store: crediting purchases, finishing timers, exchanging for coins, exclusive gear.
extension GameStore {
    var gems: Int { state?.gems ?? 0 }

    /// Credits a gem pack from the App Store. True once the gems are in and saved (the transaction is then finished).
    func creditGems(_ t: Transaction) -> Bool {
        guard state != nil, let suffix = Brand.Product.gemSuffix(t.productID) else { return false }
        var added = 0
        var ok = true
        mutate { s in
            do { added = try engine.creditGemPack(product: suffix, transaction: String(t.id), &s) } catch { ok = false; throw error }
            return nil
        }
        guard ok, saves.failure == nil else { return false }
        if added > 0 {
            toast(L("gems.bought", added.formatted()), art: "ui_gems_chest", symbol: "diamond.fill", style: .celebrate)
            feedback.play(.unlock)
        }
        return true
    }

    /// Tapping a bed, stove or post that's still working offers to finish it for gems.
    func offerFinish(_ source: FarmWork.Source, name: String, art: String?) {
        guard let s = state, engine.finishNowCost(source, s, at: .now) != nil else { return }
        finishOffer = FinishOffer(source: source, name: name, art: art)
        feedback.play(.tap)
    }

    /// Same, naming the timer by what it's making.
    func offerFinish(_ source: FarmWork.Source, activity: String?) {
        let a = activity.flatMap { content.activityByID[$0] }
        offerFinish(source, name: a.map { activityName($0.id) } ?? "", art: a.map { "item_\($0.primaryOutput)" })
    }

    /// Spends the gems and makes it ready. Not enough gems opens the shop and says how many are missing.
    func finishNow(_ offer: FinishOffer) {
        guard let s = state, let cost = engine.finishNowCost(offer.source, s, at: .now) else { finishOffer = nil; return }
        guard s.gems >= cost else {
            finishOffer = nil
            openGemShop(notice: L("gems.err.need", cost - s.gems))
            return
        }
        mutate { s in try engine.finishNow(offer.source, &s, at: .now); return nil }
        finishOffer = nil
        feedback.play(.unlock)
        scheduleNotifications()
    }

    func openGemShop(notice: String? = nil) {
        gemShopNotice = notice
        showGemShop = true
    }

    func exchangeGems(_ offer: GemsDef.Exchange) {
        guard let s = state else { return }
        guard s.gems >= offer.gems else { gemShopNotice = L("gems.err.need", offer.gems - s.gems); refuse(L("gems.err.need", offer.gems - s.gems)); return }
        var coins = 0
        mutate { s in coins = try engine.exchangeGems(offer.id, &s); return nil }
        if coins > 0 { toast(L("gems.exchanged", coins.formatted()), art: "ui_coins_pile", symbol: "circle.circle.fill", style: .celebrate); feedback.play(.collect) }
    }

    /// Buys an exclusive piece; returns it so the shop can show it off.
    func buyGearChest(_ chest: GemsDef.GearChest, base: String) -> GearPiece? {
        guard let s = state else { return nil }
        guard s.gems >= chest.gems else { gemShopNotice = L("gems.err.need", chest.gems - s.gems); refuse(L("gems.err.need", chest.gems - s.gems)); return nil }
        var piece: GearPiece?
        mutate { s in let (p, r) = try engine.buyGearChest(chest.id, base: base, &s, at: .now); piece = p; return r }
        if piece != nil { feedback.play(.unlock) }
        return piece
    }
}
