import SwiftUI

@MainActor
struct WelcomeView: View {
    @Environment(AppContainer.self) private var container

    var body: some View {
        ScrollView {
            VStack(spacing: Space.xxl) {
                LogoMark(size: 160)
                    .padding(.top, Space.xxxl)
                VStack(spacing: Space.s) {
                    Wordmark(font: Typo.screenTitle)
                    Text("Flick your gallery clean in 60 seconds.")
                        .font(Typo.body)
                        .foregroundStyle(Theme.textSecondary)
                        .multilineTextAlignment(.center)
                }
                VStack(alignment: .leading, spacing: Space.l) {
                    row("hand.draw", "Left bin, right keep, up favourite.")
                    row("trash", "Nothing deletes until you confirm.")
                    row("lock.fill", "Photos never leave your phone.")
                }
                .surfaceCard()
            }
            .padding(.horizontal, Space.xl)
            .padding(.bottom, Space.xxl)
        }
        .safeAreaInset(edge: .bottom) {
            VStack(spacing: Space.xs) {
                PrimaryButton(title: "Get started") { container.showTutorial() }
                QuietButton(title: "Try sample deck first") { container.startRound(.sample) }
            }
            .padding(.horizontal, Space.xl)
            .padding(.vertical, Space.s)
            .background(Theme.background)
        }
        .screenBackground()
    }

    private func row(_ symbol: String, _ text: String) -> some View {
        HStack(spacing: Space.m) {
            Image(systemName: symbol)
                .font(Typo.label)
                .foregroundStyle(Theme.accent)
                .frame(width: 32)
                .accessibilityHidden(true)
            Text(text)
                .font(Typo.body)
                .foregroundStyle(Theme.textPrimary)
        }
        .accessibilityElement(children: .combine)
    }
}
