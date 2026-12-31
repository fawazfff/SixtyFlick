import SwiftUI

@MainActor
struct RoundView: View {
    let model: RoundViewModel

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        Group {
            if model.phase == .empty {
                RoundEmptyView(model: model)
            } else {
                game
            }
        }
        .screenBackground()
        .task { await model.load() }
        .onChange(of: scenePhase) { _, phase in
            model.setAppActive(phase == .active)
        }
        .sheet(isPresented: isPaused) { PauseSheet(model: model) }
    }

    /// The sheet only closes through its own buttons.
    private var isPaused: Binding<Bool> {
        Binding(get: { model.phase == .paused }, set: { _ in })
    }

    private var game: some View {
        GeometryReader { geometry in
            VStack(spacing: Space.m) {
                topBar
                RoundTimer(model: model)
                RoundProgress(model: model)
                table
                    .frame(minHeight: geometry.size.height * 0.46, maxHeight: geometry.size.height * 0.58)
                Spacer(minLength: 0)
                dock
            }
            .padding(.horizontal, Space.xl)
            .padding(.bottom, Space.s)
            .frame(width: geometry.size.width, height: geometry.size.height)
        }
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
    }

    private var topBar: some View {
        HStack {
            IconButton(symbol: "pause.fill", label: "Pause round") { model.pause() }
                .disabled(!model.acceptsInput)
            Spacer()
            Text(model.deck.title)
                .font(Typo.secondary.weight(.semibold))
                .foregroundStyle(Theme.textSecondary)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            Spacer()
            IconButton(symbol: "arrow.uturn.backward", label: "Undo last card") {
                withAnimation(Motion.settle(reduceMotion: reduceMotion)) { model.undo() }
            }
            .disabled(!model.canUndo)
        }
    }

    @ViewBuilder
    private var table: some View {
        ZStack(alignment: .top) {
            if model.phase == .loading {
                Skeleton(radius: Radius.card)
            } else {
                CardStackView(model: model)
            }
            if let note = model.note {
                Text(note)
                    .font(Typo.secondary)
                    .foregroundStyle(Theme.textPrimary)
                    .multilineTextAlignment(.center)
                    .padding(Space.m)
                    .background(Theme.surface, in: RoundedRectangle(cornerRadius: Radius.button, style: .continuous))
                    .softShadow()
                    .padding(Space.m)
                    .transition(.opacity)
                    .allowsHitTesting(false)
                    .zIndex(2)
            }
        }
        .animation(Motion.gentle, value: model.note)
        .padding(.bottom, Space.xl)
        .zIndex(1)
    }

    private var dock: some View {
        HStack {
            ActionDockButton(decision: .bin) { model.decide(.bin) }
            Spacer()
            ActionDockButton(decision: .favourite) { model.decide(.favourite) }
            Spacer()
            ActionDockButton(decision: .keep) { model.decide(.keep) }
        }
        .padding(.horizontal, Space.l)
        .disabled(model.phase == .loading)
    }
}

// MARK: Timer

@MainActor
private struct RoundTimer: View {
    let model: RoundViewModel
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30.0, paused: model.phase != .playing)) { _ in
            content(model.remaining)
        }
        .overlay(alignment: .bottom) {
            if model.bonusVisible {
                Text("+2s")
                    .font(Typo.number)
                    .foregroundStyle(Theme.onFill)
                    .padding(.horizontal, Space.m)
                    .padding(.vertical, Space.xs)
                    .background(Theme.primaryFill, in: Capsule())
                    .transition(reduceMotion ? .opacity : .scale.combined(with: .opacity))
            }
        }
        .animation(Motion.settle(reduceMotion: reduceMotion), value: model.bonusVisible)
    }

    private func content(_ remaining: Double) -> some View {
        VStack(spacing: Space.s) {
            GeometryReader { geometry in
                ZStack(alignment: .leading) {
                    Capsule().fill(Theme.surfaceMuted)
                    Capsule()
                        .fill(tint(remaining))
                        .frame(width: geometry.size.width * CGFloat(min(1.0, remaining / GameEngine.roundSeconds)))
                        .opacity(barOpacity(remaining))
                }
            }
            .frame(height: 12)
            .accessibilityHidden(true)
            HStack {
                Text("\(Int(remaining.rounded(.up)))")
                    .font(Typo.bigScore)
                    .foregroundStyle(Theme.textPrimary)
                    .scaleEffect(numberScale(remaining), anchor: .leading)
                    .accessibilityLabel("\(Int(remaining.rounded(.up))) seconds left")
                Spacer()
                ScoreCounter(model: model)
            }
        }
    }

    private func tint(_ remaining: Double) -> Color {
        if remaining > 20 { return Theme.keep }
        if remaining >= 10 { return Theme.favourite }
        return Theme.delete
    }

    private func barOpacity(_ remaining: Double) -> Double {
        guard remaining < 10, !reduceMotion else { return 1 }
        return 0.8 + 0.2 * cos(remaining * 2 * Double.pi)
    }

    /// Jumps up as each of the last five seconds begins, then eases back.
    private func numberScale(_ remaining: Double) -> CGFloat {
        guard remaining > 0, remaining <= 5, !reduceMotion else { return 1 }
        let part = remaining - remaining.rounded(.down)
        return 1 + 0.18 * part * part
    }
}

@MainActor
private struct ScoreCounter: View {
    let model: RoundViewModel
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isPopped = false

    var body: some View {
        HStack(spacing: Space.s) {
            Text("x\(model.engine.multiplier)")
                .font(Typo.number)
                .foregroundStyle(model.engine.multiplier > 1 ? Theme.ink : Theme.textSecondary)
                .padding(.horizontal, Space.m)
                .padding(.vertical, Space.xs)
                .background(model.engine.multiplier > 1 ? Theme.accent : Theme.surfaceMuted, in: Capsule())
                .scaleEffect(isPopped ? 1.3 : 1)
                .accessibilityLabel("Combo times \(model.engine.multiplier)")
            VStack(alignment: .trailing, spacing: 0) {
                CountUpText(value: Double(model.engine.score))
                    .font(Typo.hero)
                    .foregroundStyle(Theme.textPrimary)
                    .animation(.easeOut(duration: 0.35), value: model.engine.score)
                Text("Score")
                    .font(Typo.chip)
                    .foregroundStyle(Theme.textSecondary)
            }
            .accessibilityElement(children: .combine)
        }
        .onChange(of: model.engine.multiplier) { old, new in
            guard new > old, !reduceMotion else { return }
            withAnimation(.spring(response: 0.2, dampingFraction: 0.5)) { isPopped = true }
            withAnimation(Motion.springBack.delay(0.18)) { isPopped = false }
        }
    }
}

@MainActor
private struct RoundProgress: View {
    let model: RoundViewModel

    var body: some View {
        HStack {
            Text("\(model.decidedCount) of \(model.total)")
                .accessibilityLabel("\(model.decidedCount) of \(model.total) cards decided")
            Spacer()
            HStack(spacing: Space.xs) {
                Image(systemName: "trash.fill")
                    .foregroundStyle(Theme.delete)
                    .accessibilityHidden(true)
                Text(Format.size(model.engine.bytesMarked))
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(Format.size(model.engine.bytesMarked)) marked to free")
        }
        .font(Typo.secondary.weight(.semibold).monospacedDigit())
        .foregroundStyle(Theme.textPrimary)
        .lineLimit(1)
    }
}

// MARK: Empty deck

@MainActor
private struct RoundEmptyView: View {
    let model: RoundViewModel
    @Environment(AppContainer.self) private var container

    private var isWholeGallery: Bool {
        model.deck != .screenshots && model.deck != .videos
    }

    var body: some View {
        ScrollView {
            VStack(spacing: Space.s) {
                if isWholeGallery {
                    EmptyStateView(
                        symbol: "checkmark.seal.fill",
                        heading: "Nothing left to sort",
                        message: "Every photo and video here is decided. Space freed so far: \(Format.size(model.spaceFreed)).",
                        buttonTitle: "Play sample deck"
                    ) { container.startRound(.sample) }
                    QuietButton(title: "Home") { container.goHome() }
                } else {
                    EmptyStateView(
                        symbol: model.deck == .videos ? "video.fill" : "camera.viewfinder",
                        heading: "No \(model.deck.title.lowercased()) left",
                        message: "There are no undecided \(model.deck.title.lowercased()) in this deck. Try another one.",
                        buttonTitle: "Pick another deck"
                    ) { container.goHome() }
                }
            }
            .padding(.horizontal, Space.xl)
            .padding(.top, Space.xxxl)
        }
    }
}
