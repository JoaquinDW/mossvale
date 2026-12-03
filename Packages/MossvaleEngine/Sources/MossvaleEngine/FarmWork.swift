import Foundation

/// Something planted, cooking or running at a post. It stays here until the player collects it.
public struct FarmWork: Equatable, Sendable {
    public enum Source: Equatable, Sendable {
        case bed(Int)
        case stove(Int)
        case post(structure: String, index: Int)
    }

    public let source: Source
    public let activity: String
    public let readyAt: Date
}

public extension Engine {
    func farmWork(_ s: GameState) -> [FarmWork] {
        let crops = beds(s).enumerated().compactMap { i, bed -> FarmWork? in
            guard let crop = bed.crop, garden?.crop(crop) != nil, let date = ripeAt(bed) else { return nil }
            return FarmWork(source: .bed(i), activity: crop, readyAt: date)
        }
        let dishes = stoves(s).enumerated().compactMap { i, stove -> FarmWork? in
            guard let dish = stove.dish, kitchen?.dish(dish) != nil, let date = doneAt(stove) else { return nil }
            return FarmWork(source: .stove(i), activity: dish, readyAt: date)
        }
        let jobs = (stations?.structures ?? []).flatMap { structure in
            posts(structure, s).enumerated().compactMap { i, post -> FarmWork? in
                guard let job = post.job, content.activityByID[job] != nil, let date = readyAt(post) else { return nil }
                return FarmWork(source: .post(structure: structure.id, index: i), activity: job, readyAt: date)
            }
        }
        return crops + dishes + jobs
    }

    /// Collects everything already ready at this instant using the same rules as the individual tiles.
    @discardableResult
    func collectReadyFarmWork(_ s: inout GameState, at now: Date) throws -> ProgressReport {
        var updated = s
        var report = ProgressReport(from: now, to: now)
        for work in farmWork(s) where work.readyAt <= now {
            switch work.source {
            case .bed(let i):
                report.merge(try harvest(bed: i, &updated, at: now).1)
            case .stove(let i):
                report.merge(try takeOut(stove: i, &updated, at: now).1)
            case .post(let structure, let i):
                report.merge(try collectJob(structure: structure, post: i, &updated, at: now).1)
            }
        }
        s = updated
        return report
    }
}
