import Foundation

enum DeckKind: String, Codable, CaseIterable, Identifiable {
    case everything, screenshots, videos, biggest, oldest, sample

    var id: String { rawValue }

    static let galleryDecks: [DeckKind] = [.everything, .screenshots, .videos, .biggest, .oldest]

    var title: String {
        switch self {
        case .everything: return "Everything"
        case .screenshots: return "Screenshots"
        case .videos: return "Videos"
        case .biggest: return "Biggest first"
        case .oldest: return "Oldest first"
        case .sample: return "Sample deck"
        }
    }

    func summary(cards: Int) -> String {
        switch self {
        case .everything: return "\(cards) cards mixed from your whole gallery."
        case .screenshots: return "\(cards) screenshots, oldest first."
        case .videos: return "\(cards) recent videos, largest first."
        case .biggest: return "\(cards) recent files, biggest first."
        case .oldest: return "\(cards) cards in strict date order, oldest first."
        case .sample: return "\(cards) made up cards to practise with."
        }
    }
}

enum Decision: String, Codable {
    case bin, keep, favourite

    var title: String {
        switch self {
        case .bin: return "Bin"
        case .keep: return "Keep"
        case .favourite: return "Favourite"
        }
    }

    var stamp: String {
        switch self {
        case .bin: return "DELETE"
        case .keep: return "KEEP"
        case .favourite: return "FAVOURITE"
        }
    }

    var symbol: String {
        switch self {
        case .bin: return "trash.fill"
        case .keep: return "checkmark"
        case .favourite: return "star.fill"
        }
    }
}

enum MediaKind: String, Codable {
    case photo, screenshot, livePhoto, video

    var title: String {
        switch self {
        case .photo: return "Photo"
        case .screenshot: return "Screenshot"
        case .livePhoto: return "Live Photo"
        case .video: return "Video"
        }
    }
}

enum SampleScene: String {
    case beach, mountain, chat, map, receipt, plate, city, concert, forest, note, pet, party
}

struct GalleryItem: Identifiable, Hashable {
    let id: String
    let kind: MediaKind
    let date: Date?
    let duration: TimeInterval
    /// nil means PhotoKit did not report a size.
    let bytes: Int64?
    var sampleTitle: String? = nil
    var sampleScene: SampleScene? = nil

    var isSample: Bool { sampleScene != nil }

    var heading: String {
        if let sampleTitle { return sampleTitle }
        if let date { return Format.date(date) }
        return "No date"
    }

    var sizeText: String {
        guard let bytes else { return "Size unknown" }
        return Format.size(bytes)
    }

    var spokenLabel: String {
        var parts: [String] = [isSample ? "Sample \(kind.title)" : kind.title, heading]
        if kind == .video { parts.append(Format.duration(duration)) }
        parts.append(sizeText)
        return parts.joined(separator: ", ")
    }
}

struct LibraryCounts: Equatable {
    var photos: Int
    var videos: Int
    var screenshots: Int
}

enum PermissionState: Equatable {
    case notDetermined, full, limited, none

    var canRead: Bool { self == .full || self == .limited }

    var title: String {
        switch self {
        case .notDetermined: return "Not asked yet"
        case .full: return "Full"
        case .limited: return "Limited"
        case .none: return "None"
        }
    }
}

enum DeleteOutcome {
    case deleted, cancelled, failed
}

enum RoundEnd {
    case cardsDone, timeUp, endedEarly
}

struct RoundResult {
    let deck: DeckKind
    let score: Int
    let bestCombo: Int
    let secondsUsed: Int
    let kept: Int
    let binned: Int
    let favourited: Int
    let bytesMarked: Int64
    let unknownSizes: Int
    let end: RoundEnd

    var decided: Int { kept + binned + favourited }
}

/// Everything the score card shows, after the round has been stored.
struct ScoreSummary {
    let result: RoundResult
    let isNewBest: Bool
    let bestScore: Int
    /// Set only when this round was the first completed one today.
    let streakDay: Int?
    /// Items waiting in the bin that Review would show.
    let binCount: Int
}

struct RoundRecord: Codable, Identifiable {
    let id: UUID
    let date: Date
    let deck: DeckKind
    let score: Int
    let bytesMarked: Int64
}

struct DecidedRecord: Codable {
    var decision: Decision
    var date: Date
    var bytes: Int64?
}

struct LifetimeStats: Codable, Equatable {
    var rounds = 0
    var cardsDecided = 0
    var itemsDeleted = 0
    var bytesFreed: Int64 = 0
    var favourites = 0
    var bestScore = 0
    var bestCombo = 0
}

enum Appearance: String, Codable, CaseIterable, Identifiable {
    case system, light, dark
    var id: String { rawValue }
    var title: String { rawValue.capitalized }
}

struct AppSettings: Codable, Equatable {
    var appearance: Appearance = .system
    var cardsPerRound = 20
    var haptics = true
    var sound = false
    var reminderOn = false
    /// Minutes after midnight, 8pm by default.
    var reminderMinutes = 20 * 60
}

enum Format {
    static let bytesPerMB: Double = 1_048_576

    static func size(_ bytes: Int64) -> String {
        let mb = Double(bytes) / bytesPerMB
        if bytes <= 0 { return "0 MB" }
        if mb < 0.1 { return "Under 0.1 MB" }
        if mb < 99.95 { return String(format: "%.1f MB", mb) }
        if mb <= 1024 { return String(format: "%.0f MB", mb) }
        return String(format: "%.1f GB", mb / 1024)
    }

    static func date(_ date: Date) -> String {
        date.formatted(date: .abbreviated, time: .omitted)
    }

    static func duration(_ seconds: TimeInterval) -> String {
        let total = Int(seconds.rounded())
        if total >= 3600 {
            return String(format: "%d:%02d:%02d", total / 3600, (total % 3600) / 60, total % 60)
        }
        return String(format: "%d:%02d", total / 60, total % 60)
    }

    static func count(_ number: Int, _ noun: String) -> String {
        "\(number.formatted()) \(noun)\(number == 1 ? "" : "s")"
    }
}
