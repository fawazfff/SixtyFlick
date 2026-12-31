import SwiftUI

@MainActor
struct StatsView: View {
    @State private var model: StatsViewModel
    @Environment(AppContainer.self) private var container

    private let columns = [GridItem(.adaptive(minimum: 140), spacing: Space.l, alignment: .top)]

    init(model: StatsViewModel) {
        _model = State(initialValue: model)
    }

    var body: some View {
        ScrollView {
            Group {
                if model.isEmpty {
                    EmptyStateView(
                        symbol: "chart.bar.fill",
                        heading: "No rounds yet",
                        message: "Play your first round to start your stats.",
                        buttonTitle: "Home"
                    ) { container.goHome() }
                } else {
                    VStack(alignment: .leading, spacing: Space.xxl) {
                        totals
                        streakCard
                        if !model.recent.isEmpty { recentRounds }
                        weekChart
                    }
                }
            }
            .padding(.horizontal, Space.xl)
            .padding(.vertical, Space.l)
        }
        .screenBackground()
        .navigationTitle("Stats")
    }

    private var totals: some View {
        let stats = model.lifetime
        return section("All time") {
            LazyVGrid(columns: columns, alignment: .leading, spacing: Space.l) {
                StatTile(value: stats.rounds.formatted(), label: "Rounds played")
                StatTile(value: stats.cardsDecided.formatted(), label: "Cards decided")
                StatTile(value: stats.itemsDeleted.formatted(), label: "Items deleted")
                StatTile(value: Format.size(stats.bytesFreed), label: "Space freed")
                StatTile(value: stats.favourites.formatted(), label: "Favourites given")
                StatTile(value: stats.bestScore.formatted(), label: "Best score")
                StatTile(
                    value: "x\(GameEngine.multiplier(combo: stats.bestCombo))",
                    label: "Best combo"
                )
            }
        }
    }

    private var streakCard: some View {
        let streak = model.streak
        return section("Streak") {
            VStack(alignment: .leading, spacing: Space.l) {
                HStack(alignment: .top, spacing: Space.l) {
                    StatTile(value: Format.count(streak.current, "day"), label: "Current")
                    StatTile(value: Format.count(streak.longest, "day"), label: "Longest")
                }
                Label(model.freezeText, systemImage: "snowflake")
                    .font(Typo.secondary)
                    .foregroundStyle(Theme.textSecondary)
            }
        }
    }

    private var recentRounds: some View {
        section("Recent rounds") {
            VStack(spacing: Space.m) {
                ForEach(model.recent) { round in
                    roundRow(round)
                    if round.id != model.recent.last?.id {
                        Rectangle().fill(Theme.border).frame(height: 1)
                    }
                }
            }
        }
    }

    private func roundRow(_ round: RoundRecord) -> some View {
        HStack(spacing: Space.m) {
            VStack(alignment: .leading, spacing: Space.xs) {
                Text(round.deck.title)
                    .font(Typo.label)
                    .foregroundStyle(Theme.textPrimary)
                Text(round.date.formatted(date: .abbreviated, time: .shortened))
                    .font(Typo.secondary)
                    .foregroundStyle(Theme.textSecondary)
            }
            Spacer()
            VStack(alignment: .trailing, spacing: Space.xs) {
                Text(round.score.formatted())
                    .font(Typo.number)
                    .foregroundStyle(Theme.textPrimary)
                Text("\(Format.size(round.bytesMarked)) marked")
                    .font(Typo.secondary)
                    .foregroundStyle(Theme.textSecondary)
            }
        }
        .accessibilityElement(children: .combine)
    }

    private var weekChart: some View {
        let bars = model.week
        let most = max(1, bars.map(\.rounds).max() ?? 1)
        return section("Rounds, last 7 days") {
            HStack(alignment: .bottom, spacing: Space.s) {
                ForEach(bars) { bar in
                    VStack(spacing: Space.xs) {
                        Text(bar.rounds.formatted())
                            .font(Typo.chip.monospacedDigit())
                            .foregroundStyle(Theme.textPrimary)
                        RoundedRectangle(cornerRadius: Space.xs, style: .continuous)
                            .fill(bar.isToday ? Theme.accent : Theme.textSecondary.opacity(0.5))
                            .frame(height: 4 + 96 * CGFloat(bar.rounds) / CGFloat(most))
                        Text(bar.label)
                            .font(bar.isToday ? Typo.chip.weight(.heavy) : Typo.chip)
                            .foregroundStyle(bar.isToday ? Theme.textPrimary : Theme.textSecondary)
                    }
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
                    .frame(maxWidth: .infinity)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("\(bar.isToday ? "Today" : bar.label), \(Format.count(bar.rounds, "round"))")
                }
            }
        }
    }

    private func section<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: Space.m) {
            Text(title)
                .font(Typo.label)
                .foregroundStyle(Theme.textPrimary)
                .accessibilityAddTraits(.isHeader)
            content().surfaceCard()
        }
    }
}
