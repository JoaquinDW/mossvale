import Foundation

/// Where a save came from when the game picked one to load.
public enum SaveSource: Equatable, Sendable {
    case database
    case file
    case backup(Date)
}

/// What loading found.
public enum SaveLoad {
    /// Nothing saved yet: a new game.
    case empty
    /// A save was loaded. `recovered` is true when some copy couldn't be read and another one was used.
    case loaded(GameState, from: SaveSource, recovered: Bool)
    /// Saves exist but none can be read. They were copied aside and must never be written over.
    case unreadable(quarantine: URL?)
    /// The save was made by a newer version of the app.
    case tooNew
}

/// A plain-file mirror of the save, next to the database: the current copy plus a few older backups.
/// It is a second place the game survives in if the database can't open or a write goes wrong,
/// and the source for recovering when the newest copy can't be read.
public final class SaveVault {
    public let directory: URL
    let keep: Int
    let backupEvery: TimeInterval
    private let fm = FileManager.default

    /// `keep` older copies, each at least `backupEvery` seconds apart, so a bad write can't replace them all quickly.
    public init(directory: URL, keep: Int = 3, backupEvery: TimeInterval = 15 * 60) {
        self.directory = directory
        self.keep = keep
        self.backupEvery = backupEvery
    }

    var currentURL: URL { directory.appendingPathComponent("save.json") }
    var backupsDir: URL { directory.appendingPathComponent("Backups", isDirectory: true) }
    var quarantineDir: URL { directory.appendingPathComponent("Unreadable", isDirectory: true) }

    /// The current copy (atomically), and a new backup when the newest one is old enough.
    public func write(_ data: Data, at now: Date) throws {
        try fm.createDirectory(at: backupsDir, withIntermediateDirectories: true)
        try data.write(to: currentURL, options: .atomic)
        let list = backups()
        if list.first.map({ now.timeIntervalSince($0.date) >= backupEvery }) ?? true {
            let url = backupsDir.appendingPathComponent("save-\(Int(now.timeIntervalSince1970)).json")
            try data.write(to: url, options: .atomic)
            for old in backups().dropFirst(keep) { try? fm.removeItem(at: old.url) }
        }
    }

    /// Backups, newest first.
    public func backups() -> [(url: URL, date: Date)] {
        let files = (try? fm.contentsOfDirectory(at: backupsDir, includingPropertiesForKeys: nil)) ?? []
        return files.compactMap { url -> (URL, Date)? in
            let name = url.deletingPathExtension().lastPathComponent
            guard name.hasPrefix("save-"), let t = Double(name.dropFirst(5)) else { return nil }
            return (url, Date(timeIntervalSince1970: t))
        }
        .sorted { $0.1 > $1.1 }
        .map { (url: $0.0, date: $0.1) }
    }

    /// Every copy on disk: the current one, then the backups.
    public func copies() -> [(data: Data, source: SaveSource)] {
        var out: [(Data, SaveSource)] = []
        if let d = try? Data(contentsOf: currentURL) { out.append((d, .file)) }
        for b in backups() { if let d = try? Data(contentsOf: b.url) { out.append((d, .backup(b.date))) } }
        return out.map { (data: $0.0, source: $0.1) }
    }

    /// Keeps copies that couldn't be read in their own folder, so starting over never destroys them.
    @discardableResult
    public func quarantine(_ datas: [Data], at now: Date) -> URL? {
        let dir = quarantineDir.appendingPathComponent("\(Int(now.timeIntervalSince1970))", isDirectory: true)
        guard (try? fm.createDirectory(at: dir, withIntermediateDirectories: true)) != nil else { return nil }
        for (i, d) in datas.enumerated() { try? d.write(to: dir.appendingPathComponent("copy-\(i).json"), options: .atomic) }
        return dir
    }

    /// Removes the current copy and the backups (quarantined copies stay).
    public func wipe() {
        try? fm.removeItem(at: currentURL)
        try? fm.removeItem(at: backupsDir)
    }

    /// Picks the copy to load: the readable one with the most progress (database first on a tie).
    /// Unreadable copies only matter when nothing else can be read.
    public static func choose(_ copies: [(data: Data, source: SaveSource)]) -> (SaveLoad, unreadable: [Data]) {
        guard !copies.isEmpty else { return (.empty, []) }
        let decoder = JSONDecoder()
        var readable: [(GameState, SaveSource, Int)] = []
        var bad: [Data] = []
        var newestBroken = false
        for (i, c) in copies.enumerated() {
            if let s = try? decoder.decode(GameState.self, from: c.data) { readable.append((s, c.source, i)) } else {
                bad.append(c.data)
                if case .backup = c.source {} else { newestBroken = true }
            }
        }
        guard let best = readable.max(by: { a, b in
            let ka = (a.0.totalActions, a.0.savedAt ?? a.0.lastSimulatedAt), kb = (b.0.totalActions, b.0.savedAt ?? b.0.lastSimulatedAt)
            return ka != kb ? ka < kb : a.2 > b.2
        }) else { return (.unreadable(quarantine: nil), bad) }
        if best.0.version > GameState.currentVersion { return (.tooNew, []) }
        // "Recovered": the database or the current file couldn't be read, so an older copy was used.
        return (.loaded(best.0, from: best.1, recovered: newestBroken), bad)
    }
}
