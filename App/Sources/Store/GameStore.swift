import SwiftUI
import WidgetKit
import MossvaleEngine

struct Toast: Identifiable, Equatable {
    enum Style { case normal, celebrate, rare }
    let id = UUID()
    var text: String
    var art: String?
    var symbol: String?
    var style: Style = .normal
}

/// Farm (home workspace), Crafts, the Valley map and Villagers. The Book and stats live in the profile.
enum AppTab: Hashable { case farm, skills, valley, villagers }

/// What the player just got for a delivery, shown as its own moment.
struct RewardMoment: Identifiable {
    let id = UUID()
    let request: RequestDef
    let coins: Int
    let xp: [XPReward]
    let friendshipBefore: Int
    let friendshipAfter: Int
    let renown: Int
    let valleyBefore: Int
    let valleyAfter: Int
    let valleyCoins: Int
    let unlocked: [GameEvent]
}

/// First-session guide, told by Tomás. Derived from the save, so it can't get out of sync.
enum GuideStep: Int, CaseIterable {
    case watch, deliver, restore, fish, away
    var index: Int { rawValue + 1 }
}

/// The app's single source of game truth. Owns the save, runs the engine, turns events into UI moments.
@MainActor @Observable final class GameStore {
    let content: GameContent
    let engine: Engine
    let settings: AppSettings
    let purchases: Purchases
    let feedback: Feedback
    let saves: SaveStore
    /// The optional account and cloud copy of the farm.
    let account = Account()
    /// The short guided tours (spotlight + Tomás's speech card).
    let coach = Coach()

    private(set) var state: GameState?
    /// Set when the save on disk can't be loaded safely: the app shows why instead of the farm.
    var saveProblem: SaveProblem?
    private var lastSaveWarning = Date.distantPast
    var awaySummary: AwaySummary?
    var awayNextStep: Suggestion?
    var toasts: [Toast] = []
    var restorationMoment: String?
    var rewardMoment: RewardMoment?
    /// The gift being shown (kept here, because opening it removes it from the save).
    var giftMoment: PendingGift?
    /// A piece just made at the workshop, shown with its rarity.
    var gearReveal: GearPiece?
    var showValley = false
    var tab: AppTab = .farm
    var skillPath: [String] = []
    var showPaywall = false
    var showSettings = false
    var selectedBuilding: String?
    var selectedVillager: String?
    /// A sheet from the farm is up: building and villager sheets wait until it has closed.
    var farmSheetOpen = false
    /// Fishing about to start: the cast mini-game is up for it.
    var castTrip: FishingTrip?
    /// The gem shop, and why it was opened (e.g. "you need 12 more gems").
    var showGemShop = false
    var gemShopNotice: String?
    /// A timer the player tapped while it runs: offered to finish now for gems.
    var finishOffer: FinishOffer?
    /// The followed goal's sheet (what's missing, where to get it, complete it).
    var goalSheetOpen = false
    /// A goal to complete once the away summary has closed (its moment can't stack on the sheet).
    var completeAfterSummary: PinnedGoal?

    /// Activities and recipes the player has already looked at since they unlocked (drives the "New" badges).
    private(set) var seenActivities: Set<String> = Set(UserDefaults.standard.stringArray(forKey: "mv.seenActivities") ?? []) {
        didSet { UserDefaults.standard.set(Array(seenActivities), forKey: "mv.seenActivities") }
    }

    /// Developer tool: Pro on without buying it (admins and debug builds).
    var devPro: Bool = UserDefaults.standard.bool(forKey: "mv.dev.pro") {
        didSet { UserDefaults.standard.set(devPro, forKey: "mv.dev.pro"); applyPro(devPro || purchases.ownsPro) }
    }

    var guideDone: Bool = UserDefaults.standard.bool(forKey: "mv.guideDone") {
        didSet { UserDefaults.standard.set(guideDone, forKey: "mv.guideDone") }
    }
    private var tickTask: Task<Void, Never>?
    private var lastSave = Date.distantPast
    private var lastWidgetWrite = Date.distantPast

    init() {
        let settings = AppSettings()
        self.settings = settings
        self.content = try! GameContent.bundled()
        self.engine = Engine(content: content)
        self.purchases = Purchases()
        self.feedback = Feedback(settings: settings)
        self.saves = SaveStore(iCloud: settings.iCloudBackup)
        let loaded = saves.load()
        self.state = loaded.state
        self.saveProblem = loaded.problem
        // The farmer no longer works on their own: everything is made at the farm's stations now.
        if var s = state { GameStore.retireWorkers(&s); state = s }
        #if DEBUG
        // Dev aid: launch with `-MVDebugAwayHours 5` to pretend the app was closed for 5 hours.
        let away = UserDefaults.standard.double(forKey: "MVDebugAwayHours")
        if away > 0, var s = state {
            s.lastSimulatedAt = s.lastSimulatedAt.addingTimeInterval(-away * 3600)
            state = s
        }
        // `-MVDebugPro 1` turns Pro on (second worker and the rest) without StoreKit.
        if UserDefaults.standard.bool(forKey: "MVDebugPro") { applyPro(true) }
        // `-MVDebugMoment footbridge` replays a building's restoration moment.
        if let b = UserDefaults.standard.string(forKey: "MVDebugMoment"), content.buildingByID[b] != nil { restorationMoment = b }
        // `-MVDebugGift marisol` (a villager) or `-MVDebugGift marisol_keepsake` (a gift entry) leaves a gift at the door.
        if let key = UserDefaults.standard.string(forKey: "MVDebugGift"), var s = state,
           let e = content.gifts?.entries.first(where: { $0.id == key || $0.villager == key }) {
            s.gifts.removeAll { $0.villager == e.villager }
            s.gifts.append(PendingGift(id: "debug-\(e.id)", villager: e.villager, entry: e.id, at: .now,
                                       items: e.item.map { [ItemQty(item: $0, qty: e.qty?.last ?? 1)] } ?? [],
                                       coins: e.coins?.last ?? 0, cosmetic: e.cosmetic))
            state = s
        }
        // `-MVDebugGems 500` sets the gem balance (to try the shop and finishing timers).
        if UserDefaults.standard.object(forKey: "MVDebugGems") != nil, var s = state { s.gems = UserDefaults.standard.integer(forKey: "MVDebugGems"); state = s }
        // `-MVDebugSettings 1` opens Settings on launch.
        if UserDefaults.standard.bool(forKey: "MVDebugSettings") { showSettings = true }
        // `-MVDebugCloudSignup 1` signs in with a throwaway test account and copies the farm to the cloud.
        if UserDefaults.standard.bool(forKey: "MVDebugCloudSignup"), !account.isSignedIn {
            Task { await account.debugSignUp(); await reconcileCloud() }
        }
        // `-MVDebugCast 1` clears the fishing-cast cooldown, so the next fish starts with a cast.
        if UserDefaults.standard.bool(forKey: "MVDebugCast"), var s = state { s.lastCastAt = nil; state = s }
        // `-MVDebugKitchen 1` opens the stoves and the order board (restores the first two buildings) and adds turnips.
        if UserDefaults.standard.bool(forKey: "MVDebugKitchen"), var s = state {
            for b in ["garden_plots", "footbridge"] where !s.isRestored(b) {
                s.buildings[b, default: BuildingProgress()].restored = true
                s.buildings[b]?.restoredAt = .now
            }
            s.inventory["turnip", default: 0] += 60
            state = s
        }
        #endif
        // First run with "New" badges: what's already unlocked isn't news.
        if UserDefaults.standard.object(forKey: "mv.seenActivities") == nil, let s = state {
            seenActivities = engine.unlockedActivityIDs(s)
        }
        // Saves from before gems existed get the welcome gems a new farm starts with.
        if var s = state, engine.grantWelcomeGems(&s) > 0 { state = s; save(force: true) }
        purchases.gemProducts = (content.gems?.packs ?? []).map { Brand.Product.gems($0.product) }
        purchases.onGems = { [weak self] t in self?.creditGems(t) ?? false }
        purchases.onProChanged = { [weak self] pro in self?.applyPro(pro || (self?.devPro ?? false)) }
        if devPro { applyPro(true) }
        if account.isSignedIn { Task { await account.refreshRole() } }
        purchases.onCompleted = { [weak self] _ in self?.toast(L("buy.confirmed"), symbol: "checkmark.seal.fill", style: .celebrate) }
        purchases.start()
    }

    // MARK: Equipment

    /// Pieces the player has already looked at (drives the "new gear" badge).
    private(set) var seenGear: Set<String> = Set(UserDefaults.standard.stringArray(forKey: "mv.seenGear") ?? []) {
        didSet { UserDefaults.standard.set(Array(seenGear), forKey: "mv.seenGear") }
    }
    func newGearCount(_ s: GameState) -> Int { s.gearBag.filter { !seenGear.contains($0.id) }.count }
    func markGearSeen() { if let s = state { seenGear = Set(s.gearBag.map(\.id)) } }

    func gearName(_ p: GearPiece) -> String { t(engine.gearBase(p)?.name) }
    func rarityName(_ i: Int) -> String { t(content.gear?.rarities[safeIndex: i]?.name) }

    /// "+4.5% Fishing speed", "+2% XP (all crafts)", "+8% rare finds"…
    func statText(_ st: GearStat) -> String {
        let pct = Self.percent(st.value)
        let sk = st.skill == "all" ? L("stat.allskills") : skillName(st.skill)
        switch st.type {
        case "speed": return L("stat.speed", pct, sk)
        case "xp": return L("stat.xp", pct, sk)
        case "double": return L("stat.double", pct, sk)
        default: return L("stat.rare", pct)
        }
    }
    static func percent(_ v: Double) -> String {
        let p = v * 100
        return (p >= 10 || p == p.rounded() ? String(format: "%.0f", p) : String(format: "%.1f", p)) + "%"
    }

    func equip(_ piece: GearPiece) { mutate { s in try engine.equip(piece.id, &s); return nil }; feedback.play(.collect) }
    func unequip(_ slot: String) { mutate { s in engine.unequip(slot, &s); return nil } }
    func salvage(_ piece: GearPiece) {
        var coins = 0
        mutate { s in coins = try engine.salvage(piece.id, &s); return nil }
        if coins > 0 { toast(L("gear.salvaged", coins.formatted()), symbol: "hammer.fill") }
    }
    /// Salvages every piece you don't wear up to a rarity (inclusive).
    func salvageAll(upTo rarity: Int) {
        var coins = 0
        mutate { s in
            for p in s.gearBag where p.rarity <= rarity && !s.equipped.values.contains(p.id) { coins += (try? engine.salvage(p.id, &s)) ?? 0 }
            return nil
        }
        if coins > 0 { toast(L("gear.salvaged", coins.formatted()), symbol: "hammer.fill"); feedback.play(.collect) }
    }
    func craftGear(_ base: GearDef.Base) {
        var made: GearPiece?
        mutate { s in let (p, r) = try engine.craftGear(base.id, &s, at: .now); made = p; return r }
        if let made { gearReveal = made; feedback.play(made.rarity >= 2 ? .levelUp : .collect) }
    }

    // MARK: Talents

    func learnTalent(_ id: String) {
        mutate { s in try engine.learnTalent(id, &s); return nil }
        feedback.play(.collect)
    }
    func respecTalents() {
        mutate { s in try engine.respecTalents(&s); return nil }
        feedback.play(.tap)
    }
    func talentName(_ id: String) -> String { t(content.talents?.node(id)?.1.name) }

    // MARK: What's new

    /// Unlocked activities the player hasn't looked at yet.
    func newActivities(_ s: GameState) -> Set<String> { engine.unlockedActivityIDs(s).subtracting(seenActivities) }

    /// New gathering activities (Skills tab) or new recipes (Kitchen tab).
    func newCount(recipes: Bool, _ s: GameState) -> Int {
        newActivities(s).filter { (content.activityByID[$0]?.kind == .craft) == recipes }.count
    }

    func markSeen(_ ids: [String]) {
        guard let s = state else { return }
        let fresh = Set(ids).intersection(engine.unlockedActivityIDs(s)).subtracting(seenActivities)
        if !fresh.isEmpty { seenActivities.formUnion(fresh) }
    }

    /// Where an ingredient comes from: the quickest unlocked way to make it (a crop, a dish or a station job).
    func source(of item: String) -> ActivityDef? {
        guard let s = state else { return nil }
        if let g = engine.refillActivity(for: item, s) { return g }
        return (content.producers[item] ?? []).first { engine.lockReason($0, s) == nil }
    }

    /// The farm area where an activity is done.
    func space(for a: ActivityDef) -> FarmSpace? {
        if a.station == "garden" { return .garden }
        if a.station == "stove" { return .stoves }
        guard let st = engine.structure(for: a.id) else { return nil }
        return FarmSpace(rawValue: st.family)
    }

    /// The words on a "get more" button: plant / cook / gather / make.
    func fetchLabel(_ item: String, _ src: ActivityDef) -> (text: String, symbol: String) {
        switch src.station {
        case "garden": return (L("kitchen.get.plant", itemName(item)), "leaf.fill")
        case "stove": return (L("kitchen.get.cook", itemName(item)), "flame.fill")
        default: return src.kind == .gather ? (L("kitchen.get", itemName(item)), "basket.fill") : (L("kitchen.get.make", itemName(item)), "hammer.fill")
        }
    }

    /// The farm area for a valley place (the creek → outings, the meadow → corral).
    func space(forZone z: String) -> FarmSpace? {
        engine.stations?.structures.first { $0.zone == z }.flatMap { FarmSpace(rawValue: $0.family) }
    }

    /// Shows the farm with one of its areas in front.
    func openFarm(_ space: FarmSpace) {
        UserDefaults.standard.set(space.rawValue, forKey: "mv.farmSpace")
        selectedVillager = nil
        tab = .farm
    }

    /// "Get more": sends the farmer to gather it, queues the recipe that makes it, or (crops and dishes)
    /// opens the garden or the stoves.
    func fetch(_ item: String, missing: Int) {
        guard let a = source(of: item) else { return }
        if a.station == "garden" {
            openFarm(.garden)
            toast(L("fetch.garden", itemName(item)), art: "item_\(item)")
        } else if a.station == "stove" {
            openFarm(.stoves)
            toast(L("fetch.stove", itemName(item)), art: "item_\(item)")
        } else if let sp = space(for: a), let st = engine.structure(for: a.id) {
            openFarm(sp)
            toast(L("fetch.station", itemName(item), t(st.name)), art: "item_\(item)")
        }
    }

    var hasGame: Bool { state != nil }
    var lang: String { settings.language }
    func t(_ text: LocalizedText?) -> String { text?.resolve(lang) ?? "" }
    func itemName(_ id: String) -> String { content.itemName(id, lang) }
    func activityName(_ id: String) -> String { t(content.activityByID[id]?.name) }
    func skillName(_ id: String) -> String { id == "all" ? L("all.skills") : t(content.skillByID[id]?.name) }
    func buildingName(_ id: String) -> String { t(content.buildingByID[id]?.name) }
    func zoneName(_ id: String) -> String { t(content.zoneByID[id]?.name) }
    func villagerName(_ id: String) -> String { content.villagerByID[id]?.name ?? id }
    /// "A", "A and B", "A, B and C" in the app's language.
    func joined(_ parts: [String]) -> String {
        guard parts.count > 1 else { return parts.first ?? "" }
        return parts.dropLast().joined(separator: ", ") + " \(L("and")) " + parts.last!
    }

    // MARK: Guide

    var guideStep: GuideStep? {
        guard !guideDone, let s = state else { return nil }
        if let request = content.requestByID["tomas_1"], !s.completedRequests.contains(request.id) {
            return engine.canDeliver(request, s) ? .deliver : .watch
        }
        if !s.isRestored("garden_plots") { return .restore }
        if let creek = engine.structure("creek"), !creek.jobs.contains(where: { (s.actionCounts[$0] ?? 0) > 0 }) { return .fish }
        return .away
    }

    var guideFishingInProgress: Bool {
        guard let s = state, let creek = engine.structure("creek") else { return false }
        return engine.posts(creek, s).contains { $0.job != nil }
    }

    /// Board cell the guide points at.
    var guideHighlight: String? {
        switch guideStep {
        case .restore: return "building:garden_plots"
        case .fish: return "zone:mill_creek"
        default: return nil
        }
    }

    func performGuide() {
        guard let step = guideStep, let s = state else { return }
        switch step {
        case .watch: break
        case .deliver: if let r = content.requestByID["tomas_1"] { deliver(r) }
        case .restore:
            if let b = content.buildingByID["garden_plots"], engine.canRestore(b, s) { contribute(b) } else { selectedBuilding = "garden_plots" }
        case .fish:
            if !guideFishingInProgress, let length = engine.stations?.lengths.first {
                startJob("fish_minnow", length: length, structure: "creek", post: 0)
            }
        case .away: guideDone = true; feedback.play(.unlock)
        }
    }

    // MARK: Lifecycle

    func createGame(name: String) {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        var s = GameState(content: content, farmerName: trimmed.isEmpty ? L("onb.name.default") : trimmed, now: .now,
                          seed: UInt64.random(in: 1...UInt64.max))
        if purchases.ownsPro { engine.setPro(true, &s) }
        seenActivities = engine.unlockedActivityIDs(s)
        state = s
        save(force: true)
        writeWidgetSnapshot(force: true)
        startTicking()
        feedback.play(.collect)
    }

    func becameActive() {
        guard var s = state else { return }
        let before = engine.levelSnapshot(s)
        let r = engine.advance(&s, to: .now)
        state = s
        Notifier.cancelAll()
        let away = r.to.timeIntervalSince(r.from)
        let ready = engine.farmWork(s).filter { $0.readyAt <= r.to }
        // On a short visit away, only interrupt if something actually finished.
        let farmFinished = ready.contains { $0.readyAt > r.from } || (away >= 60 && !ready.isEmpty)
        if awaySummary == nil, farmFinished || r.clockWentBackward || (away >= 60 && !r.isEmpty) {
            awaySummary = engine.summary(of: r, levelsBefore: before, s)
        } else {
            handle(r.events, quiet: true)
        }
        feedback.setAmbient(currentZone)
        feedback.resumeAmbient()
        startTicking()
        save(force: true)
        writeWidgetSnapshot(force: true)
    }

    func resignedActive() {
        tickTask?.cancel(); tickTask = nil
        advanceNow(quiet: true)
        save(force: true)
        uploadToCloudInBackground()
        writeWidgetSnapshot(force: true)
        scheduleNotifications()
        feedback.stopAmbient()
    }

    /// Wakes up exactly when the next action finishes. Nothing runs while the app is in the background.
    private func startTicking() {
        tickTask?.cancel()
        tickTask = Task { [weak self] in
            while !Task.isCancelled {
                guard let self else { return }
                let wait = self.state.flatMap { self.engine.secondsUntilNextAction($0) } ?? 30
                try? await Task.sleep(for: .seconds(min(30, max(0.2, wait + 0.05))))
                if Task.isCancelled { return }
                self.advanceNow()
            }
        }
    }

    func advanceNow(quiet: Bool = false) {
        guard var s = state else { return }
        let r = engine.advance(&s, to: .now)
        state = s
        handle(r.events, quiet: quiet)
        if Date.now.timeIntervalSince(lastSave) > 30 { save() }
        writeWidgetSnapshot()
    }

    func openFarmSummary() {
        guard let s = state else { return }
        if awaySummary == nil {
            let now = Date.now
            awaySummary = engine.summary(of: ProgressReport(from: now, to: now), levelsBefore: engine.levelSnapshot(s), s)
        }
    }

    func collectReadyProduction() -> (items: [String: Int], coins: Int)? {
        var result: (items: [String: Int], coins: Int)?
        mutate { s in
            let before = s.coins
            let report = try engine.collectReadyFarmWork(&s, at: .now)
            if !report.gained.isEmpty || s.coins != before {
                result = (report.gained, s.coins - before)
            }
            return report
        }
        if result != nil { feedback.play(.collect) }
        return result
    }

    // MARK: Commands

    /// Clears whatever the farmer was doing in older saves (gathering and the work queue).
    static func retireWorkers(_ s: inout GameState) {
        for i in s.slots.indices { s.slots[i].queue = []; s.slots[i].fallback = nil; s.slots[i].progress = 0 }
    }

    func mutate(_ f: (inout GameState) throws -> ProgressReport?) {
        guard var s = state else { return }
        let r0 = engine.advance(&s, to: .now)
        handle(r0.events, quiet: false)
        let before = s
        defer { announceGoalReady(before: before) }
        do {
            if let r = try f(&s) { state = s; handle(r.events, quiet: false) } else { state = s }
        } catch {
            state = s
            refuse(explain(error))
        }
        save(force: true)
        writeWidgetSnapshot(force: true)
        startTicking()
    }

    func start(_ activity: ActivityDef, slot: Int = 0) {
        mutate { s in
            if activity.kind == .gather { try engine.startGathering(activity.id, slot: slot, &s) }
            else { try engine.enqueue(activity.id, count: nil, slot: slot, &s) }
            return nil
        }
        feedback.play(.tap)
        feedback.setAmbient(currentZone)
        markSeen([activity.id])
    }

    func enqueue(_ activity: ActivityDef, count: Int?, slot: Int = 0) {
        mutate { s in try engine.enqueue(activity.id, count: count, slot: slot, &s); return nil }
        markSeen([activity.id])
        feedback.play(.tap)
    }

    func removeQueued(_ index: Int, slot: Int = 0) { mutate { s in engine.removeQueued(at: index, slot: slot, &s); return nil } }
    func stopHelper() { mutate { s in engine.stop(slot: 1, &s); return nil } }

    func deliver(_ request: RequestDef) {
        guard let s0 = state else { return }
        let fBefore = s0.friendship[request.villager] ?? 0
        let vBefore = engine.valleyLevel(s0)
        let coinsBefore = s0.coins
        var events: [GameEvent] = []
        mutate { s in
            let r = try engine.deliver(request.id, &s, at: .now)
            events = r.events.map(\.event)
            return nil   // the reward moment replaces the individual toasts
        }
        guard let s1 = state, s1.completedRequests.contains(request.id) else { return }
        let moment = RewardMoment(
            request: request, coins: request.rewards.coins, xp: request.rewards.xp,
            friendshipBefore: fBefore, friendshipAfter: s1.friendship[request.villager] ?? 0,
            renown: engine.renownFor(request), valleyBefore: vBefore, valleyAfter: engine.valleyLevel(s1),
            valleyCoins: max(0, s1.coins - coinsBefore - request.rewards.coins),
            unlocked: events.filter { if case .petUnlocked = $0 { return true }; if case .cosmeticUnlocked = $0 { return true }
                                      if case .activityUnlocked = $0 { return true }; return false })
        // Close the villager sheet first so the reward moment isn't stacked on top of it.
        if selectedVillager != nil {
            selectedVillager = nil
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) { [weak self] in self?.rewardMoment = moment }
        } else {
            rewardMoment = moment
        }
        feedback.play(.levelUp)
    }

    /// Shows a waiting gift (wrapped). Closes the villager or away sheet first so the moment isn't stacked on it.
    func showGift(_ gift: PendingGift) {
        if selectedVillager != nil || awaySummary != nil {
            awaySummary = nil
            selectedVillager = nil
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) { [weak self] in self?.giftMoment = gift }
        } else {
            giftMoment = gift
        }
        feedback.play(.tap)
    }

    /// Unwraps it: the contents go to the inventory (the moment view keeps showing them).
    func openGift(_ gift: PendingGift) {
        mutate { s in try engine.openGift(gift.id, &s, at: .now) }
        feedback.play(.levelUp)
    }

    func upgrade(_ building: BuildingDef) {
        mutate { s in try engine.upgrade(building.id, &s, at: .now) }
        feedback.play(.restore)
    }

    func contribute(_ building: BuildingDef) {
        mutate { s in try engine.contribute(building.id, &s, at: .now) }
        feedback.play(.collect)
    }

    func sell(_ item: String, qty: Int) {
        var coins = 0
        mutate { s in coins = engine.sell(item, qty: qty, &s); return nil }
        if coins > 0 { toast(L("toast.sold", coins.formatted()), symbol: "circle.circle.fill"); feedback.play(.collect) }
    }

    // MARK: Garden beds

    func plant(_ crop: String, bed: Int) {
        mutate { s in try engine.plant(crop, bed: bed, &s, at: .now); return nil }
        feedback.play(.plant)
        scheduleNotifications()
    }

    /// Harvests one bed; the tile shows what came out.
    /// `quiet` when a sweep plays its own rising notes.
    @discardableResult
    func harvest(bed: Int, quiet: Bool = false) -> HarvestResult? {
        var res: HarvestResult?
        mutate { s in let (h, r) = try engine.harvest(bed: bed, &s, at: .now); res = h; return r }
        if let h = res { celebrate([h], quiet: quiet); if !quiet { noteCollected([h.item: h.qty]) } }
        return res
    }

    /// Harvests every ripe bed. Returns what each bed gave, by index.
    @discardableResult
    func harvestAll() -> [Int: HarvestResult] {
        var out: [Int: HarvestResult] = [:]
        mutate { s in
            var all = ProgressReport(from: .now, to: .now)
            for (i, b) in engine.beds(s).enumerated() where engine.phase(b, at: .now).isRipe {
                let (h, r) = try engine.harvest(bed: i, &s, at: .now)
                out[i] = h; all.merge(r)
            }
            return all
        }
        celebrate(Array(out.values))
        return out
    }

    /// Plants each empty bed again with what it grew last, while there are seeds.
    func replantAll() {
        var n = 0
        mutate { s in
            for (i, b) in engine.beds(s).enumerated() where b.crop == nil {
                guard let c = b.lastCrop, (try? engine.plant(c, bed: i, &s, at: .now)) != nil else { continue }
                n += 1
            }
            return nil
        }
        if n > 0 { feedback.play(.plant) }
        scheduleNotifications()
    }

    /// Beds that can be planted again right now with their last crop.
    func replantable(_ s: GameState) -> Int {
        var seeds = s.inventory
        var n = 0
        for b in engine.beds(s) where b.crop == nil {
            guard let c = b.lastCrop, engine.cropLock(c, s) == nil, let item = engine.cropItem(c), (seeds[item] ?? 0) > 0 else { continue }
            seeds[item, default: 0] -= 1; n += 1
        }
        return n
    }

    func buyBed() {
        mutate { s in try engine.buyBed(&s); return nil }
        feedback.play(.unlock)
    }

    func upgradeBed(_ i: Int) {
        mutate { s in try engine.upgradeBed(i, &s); return nil }
        feedback.play(.unlock)
    }

    private func celebrate(_ hs: [HarvestResult], quiet: Bool = false) {
        guard !hs.isEmpty else { return }
        if let g = hs.first(where: \.golden) {
            toast(L("garden.golden", itemName(g.item), g.coins.formatted()), art: "item_\(g.item)", symbol: "sparkles", style: .rare)
            feedback.play(.unlock)
        } else if !quiet {
            // A quick rising run, one note per bed.
            for i in hs.indices {
                DispatchQueue.main.asyncAfter(deadline: .now() + Double(i) * 0.08) { [feedback] in feedback.harvestNote(i) }
            }
        }
    }

    // MARK: Kitchen stoves and the order board

    func startPot(_ dish: String, stove: Int) {
        mutate { s in try engine.startPot(dish, stove: stove, &s, at: .now); return nil }
        feedback.play(.potIn)
        scheduleNotifications()
    }

    /// Takes one finished pot off the stove; the tile shows what came out.
    @discardableResult
    func takeOut(stove: Int) -> PotResult? {
        var res: PotResult?
        mutate { s in let (p, r) = try engine.takeOut(stove: stove, &s, at: .now); res = p; return r }
        if let p = res { feedback.play(.potOut); noteCollected([p.item: p.qty]) }
        return res
    }

    /// Takes every finished pot off. Returns what each stove gave, by index.
    @discardableResult
    func takeOutAll() -> [Int: PotResult] {
        var out: [Int: PotResult] = [:]
        mutate { s in
            var all = ProgressReport(from: .now, to: .now)
            for (i, st) in engine.stoves(s).enumerated() where engine.phase(st, at: .now).isDone {
                let (p, r) = try engine.takeOut(stove: i, &s, at: .now)
                out[i] = p; all.merge(r)
            }
            return all
        }
        if !out.isEmpty {
            feedback.play(.potOut)
            // and a rising run, one note per pot, like harvesting
            for i in 0..<out.count {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.15 + Double(i) * 0.08) { [feedback] in feedback.harvestNote(i) }
            }
        }
        return out
    }

    /// Puts the last dish back on each free stove, while there are ingredients.
    func cookAgainAll() {
        var n = 0
        mutate { s in
            for (i, st) in engine.stoves(s).enumerated() where st.dish == nil {
                guard let d = st.lastDish, (try? engine.startPot(d, stove: i, &s, at: .now)) != nil else { continue }
                n += 1
            }
            return nil
        }
        if n > 0 { feedback.play(.potIn) }
        scheduleNotifications()
    }

    /// Free stoves that can cook their last dish again right now.
    func recookable(_ s: GameState) -> Int {
        var t = s
        var n = 0
        for (i, st) in engine.stoves(s).enumerated() where st.dish == nil {
            guard let d = st.lastDish, (try? engine.startPot(d, stove: i, &t, at: .now)) != nil else { continue }
            n += 1
        }
        return n
    }

    func buyStove() {
        mutate { s in try engine.buyStove(&s); return nil }
        feedback.play(.unlock)
    }

    func upgradeStove(_ i: Int) {
        mutate { s in try engine.upgradeStove(i, &s); return nil }
        feedback.play(.unlock)
    }

    func fillOrder(_ i: Int) {
        guard let s = state, let o = engine.orders(s, at: .now)[safeIndex: i] else { return }
        var ok = false
        mutate { s in let r = try engine.fillOrder(i, &s, at: .now); ok = true; return r }
        guard ok else { return }
        toast(L("orders.done", villagerName(o.villager), o.coins.formatted()), art: "villager_\(o.villager)", symbol: "checkmark.seal.fill")
        feedback.play(.unlock)
    }

    func swapOrder(_ i: Int) {
        mutate { s in try engine.swapOrder(i, &s, at: .now); return nil }
        feedback.play(.tap)
    }

    func equip(cosmetic: String?) { mutate { s in s.equippedCosmetic = cosmetic; return nil } }
    func choose(pet: String?) { mutate { s in s.activePet = pet; return nil } }

    func applyPro(_ pro: Bool) {
        guard var s = state, s.isPro != pro else { return }
        engine.advance(&s, to: .now)
        engine.setPro(pro, &s)
        state = s
        save(force: true)
    }

    /// Acts on a suggestion from the engine (home card, away summary).
    func perform(_ suggestion: Suggestion) {
        switch suggestion {
        case .deliver(let r): if let req = content.requestByID[r] { selectedVillager = req.villager; tab = .villagers }
        case .restore(let b), .upgrade(let b): selectedBuilding = b
        case .gatherFor(_, _, _, let a), .gatherForRequest(_, _, _, let a), .train(_, let a, _), .craftFor(_, _, _, _, let a):
            // Everything is made at a farm station now: open the area that makes it.
            if let act = content.activityByID[a], let sp = space(for: act) { openFarm(sp) }
        case .grow(_, _, _): openFarm(.garden)
        case .cook(_, _, _): openFarm(.stoves)
        case .pickActivity: openFarm(.outings)
        }
    }

    // MARK: Events → moments

    private func handle(_ events: [TimedEvent], quiet: Bool) {
        var celebrated = false
        for e in events {
            switch e.event {
            case .levelUp(let sk, let lv):
                if !quiet { toast(L("toast.level", skillName(sk), lv), art: "skill_\(sk)", symbol: content.skillByID[sk]?.symbol, style: .celebrate) }
                if !celebrated { feedback.play(.levelUp); celebrated = true }
            case .discovered(let i):
                if !quiet { toast(L("toast.found", itemName(i)), art: "item_\(i)") }
            case .rareFind(let i):
                if !quiet { toast(L("toast.rare", itemName(i)), art: "item_\(i)", style: .rare) }
            case .activityUnlocked(let a):
                if !quiet { toast(L("toast.unlocked", activityName(a)), art: content.activityByID[a]?.art) }
            case .queueItemFinished(let a):
                if !quiet { toast(L("toast.crafted", activityName(a)), symbol: "checkmark.circle") }
            case .ranOut(_, let m):
                if !quiet { toast(L("toast.ranout", itemName(m)), symbol: "basket") }
            case .pageCompleted(let p):
                toast(L("toast.page", t(content.collections.first { $0.id == p }?.name)), symbol: "book.closed.fill", style: .celebrate)
            case .buildingRestored(let b):
                restorationMoment = b
                feedback.play(.restore)
            case .buildingStage(let b, _):
                toast(L("toast.stage", buildingName(b)), art: "building_\(b)")
            case .buildingUpgraded(let b, let lv):
                toast(L("toast.upgraded", buildingName(b), lv), art: "building_\(b)", style: .celebrate)
            case .valleyLevelUp(let lv):
                let coins = content.valley?.rewards.first { $0.level == lv && $0.reward?.type == "coins" }?.reward?.amount ?? 0
                toast(L("toast.valley", lv, coins.formatted()), art: "ui_tab_valley", style: .celebrate)
                if !celebrated { feedback.play(.levelUp); celebrated = true }
            case .friendshipUp(let v, let lv):
                toast(L("toast.friend", villagerName(v), lv), art: "villager_\(v)", symbol: "heart.fill", style: .celebrate)
            case .collectionStar(let i, let star):
                if !quiet && star >= 2 { toast(L("toast.star", L("star.\(star)"), itemName(i)), art: "item_\(i)", symbol: "star.fill") }
            case .toolUpgraded(_, let i):
                if !quiet { toast(L("toast.unlocked", itemName(i)), art: "item_\(i)", style: .celebrate) }
            case .giftLeft(let v):
                if !quiet {
                    toast(L("gift.left", villagerName(v)), art: "villager_\(v)", symbol: "gift.fill", style: .celebrate)
                    feedback.play(.unlock)
                }
            case .gemsEarned(let n):
                if !quiet { toast(L("gems.earned", n), art: "ui_gem", symbol: "diamond.fill", style: .celebrate) }
            case .gearFound(let id, let rarity):
                if !quiet, let p = state?.gearBag.first(where: { $0.id == id }) {
                    toast(L("gear.found", gearName(p), rarityName(rarity)), art: engine.gearBase(p)?.art, style: rarity >= 2 ? .rare : .normal)
                    if rarity >= 2 { feedback.play(.unlock) }
                }
            case .gearSalvaged:
                break
            case .masteryUp, .switchedActivity, .cosmeticUnlocked, .petUnlocked, .requestCompleted:
                break
            }
        }
    }

    func toast(_ text: String, art: String? = nil, symbol: String? = nil, style: Toast.Style = .normal) {
        let t = Toast(text: text, art: art, symbol: symbol, style: style)
        toasts.append(t)
        UIAccessibility.post(notification: .announcement, argument: text)
        if toasts.count > 3 { toasts.removeFirst(toasts.count - 3) }
        Task { [weak self] in
            try? await Task.sleep(for: .seconds(style == .normal ? 2.6 : 3.6))
            self?.toasts.removeAll { $0.id == t.id }
        }
    }

    // MARK: Persistence, widgets, notifications

    func save(force: Bool = false) {
        guard let s = state, force || Date.now.timeIntervalSince(lastSave) > 5 else { return }
        lastSave = .now
        if account.isSignedIn, Date.now.timeIntervalSince(account.lastAttempt) > 600 { Task { await syncCloud() } }
        if !saves.save(s), Date.now.timeIntervalSince(lastSaveWarning) > 120 {
            // Tell the player once in a while, not on every tap; Settings shows the details and a retry.
            lastSaveWarning = .now
            toast(L("save.failed"), symbol: "exclamationmark.icloud.fill")
            feedback.play(.error)
        }
    }

    /// Restore purchases from Settings or the shop, always with an answer.
    func restorePurchases() async {
        switch await purchases.restore() {
        case .restored: toast(L("buy.restored"), symbol: "checkmark.seal.fill", style: .celebrate); feedback.play(.unlock)
        case .nothing: toast(L("buy.restored.none"), symbol: "info.circle.fill")
        case .cancelled: break
        case .failed(let why): refuse(why)
        }
    }

    /// Puts a farm from somewhere else (the cloud) in place of this one. The farm it replaces is kept aside in the vault.
    func replaceState(with incoming: GameState) {
        if let old = state, let d = try? JSONEncoder().encode(old) { saves.vault.quarantine([d], at: .now) }
        var s = incoming
        GameStore.retireWorkers(&s)
        engine.grantWelcomeGems(&s)
        saveProblem = nil
        state = s
        save(force: true)
        becameActive()
    }

    /// "The creek outing is back: you can repair the Footbridge" — when the work running now brings the last of it.
    private func goalNotification(_ s: GameState) -> (at: Date, title: String, body: String)? {
        guard settings.notifyGarden || settings.notifyCraft, let g = engine.followedGoal(s),
              let st = engine.goalStatus(g, s), !st.ready, st.lock == nil,
              let at = engine.goalItemsReadyAt(g, s, now: .now), at > .now.addingTimeInterval(60) else { return nil }
        return (at, L("notif.goal.title", goalTitle(g)), L("notif.goal.body", goalAction(g)))
    }

    /// "Now you can repair the Footbridge": once, when collecting something makes the followed goal complete.
    private func announceGoalReady(before: GameState) {
        guard let s = state, let g = engine.goalJustReady(s, before: before) else { return }
        toast(L("goal.ready.toast", goalAction(g)), art: goalArt(g), symbol: "checkmark.seal.fill", style: .celebrate)
        feedback.play(.unlock)
    }

    /// Settings' "Save now": a direct retry that always reports the result.
    func saveNow() {
        guard let s = state else { return }
        lastSave = .now
        if saves.save(s) { toast(L("save.done"), symbol: "checkmark.circle.fill") } else { toast(L("save.failed"), symbol: "exclamationmark.icloud.fill"); feedback.play(.error) }
    }

    /// Looks for the save again (after the player freed space, updated the app, or iCloud caught up).
    func retryLoad() {
        saves.open(iCloud: settings.iCloudBackup)
        let loaded = saves.load()
        saveProblem = loaded.problem
        if var s = loaded.state { GameStore.retireWorkers(&s); engine.grantWelcomeGems(&s); state = s; becameActive() }
    }

    /// After an unreadable save, the player chose a new farm. The old copies stay aside in the vault.
    func startOverAfterProblem() {
        saves.clearForNewGame()
        saveProblem = nil
    }

    /// Shown once on launch when a backup had to be used.
    func announceRecovery() {
        guard let at = saves.takeRecovery() else { return }
        toast(L("save.recovered", at.formatted(Date.FormatStyle(date: .abbreviated, time: .shortened, locale: Locale(identifier: settings.language)))), symbol: "arrow.counterclockwise.circle.fill", style: .celebrate)
    }

    var currentZone: String? {
        state.flatMap { $0.slots.first?.currentActivity }.flatMap { content.activityByID[$0]?.zone }
    }

    func writeWidgetSnapshot(force: Bool = false) {
        guard let s = state, force || Date.now.timeIntervalSince(lastWidgetWrite) > 60 else { return }
        lastWidgetWrite = .now
        let work = engine.farmWork(s).compactMap { work -> WidgetSnapshot.Work? in
            guard let activity = content.activityByID[work.activity] else { return nil }
            return WidgetSnapshot.Work(name: itemName(activity.primaryOutput), art: "zone_\(activity.zone)", readyAt: work.readyAt)
        }
        let snap = WidgetSnapshot(work: work, language: lang)
        if snap != WidgetSnapshot.load(group: Brand.appGroup) {
            snap.save(group: Brand.appGroup)
            WidgetCenter.shared.reloadAllTimelines()
        }
    }

    func scheduleNotifications() {
        guard let s = state, settings.notifyCap || settings.notifyCraft || settings.notifyGarden else { Notifier.cancelAll(); return }
        let p = engine.project(s)
        Notifier.schedule(capAt: settings.notifyCap ? p.offlineCapAt : nil,
                          queueDoneAt: settings.notifyCraft ? (p.queueDoneAt ?? nil) : nil,
                          gardenAt: settings.notifyGarden ? engine.nextRipeAt(s, after: .now) : nil,
                          potAt: settings.notifyGarden ? [engine.nextPotDoneAt(s, after: .now), engine.nextPostReadyAt(s, after: .now)].compactMap { $0 }.min() : nil,
                          goal: goalNotification(s))
    }
}

extension Array {
    /// nil instead of a crash when the index is out of range.
    subscript(safeIndex i: Int) -> Element? { indices.contains(i) ? self[i] : nil }
}
