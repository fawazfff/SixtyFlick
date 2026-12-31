import Foundation
import Observation

struct StoreData: Codable {
    var version = 1
    var onboardingDone = false
    var settings = AppSettings()
    var lifetime = LifetimeStats()
    var decided: [String: DecidedRecord] = [:]
    var recentRounds: [RoundRecord] = []
    /// Days with a completed round. These drive the streak.
    var playedDays: [Int] = []
    var roundsPerDay: [Int: Int] = [:]
    /// Written before asking PhotoKit to delete, so a relaunch mid delete still counts once.
    var deletingIDs: [String] = []
}

/// One JSON file in Application Support.
@MainActor
@Observable
final class StatsStore {
    private(set) var data: StoreData

    @ObservationIgnored private let fileURL: URL
    @ObservationIgnored private let queue = DispatchQueue(label: "SixtyFlick.store", qos: .utility)
    @ObservationIgnored private var pendingSave: Task<Void, Never>?
    @ObservationIgnored private var deleteInFlight = false

    init(fileURL: URL = StatsStore.defaultURL) {
        self.fileURL = fileURL
        self.data = StatsStore.read(fileURL)
    }

    nonisolated private static func read(_ url: URL) -> StoreData {
        guard let raw = try? Data(contentsOf: url) else { return StoreData() }
        if let decoded = try? JSONDecoder().decode(StoreData.self, from: raw) { return decoded }
        // Keep the unreadable file aside instead of overwriting it.
        let backup = url.appendingPathExtension("unreadable")
        try? FileManager.default.removeItem(at: backup)
        try? FileManager.default.moveItem(at: url, to: backup)
        return StoreData()
    }

    nonisolated static var defaultURL: URL {
        let folder = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        return folder.appendingPathComponent("SixtyFlick.json")
    }

    // MARK: Saving

    private func save() {
        pendingSave?.cancel()
        pendingSave = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 250_000_000)
            guard let self, !Task.isCancelled else { return }
            let snapshot = self.data
            let url = self.fileURL
            self.queue.async { StatsStore.write(snapshot, to: url) }
        }
    }

    /// Blocks until the file is on disk. Used around deletes and when leaving the app.
    func saveNow() {
        pendingSave?.cancel()
        let snapshot = data
        let url = fileURL
        queue.sync { StatsStore.write(snapshot, to: url) }
    }

    nonisolated private static func write(_ data: StoreData, to url: URL) {
        try? FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        guard let encoded = try? JSONEncoder().encode(data) else { return }
        try? encoded.write(to: url, options: .atomic)
    }

    // MARK: Settings

    var settings: AppSettings {
        get { data.settings }
        set {
            data.settings = newValue
            save()
        }
    }

    func completeOnboarding() {
        guard !data.onboardingDone else { return }
        data.onboardingDone = true
        save()
    }

    // MARK: Decisions

    var decidedIDs: Set<String> { Set(data.decided.keys) }

    var pendingBin: [String: DecidedRecord] {
        data.decided.filter { $0.value.decision == .bin }
    }

    func record(_ decision: Decision, id: String, bytes: Int64?) {
        data.decided[id] = DecidedRecord(decision: decision, date: Date(), bytes: bytes)
        save()
    }

    func forget(_ ids: [String]) {
        guard !ids.isEmpty else { return }
        for id in ids { data.decided[id] = nil }
        save()
    }

    /// Rescuing turns a binned item into a kept one. It can be put back while Review is open.
    func setRescued(_ rescued: Bool, ids: [String]) {
        for id in ids { data.decided[id]?.decision = rescued ? .keep : .bin }
        save()
    }

    /// Clears history but never an unreviewed bin.
    func resetDecided() {
        data.decided = pendingBin
        saveNow()
    }

    // MARK: Deleting

    func beginDelete(_ ids: [String]) {
        deleteInFlight = true
        data.deletingIDs = ids
        saveNow()
    }

    func abandonDelete() {
        deleteInFlight = false
        data.deletingIDs = []
        saveNow()
    }

    /// Only items still in the bin are counted, so calling this twice is harmless.
    @discardableResult
    func commitDelete(_ ids: [String]) -> (count: Int, bytes: Int64) {
        var count = 0
        var bytes: Int64 = 0
        for id in ids {
            guard let record = data.decided[id], record.decision == .bin else { continue }
            count += 1
            bytes += record.bytes ?? 0
            data.decided[id] = nil
        }
        data.lifetime.itemsDeleted += count
        data.lifetime.bytesFreed += bytes
        deleteInFlight = false
        data.deletingIDs = []
        saveNow()
        return (count, bytes)
    }

    /// Matches the bin with the library and settles a delete that a relaunch interrupted.
    func reconcileBin(with photos: PhotoLibraryServicing) async -> [GalleryItem] {
        let pending = pendingBin
        guard photos.permission.canRead, !pending.isEmpty else { return [] }
        let sizes: [String: Int64] = pending.compactMapValues { $0.bytes }
        let found = await photos.items(ids: Array(pending.keys), sizes: sizes)
        if !deleteInFlight {
            let foundIDs = Set(found.map { $0.id })
            if !data.deletingIDs.isEmpty {
                commitDelete(data.deletingIDs.filter { !foundIDs.contains($0) })
            }
            // With limited access a missing item may only be hidden from us.
            if photos.permission == .full {
                forget(pending.keys.filter { !foundIDs.contains($0) })
            }
        }
        return found.sorted { first, second in
            let firstDate = pending[first.id]?.date ?? .distantPast
            let secondDate = pending[second.id]?.date ?? .distantPast
            return firstDate < secondDate
        }
    }

    // MARK: Rounds and streak

    func streak(on date: Date = Date()) -> GameEngine.Streak {
        GameEngine.streak(playedDays: data.playedDays, today: GameEngine.dayNumber(date))
    }

    /// Stores a gallery round. Rounds with no decisions leave no trace.
    func finishRound(_ result: RoundResult, on date: Date = Date()) -> ScoreSummary {
        let previousBest = data.lifetime.bestScore
        var streakDay: Int?
        if result.decided > 0 {
            data.lifetime.rounds += 1
            data.lifetime.cardsDecided += result.decided
            data.lifetime.favourites += result.favourited
            data.lifetime.bestScore = max(previousBest, result.score)
            data.lifetime.bestCombo = max(data.lifetime.bestCombo, result.bestCombo)
            let record = RoundRecord(id: UUID(), date: date, deck: result.deck, score: result.score, bytesMarked: result.bytesMarked)
            data.recentRounds.insert(record, at: 0)
            data.recentRounds = Array(data.recentRounds.prefix(20))
            let today = GameEngine.dayNumber(date)
            data.roundsPerDay[today, default: 0] += 1
            if result.end != .endedEarly, !data.playedDays.contains(today) {
                data.playedDays.append(today)
                streakDay = streak(on: date).current
            }
            saveNow()
        }
        return ScoreSummary(
            result: result,
            isNewBest: result.score > previousBest,
            bestScore: data.lifetime.bestScore,
            streakDay: streakDay,
            binCount: pendingBin.count
        )
    }

    func resetStats() {
        data.lifetime = LifetimeStats()
        data.recentRounds = []
        data.playedDays = []
        data.roundsPerDay = [:]
        saveNow()
    }
}
