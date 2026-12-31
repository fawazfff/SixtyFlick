import Foundation
import Observation

@MainActor
@Observable
final class SettingsViewModel {
    private(set) var permission: PermissionState
    var reminderBlocked = false

    private let store: StatsStore
    @ObservationIgnored private let photos: PhotoLibraryServicing
    @ObservationIgnored private let reminders: ReminderService

    init(store: StatsStore, photos: PhotoLibraryServicing, reminders: ReminderService) {
        self.store = store
        self.photos = photos
        self.reminders = reminders
        self.permission = photos.permission
    }

    var settings: AppSettings {
        get { store.settings }
        set { store.settings = newValue }
    }

    var version: String {
        let value = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String
        return value ?? "1.0"
    }

    func refresh() async {
        permission = photos.permission
        if settings.reminderOn {
            let allowed = await reminders.isAllowed()
            if !allowed { turnOffReminder() }
        }
    }

    // MARK: Reminder

    func turnOnReminder() async {
        if await reminders.requestPermission() {
            settings.reminderOn = true
            reminders.schedule(minutes: settings.reminderMinutes)
        } else {
            reminderBlocked = true
        }
    }

    func turnOffReminder() {
        settings.reminderOn = false
        reminders.cancel()
    }

    var reminderTime: Date {
        get {
            let start = Calendar.current.startOfDay(for: Date())
            return Calendar.current.date(
                bySettingHour: settings.reminderMinutes / 60,
                minute: settings.reminderMinutes % 60,
                second: 0,
                of: start
            ) ?? start
        }
        set {
            let parts = Calendar.current.dateComponents([.hour, .minute], from: newValue)
            settings.reminderMinutes = (parts.hour ?? 20) * 60 + (parts.minute ?? 0)
            if settings.reminderOn { reminders.schedule(minutes: settings.reminderMinutes) }
        }
    }

    // MARK: Photos and resets

    func requestPhotos() async {
        permission = await photos.requestPermission()
    }

    func chooseMorePhotos() {
        photos.presentLimitedPicker { [weak self] in
            self?.permission = self?.photos.permission ?? .limited
        }
    }

    func resetDecided() { store.resetDecided() }
    func resetStats() { store.resetStats() }
}
