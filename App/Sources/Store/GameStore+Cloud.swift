import UIKit
import MossvaleEngine

/// Keeping the farm and its cloud copy together. Nothing here is needed to play: signed out, or offline,
/// the game behaves exactly as before.
extension GameStore {
    var appVersion: String { Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "0" }

    /// Right after signing in: restore the cloud farm on a new phone, upload this one, or ask when both have progress.
    func reconcileCloud() async {
        guard account.isSignedIn else { return }
        await account.refreshRole()
        account.busy = true
        defer { account.busy = false }
        do {
            let cloud = try await account.download()
            guard let local = state else {
                guard let cloud else { account.error = L("cloud.none"); return }
                try apply(cloud)
                return
            }
            if let cloud, cloud.totalActions > local.totalActions {
                account.conflict = cloud.summary
                return
            }
            try await account.upload(local, appVersion: appVersion)
            toast(L("cloud.saved"), symbol: "checkmark.icloud.fill")
        } catch let CloudError.conflict(summary) {
            account.conflict = summary
        } catch {
            account.error = (error as? CloudError)?.message ?? CloudError.offline.message
        }
    }

    /// Automatic upload (every ten minutes while playing and when the app goes to the background). Silent when offline.
    func syncCloud() async {
        guard account.isSignedIn, account.conflict == nil, let s = state else { return }
        account.lastAttempt = .now
        do {
            try await account.upload(s, appVersion: appVersion)
        } catch let CloudError.conflict(summary) {
            account.conflict = summary
            toast(L("cloud.conflict.toast"), symbol: "exclamationmark.icloud.fill")
        } catch {
            // Offline or a server hiccup: the next attempt tries again. Settings shows when the last copy was made.
        }
    }

    /// "Upload now" in Settings: always says how it went.
    func uploadNow() async {
        guard let s = state else { return }
        account.busy = true
        defer { account.busy = false }
        do {
            try await account.upload(s, appVersion: appVersion)
            toast(L("cloud.saved"), symbol: "checkmark.icloud.fill")
        } catch let CloudError.conflict(summary) {
            account.conflict = summary
        } catch {
            refuse((error as? CloudError)?.message ?? CloudError.offline.message)
        }
    }

    func uploadToCloudInBackground() {
        guard account.isSignedIn, account.conflict == nil, state != nil else { return }
        var task = UIBackgroundTaskIdentifier.invalid
        task = UIApplication.shared.beginBackgroundTask(withName: "cloud-save") { UIApplication.shared.endBackgroundTask(task) }
        Task {
            await syncCloud()
            UIApplication.shared.endBackgroundTask(task)
        }
    }

    /// The player picked the cloud farm.
    func useCloudFarm() async {
        account.busy = true
        defer { account.busy = false }
        do {
            guard let cloud = try await account.download() else { account.conflict = nil; return }
            try apply(cloud)
            account.conflict = nil
        } catch {
            account.error = (error as? CloudError)?.message ?? CloudError.offline.message
        }
    }

    /// The player picked this phone's farm: it replaces the cloud copy.
    func keepThisFarm() async {
        guard let s = state else { return }
        account.busy = true
        defer { account.busy = false }
        do {
            try await account.upload(s, appVersion: appVersion, force: true)
            account.conflict = nil
            toast(L("cloud.saved"), symbol: "checkmark.icloud.fill")
        } catch {
            account.error = (error as? CloudError)?.message ?? CloudError.offline.message
        }
    }

    private func apply(_ cloud: CloudSave) throws {
        guard let d = cloud.data.data(using: .utf8), let s = try? JSONDecoder().decode(GameState.self, from: d) else { throw CloudError.unreadable }
        guard s.version <= GameState.currentVersion else { throw CloudError.server(426) }
        replaceState(with: s)
        toast(L("cloud.restored", s.farmerName), symbol: "icloud.and.arrow.down.fill", style: .celebrate)
        feedback.play(.unlock)
    }
}
