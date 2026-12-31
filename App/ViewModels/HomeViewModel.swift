import Foundation
import Observation

@MainActor
@Observable
final class HomeViewModel {
    var selectedDeck: DeckKind = .everything
    private(set) var permission: PermissionState
    private(set) var counts: LibraryCounts?
    private(set) var binCount = 0
    private(set) var binBytes: Int64 = 0

    @ObservationIgnored private let photos: PhotoLibraryServicing
    private let store: StatsStore

    init(photos: PhotoLibraryServicing, store: StatsStore) {
        self.photos = photos
        self.store = store
        self.permission = photos.permission
    }

    var cardsPerRound: Int { store.settings.cardsPerRound }
    var lifetime: LifetimeStats { store.data.lifetime }
    var streak: GameEngine.Streak { store.streak() }

    func refresh() async {
        permission = photos.permission
        guard permission.canRead else {
            counts = nil
            binCount = 0
            binBytes = 0
            return
        }
        counts = await photos.counts()
        let waiting = await store.reconcileBin(with: photos)
        binCount = waiting.count
        binBytes = waiting.reduce(0) { $0 + ($1.bytes ?? 0) }
    }

    func chooseMorePhotos() {
        photos.presentLimitedPicker { [weak self] in
            Task { await self?.refresh() }
        }
    }
}
