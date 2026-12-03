import Foundation

/// The cast: when the farmer starts fishing (or switches fish), the player casts once by stopping a needle
/// in a target. A good cast lands a first catch right away; then fishing goes on as usual. The bonus has a
/// cooldown, so switching fish back and forth doesn't farm it.
public struct FishingCastDef: Codable, Sendable {
    public struct Zone: Codable, Sendable {
        public var goodHalfWidth: Double, goodPerLevel: Double, perfectHalfWidth: Double, perfectPerLevel: Double
        public var minGood: Double, minPerfect: Double
    }
    public struct Needle: Codable, Sendable {
        public var periodSeconds: Double, periodPerLevel: Double, minPeriod: Double
    }
    /// Skills whose activities start with a cast.
    public var skills: [String]
    public var cooldownSeconds: Double
    /// Seconds of fishing the first catch is worth, for a weak, good and perfect cast.
    public var seconds: [Double]
    /// Share of the XP those catches would have given.
    public var xpFraction: Double
    public var zone: Zone
    public var needle: Needle
}

public enum CastQuality: Int, Codable, Sendable, CaseIterable { case weak, good, perfect }

public struct CastResult: Equatable, Sendable {
    public var item: String
    public var qty: Int
    public var quality: CastQuality
}

public enum CastError: Error, Equatable { case notACast, locked, cooling }

public extension Engine {
    var fishingCast: FishingCastDef? { content.fishing }

    func startsWithCast(_ a: ActivityDef) -> Bool { fishingCast?.skills.contains(a.skill) ?? false }

    /// When the next cast bonus is available (nil = now).
    func castReadyAt(_ s: GameState, now: Date) -> Date? {
        guard let f = fishingCast, let last = s.lastCastAt else { return nil }
        let ready = last.addingTimeInterval(f.cooldownSeconds)
        return ready > now ? ready : nil
    }

    /// The target for a fish: half-widths of the good and perfect zones (0...1 of the bar) and the needle's
    /// time for one sweep. Harder (higher-level) fish: narrower zones, faster needle.
    func castTarget(_ a: ActivityDef) -> (good: Double, perfect: Double, period: Double) {
        guard let f = fishingCast else { return (0.12, 0.04, 1.4) }
        let lv = Double(a.level)
        return (max(f.zone.minGood, f.zone.goodHalfWidth - f.zone.goodPerLevel * lv),
                max(f.zone.minPerfect, f.zone.perfectHalfWidth - f.zone.perfectPerLevel * lv),
                max(f.needle.minPeriod, f.needle.periodSeconds - f.needle.periodPerLevel * lv))
    }

    func castQuality(distance: Double, _ a: ActivityDef) -> CastQuality {
        let t = castTarget(a)
        return distance <= t.perfect ? .perfect : distance <= t.good ? .good : .weak
    }

    /// What a cast of this quality would land right away.
    func castYield(_ a: ActivityDef, _ q: CastQuality, _ s: GameState) -> Int {
        guard let f = fishingCast else { return 0 }
        let secs = f.seconds[safe: q.rawValue] ?? 0
        let per = Double(a.outputs.first?.qty ?? 1)
        return max(1, Int((secs / max(0.5, actionDuration(a, s)) * per).rounded()))
    }

    /// Starts the chosen post after casting. Only a successfully started outing can grant the bonus catch.
    func startFishingTrip(_ activity: String, length: Double, structure: String, post: Int,
                          quality: CastQuality?, _ s: inout GameState, at now: Date) throws -> ProgressReport? {
        guard let fish = content.activityByID[activity], startsWithCast(fish) else { throw CastError.notACast }
        try startJob(activity, length: length, structure: structure, post: post, &s, at: now)
        guard let quality, castReadyAt(s, now: now) == nil else { return nil }
        return try cast(activity, quality, &s, at: now).1
    }

    /// Lands the first catch of a cast and starts the cooldown. Starting the activity itself is separate.
    func cast(_ activityID: String, _ q: CastQuality, _ s: inout GameState, at now: Date) throws -> (CastResult, ProgressReport) {
        guard let a = content.activityByID[activityID], startsWithCast(a) else { throw CastError.notACast }
        if lockReason(a, s) != nil { throw CastError.locked }
        if castReadyAt(s, now: now) != nil { throw CastError.cooling }
        var r = ProgressReport(from: now, to: now)
        let qty = castYield(a, q, s)
        gain(&s, item: a.primaryOutput, qty: qty, at: now, report: &r)
        let xp = Int((Double(xpPerAction(a, s) * qty) * (fishingCast?.xpFraction ?? 0)).rounded())
        addXP(&s, skill: a.skill, amount: xp, at: now, report: &r)
        s.lastCastAt = now
        s.casts += 1
        if q == .perfect { s.perfectCasts += 1 }
        return (CastResult(item: a.primaryOutput, qty: qty, quality: q), r)
    }
}
