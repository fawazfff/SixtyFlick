import Foundation

/// Pure rules. No UI and no PhotoKit.
enum GameEngine {
    static let roundSeconds: Double = 60
    static let comboWindow: Double = 2.5
    static let maxBonusSeconds: Double = 10

    static func basePoints(_ decision: Decision, bytes: Int64?) -> Int {
        switch decision {
        case .keep: return 5
        case .favourite: return 15
        case .bin:
            let fullMB = Int((bytes ?? 0) / Int64(Format.bytesPerMB))
            return min(60, 10 + fullMB)
        }
    }

    static func multiplier(combo: Int) -> Int {
        if combo >= 10 { return 3 }
        if combo >= 5 { return 2 }
        return 1
    }

    /// The single largest file with a known size.
    static func boss(in items: [GalleryItem]) -> String? {
        var best: GalleryItem?
        for item in items {
            guard let bytes = item.bytes, bytes > 0 else { continue }
            if bytes > (best?.bytes ?? 0) { best = item }
        }
        return best?.id
    }

    /// Takes one from each list in turn, skipping lists that have run out.
    static func interleave<T>(_ lists: [[T]], limit: Int) -> [T] {
        var result: [T] = []
        let longest = lists.map(\.count).max() ?? 0
        for index in 0..<longest {
            for list in lists where index < list.count {
                if result.count == limit { return result }
                result.append(list[index])
            }
        }
        return result
    }

    static func swipe(width: Double, height: Double, predictedWidth: Double) -> Decision? {
        if height < -90 && abs(width) < 60 { return .favourite }
        if abs(width) > 110 { return width < 0 ? .bin : .keep }
        if abs(predictedWidth) > 220 { return predictedWidth < 0 ? .bin : .keep }
        return nil
    }

    // MARK: Streak

    /// A whole number per calendar day in the given time zone.
    static func dayNumber(_ date: Date, timeZone: TimeZone = .current) -> Int {
        var local = Calendar(identifier: .gregorian)
        local.timeZone = timeZone
        var utc = Calendar(identifier: .gregorian)
        utc.timeZone = TimeZone(secondsFromGMT: 0) ?? timeZone
        let parts = local.dateComponents([.year, .month, .day], from: date)
        let midnight = utc.date(from: parts) ?? date
        return Int((midnight.timeIntervalSince1970 / 86_400).rounded(.down))
    }

    /// Midday of a day number, for showing weekday and date labels.
    static func date(ofDay day: Int) -> Date {
        Date(timeIntervalSince1970: Double(day) * 86_400 + 43_200)
    }

    struct Streak: Equatable {
        var current = 0
        var longest = 0
        var playedToday = false
        /// The most recent missed day that the grace freeze covered.
        var frozenDay: Int?
        var freezeReady = true
    }

    /// One missed day in any rolling 7 days is covered automatically.
    static func streak(playedDays: [Int], today: Int) -> Streak {
        let days = Set(playedDays).sorted()
        var result = Streak()
        guard let last = days.last else { return result }

        func canFreeze(_ day: Int) -> Bool {
            guard let frozen = result.frozenDay else { return true }
            return day - frozen >= 7
        }

        var previous: Int?
        for day in days {
            if let previous, day - previous == 1 {
                result.current += 1
            } else if let previous, day - previous == 2, canFreeze(previous + 1) {
                result.frozenDay = previous + 1
                result.current += 1
            } else {
                result.current = 1
            }
            result.longest = max(result.longest, result.current)
            previous = day
        }

        result.playedToday = last == today
        let gap = today - last
        if gap == 2, canFreeze(last + 1) {
            result.frozenDay = last + 1
        } else if gap >= 2 {
            result.current = 0
        }
        result.freezeReady = canFreeze(today)
        return result
    }
}

/// Score, combo and time bonus for one round.
struct RoundEngine {
    struct Entry {
        let token = UUID()
        let itemID: String
        let decision: Decision
        let points: Int
        let bytes: Int64?
    }

    struct Outcome {
        let entry: Entry
        let bonusSeconds: Double
        let multiplierRose: Bool
    }

    private(set) var score = 0
    private(set) var combo = 0
    private(set) var bestCombo = 0
    private(set) var bonusSeconds: Double = 0
    private(set) var log: [Entry] = []
    private var lastDecisionAt: Double?

    var multiplier: Int { GameEngine.multiplier(combo: combo) }

    var bytesMarked: Int64 {
        log.reduce(0) { $1.decision == .bin ? $0 + ($1.bytes ?? 0) : $0 }
    }

    var unknownSizes: Int {
        log.filter { $0.decision == .bin && $0.bytes == nil }.count
    }

    func count(_ decision: Decision) -> Int {
        log.filter { $0.decision == decision }.count
    }

    /// `time` is seconds of play so far, so pausing never breaks a combo.
    mutating func decide(_ decision: Decision, itemID: String, bytes: Int64?, isBoss: Bool, at time: Double) -> Outcome {
        let oldMultiplier = multiplier
        if let last = lastDecisionAt, time - last <= GameEngine.comboWindow {
            combo += 1
        } else {
            combo = 0
        }
        lastDecisionAt = time
        bestCombo = max(bestCombo, combo)

        var bonus: Double = 0
        if combo > 0, combo % 5 == 0, bonusSeconds < GameEngine.maxBonusSeconds {
            bonus = 2
            bonusSeconds += bonus
        }

        let points = GameEngine.basePoints(decision, bytes: bytes) * (isBoss ? 2 : 1) * multiplier
        let entry = Entry(itemID: itemID, decision: decision, points: points, bytes: bytes)
        log.append(entry)
        score += points
        return Outcome(entry: entry, bonusSeconds: bonus, multiplierRose: multiplier > oldMultiplier)
    }

    mutating func undo() -> Entry? {
        guard let entry = log.popLast() else { return nil }
        score -= entry.points
        combo = 0
        lastDecisionAt = nil
        return entry
    }

    /// Takes back one decision that could not be applied. Returns nil if it was already undone.
    mutating func revoke(token: UUID) -> Entry? {
        guard let index = log.firstIndex(where: { $0.token == token }) else { return nil }
        let entry = log.remove(at: index)
        score -= entry.points
        return entry
    }

    /// A skipped card is not a decision and does not break the combo.
    mutating func skip(at time: Double) {
        if lastDecisionAt != nil { lastDecisionAt = time }
    }
}
