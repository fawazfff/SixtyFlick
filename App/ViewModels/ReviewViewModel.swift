import Foundation
import Observation

@MainActor
@Observable
final class ReviewViewModel {
    enum Phase: Equatable {
        case loading, ready, deleting, empty
        case done(count: Int, bytes: Int64)
    }

    let isSample: Bool
    private(set) var phase: Phase = .loading
    private(set) var items: [GalleryItem] = []
    private(set) var rescued: Set<String> = []
    private(set) var note: String?

    @ObservationIgnored private let photos: PhotoLibraryServicing
    @ObservationIgnored private let store: StatsStore
    @ObservationIgnored private let haptics: HapticsService
    @ObservationIgnored private let sound: SoundService

    init(sample: [GalleryItem]?, photos: PhotoLibraryServicing, store: StatsStore, haptics: HapticsService, sound: SoundService) {
        self.photos = photos
        self.store = store
        self.haptics = haptics
        self.sound = sound
        isSample = sample != nil
        if let sample {
            items = sample
            phase = sample.isEmpty ? .empty : .ready
        }
    }

    var toDelete: [GalleryItem] { items.filter { !rescued.contains($0.id) } }
    var deleteBytes: Int64 { toDelete.reduce(0) { $0 + ($1.bytes ?? 0) } }
    var unknownSizes: Int { toDelete.filter { $0.bytes == nil }.count }

    func load() async {
        guard phase == .loading else { return }
        items = await store.reconcileBin(with: photos)
        phase = items.isEmpty ? .empty : .ready
    }

    func toggle(_ item: GalleryItem) {
        guard phase == .ready else { return }
        note = nil
        let rescue = !rescued.contains(item.id)
        if rescue { rescued.insert(item.id) } else { rescued.remove(item.id) }
        if !isSample { store.setRescued(rescue, ids: [item.id]) }
        haptics.threshold()
    }

    func rescueAll() {
        guard phase == .ready else { return }
        note = nil
        let ids = items.map { $0.id }
        rescued = Set(ids)
        if !isSample { store.setRescued(true, ids: ids) }
        haptics.threshold()
    }

    func deleteItems() async {
        guard phase == .ready, !isSample, !toDelete.isEmpty else { return }
        phase = .deleting
        note = nil
        let ids = toDelete.map { $0.id }
        let bytes = deleteBytes
        store.beginDelete(ids)
        switch await photos.delete(ids: ids) {
        case .deleted:
            store.commitDelete(ids)
            haptics.success()
            sound.play(.success)
            phase = .done(count: ids.count, bytes: bytes)
        case .cancelled:
            store.abandonDelete()
            note = "Nothing was deleted. Your bin is just as you left it."
            phase = .ready
        case .failed:
            store.abandonDelete()
            note = "The delete did not go through. Your photos are unchanged. Try again."
            phase = .ready
        }
    }

    func thumbnail(for item: GalleryItem) -> AsyncStream<CardImage> {
        photos.images(for: item.id, pixelSize: CGSize(width: 400, height: 400))
    }
}
