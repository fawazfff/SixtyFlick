import Foundation
import Observation

@MainActor
@Observable
final class StatsViewModel {
    struct Bar: Identifiable {
        let id: Int
        let label: String
        let rounds: Int
        let isToday: Bool
    }

    private let store: StatsStore

    init(store: StatsStore) {
        self.store = store
    }

    var lifetime: LifetimeStats { store.data.lifetime }
    var recent: [RoundRecord] { store.data.recentRounds }
    var streak: GameEngine.Streak { store.streak() }
    var isEmpty: Bool { lifetime.rounds == 0 && lifetime.itemsDeleted == 0 }

    var week: [Bar] {
        let today = GameEngine.dayNumber(Date())
        return (0..<7).map { index in
            let day = today - 6 + index
            return Bar(
                id: day,
                label: Self.label(day, style: Date.FormatStyle().weekday(.abbreviated)),
                rounds: store.data.roundsPerDay[day] ?? 0,
                isToday: day == today
            )
        }
    }

    var freezeText: String {
        let streak = self.streak
        if let day = streak.frozenDay, !streak.freezeReady {
            let name = Self.label(day, style: Date.FormatStyle().day().month(.abbreviated))
            return "Your freeze covered \(name). A new one is ready 7 days after that."
        }
        return "Freeze ready. It covers one missed day in any 7."
    }

    private static func label(_ day: Int, style: Date.FormatStyle) -> String {
        var style = style
        style.timeZone = .gmt
        return GameEngine.date(ofDay: day).formatted(style)
    }
}
