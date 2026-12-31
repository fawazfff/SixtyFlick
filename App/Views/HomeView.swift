import SwiftUI

@MainActor
struct HomeView: View {
    @Bindable var model: HomeViewModel

    @Environment(AppContainer.self) private var container
    @Environment(\.openURL) private var openURL
    @Environment(\.scenePhase) private var scenePhase
    @State private var showPrimer = false
    @State private var answered = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Space.xxl) {
                topRow
                galleryCard
                streakCard
                if model.permission.canRead {
                    deckPicker
                    playButtons
                    if model.binCount > 0 { binBanner }
                    if model.permission == .limited { limitedNote }
                } else {
                    PrimaryButton(title: "Play sample deck", subtitle: roundText) {
                        container.startRound(.sample)
                    }
                    accessCard
                }
            }
            .padding(.horizontal, Space.xl)
            .padding(.vertical, Space.l)
        }
        .refreshable { await model.refresh() }
        .screenBackground()
        .toolbar(.hidden, for: .navigationBar)
        .task { await model.refresh() }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { Task { await model.refresh() } }
        }
        .sheet(isPresented: $showPrimer, onDismiss: primerClosed) {
            PermissionPrimerView { answered = true }
        }
    }

    private var roundText: String { "60 seconds, \(model.cardsPerRound) cards" }

    private func primerClosed() {
        guard answered else { return }
        answered = false
        container.primerAnswered(deck: model.selectedDeck)
    }

    // MARK: Sections

    private var topRow: some View {
        HStack(spacing: Space.s) {
            LogoMark(size: 36)
            Wordmark()
            Spacer()
            IconButton(symbol: "chart.bar.fill", label: "Stats") { container.open(.stats) }
            IconButton(symbol: "gearshape.fill", label: "Settings") { container.open(.settings) }
        }
    }

    private var galleryCard: some View {
        VStack(alignment: .leading, spacing: Space.l) {
            Text("Your gallery")
                .font(Typo.label)
                .foregroundStyle(Theme.textPrimary)
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .top, spacing: Space.l) { galleryNumbers }
                VStack(alignment: .leading, spacing: Space.m) { galleryNumbers }
            }
            if !model.permission.canRead {
                Text("Allow photo access to see your real counts.")
                    .font(Typo.secondary)
                    .foregroundStyle(Theme.textSecondary)
            }
        }
        .surfaceCard()
        .softShadow()
    }

    @ViewBuilder
    private var galleryNumbers: some View {
        galleryNumber(model.counts?.photos, "Photos")
        galleryNumber(model.counts?.videos, "Videos")
        galleryNumber(model.counts?.screenshots, "Screenshots")
    }

    private func galleryNumber(_ value: Int?, _ label: String) -> some View {
        VStack(alignment: .leading, spacing: Space.xs) {
            if value == nil && model.permission.canRead {
                Text("0000").font(Typo.hero).hidden().overlay { Skeleton() }
            } else {
                Text(value?.formatted() ?? "-")
                    .font(Typo.hero)
                    .foregroundStyle(Theme.textPrimary)
                    .accessibilityLabel(value?.formatted() ?? "Not available")
            }
            Text(label)
                .font(Typo.secondary)
                .foregroundStyle(Theme.textSecondary)
        }
        .fixedSize(horizontal: true, vertical: false)
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    private var streakCard: some View {
        let streak = model.streak
        return VStack(alignment: .leading, spacing: Space.m) {
            HStack(spacing: Space.s) {
                Image(systemName: "flame.fill")
                    .foregroundStyle(Theme.accent)
                    .accessibilityHidden(true)
                Text(streak.current > 0 ? "\(streak.current) day streak" : "Start your streak today")
                    .foregroundStyle(Theme.textPrimary)
            }
            .font(Typo.label)
            if streak.current > 0 && !streak.playedToday {
                Text("Play a round today to keep it.")
                    .font(Typo.secondary)
                    .foregroundStyle(Theme.textSecondary)
            }
            HStack(alignment: .top, spacing: Space.l) {
                StatTile(value: model.lifetime.bestScore.formatted(), label: "Best score")
                StatTile(value: Format.size(model.lifetime.bytesFreed), label: "Space freed")
            }
        }
        .surfaceCard()
    }

    private var deckPicker: some View {
        VStack(alignment: .leading, spacing: Space.s) {
            Text("Pick a deck")
                .font(Typo.label)
                .foregroundStyle(Theme.textPrimary)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: Space.s) {
                    ForEach(DeckKind.galleryDecks) { deck in
                        DeckChip(title: deck.title, isSelected: model.selectedDeck == deck) {
                            withAnimation(Motion.gentle) { model.selectedDeck = deck }
                        }
                    }
                }
                .padding(.horizontal, Space.xl)
            }
            .padding(.horizontal, -Space.xl)
            Text("\(model.selectedDeck.title): \(model.selectedDeck.summary(cards: model.cardsPerRound))")
                .font(Typo.secondary)
                .foregroundStyle(Theme.textSecondary)
        }
    }

    private var playButtons: some View {
        VStack(spacing: Space.m) {
            PrimaryButton(title: "Start round", subtitle: roundText) {
                container.startRound(model.selectedDeck)
            }
            SecondaryButton(title: "Try sample deck") { container.startRound(.sample) }
        }
    }

    private var binBanner: some View {
        let size = model.binBytes > 0 ? ", about \(Format.size(model.binBytes))" : ""
        return BannerCard(
            symbol: "trash.fill",
            title: "\(Format.count(model.binCount, "item")) waiting in your bin\(size)",
            message: "Nothing is deleted until you confirm.",
            buttonTitle: "Review bin"
        ) { container.open(.review) }
    }

    private var limitedNote: some View {
        BannerCard(
            symbol: "photo.badge.checkmark",
            title: "Limited access",
            message: "SixtyFlick can only see the photos you selected.",
            buttonTitle: "Manage access"
        ) { model.chooseMorePhotos() }
    }

    @ViewBuilder
    private var accessCard: some View {
        if model.permission == .notDetermined {
            BannerCard(
                symbol: "photo.on.rectangle",
                title: "Ready for your own gallery?",
                message: "Allow photo access to play with your photos and videos. They never leave your phone.",
                buttonTitle: "Allow photo access"
            ) { showPrimer = true }
        } else {
            BannerCard(
                symbol: "lock.fill",
                title: "Photo access is off",
                message: "To play with your own gallery, open Settings, tap Photos and choose Full Access. Your photos never leave your phone.",
                buttonTitle: "Open Settings"
            ) { openURL(SystemSettings.url) }
        }
    }
}
