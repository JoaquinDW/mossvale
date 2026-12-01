import Foundation

/// Villager gifts. Once per simulated hour, every present villager with at least one heart may leave a gift at
/// the door: the chance grows with friendship, a cooldown keeps it to about one a day at five hearts, and a
/// villager never leaves a second gift while the first one is still unopened.
///
/// Gifts are rolled from their own random stream and don't touch the inventory until they are opened, so they
/// never change what the farmer's actions produce, and advancing in chunks still equals one long advance.
public extension Engine {
    /// The chance per hour of a gift from this villager right now (0 when absent or not yet friends).
    func giftChancePerHour(_ villager: String, _ s: GameState) -> Double {
        guard let g = content.gifts, let v = content.villagerByID[villager], isVillagerPresent(v, s) else { return 0 }
        let lvl = friendshipLevel(villager, s)
        let base = g.chancePerHour.isEmpty ? 0 : g.chancePerHour[min(lvl, g.chancePerHour.count - 1)]
        return base * (1 + talentValue("giftChance", s))
    }

    /// What a villager could leave at their current friendship level (keepsakes already owned are left out).
    func possibleGifts(_ villager: String, _ s: GameState) -> [GiftEntry] {
        let lvl = friendshipLevel(villager, s)
        return (content.gifts?.entries ?? []).filter { e in
            e.villager == villager && e.minLevel <= lvl && !(e.cosmetic.map { c in
                s.cosmetics.contains(c) || s.gifts.contains { $0.cosmetic == c }
            } ?? false)
        }
    }

    func giftEntry(_ id: String) -> GiftEntry? { content.gifts?.entries.first { $0.id == id } }

    /// Opens a waiting gift: its items, coins and keepsake go to the player.
    @discardableResult
    func openGift(_ id: String, _ s: inout GameState, at now: Date) throws -> ProgressReport {
        guard let i = s.gifts.firstIndex(where: { $0.id == id }) else { throw CommandError.notAvailable }
        let g = s.gifts.remove(at: i)
        var r = ProgressReport(from: now, to: now)
        for it in g.items { gain(&s, item: it.item, qty: it.qty, at: now, report: &r) }
        s.coins += g.coins
        if let c = g.cosmetic, !s.cosmetics.contains(c) {
            s.cosmetics.insert(c)
            r.add(.cosmeticUnlocked(c), at: now)
        }
        return r
    }
}

extension Engine {
    /// Hourly gift checks over `seconds` of simulated time starting at `start`.
    func rollGifts(_ s: inout GameState, seconds: Double, start: Date, report r: inout ProgressReport) {
        guard let g = content.gifts, seconds > 0 else { return }
        let hour = 3600.0
        var t = hour - s.giftClock
        while t <= seconds {
            let at = start.addingTimeInterval(t)
            for v in content.villagers {
                let chance = giftChancePerHour(v.id, s)
                guard chance > 0, !s.gifts.contains(where: { $0.villager == v.id }) else { continue }
                if let last = s.lastGiftAt[v.id], at.timeIntervalSince(last) < g.cooldownHours * hour { continue }
                guard s.nextGiftRandom() < chance else { continue }
                let options = possibleGifts(v.id, s)
                guard let e = pick(options, &s) else { continue }
                func roll(_ range: [Int]?) -> Int {
                    guard let range, range.count == 2 else { return 0 }
                    return range[0] + min(range[1] - range[0], Int(s.nextGiftRandom() * Double(range[1] - range[0] + 1)))
                }
                let qty = roll(e.qty)
                let coins = roll(e.coins)
                s.gifts.append(PendingGift(id: "\(v.id)-\(s.giftCounter)", villager: v.id, entry: e.id, at: at,
                                           items: e.item.map { [ItemQty(item: $0, qty: max(1, qty))] } ?? [],
                                           coins: coins, cosmetic: e.cosmetic))
                s.lastGiftAt[v.id] = at
                r.add(.giftLeft(villager: v.id), at: at)
            }
            t += hour
        }
        s.giftClock = (s.giftClock + seconds).truncatingRemainder(dividingBy: hour)
    }

    /// Weighted pick.
    private func pick(_ options: [GiftEntry], _ s: inout GameState) -> GiftEntry? {
        let total = options.reduce(0) { $0 + $1.weight }
        guard total > 0 else { return nil }
        var x = s.nextGiftRandom() * Double(total)
        for o in options {
            x -= Double(o.weight)
            if x < 0 { return o }
        }
        return options.last
    }
}
