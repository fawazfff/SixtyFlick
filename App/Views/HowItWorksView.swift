import SwiftUI

@MainActor
struct HowItWorksView: View {
    private struct Step {
        let decision: Decision
        let item: GalleryItem
        let text: String
    }

    private static let steps: [Step] = [
        Step(decision: .bin, item: SampleDeck.tutorialBin, text: "Swipe left to bin it"),
        Step(decision: .keep, item: SampleDeck.tutorialKeep, text: "Swipe right to keep it"),
        Step(decision: .favourite, item: SampleDeck.tutorialFavourite, text: "Swipe up for favourites")
    ]

    @Environment(AppContainer.self) private var container
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var index = 0
    @State private var offset: CGSize = .zero
    @State private var isLeaving = false
    @State private var showPrimer = false
    @State private var answered = false

    private var step: Step? { index < Self.steps.count ? Self.steps[index] : nil }

    var body: some View {
        GeometryReader { geometry in
            VStack(spacing: Space.l) {
                header
                if let step {
                    lesson(step, size: geometry.size)
                } else {
                    finished
                }
            }
            .padding(.horizontal, Space.xl)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .screenBackground()
        .sheet(isPresented: $showPrimer, onDismiss: primerClosed) {
            PermissionPrimerView { answered = true }
        }
    }

    private var header: some View {
        HStack {
            HStack(spacing: Space.s) {
                ForEach(0..<Self.steps.count, id: \.self) { dot in
                    Capsule()
                        .fill(dot <= index ? Theme.accent : Theme.border)
                        .frame(width: dot == index ? 24 : 8, height: 8)
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Step \(min(index + 1, Self.steps.count)) of \(Self.steps.count)")
            Spacer()
            if step != nil {
                QuietButton(title: "Skip") { leave(skipped: true) }
            }
        }
        .frame(minHeight: 44)
    }

    private func lesson(_ step: Step, size: CGSize) -> some View {
        VStack(spacing: Space.l) {
            Text(step.text)
                .font(.title.bold())
                .foregroundStyle(Theme.textPrimary)
                .multilineTextAlignment(.center)
                .minimumScaleFactor(0.6)
            CardView(item: step.item, isBoss: false)
                .overlay { StampView(decision: step.decision).padding(Space.xl) }
                .softShadow()
                .rotationEffect(.degrees(tilt), anchor: .bottom)
                .offset(offset)
                .opacity(isLeaving && reduceMotion ? 0 : 1)
                .gesture(drag(step, size: size))
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Practice card. \(step.text).")
                .frame(maxHeight: size.height * 0.58)
                .id(index)
                .transition(.asymmetric(insertion: .opacity, removal: .identity))
            ActionDockButton(decision: step.decision) { leaveCard(step, size: size) }
            Spacer(minLength: 0)
        }
        .task(id: index) { await nudge(step) }
    }

    private var finished: some View {
        VStack(spacing: Space.xl) {
            Spacer()
            LogoMark(size: 140)
            Text("That is the whole game.")
                .font(.title.bold())
                .foregroundStyle(Theme.textPrimary)
                .multilineTextAlignment(.center)
            Text("Quick choices build a combo. Tap undo if you slip.")
                .font(Typo.body)
                .foregroundStyle(Theme.textSecondary)
                .multilineTextAlignment(.center)
            Spacer()
            PrimaryButton(title: "Play my first round", subtitle: "60 seconds") { leave(skipped: false) }
                .padding(.bottom, Space.l)
        }
        .transition(.opacity)
    }

    // MARK: Card

    private var tilt: Double {
        reduceMotion ? 0 : max(-14, min(14, Double(offset.width) / 24))
    }

    private func drag(_ step: Step, size: CGSize) -> some Gesture {
        DragGesture(minimumDistance: 2)
            .onChanged { value in
                guard !isLeaving else { return }
                offset = value.translation
            }
            .onEnded { value in
                guard !isLeaving else { return }
                let decision = GameEngine.swipe(
                    width: value.translation.width,
                    height: value.translation.height,
                    predictedWidth: value.predictedEndTranslation.width
                )
                if decision == step.decision {
                    leaveCard(step, size: size)
                } else {
                    withAnimation(Motion.settle(reduceMotion: reduceMotion)) { offset = .zero }
                }
            }
    }

    private func direction(_ decision: Decision) -> CGSize {
        switch decision {
        case .bin: return CGSize(width: -1, height: 0)
        case .keep: return CGSize(width: 1, height: 0)
        case .favourite: return CGSize(width: 0, height: -1)
        }
    }

    /// Shows the way to swipe without a word.
    private func nudge(_ step: Step) async {
        guard !reduceMotion else { return }
        try? await Task.sleep(nanoseconds: 700_000_000)
        guard !Task.isCancelled, !isLeaving, offset == .zero else { return }
        let way = direction(step.decision)
        withAnimation(.easeInOut(duration: 0.35)) {
            offset = CGSize(width: way.width * 48, height: way.height * 40)
        }
        try? await Task.sleep(nanoseconds: 380_000_000)
        guard !Task.isCancelled, !isLeaving else { return }
        withAnimation(Motion.springBack) { offset = .zero }
    }

    private func leaveCard(_ step: Step, size: CGSize) {
        guard !isLeaving else { return }
        container.haptics.commit()
        let way = direction(step.decision)
        let distance: CGFloat = reduceMotion ? 60 : max(size.width, size.height) * 1.3
        withAnimation(Motion.fling(reduceMotion: reduceMotion)) {
            isLeaving = true
            offset = CGSize(width: way.width * distance, height: way.height * distance)
        }
        Task {
            try? await Task.sleep(nanoseconds: 300_000_000)
            offset = .zero
            isLeaving = false
            withAnimation(Motion.gentle) { index += 1 }
        }
    }

    // MARK: Leaving

    private func leave(skipped: Bool) {
        switch container.photos.permission {
        case .notDetermined:
            showPrimer = true
        case .full, .limited:
            if skipped && container.onboardingDone {
                container.goHome()
            } else {
                container.startRound(.everything)
            }
        case .none:
            container.store.completeOnboarding()
            container.goHome()
        }
    }

    private func primerClosed() {
        if answered { container.primerAnswered() }
    }
}
