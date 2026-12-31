import AVFoundation
import Observation
import UIKit

@MainActor
@Observable
final class RoundViewModel {
    enum Phase {
        case loading, ready, playing, paused, finished, empty
    }

    /// A card on its way off screen. A nil decision means it was skipped.
    struct Flight {
        let token = UUID()
        let item: GalleryItem
        let decision: Decision?
        /// Vertical drag at release, so the card keeps its line of travel.
        let drift: CGFloat
    }

    struct StackEntry: Identifiable {
        let item: GalleryItem
        let depth: Int
        let flight: Flight?
        var id: String { item.id }
    }

    struct CardArt {
        var image: UIImage?
        var isDownloading = false
        var failed = false
    }

    let deck: DeckKind
    private(set) var phase: Phase = .loading
    private(set) var cards: [GalleryItem] = []
    private(set) var flights: [Flight] = []
    private(set) var total = 0
    private(set) var bossID: String?
    private(set) var engine = RoundEngine()
    private(set) var art: [String: CardArt] = [:]
    private(set) var players: [String: AVQueuePlayer] = [:]
    private(set) var bonusVisible = false
    private(set) var note: String?
    /// Tells the stack which side an undone card comes back from.
    private(set) var returningFrom: Decision?

    @ObservationIgnored var onFinish: ((RoundResult, [GalleryItem]) -> Void)?

    @ObservationIgnored private let limit: Int
    @ObservationIgnored private let photos: PhotoLibraryServicing
    @ObservationIgnored private let store: StatsStore
    @ObservationIgnored private let haptics: HapticsService
    @ObservationIgnored private let sound: SoundService

    @ObservationIgnored private var hasStarted = false
    @ObservationIgnored private var isAppActive = true
    @ObservationIgnored private var dealt: [GalleryItem] = []
    @ObservationIgnored private var spares: [GalleryItem] = []
    @ObservationIgnored private var reserve: [GalleryItem] = []
    @ObservationIgnored private var itemsByID: [String: GalleryItem] = [:]
    @ObservationIgnored private var bossAnnounced = false

    private var playedBefore: Double = 0
    private var startedAt: Double?
    @ObservationIgnored private var lastTick = 0

    @ObservationIgnored private var ticker: Task<Void, Never>?
    @ObservationIgnored private var bonusTask: Task<Void, Never>?
    @ObservationIgnored private var noteTask: Task<Void, Never>?
    @ObservationIgnored private var artTasks: [String: Task<Void, Never>] = [:]
    @ObservationIgnored private var playerTasks: [String: Task<Void, Never>] = [:]
    @ObservationIgnored private var loopers: [String: AVPlayerLooper] = [:]
    @ObservationIgnored private var favouriteTasks: [String: Task<Void, Never>] = [:]

    private static let spareCount = 10
    private static let cardPixels = CGSize(width: 1080, height: 1440)

    init(deck: DeckKind, limit: Int, photos: PhotoLibraryServicing, store: StatsStore, haptics: HapticsService, sound: SoundService) {
        self.deck = deck
        self.limit = limit
        self.photos = photos
        self.store = store
        self.haptics = haptics
        self.sound = sound
    }

    // MARK: Reading

    var isSample: Bool { deck == .sample }
    var top: GalleryItem? { cards.first }
    /// The first swipe or tap may arrive during the short beat before the clock starts.
    var acceptsInput: Bool { phase == .playing || phase == .ready }
    var canUndo: Bool { phase == .playing && !engine.log.isEmpty }
    var decidedCount: Int { engine.log.count }
    var spaceFreed: Int64 { store.data.lifetime.bytesFreed }

    var canSkip: Bool {
        guard let top, let state = art[top.id] else { return false }
        return state.isDownloading || state.failed
    }

    var stack: [StackEntry] {
        var entries: [StackEntry] = flights.map { StackEntry(item: $0.item, depth: 0, flight: $0) }
        for (depth, item) in cards.prefix(3).enumerated() {
            entries.append(StackEntry(item: item, depth: depth, flight: nil))
        }
        return entries
    }

    private var now: Double { ProcessInfo.processInfo.systemUptime }

    var elapsed: Double {
        guard let startedAt else { return playedBefore }
        return playedBefore + max(0, now - startedAt)
    }

    var remaining: Double {
        max(0, GameEngine.roundSeconds + engine.bonusSeconds - elapsed)
    }

    // MARK: Starting

    func load() async {
        guard !hasStarted else { return }
        hasStarted = true
        let items: [GalleryItem]
        if isSample {
            items = SampleDeck.cards(limit: limit)
        } else {
            items = await photos.deck(deck, excluding: store.decidedIDs, limit: limit + Self.spareCount)
        }
        guard !items.isEmpty else {
            phase = .empty
            return
        }
        dealt = Array(items.prefix(limit))
        spares = Array(items.dropFirst(limit))
        for item in items { itemsByID[item.id] = item }
        deal()
    }

    private func deal() {
        ticker?.cancel()
        engine = RoundEngine()
        flights = []
        cards = dealt
        reserve = spares
        total = dealt.count
        bossID = GameEngine.boss(in: dealt)
        bossAnnounced = false
        returningFrom = nil
        playedBefore = 0
        startedAt = nil
        lastTick = 0
        phase = .ready
        refreshCards()
        ticker = Task { [weak self] in
            // A short beat, then wait up to two seconds for the first picture.
            try? await Task.sleep(nanoseconds: 700_000_000)
            for _ in 0..<20 {
                guard let self, !Task.isCancelled else { return }
                if self.isTopVisible { break }
                try? await Task.sleep(nanoseconds: 100_000_000)
            }
            guard let self, !Task.isCancelled, self.phase == .ready else { return }
            if self.isAppActive { self.startClock() } else { self.phase = .paused }
        }
    }

    private var isTopVisible: Bool {
        guard let top, !isSample else { return true }
        return art[top.id]?.image != nil
    }

    private func startClock() {
        startedAt = now
        phase = .playing
        refreshPlayers()
        announceBoss()
        ticker?.cancel()
        ticker = Task { [weak self] in
            while !Task.isCancelled {
                guard let self, self.phase == .playing else { return }
                let left = self.remaining
                if left <= 0 {
                    self.finish(.timeUp)
                    return
                }
                let second = Int(left.rounded(.up))
                if second <= 3, second != self.lastTick {
                    self.lastTick = second
                    self.sound.play(.tick)
                }
                try? await Task.sleep(nanoseconds: 50_000_000)
            }
        }
    }

    // MARK: Pausing

    func pause() {
        guard phase == .playing || phase == .ready else { return }
        ticker?.cancel()
        playedBefore = elapsed
        startedAt = nil
        phase = .paused
        refreshPlayers()
    }

    func resume() {
        guard phase == .paused else { return }
        startClock()
    }

    func setAppActive(_ active: Bool) {
        isAppActive = active
        if !active { pause() }
    }

    /// Takes back this round's decisions and deals the same cards again.
    func restart() {
        guard phase == .paused else { return }
        if !isSample {
            store.forget(engine.log.map { $0.itemID })
            for entry in engine.log where entry.decision == .favourite {
                if let item = itemsByID[entry.itemID] { applyFavourite(false, item: item, token: nil) }
            }
        }
        deal()
    }

    func endRound() {
        guard phase == .paused else { return }
        finish(.endedEarly)
    }

    // MARK: Playing

    func beginIfReady() {
        if phase == .ready { startClock() }
    }

    func decide(_ decision: Decision, drift: CGFloat = 0) {
        beginIfReady()
        guard phase == .playing, let item = cards.first else { return }
        let outcome = engine.decide(
            decision,
            itemID: item.id,
            bytes: item.bytes,
            isBoss: item.id == bossID,
            at: elapsed
        )
        cards.removeFirst()
        launch(Flight(item: item, decision: decision, drift: drift))
        haptics.commit()
        sound.play(.flick)
        if outcome.bonusSeconds > 0 { showBonus() }
        if !isSample {
            store.record(decision, id: item.id, bytes: item.bytes)
            if decision == .favourite { applyFavourite(true, item: item, token: outcome.entry.token) }
        }
        afterTopChanged()
    }

    func skip() {
        beginIfReady()
        guard phase == .playing, canSkip, let item = cards.first else { return }
        engine.skip(at: elapsed)
        cards.removeFirst()
        launch(Flight(item: item, decision: nil, drift: 0))
        if reserve.isEmpty {
            total -= 1
        } else {
            cards.append(reserve.removeFirst())
        }
        let bossDecided = engine.log.contains { $0.itemID == bossID }
        if !bossDecided {
            let newBoss = GameEngine.boss(in: cards)
            if newBoss != bossID { bossAnnounced = false }
            bossID = newBoss
        }
        afterTopChanged()
    }

    func undo() {
        guard canUndo, let entry = engine.undo(), let item = itemsByID[entry.itemID] else { return }
        flights.removeAll { $0.item.id == item.id }
        returningFrom = entry.decision
        cards.insert(item, at: 0)
        if !isSample {
            store.forget([item.id])
            if entry.decision == .favourite { applyFavourite(false, item: item, token: nil) }
        }
        haptics.threshold()
        refreshCards()
    }

    func crossedThreshold() {
        haptics.threshold()
    }

    private func afterTopChanged() {
        returningFrom = nil
        refreshCards()
        if cards.isEmpty {
            finish(.cardsDone)
        } else {
            announceBoss()
        }
    }

    private func announceBoss() {
        guard !bossAnnounced, let bossID, cards.first?.id == bossID else { return }
        bossAnnounced = true
        haptics.boss()
    }

    private func launch(_ flight: Flight) {
        flights.append(flight)
        Task { [weak self] in
            try? await Task.sleep(nanoseconds: 320_000_000)
            guard let self else { return }
            self.flights.removeAll { $0.token == flight.token }
            self.refreshCards()
        }
    }

    private func showBonus() {
        bonusVisible = true
        bonusTask?.cancel()
        bonusTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 1_000_000_000)
            guard !Task.isCancelled else { return }
            self?.bonusVisible = false
        }
    }

    private func show(note text: String) {
        note = text
        noteTask?.cancel()
        noteTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 3_000_000_000)
            guard !Task.isCancelled else { return }
            self?.note = nil
        }
    }

    // MARK: Favourites

    /// Changes for one item run in order, so a quick undo always lands last.
    private func applyFavourite(_ value: Bool, item: GalleryItem, token: UUID?) {
        let previous = favouriteTasks[item.id]
        let photos = self.photos
        favouriteTasks[item.id] = Task {
            await previous?.value
            let worked = await photos.setFavourite(value, id: item.id)
            if !worked { self.favouriteFailed(value, item: item, token: token) }
        }
    }

    private func favouriteFailed(_ value: Bool, item: GalleryItem, token: UUID?) {
        guard value else {
            show(note: "That one is still a favourite. You can change it in Photos.")
            return
        }
        guard let token, engine.revoke(token: token) != nil else { return }
        store.forget([item.id])
        if phase == .playing || phase == .paused {
            flights.removeAll { $0.item.id == item.id }
            cards.append(item)
            refreshCards()
        }
        show(note: "Could not favourite that one. Your photo is unchanged.")
    }

    // MARK: Finishing

    private func finish(_ end: RoundEnd) {
        guard phase == .playing || phase == .paused else { return }
        ticker?.cancel()
        playedBefore = elapsed
        startedAt = nil
        phase = .finished
        refreshPlayers()
        Task {
            // Lets the last card leave, or a held card spring back, before the score.
            try? await Task.sleep(nanoseconds: 500_000_000)
            for task in favouriteTasks.values { await task.value }
            let result = RoundResult(
                deck: deck,
                score: engine.score,
                bestCombo: engine.bestCombo,
                secondsUsed: Int(min(playedBefore, GameEngine.roundSeconds + engine.bonusSeconds).rounded()),
                kept: engine.count(.keep),
                binned: engine.count(.bin),
                favourited: engine.count(.favourite),
                bytesMarked: engine.bytesMarked,
                unknownSizes: engine.unknownSizes,
                end: end
            )
            let binned = engine.log.filter { $0.decision == .bin }.compactMap { itemsByID[$0.itemID] }
            release()
            onFinish?(result, binned)
        }
    }

    private func release() {
        for task in artTasks.values { task.cancel() }
        for task in playerTasks.values { task.cancel() }
        for player in players.values { player.pause() }
        artTasks = [:]
        playerTasks = [:]
        loopers = [:]
    }

    // MARK: Pictures and video

    private func refreshCards() {
        guard !isSample, phase != .finished else { return }
        let wanted: [String] = cards.prefix(4).map { $0.id }
        var keep = Set(wanted)
        for flight in flights { keep.insert(flight.item.id) }
        if let last = engine.log.last { keep.insert(last.itemID) }

        for (id, task) in artTasks where !keep.contains(id) {
            task.cancel()
            artTasks[id] = nil
            art[id] = nil
        }
        for id in wanted where artTasks[id] == nil {
            let updates = photos.images(for: id, pixelSize: Self.cardPixels)
            artTasks[id] = Task { [weak self] in
                for await update in updates {
                    guard let self, !Task.isCancelled else { return }
                    self.apply(update, to: id)
                }
            }
        }
        refreshPlayers()
    }

    private func apply(_ update: CardImage, to id: String) {
        var state = art[id] ?? CardArt()
        switch update {
        case .image(let image, let isFinal):
            state.image = image
            if isFinal { state.isDownloading = false }
        case .downloading:
            if state.isDownloading { return }
            state.isDownloading = true
        case .failed:
            state.isDownloading = false
            state.failed = true
        }
        art[id] = state
    }

    /// Only the top card plays. A player is dropped once its card has left the screen.
    private func refreshPlayers() {
        guard !isSample else { return }
        let topID = cards.first?.id
        let flying = Set(flights.map { $0.item.id })

        for (id, player) in players {
            if id == topID {
                if phase == .playing { player.play() } else { player.pause() }
            } else {
                player.pause()
                if !flying.contains(id) {
                    players[id] = nil
                    loopers[id] = nil
                }
            }
        }
        for (id, task) in playerTasks where id != topID {
            task.cancel()
            playerTasks[id] = nil
        }

        guard let item = cards.first, item.kind == .video, phase != .finished,
              players[item.id] == nil, playerTasks[item.id] == nil else { return }
        let id = item.id
        let photos = self.photos
        playerTasks[id] = Task { [weak self] in
            let template = await photos.playerItem(for: id)
            guard let self, !Task.isCancelled else { return }
            self.playerTasks[id] = nil
            guard let template, self.cards.first?.id == id else { return }
            let player = AVQueuePlayer()
            player.isMuted = true
            self.loopers[id] = AVPlayerLooper(player: player, templateItem: template)
            self.players[id] = player
            if self.phase == .playing { player.play() }
        }
    }
}
