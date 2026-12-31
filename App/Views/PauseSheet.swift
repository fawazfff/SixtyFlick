import SwiftUI

@MainActor
struct PauseSheet: View {
    let model: RoundViewModel

    var body: some View {
        ScrollView {
            VStack(spacing: Space.xxl) {
                VStack(spacing: Space.s) {
                    Text("Paused")
                        .font(Typo.screenTitle)
                        .foregroundStyle(Theme.textPrimary)
                    Text("Score \(model.engine.score.formatted()), \(model.decidedCount) of \(model.total) cards")
                        .font(Typo.body.monospacedDigit())
                        .foregroundStyle(Theme.textSecondary)
                    Text("\(Int(model.remaining.rounded(.up))) seconds left. The clock is stopped.")
                        .font(Typo.secondary.monospacedDigit())
                        .foregroundStyle(Theme.textSecondary)
                }
                .multilineTextAlignment(.center)
                VStack(spacing: Space.m) {
                    PrimaryButton(title: "Resume") { model.resume() }
                    SecondaryButton(title: "Restart round", symbol: "arrow.counterclockwise") { model.restart() }
                    Text("Restart takes back this round's choices.")
                        .font(Typo.secondary)
                        .foregroundStyle(Theme.textSecondary)
                    QuietButton(title: "End round", tint: Theme.destructiveText) { model.endRound() }
                }
            }
            .padding(Space.xl)
            .padding(.top, Space.m)
        }
        .background(Theme.background)
        .presentationDetents([.medium, .large])
        .presentationCornerRadius(Radius.sheet)
        .interactiveDismissDisabled()
    }
}
