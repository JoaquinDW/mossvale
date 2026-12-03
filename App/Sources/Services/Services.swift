import Foundation
import SwiftData
import StoreKit
import UserNotifications
import UIKit
import AVFoundation
import MossvaleEngine

// MARK: - Settings

/// User preferences (device-local; the save game itself syncs separately).
@MainActor @Observable final class AppSettings {
    private let d = UserDefaults.standard
    var language: String { didSet { d.set(language, forKey: "mv.language"); Copy.language = language } }
    var ambientSound: Bool { didSet { d.set(ambientSound, forKey: "mv.ambient") } }
    var uiSounds: Bool { didSet { d.set(uiSounds, forKey: "mv.uiSounds") } }
    var music: Bool { didSet { d.set(music, forKey: "mv.music") } }
    var haptics: Bool { didSet { d.set(haptics, forKey: "mv.haptics") } }
    var notifyCap: Bool { didSet { d.set(notifyCap, forKey: "mv.notifyCap") } }
    var notifyCraft: Bool { didSet { d.set(notifyCraft, forKey: "mv.notifyCraft") } }
    var notifyGarden: Bool { didSet { d.set(notifyGarden, forKey: "mv.notifyGarden") } }
    var iCloudBackup: Bool { didSet { d.set(iCloudBackup, forKey: "mv.icloud") } }

    init() {
        language = d.string(forKey: "mv.language") ?? Copy.defaultLanguage()
        ambientSound = d.object(forKey: "mv.ambient") as? Bool ?? true
        uiSounds = d.object(forKey: "mv.uiSounds") as? Bool ?? true
        music = d.object(forKey: "mv.music") as? Bool ?? true
        haptics = d.object(forKey: "mv.haptics") as? Bool ?? true
        notifyCap = d.object(forKey: "mv.notifyCap") as? Bool ?? false
        notifyCraft = d.object(forKey: "mv.notifyCraft") as? Bool ?? false
        notifyGarden = d.object(forKey: "mv.notifyGarden") as? Bool ?? false
        iCloudBackup = d.object(forKey: "mv.icloud") as? Bool ?? true
        Copy.language = language
    }

    /// iCloud needs the CloudKit entitlement, which needs a development team. Builds without it run local-only.
    static var cloudKitAvailable: Bool { (Bundle.main.object(forInfoDictionaryKey: "MVCloudKitEnabled") as? String)?.uppercased() == "YES" }
}

// MARK: - Save game (SwiftData, optionally mirrored to the private iCloud database)

@Model final class SaveRecord {
    // CloudKit-compatible: every property has a default, no unique constraints.
    var slot: String = "main"
    var data: Data = Data()
    var updatedAt: Date = Date.distantPast
    var totalActions: Int = 0
    init(slot: String = "main", data: Data, updatedAt: Date, totalActions: Int) {
        self.slot = slot; self.data = data; self.updatedAt = updatedAt; self.totalActions = totalActions
    }
}

@MainActor final class SaveStore {
    let container: ModelContainer
    private(set) var usingCloud = false

    init(iCloud: Bool) {
        let schema = Schema([SaveRecord.self])
        if iCloud && AppSettings.cloudKitAvailable,
           let c = try? ModelContainer(for: schema, configurations: ModelConfiguration("Mossvale", schema: schema, cloudKitDatabase: .private(Brand.iCloudContainer))) {
            container = c; usingCloud = true
        } else if let c = try? ModelContainer(for: schema, configurations: ModelConfiguration("Mossvale", schema: schema, cloudKitDatabase: .none)) {
            container = c
        } else {
            container = try! ModelContainer(for: schema, configurations: ModelConfiguration(isStoredInMemoryOnly: true))
        }
    }

    /// If two devices both wrote a save, keep the one with the most progress.
    func load() -> GameState? {
        let records = (try? container.mainContext.fetch(FetchDescriptor<SaveRecord>())) ?? []
        let best = records.max { ($0.totalActions, $0.updatedAt) < ($1.totalActions, $1.updatedAt) }
        return best.flatMap { try? JSONDecoder().decode(GameState.self, from: $0.data) }
    }

    func save(_ s: GameState) {
        let ctx = container.mainContext
        guard let data = try? JSONEncoder().encode(s) else { return }
        let records = (try? ctx.fetch(FetchDescriptor<SaveRecord>())) ?? []
        let keep = records.max { ($0.totalActions, $0.updatedAt) < ($1.totalActions, $1.updatedAt) }
        if let keep {
            keep.data = data; keep.updatedAt = .now; keep.totalActions = s.totalActions
            for r in records where r !== keep { ctx.delete(r) }
        } else {
            ctx.insert(SaveRecord(data: data, updatedAt: .now, totalActions: s.totalActions))
        }
        try? ctx.save()
    }

    func wipe() {
        let ctx = container.mainContext
        for r in (try? ctx.fetch(FetchDescriptor<SaveRecord>())) ?? [] { ctx.delete(r) }
        try? ctx.save()
    }
}

// MARK: - Purchases (StoreKit 2)

@MainActor @Observable final class Purchases {
    var products: [String: Product] = [:]
    var ownsPro = false
    var ownedCosmetics: Set<String> = []
    var busy = false
    var storeUnavailable = false
    var onProChanged: ((Bool) -> Void)?
    private var updates: Task<Void, Never>?

    func start() {
        updates = Task { [weak self] in
            for await result in Transaction.updates {
                if case .verified(let t) = result { await t.finish() }
                await self?.refreshEntitlements()
            }
        }
        Task { await load(); await refreshEntitlements() }
    }

    func load() async {
        do {
            let list = try await Product.products(for: Brand.Product.all)
            products = Dictionary(uniqueKeysWithValues: list.map { ($0.id, $0) })
            storeUnavailable = list.isEmpty
        } catch { storeUnavailable = true }
    }

    func refreshEntitlements() async {
        var pro = false
        var cos: Set<String> = []
        for await result in Transaction.currentEntitlements {
            guard case .verified(let t) = result, t.revocationDate == nil else { continue }
            if t.productID == Brand.Product.pro { pro = true }
            if t.productID == Brand.Product.cosmeticAutumn { cos.insert("pack_autumn") }
            if t.productID == Brand.Product.cosmeticMeadow { cos.insert("pack_meadow") }
        }
        ownedCosmetics = cos
        if pro != ownsPro { ownsPro = pro; onProChanged?(pro) }
    }

    /// Returns true when the purchase completed.
    @discardableResult
    func buy(_ id: String) async -> Bool {
        guard let p = products[id] else { return false }
        busy = true; defer { busy = false }
        do {
            switch try await p.purchase() {
            case .success(let v):
                if case .verified(let t) = v { await t.finish(); await refreshEntitlements(); return true }
                return false
            default: return false
            }
        } catch { return false }
    }

    func restore() async {
        busy = true; defer { busy = false }
        try? await AppStore.sync()
        await refreshEntitlements()
    }

    func price(_ id: String, fallback: String = "") -> String { products[id]?.displayPrice ?? fallback }
}

/// Hook for optional rewarded ads later (e.g. "double harvest for 1 hour"). Never forced; nothing ships in the MVP.
protocol RewardedBoostProvider {
    var isAvailable: Bool { get }
    func present() async -> Bool
}
struct NoRewardedAds: RewardedBoostProvider {
    var isAvailable: Bool { false }
    func present() async -> Bool { false }
}

// MARK: - Local notifications (opt-in)

enum Notifier {
    static func authorize() async -> Bool {
        (try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])) ?? false
    }
    static func status() async -> UNAuthorizationStatus {
        await UNUserNotificationCenter.current().notificationSettings().authorizationStatus
    }
    static func cancelAll() {
        UNUserNotificationCenter.current().removeAllPendingNotificationRequests()
    }
    static func schedule(capAt: Date?, queueDoneAt: Date?, gardenAt: Date? = nil, potAt: Date? = nil) {
        let c = UNUserNotificationCenter.current()
        c.removeAllPendingNotificationRequests()
        func add(_ id: String, _ at: Date, _ title: String, _ body: String) {
            let secs = at.timeIntervalSinceNow
            guard secs > 60 else { return }
            let content = UNMutableNotificationContent()
            content.title = title; content.body = body; content.sound = .default
            c.add(UNNotificationRequest(identifier: id, content: content, trigger: UNTimeIntervalNotificationTrigger(timeInterval: secs, repeats: false)))
        }
        if let capAt { add("cap", capAt, L("notif.cap.title"), L("notif.cap.body")) }
        if let queueDoneAt { add("craft", queueDoneAt, L("notif.craft.title"), L("notif.craft.body")) }
        if let gardenAt { add("garden", gardenAt, L("notif.garden.title"), L("notif.garden.body")) }
        if let potAt { add("pot", potAt, L("notif.pot.title"), L("notif.pot.body")) }
    }
}

// MARK: - Haptics & sound

@MainActor final class Feedback {
    var settings: AppSettings
    private var players: [String: AVAudioPlayer] = [:]
    private var ambient: AVAudioPlayer?
    private var ambientName: String?

    init(settings: AppSettings) {
        self.settings = settings
        try? AVAudioSession.sharedInstance().setCategory(.ambient, options: [.mixWithOthers])
    }

    enum Kind { case tap, collect, levelUp, unlock, restore, error, cast, plop, reel, catchFish, perfect, clouds, sheet, plant, potIn, potOut, stir }

    func play(_ kind: Kind) {
        if settings.haptics {
            switch kind {
            case .tap: UIImpactFeedbackGenerator(style: .soft).impactOccurred(intensity: 0.6)
            case .collect: UIImpactFeedbackGenerator(style: .light).impactOccurred()
            case .levelUp, .unlock: UINotificationFeedbackGenerator().notificationOccurred(.success)
            case .restore: UIImpactFeedbackGenerator(style: .medium).impactOccurred()
            case .error: UINotificationFeedbackGenerator().notificationOccurred(.warning)
            case .cast: UIImpactFeedbackGenerator(style: .rigid).impactOccurred(intensity: 0.8)
            case .plop: UIImpactFeedbackGenerator(style: .soft).impactOccurred()
            case .reel: UIImpactFeedbackGenerator(style: .light).impactOccurred(intensity: 0.5)
            case .catchFish: UIImpactFeedbackGenerator(style: .medium).impactOccurred()
            case .perfect: UINotificationFeedbackGenerator().notificationOccurred(.success)
            case .clouds, .sheet: break
            case .plant, .stir: UIImpactFeedbackGenerator(style: .soft).impactOccurred(intensity: 0.7)
            case .potIn: UIImpactFeedbackGenerator(style: .light).impactOccurred()
            case .potOut: UIImpactFeedbackGenerator(style: .medium).impactOccurred(intensity: 0.8)
            }
        }
        guard settings.uiSounds else { return }
        let file: String
        switch kind {
        case .tap: file = "sfx_tap"
        case .collect: file = "sfx_collect"
        case .levelUp: file = "sfx_levelup"
        case .unlock: file = "sfx_unlock"
        case .restore: file = "sfx_restore"
        case .error: file = "sfx_error"
        case .cast: file = "sfx_cast"
        case .plop: file = "sfx_plop"
        case .reel: file = "sfx_reel"
        case .catchFish: file = "sfx_catch"
        case .perfect: file = "sfx_perfect"
        case .clouds: file = "sfx_clouds"
        case .sheet: file = "sfx_sheet"
        case .plant: file = "sfx_plant"
        case .potIn: file = "sfx_pot_in"
        case .potOut: file = "sfx_pot_out"
        case .stir: file = "sfx_stir"
        }
        sound(file, volume: kind == .sheet ? 0.45 : kind == .clouds ? 0.6 : 0.7)
    }

    private func sound(_ name: String, volume: Float = 0.7) {
        if players[name] == nil, let url = Bundle.main.url(forResource: name, withExtension: "wav") ?? Bundle.main.url(forResource: name, withExtension: "caf") {
            players[name] = try? AVAudioPlayer(contentsOf: url)
            players[name]?.volume = volume
        }
        players[name]?.currentTime = 0
        players[name]?.play()
    }

    /// Soft zone loop while the app is open. Missing files are simply silent.
    func setAmbient(_ zone: String?) {
        guard settings.ambientSound, let zone else { ambient?.stop(); ambientName = nil; return }
        // Zones without their own loop share the farm one.
        let own = "amb_\(zone)"
        let name = Bundle.main.url(forResource: own, withExtension: "m4a") != nil ? own : "amb_garden_plots"
        guard name != ambientName else { return }
        ambient?.stop()
        ambientName = name
        guard let url = Bundle.main.url(forResource: name, withExtension: "m4a") else { ambient = nil; return }
        ambient = try? AVAudioPlayer(contentsOf: url)
        ambient?.numberOfLoops = -1
        ambient?.volume = 0.35
        ambient?.play()
    }

    func stopAmbient() { ambient?.pause(); music?.pause() }
    func resumeAmbient() {
        if settings.ambientSound { ambient?.play() }
        if settings.music { music?.play() }
    }

    // MARK: Harvest notes

    private var notes: [AVAudioPlayer] = []
    private lazy var harvestData: Data? = Bundle.main.url(forResource: "sfx_harvest", withExtension: "wav").flatMap { try? Data(contentsOf: $0) }

    /// One note per bed harvested in a row, climbing a pentatonic scale, so any number of beds plays a little tune.
    func harvestNote(_ step: Int) {
        if settings.haptics { UIImpactFeedbackGenerator(style: .light).impactOccurred(intensity: min(1, 0.55 + Double(step) * 0.07)) }
        guard settings.uiSounds, let data = harvestData, let p = try? AVAudioPlayer(data: data) else { return }
        let scale = [-5, -3, 0, 2, 4, 7, 9, 12]
        p.enableRate = true
        p.rate = Float(pow(2, Double(scale[min(max(0, step), scale.count - 1)]) / 12))
        p.volume = 0.42
        p.prepareToPlay()
        p.play()
        notes.removeAll { !$0.isPlaying }
        notes.append(p)
    }

    // MARK: Music

    private var music: AVAudioPlayer?
    private var musicName: String?
    private var duckDepth = 0
    private var musicVolume: Float { duckDepth > 0 ? 0.07 : 0.2 }

    /// The tune for each tab: the homely one at the farm, the airy one exploring the valley.
    static func track(for tab: AppTab) -> String { tab == .valley ? "music_valley" : "music_farm" }

    /// Crossfades to another loop (or fades out with nil).
    func setMusic(_ name: String?) {
        guard settings.music, let name else {
            let old = music
            old?.setVolume(0, fadeDuration: 0.6)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.7) { old?.stop() }
            music = nil; musicName = nil
            return
        }
        guard name != musicName else { return }
        let old = music
        old?.setVolume(0, fadeDuration: 1.2)
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.3) { old?.stop() }
        musicName = name
        guard let url = Bundle.main.url(forResource: name, withExtension: "m4a"), let p = try? AVAudioPlayer(contentsOf: url) else { music = nil; return }
        p.numberOfLoops = -1
        p.volume = 0
        p.play()
        p.setVolume(musicVolume, fadeDuration: 1.6)
        music = p
    }

    /// Lowers the music while a sheet is open; nested sheets stack.
    func duck(_ on: Bool) {
        duckDepth = max(0, duckDepth + (on ? 1 : -1))
        music?.setVolume(musicVolume, fadeDuration: 0.4)
    }
}
