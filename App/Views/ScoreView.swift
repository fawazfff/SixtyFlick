import Accessibility
import SwiftUI

@MainActor
struct ScoreView: View {
    let summary: ScoreSummary
    let binned: [GalleryItem]

    @Environment(AppContainer.self) private var container
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var shownScore: Double = 0

    private var result: RoundResult { summary.result }
    private var isSample: Bool { result.deck == .sample }
    private var hasBin: Bool { summary.binCount > 0 }

    var body: some View {
        ScrollView {
            VStack(spacing: Space.xxl) {
                scoreHeader
                tiles
                spaceLine
                if let day = summary.streakDay { streakLine(day) }
                buttons
            }
            .padding(.horizontal, Space.xl)
            .padding(.vertical, Space.xxl)
        }
        .screenBackground()
        .overlay {
            if summary.isNewBest && !reduceMotion { ConfettiView() }
        }
        .task {
            withAnimation(.easeOut(duration: reduceMotion ? 0.2 : 0.9)) { shownScore = Double(result.score) }
            try? await Task.sleep(nanoseconds: 600_000_000)
            guard !Task.isCancelled else { return }
            AccessibilityNotification.Announcement(spokenSummary).post()
        }
    }

    // MARK: Text

    private var headline: String {
        if summary.isNewBest { return "New best" }
        switch result.end {
        case .timeUp: return "Time up"
        case .cardsDone, .endedEarly: return "Round complete"
        }
    }

    private var comboText: String { "x\(GameEngine.multiplier(combo: result.bestCombo))" }

    private var spaceText: String {
        if isSample {
            return "Sample cards and sizes are made up. Nothing here is in your library."
        }
        var text: String
        if result.binned == 0 {
            text = "Nothing binned this round."
        } else if result.bytesMarked > 0 {
            text = "About \(Format.size(result.bytesMarked)) ready to free. The space comes back once Recently Deleted is emptied, or after 30 days."
        } else {
            text = "\(Format.count(result.binned, "item")) ready to delete."
        }
        if result.unknownSizes > 0 {
            text += " \(Format.count(result.unknownSizes, "item")) with an unknown size not counted."
        }
        return text
    }

    private var shareText: String {
        let name = isSample ? "SixtyFlick sample round" : "SixtyFlick round"
        var text = "\(name): score \(result.score.formatted()), best combo \(comboText)"
        if !isSample && result.bytesMarked > 0 {
            text += ", about \(Format.size(result.bytesMarked)) ready to free"
        }
        return text
    }

    private var spokenSummary: String {
        "\(headline). Score \(result.score). Kept \(result.kept), binned \(result.binned), favourited \(result.favourited)."
    }

    // MARK: Sections

    private var scoreHeader: some View {
        VStack(spacing: Space.s) {
            Text(headline)
                .font(Typo.screenTitle)
                .foregroundStyle(Theme.textPrimary)
                .accessibilityAddTraits(.isHeader)
            CountUpText(value: shownScore)
                .font(Typo.bigScore)
                .foregroundStyle(Theme.textPrimary)
                .scaleEffect(1.5)
                .padding(.vertical, Space.l)
                .accessibilityLabel("Score \(result.score)")
            Text(isSample ? "Sample rounds do not count towards your stats." : "Best score \(summary.bestScore.formatted())")
                .font(Typo.label)
                .foregroundStyle(Theme.textPrimary)
            Text("Best combo \(comboText), \(Format.count(result.secondsUsed, "second")) used")
                .font(Typo.secondary)
                .foregroundStyle(Theme.textSecondary)
        }
        .multilineTextAlignment(.center)
    }

    private var tiles: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: Space.s) { tileContent }
                .fixedSize(horizontal: false, vertical: true)
            VStack(spacing: Space.s) { tileContent }
        }
    }

    @ViewBuilder
    private var tileContent: some View {
        ScoreTile(decision: .keep, label: "Kept", count: result.kept)
        ScoreTile(decision: .bin, label: "Binned", count: result.binned, detail: Format.size(result.bytesMarked))
        ScoreTile(decision: .favourite, label: "Favourited", count: result.favourited)
    }

    private var spaceLine: some View {
        Text(spaceText)
            .font(Typo.body)
            .foregroundStyle(Theme.textPrimary)
            .multilineTextAlignment(.center)
    }

    private func streakLine(_ day: Int) -> some View {
        HStack(spacing: Space.s) {
            Image(systemName: "flame.fill")
                .foregroundStyle(Theme.accent)
                .accessibilityHidden(true)
            Text("Day \(day) streak, see you tomorrow.")
                .foregroundStyle(Theme.textPrimary)
        }
        .font(Typo.label)
        .padding(.horizontal, Space.l)
        .padding(.vertical, Space.m)
        .background(Theme.surfaceMuted, in: RoundedRectangle(cornerRadius: Radius.button, style: .continuous))
    }

    private var buttons: some View {
        VStack(spacing: Space.m) {
            if hasBin {
                PrimaryButton(title: "Review bin", badge: summary.binCount) {
                    container.reviewBin(after: summary, binned: binned)
                }
                .accessibilityLabel("Review bin, \(Format.count(summary.binCount, "item"))")
                SecondaryButton(title: "Play again", symbol: "arrow.counterclockwise") { container.playAgain() }
            } else {
                PrimaryButton(title: "Play again") { container.playAgain() }
            }
            ShareLink(item: shareText) {
                SecondaryLabel(title: "Share score", symbol: "square.and.arrow.up")
            }
            .buttonStyle(PressStyle())
            SecondaryButton(title: "Home", symbol: "house.fill") { container.goHome() }
        }
    }
}

/// Flat paper pieces that fall once.
private struct ConfettiView: View {
    private struct Piece {
        let x = Double.random(in: 0...1)
        let delay = Double.random(in: 0...0.6)
        let speed = Double.random(in: 0.35...0.6)
        let spin = Double.random(in: -5...5)
        let sway = Double.random(in: 10...30)
        let color = [Theme.accent, Theme.keep, Theme.favourite, Theme.bossGold].randomElement() ?? Theme.accent
    }

    @State private var pieces: [Piece] = (0..<70).map { _ in Piece() }
    @State private var start = Date()
    @State private var isDone = false

    var body: some View {
        TimelineView(.animation(minimumInterval: nil, paused: isDone)) { timeline in
            Canvas { context, size in
                let elapsed = timeline.date.timeIntervalSince(start)
                for piece in pieces { draw(piece, at: elapsed - piece.delay, context: context, size: size) }
            }
        }
        .opacity(isDone ? 0 : 1)
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .task {
            try? await Task.sleep(nanoseconds: 3_800_000_000)
            isDone = true
        }
    }

    private func draw(_ piece: Piece, at time: Double, context: GraphicsContext, size: CGSize) {
        guard time > 0 else { return }
        var layer = context
        let x: Double = piece.x * Double(size.width) + sin(time * 3) * piece.sway
        let y: Double = time * piece.speed * Double(size.height) - 20
        layer.translateBy(x: CGFloat(x), y: CGFloat(y))
        layer.rotate(by: .radians(time * piece.spin))
        layer.fill(Path(CGRect(x: -4, y: -6, width: 8, height: 12)), with: .color(piece.color))
    }
}
