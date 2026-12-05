import Foundation
import MossvaleEngine

struct FishingTrip: Identifiable {
    let id = UUID()
    let activity: ActivityDef
    let length: Double
    let structureID: String
    let post: Int
    let hasCastBonus: Bool
}

/// Workbenches, pens and outings: build them, start jobs, collect them (one by one or all at once).
extension GameStore {
    func buyStructure(_ id: String) {
        mutate { s in try engine.buyStructure(id, &s); return nil }
        feedback.play(.unlock)
    }

    func buyPost(_ id: String) {
        mutate { s in try engine.buyPost(id, &s); return nil }
        feedback.play(.unlock)
    }

    func upgradePost(_ id: String, post i: Int) {
        mutate { s in try engine.upgradePost(id, post: i, &s); return nil }
        feedback.play(.unlock)
    }

    func startJob(_ activity: String, length: Double, structure id: String, post i: Int) {
        if let fish = content.activityByID[activity], engine.startsWithCast(fish) {
            guard castTrip == nil, let s = state, let structure = engine.structure(id),
                  structure.jobs.contains(activity), let post = engine.posts(structure, s)[safeIndex: i],
                  post.job == nil, engine.jobLock(fish, in: structure, s) == nil,
                  engine.canAffordJob(fish, length: length, s) else { return }
            castTrip = FishingTrip(activity: fish, length: length, structureID: id, post: i,
                                  hasCastBonus: engine.castReadyAt(s, now: .now) == nil)
            return
        }
        if let s = state, let a = content.activityByID[activity], let short = shortfall(engine.jobInputs(a, length: length, s), s) {
            return refuse(short)
        }
        mutate { s in try engine.startJob(activity, length: length, structure: id, post: i, &s, at: .now); return nil }
        feedback.play(engine.structure(id)?.family == "workshop" ? .potIn : .plant)
        scheduleNotifications()
    }

    func finishCast(_ quality: CastQuality?) {
        guard let trip = castTrip else { return }
        castTrip = nil
        mutate { s in
            try engine.startFishingTrip(trip.activity.id, length: trip.length, structure: trip.structureID,
                                        post: trip.post, quality: trip.hasCastBonus ? quality : nil, &s, at: .now)
        }
        scheduleNotifications()
    }

    func startJob(_ activity: String, actions n: Int, structure id: String, post i: Int) {
        mutate { s in try engine.startJob(activity, actions: n, structure: id, post: i, &s, at: .now); return nil }
        feedback.play(.potIn)
        scheduleNotifications()
    }

    /// Collects one finished job. `quiet` when a sweep plays its own rising notes.
    @discardableResult
    func collectJob(structure id: String, post i: Int, quiet: Bool = false) -> PostResult? {
        var res: PostResult?
        var gained: [String: Int] = [:]
        mutate { s in let (p, r) = try engine.collectJob(structure: id, post: i, &s, at: .now); res = p; gained = r.gained; return r }
        if res != nil, !quiet { feedback.harvestNote(0); noteCollected(gained) }
        return res
    }

    /// Collects every finished job in a family; returns what each post gave, keyed "structure#post".
    @discardableResult
    func collectAll(family: String) -> [String: PostResult] {
        guard let s0 = state else { return [:] }
        var out: [String: PostResult] = [:]
        mutate { s in
            var all = ProgressReport(from: .now, to: .now)
            for st in engine.structures(in: family) {
                for (i, p) in engine.posts(st, s0).enumerated() where engine.phase(p, at: .now).isReady {
                    let (res, r) = try engine.collectJob(structure: st.id, post: i, &s, at: .now)
                    out["\(st.id)#\(i)"] = res; all.merge(r)
                }
            }
            return all
        }
        for i in 0..<out.count {
            DispatchQueue.main.asyncAfter(deadline: .now() + Double(i) * 0.08) { [feedback] in feedback.harvestNote(i) }
        }
        return out
    }

    /// Empty posts that can run their last job again right now.
    func repeatable(family: String, _ s: GameState) -> Int {
        var inv = s.inventory
        var n = 0
        for st in engine.structures(in: family) where engine.isOwned(st, s) {
            for p in engine.posts(st, s) where p.job == nil {
                guard let j = p.lastJob, let len = p.lastLength, let a = content.activityByID[j], engine.jobLock(a, in: st, s) == nil else { continue }
                var tmp = s; tmp.inventory = inv
                guard engine.canAffordJob(a, length: len, tmp) else { continue }
                for i in engine.jobInputs(a, length: len, tmp) { inv[i.item, default: 0] -= i.qty }
                n += 1
            }
        }
        return n
    }

    /// Starts every empty post again with what it ran last, while there are materials.
    func repeatAll(family: String) {
        var n = 0
        mutate { s in
            for st in engine.structures(in: family) where engine.isOwned(st, s) {
                for (i, p) in engine.posts(st, s).enumerated() where p.job == nil {
                    guard let j = p.lastJob, let len = p.lastLength else { continue }
                    if (try? engine.startJob(j, length: len, structure: st.id, post: i, &s, at: .now)) != nil { n += 1 }
                }
            }
            return nil
        }
        if n > 0 { feedback.play(family == "workshop" ? .potIn : .plant) }
        scheduleNotifications()
    }
}
