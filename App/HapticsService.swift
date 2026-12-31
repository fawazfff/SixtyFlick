import Foundation
import UIKit

@MainActor
final class HapticsService {
    private let store: StatsStore
    private let light = UIImpactFeedbackGenerator(style: .light)
    private let medium = UIImpactFeedbackGenerator(style: .medium)
    private let selection = UISelectionFeedbackGenerator()
    private let notification = UINotificationFeedbackGenerator()
    private var lastFired: Double = 0

    init(store: StatsStore) {
        self.store = store
    }

    func commit() {
        guard ready(gap: 0.12) else { return }
        light.impactOccurred()
    }

    func threshold() {
        guard ready(gap: 0.08) else { return }
        selection.selectionChanged()
    }

    func boss() {
        guard store.settings.haptics else { return }
        medium.impactOccurred()
    }

    func success() {
        guard store.settings.haptics else { return }
        notification.notificationOccurred(.success)
    }

    /// Fast play should never turn into one long buzz.
    private func ready(gap: Double) -> Bool {
        guard store.settings.haptics else { return false }
        let now = ProcessInfo.processInfo.systemUptime
        guard now - lastFired >= gap else { return false }
        lastFired = now
        return true
    }
}
