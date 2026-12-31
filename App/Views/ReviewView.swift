import SwiftUI
import UIKit

@MainActor
struct ReviewView: View {
    @State private var model: ReviewViewModel
    @Environment(AppContainer.self) private var container

    private let columns = Array(repeating: GridItem(.flexible(), spacing: Space.s), count: 3)

    init(model: ReviewViewModel) {
        _model = State(initialValue: model)
    }

    var body: some View {
        ScrollView {
            content
                .padding(.horizontal, Space.xl)
                .padding(.bottom, Space.xxl)
        }
        .screenBackground()
        .safeAreaInset(edge: .bottom) { bottomBar }
        .navigationTitle("Review bin")
        .navigationBarBackButtonHidden(model.phase == .deleting)
        .task { await model.load() }
    }

    @ViewBuilder
    private var content: some View {
        switch model.phase {
        case .loading:
            LazyVGrid(columns: columns, spacing: Space.s) {
                ForEach(0..<9, id: \.self) { _ in
                    Skeleton().aspectRatio(1, contentMode: .fit)
                }
            }
        case .ready, .deleting:
            bin
        case .empty:
            EmptyStateView(
                symbol: "trash",
                heading: "Nothing in the bin",
                message: "Cards you swipe left wait here until you confirm.",
                buttonTitle: "Play a round"
            ) { container.startRound(playDeck) }
        case .done(let count, let bytes):
            success(count: count, bytes: bytes)
        }
    }

    private var playDeck: DeckKind {
        container.photos.permission.canRead ? .everything : .sample
    }

    // MARK: Bin

    private var bin: some View {
        VStack(alignment: .leading, spacing: Space.l) {
            VStack(alignment: .leading, spacing: Space.xs) {
                Text(subtitle)
                    .font(Typo.label)
                    .foregroundStyle(Theme.textPrimary)
                Text(explanation)
                    .font(Typo.secondary)
                    .foregroundStyle(Theme.textSecondary)
            }
            if let note = model.note {
                Text(note)
                    .font(Typo.secondary)
                    .foregroundStyle(Theme.textPrimary)
                    .surfaceCard()
            }
            HStack {
                Text("Tap to rescue")
                    .font(Typo.secondary)
                    .foregroundStyle(Theme.textSecondary)
                Spacer()
                QuietButton(title: "Rescue all") {
                    withAnimation(Motion.gentle) { model.rescueAll() }
                }
                .disabled(model.toDelete.isEmpty || model.phase == .deleting)
            }
            LazyVGrid(columns: columns, spacing: Space.s) {
                ForEach(model.items) { item in
                    BinThumbnail(item: item, isRescued: model.rescued.contains(item.id), model: model)
                }
            }
            .disabled(model.phase == .deleting)
        }
    }

    private var subtitle: String {
        var text = Format.count(model.toDelete.count, "item")
        if model.deleteBytes > 0 { text += ", \(Format.size(model.deleteBytes))" }
        if model.unknownSizes > 0 { text += ", \(model.unknownSizes) with unknown size not counted" }
        return text
    }

    private var explanation: String {
        model.isSample
            ? "These are sample cards, so there is nothing to delete. After a real round, this is where you confirm."
            : "Deleted items stay in Recently Deleted for 30 days."
    }

    @ViewBuilder
    private var bottomBar: some View {
        if model.phase == .ready || model.phase == .deleting {
            Group {
                if model.isSample {
                    if container.photos.permission.canRead {
                        PrimaryButton(title: "Play a real round") { container.startRound(.everything) }
                    } else {
                        PrimaryButton(title: "Home") { container.goHome() }
                    }
                } else if model.toDelete.isEmpty {
                    PrimaryButton(title: "Keep them all") { container.goHome() }
                } else {
                    PrimaryButton(
                        title: "Delete \(Format.count(model.toDelete.count, "item"))",
                        isDestructive: true,
                        isLoading: model.phase == .deleting
                    ) {
                        Task { await model.deleteItems() }
                    }
                }
            }
            .padding(.horizontal, Space.xl)
            .padding(.vertical, Space.m)
            .background(Theme.background)
        }
    }

    // MARK: Done

    private func success(count: Int, bytes: Int64) -> some View {
        let size = bytes > 0 ? "About \(Format.size(bytes)) will come back" : "The space will come back"
        return VStack(spacing: Space.s) {
            EmptyStateView(
                symbol: "checkmark",
                heading: "\(Format.count(count, "item")) deleted",
                message: "\(size) after 30 days, or sooner if you empty Recently Deleted in Photos.",
                buttonTitle: "Play again"
            ) { container.playAgain() }
            SecondaryButton(title: "Home", symbol: "house.fill") { container.goHome() }
        }
    }
}

@MainActor
private struct BinThumbnail: View {
    let item: GalleryItem
    let isRescued: Bool
    let model: ReviewViewModel

    @State private var image: UIImage?
    @State private var failed = false

    var body: some View {
        Button {
            withAnimation(Motion.gentle) { model.toggle(item) }
        } label: {
            Theme.surfaceMuted
                .aspectRatio(1, contentMode: .fit)
                .overlay { picture }
                .overlay(alignment: .topLeading) { duration }
                .overlay(alignment: .bottomLeading) { PhotoChip(text: item.sizeText).padding(Space.xs) }
                .overlay { if isRescued { rescuedMark } }
                .clipShape(RoundedRectangle(cornerRadius: Radius.thumbnail, style: .continuous))
                .contentShape(Rectangle())
        }
        .buttonStyle(PressStyle())
        .accessibilityElement(children: .ignore)
        .accessibilityAddTraits(.isButton)
        .accessibilityLabel(item.spokenLabel)
        .accessibilityValue(isRescued ? "Rescued" : "In the bin")
        .accessibilityHint(isRescued ? "Puts it back in the bin" : "Rescues it from the bin")
        .task { await load() }
    }

    @ViewBuilder
    private var picture: some View {
        if let scene = item.sampleScene {
            SampleSceneView(scene: scene)
        } else if let image {
            Image(uiImage: image).resizable().scaledToFill()
        } else if failed {
            Image(systemName: "photo").foregroundStyle(Theme.textSecondary)
        }
    }

    @ViewBuilder
    private var duration: some View {
        if item.kind == .video {
            PhotoChip(text: Format.duration(item.duration), symbol: "play.fill").padding(Space.xs)
        }
    }

    private var rescuedMark: some View {
        ZStack {
            Theme.scrim
            Image(systemName: "checkmark.circle.fill")
                .font(.largeTitle)
                .foregroundStyle(Theme.onFill, Theme.keep)
        }
    }

    private func load() async {
        guard !item.isSample, image == nil else { return }
        for await update in model.thumbnail(for: item) {
            switch update {
            case .image(let loaded, _): image = loaded
            case .failed: failed = true
            case .downloading: break
            }
        }
    }
}
