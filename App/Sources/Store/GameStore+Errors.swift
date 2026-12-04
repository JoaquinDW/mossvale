import Foundation
import MossvaleEngine

/// Turns what the engine refuses into a sentence the player understands, instead of a bare buzz.
extension GameStore {
    func explain(_ error: Error) -> String {
        switch error {
        case let e as StationError:
            switch e {
            case .locked: return L("err.locked")
            case .notOwned: return L("err.notOwned")
            case .alreadyOwned: return L("err.alreadyOwned")
            case .busy: return L("err.postBusy")
            case .notReady: return L("err.notReady")
            case .missingMaterials: return L("err.materials")
            case .notEnoughCoins: return L("err.coins")
            case .maxed: return L("err.maxed")
            case .unknown: return L("err.generic")
            }
        case let e as KitchenError:
            switch e {
            case .locked: return L("err.locked")
            case .missingIngredients: return L("err.ingredients")
            case .busy: return L("err.stoveBusy")
            case .notDone: return L("err.notReady")
            case .notEnoughCoins: return L("err.coins")
            case .maxed: return L("err.maxed")
            case .notArrived: return L("err.orderNotHere")
            case .notEnoughItems: return L("err.items")
            case .unknown: return L("err.generic")
            }
        case let e as GardenError:
            switch e {
            case .locked: return L("err.locked")
            case .noSeed: return L("err.seed")
            case .busy: return L("err.bedBusy")
            case .notRipe: return L("err.notRipe")
            case .notEnoughCoins: return L("err.coins")
            case .maxed: return L("err.maxed")
            case .unknown: return L("err.generic")
            }
        case let e as CommandError:
            switch e {
            case .locked(let why): return lockText(why)
            case .notEnoughItems: return L("err.items")
            case .queueFull, .wrongKind, .notAvailable, .unknown: return L("err.generic")
            }
        case let e as CastError:
            switch e {
            case .cooling: return L("err.castCooling")
            case .locked: return L("err.locked")
            case .notACast: return L("err.generic")
            }
        case let e as TalentError:
            switch e {
            case .noPoints: return L("err.talentPoints")
            case .maxed: return L("err.maxed")
            case .tierLocked: return L("err.talentTier")
            case .unknown: return L("err.generic")
            }
        case let e as GemError:
            switch e {
            case .notEnough(let need, let have): return L("gems.err.need", need - have)
            case .nothingToFinish: return L("gems.err.nothing")
            case .bagFull: return L("gems.err.bagfull")
            case .unknownProduct, .unknown: return L("err.generic")
            }
        default:
            return L("err.generic")
        }
    }

    /// "You need 3 more pine planks" for the first thing short, or nil when everything is there.
    func shortfall(_ needs: [ItemQty], _ s: GameState) -> String? {
        guard let n = needs.first(where: { s.count($0.item) < $0.qty }) else { return nil }
        return L("err.need", n.qty - s.count(n.item), itemName(n.item))
    }

    func refuse(_ text: String) {
        toast(text, symbol: "exclamationmark.circle.fill")
        feedback.play(.error)
    }
}
