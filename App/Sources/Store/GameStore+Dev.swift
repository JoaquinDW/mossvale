import Foundation
import MossvaleEngine

/// Developer tools: for debug builds, and for admin accounts (the backend's `admins` table) in any build,
/// so the owner can test on TestFlight or the App Store version without paying.
extension GameStore {
    var devToolsAvailable: Bool {
        #if DEBUG
        return true
        #else
        return account.isAdmin
        #endif
    }

    func devAddGems(_ n: Int) {
        guard devToolsAvailable else { return }
        mutate { s in s.gems += n; return nil }
        toast(L("dev.gems.added", n.formatted()), art: "ui_gem", symbol: "wrench.and.screwdriver.fill")
    }

    func devAddCoins(_ n: Int) {
        guard devToolsAvailable else { return }
        mutate { s in s.coins += n; return nil }
        toast(L("dev.coins.added", n.formatted()), symbol: "wrench.and.screwdriver.fill")
    }

    func devFinishAll() {
        guard devToolsAvailable else { return }
        var n = 0
        mutate { s in n = engine.devFinishAll(&s, at: .now); return nil }
        toast(L("dev.finished", n), symbol: "wrench.and.screwdriver.fill")
    }
}
