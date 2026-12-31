import Observation
import SwiftUI

/// Owns the services, builds view models and decides which screen shows.
@MainActor
@Observable
final class AppContainer {
    enum Screen {
        case welcome
        case tutorial
        case home
        case round(RoundViewModel)
        case score(ScoreSummary, binned: [GalleryItem])
    }

    enum Page: Hashable {
        case stats
        case settings
        case review
        case sampleReview([GalleryItem])
    }

    let store: StatsStore
    let photos: PhotoLibraryServicing
    let haptics: HapticsService
    let sound: SoundService
    let reminders: ReminderService
    let home: HomeViewModel

    private(set) var screen: Screen
    var path: [Page] = []
    @ObservationIgnored private var lastDeck: DeckKind = .everything

    init() {
        let store = StatsStore()
        let photos = PhotoLibraryService()
        self.store = store
        self.photos = photos
        haptics = HapticsService(store: store)
        sound = SoundService(store: store)
        reminders = ReminderService()
        home = HomeViewModel(photos: photos, store: store)
        screen = store.data.onboardingDone ? .home : .welcome
    }

    var onboardingDone: Bool { store.data.onboardingDone }

    // MARK: Navigation

    private func show(_ next: Screen, path nextPath: [Page] = []) {
        withAnimation(.easeInOut(duration: 0.35)) {
            path = nextPath
            screen = next
        }
    }

    func showTutorial() { show(.tutorial) }
    func goHome() { show(.home) }
    func open(_ page: Page) { path.append(page) }

    func startRound(_ deck: DeckKind) {
        if deck != .sample {
            guard photos.permission.canRead else {
                goHome()
                return
            }
            store.completeOnboarding()
        }
        lastDeck = deck
        let round = RoundViewModel(
            deck: deck,
            limit: store.settings.cardsPerRound,
            photos: photos,
            store: store,
            haptics: haptics,
            sound: sound
        )
        round.onFinish = { [weak self] result, binned in
            self?.finish(result, binned: binned)
        }
        show(.round(round))
    }

    func playAgain() {
        startRound(lastDeck)
    }

    private func finish(_ result: RoundResult, binned: [GalleryItem]) {
        store.completeOnboarding()
        let summary: ScoreSummary
        if result.deck == .sample {
            summary = ScoreSummary(
                result: result,
                isNewBest: false,
                bestScore: store.data.lifetime.bestScore,
                streakDay: nil,
                binCount: binned.count
            )
        } else {
            summary = store.finishRound(result)
        }
        if summary.isNewBest {
            haptics.success()
            sound.play(.success)
        }
        show(.score(summary, binned: binned))
    }

    func reviewBin(after summary: ScoreSummary, binned: [GalleryItem]) {
        show(.home, path: [summary.result.deck == .sample ? .sampleReview(binned) : .review])
    }

    // MARK: Permission

    /// Called once the primer has closed after a choice.
    func primerAnswered(deck: DeckKind = .everything) {
        store.completeOnboarding()
        if photos.permission.canRead {
            startRound(deck)
        } else {
            goHome()
        }
    }

    // MARK: View models

    func makeReview(sample: [GalleryItem]?) -> ReviewViewModel {
        ReviewViewModel(sample: sample, photos: photos, store: store, haptics: haptics, sound: sound)
    }

    func makeStats() -> StatsViewModel {
        StatsViewModel(store: store)
    }

    func makeSettings() -> SettingsViewModel {
        SettingsViewModel(store: store, photos: photos, reminders: reminders)
    }
}
