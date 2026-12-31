import AVFoundation
import Photos
import PhotosUI
import UIKit

enum CardImage {
    case image(UIImage, isFinal: Bool)
    case downloading
    case failed
}

protocol PhotoLibraryServicing: AnyObject {
    var permission: PermissionState { get }
    func requestPermission() async -> PermissionState
    func counts() async -> LibraryCounts
    func deck(_ kind: DeckKind, excluding: Set<String>, limit: Int) async -> [GalleryItem]
    func items(ids: [String], sizes: [String: Int64]) async -> [GalleryItem]
    func images(for id: String, pixelSize: CGSize) -> AsyncStream<CardImage>
    func playerItem(for id: String) async -> AVPlayerItem?
    func setFavourite(_ value: Bool, id: String) async -> Bool
    func delete(ids: [String]) async -> DeleteOutcome
    @MainActor func presentLimitedPicker(onDone: @escaping () -> Void)
}

/// The only place that talks to PhotoKit. Its async work runs off the main thread.
final class PhotoLibraryService: PhotoLibraryServicing, @unchecked Sendable {
    private let manager = PHCachingImageManager()
    private let lock = NSLock()
    private var assets: [String: PHAsset] = [:]

    private static let videoPool = 200
    private static let biggestPool = 300

    // MARK: Permission

    var permission: PermissionState {
        Self.state(PHPhotoLibrary.authorizationStatus(for: .readWrite))
    }

    func requestPermission() async -> PermissionState {
        let status = await PHPhotoLibrary.requestAuthorization(for: .readWrite)
        return Self.state(status)
    }

    private static func state(_ status: PHAuthorizationStatus) -> PermissionState {
        switch status {
        case .authorized: return .full
        case .limited: return .limited
        case .notDetermined: return .notDetermined
        case .denied, .restricted: return .none
        @unknown default: return .none
        }
    }

    // MARK: Counts and decks

    func counts() async -> LibraryCounts {
        let screenshots = baseOptions()
        screenshots.predicate = NSPredicate(
            format: "(mediaSubtypes & %d) != 0",
            PHAssetMediaSubtype.photoScreenshot.rawValue
        )
        return LibraryCounts(
            photos: PHAsset.fetchAssets(with: .image, options: baseOptions()).count,
            videos: PHAsset.fetchAssets(with: .video, options: baseOptions()).count,
            screenshots: PHAsset.fetchAssets(with: .image, options: screenshots).count
        )
    }

    func deck(_ kind: DeckKind, excluding: Set<String>, limit: Int) async -> [GalleryItem] {
        let isScreenshot: (PHAsset) -> Bool = { $0.mediaSubtypes.contains(.photoScreenshot) }
        let anything: (PHAsset) -> Bool = { _ in true }

        switch kind {
        case .sample:
            return []
        case .everything:
            let photos = collect(.image, oldestFirst: true, excluding: excluding, limit: limit) { !isScreenshot($0) }
            let screenshots = collect(.image, oldestFirst: true, excluding: excluding, limit: limit, where: isScreenshot)
            let videos = collect(.video, oldestFirst: true, excluding: excluding, limit: limit, where: anything)
            return makeItems(GameEngine.interleave([photos, screenshots, videos], limit: limit))
        case .screenshots:
            return makeItems(collect(.image, oldestFirst: true, excluding: excluding, limit: limit, where: isScreenshot))
        case .oldest:
            return makeItems(collect(nil, oldestFirst: true, excluding: excluding, limit: limit, where: anything))
        case .videos:
            let pool = collect(.video, oldestFirst: false, excluding: excluding, limit: Self.videoPool, where: anything)
            return Array(largestFirst(makeItems(pool)).prefix(limit))
        case .biggest:
            let pool = collect(nil, oldestFirst: false, excluding: excluding, limit: Self.biggestPool, where: anything)
            return Array(largestFirst(makeItems(pool)).prefix(limit))
        }
    }

    func items(ids: [String], sizes: [String: Int64]) async -> [GalleryItem] {
        let fetched = PHAsset.fetchAssets(withLocalIdentifiers: ids, options: nil)
        var found: [PHAsset] = []
        fetched.enumerateObjects { asset, _, _ in found.append(asset) }
        remember(found)
        return found.map { Self.item($0, bytes: sizes[$0.localIdentifier]) }
    }

    /// Synced and shared items cannot be deleted by apps, so only the user library is used.
    private func baseOptions() -> PHFetchOptions {
        let options = PHFetchOptions()
        options.includeAssetSourceTypes = [.typeUserLibrary]
        return options
    }

    private func collect(
        _ type: PHAssetMediaType?,
        oldestFirst: Bool,
        excluding: Set<String>,
        limit: Int,
        where matches: (PHAsset) -> Bool
    ) -> [PHAsset] {
        let options = baseOptions()
        options.sortDescriptors = [NSSortDescriptor(key: "creationDate", ascending: oldestFirst)]
        if let type {
            options.predicate = NSPredicate(format: "isFavorite == NO AND mediaType == %d", type.rawValue)
        } else {
            options.predicate = NSPredicate(
                format: "isFavorite == NO AND (mediaType == %d OR mediaType == %d)",
                PHAssetMediaType.image.rawValue,
                PHAssetMediaType.video.rawValue
            )
        }
        let fetched = PHAsset.fetchAssets(with: options)
        var result: [PHAsset] = []
        for index in 0..<fetched.count {
            if result.count >= limit { break }
            let asset = fetched.object(at: index)
            if !excluding.contains(asset.localIdentifier), matches(asset) {
                result.append(asset)
            }
        }
        return result
    }

    private func makeItems(_ list: [PHAsset]) -> [GalleryItem] {
        remember(list)
        return list.map { Self.item($0, bytes: Self.fileSize($0)) }
    }

    private func largestFirst(_ items: [GalleryItem]) -> [GalleryItem] {
        items.sorted { ($0.bytes ?? -1) > ($1.bytes ?? -1) }
    }

    private static func item(_ asset: PHAsset, bytes: Int64?) -> GalleryItem {
        let kind: MediaKind
        if asset.mediaType == .video {
            kind = .video
        } else if asset.mediaSubtypes.contains(.photoScreenshot) {
            kind = .screenshot
        } else if asset.mediaSubtypes.contains(.photoLive) {
            kind = .livePhoto
        } else {
            kind = .photo
        }
        return GalleryItem(
            id: asset.localIdentifier,
            kind: kind,
            date: asset.creationDate,
            duration: asset.duration,
            bytes: bytes
        )
    }

    /// Adds up every resource, because deleting an item removes all of them.
    private static func fileSize(_ asset: PHAsset) -> Int64? {
        var total: Int64 = 0
        for resource in PHAssetResource.assetResources(for: asset) {
            if let size = resource.value(forKey: "fileSize") as? NSNumber {
                total += size.int64Value
            }
        }
        return total > 0 ? total : nil
    }

    // MARK: Asset lookup

    private func remember(_ list: [PHAsset]) {
        lock.withLock {
            for asset in list { assets[asset.localIdentifier] = asset }
        }
    }

    private func asset(_ id: String) -> PHAsset? {
        if let known = lock.withLock({ assets[id] }) { return known }
        guard let fetched = PHAsset.fetchAssets(withLocalIdentifiers: [id], options: nil).firstObject else { return nil }
        remember([fetched])
        return fetched
    }

    // MARK: Images and video

    func images(for id: String, pixelSize: CGSize) -> AsyncStream<CardImage> {
        let manager = self.manager
        let asset = self.asset(id)
        return AsyncStream<CardImage> { continuation in
            guard let asset else {
                continuation.yield(.failed)
                continuation.finish()
                return
            }
            let options = PHImageRequestOptions()
            options.deliveryMode = .opportunistic
            options.resizeMode = .fast
            options.isNetworkAccessAllowed = true
            options.progressHandler = { progress, _, _, _ in
                if progress < 1 { continuation.yield(.downloading) }
            }
            let request = manager.requestImage(
                for: asset,
                targetSize: pixelSize,
                contentMode: .aspectFill,
                options: options
            ) { image, info in
                let isDegraded = (info?[PHImageResultIsDegradedKey] as? Bool) ?? false
                if let image {
                    continuation.yield(.image(image, isFinal: !isDegraded))
                } else if !isDegraded {
                    continuation.yield(.failed)
                }
                if !isDegraded { continuation.finish() }
            }
            continuation.onTermination = { _ in
                manager.cancelImageRequest(request)
            }
        }
    }

    func playerItem(for id: String) async -> AVPlayerItem? {
        guard let asset = self.asset(id) else { return nil }
        let manager = self.manager
        let stream = AsyncStream<AVPlayerItem?> { continuation in
            let options = PHVideoRequestOptions()
            options.deliveryMode = .automatic
            options.isNetworkAccessAllowed = true
            let request = manager.requestPlayerItem(forVideo: asset, options: options) { item, _ in
                continuation.yield(item)
                continuation.finish()
            }
            continuation.onTermination = { _ in
                manager.cancelImageRequest(request)
            }
        }
        for await item in stream { return item }
        return nil
    }

    // MARK: Changes

    func setFavourite(_ value: Bool, id: String) async -> Bool {
        guard let asset = self.asset(id) else { return false }
        do {
            try await PHPhotoLibrary.shared().performChanges {
                PHAssetChangeRequest(for: asset).isFavorite = value
            }
            return true
        } catch {
            return false
        }
    }

    func delete(ids: [String]) async -> DeleteOutcome {
        let fetched = PHAsset.fetchAssets(withLocalIdentifiers: ids, options: nil)
        guard fetched.count > 0 else { return .failed }
        do {
            try await PHPhotoLibrary.shared().performChanges {
                PHAssetChangeRequest.deleteAssets(fetched)
            }
            return .deleted
        } catch let error as PHPhotosError {
            return error.code == .userCancelled ? .cancelled : .failed
        } catch {
            return .failed
        }
    }

    @MainActor
    func presentLimitedPicker(onDone: @escaping () -> Void) {
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        guard var top = scenes.compactMap({ $0.keyWindow }).first?.rootViewController else { return }
        while let presented = top.presentedViewController { top = presented }
        PHPhotoLibrary.shared().presentLimitedLibraryPicker(from: top) { _ in
            DispatchQueue.main.async { onDone() }
        }
    }
}
