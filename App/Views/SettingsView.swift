import SwiftUI

@MainActor
struct SettingsView: View {
    @State private var model: SettingsViewModel
    @Environment(AppContainer.self) private var container
    @Environment(\.openURL) private var openURL
    @Environment(\.scenePhase) private var scenePhase
    @State private var showPrimer = false
    @State private var confirmDecided = false
    @State private var confirmStats = false

    init(model: SettingsViewModel) {
        _model = State(initialValue: model)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Space.xxl) {
                section("Appearance") { appearance }
                section("Round") { round }
                section("Reminder") { reminder }
                section("Photos access") { access }
                section("Start over") { resets }
                section("Privacy") { privacy }
                Text("SixtyFlick version \(model.version)")
                    .font(Typo.secondary)
                    .foregroundStyle(Theme.textSecondary)
                    .frame(maxWidth: .infinity)
            }
            .padding(.horizontal, Space.xl)
            .padding(.vertical, Space.l)
        }
        .screenBackground()
        .navigationTitle("Settings")
        .task { await model.refresh() }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { Task { await model.refresh() } }
        }
        .sheet(isPresented: $showPrimer, onDismiss: { Task { await model.refresh() } }) {
            PermissionPrimerView { }
        }
        .alert("Reset decided items?", isPresented: $confirmDecided) {
            Button("Reset", role: .destructive) { model.resetDecided() }
            Button("Cancel", role: .cancel) { }
        } message: {
            Text("Cards you kept will appear in rounds again. Your photos are unchanged, and anything waiting in your bin stays there.")
        }
        .alert("Reset all stats?", isPresented: $confirmStats) {
            Button("Reset", role: .destructive) { model.resetStats() }
            Button("Cancel", role: .cancel) { }
        } message: {
            Text("Scores, streaks and totals go back to zero. Your photos are unchanged.")
        }
        .alert("Notifications are off", isPresented: $model.reminderBlocked) {
            Button("Open Settings") { openURL(SystemSettings.url) }
            Button("Not now", role: .cancel) { }
        } message: {
            Text("Allow notifications for SixtyFlick in Settings, then turn the reminder on here.")
        }
    }

    // MARK: Sections

    private var appearance: some View {
        Picker("Appearance", selection: $model.settings.appearance) {
            ForEach(Appearance.allCases) { option in
                Text(option.title).tag(option)
            }
        }
        .pickerStyle(.segmented)
    }

    @ViewBuilder
    private var round: some View {
        VStack(alignment: .leading, spacing: Space.s) {
            Text("Cards per round").font(Typo.body).foregroundStyle(Theme.textPrimary)
            Picker("Cards per round", selection: $model.settings.cardsPerRound) {
                ForEach([10, 20, 30], id: \.self) { count in
                    Text("\(count)").tag(count)
                }
            }
            .pickerStyle(.segmented)
        }
        divider
        toggle("Haptics", detail: nil, isOn: $model.settings.haptics)
        divider
        toggle("Sound", detail: "Short, quiet clicks. Follows the silent switch.", isOn: $model.settings.sound)
    }

    @ViewBuilder
    private var reminder: some View {
        toggle(
            "Daily reminder",
            detail: "One notification a day, at a time you pick. iOS will ask you to allow it.",
            isOn: reminderBinding
        )
        if model.settings.reminderOn {
            divider
            DatePicker("Time", selection: $model.reminderTime, displayedComponents: .hourAndMinute)
                .font(Typo.body)
                .foregroundStyle(Theme.textPrimary)
                .frame(minHeight: 44)
        }
    }

    private var reminderBinding: Binding<Bool> {
        Binding(
            get: { model.settings.reminderOn },
            set: { isOn in
                if isOn {
                    Task { await model.turnOnReminder() }
                } else {
                    model.turnOffReminder()
                }
            }
        )
    }

    @ViewBuilder
    private var access: some View {
        SettingsRow(title: "Status") {
            Text(model.permission.title)
                .font(Typo.label)
                .foregroundStyle(Theme.textPrimary)
        }
        if model.permission == .limited {
            SecondaryButton(title: "Choose photos") { model.chooseMorePhotos() }
        }
        if model.permission == .notDetermined {
            SecondaryButton(title: "Allow photo access") { showPrimer = true }
        } else {
            SecondaryButton(title: "Open iOS Settings") { openURL(SystemSettings.url) }
        }
    }

    @ViewBuilder
    private var resets: some View {
        actionRow("Replay tutorial", symbol: "play.circle") { container.showTutorial() }
        divider
        actionRow("Reset decided items", symbol: "arrow.counterclockwise") { confirmDecided = true }
        divider
        actionRow("Reset all stats", symbol: "chart.bar.xaxis") { confirmStats = true }
    }

    private var privacy: some View {
        VStack(alignment: .leading, spacing: Space.s) {
            Text("Photos never leave your phone.")
                .font(Typo.label)
                .foregroundStyle(Theme.textPrimary)
            Text("No account, no tracking, no ads.")
                .font(Typo.body)
                .foregroundStyle(Theme.textSecondary)
        }
    }

    // MARK: Pieces

    private var divider: some View {
        Rectangle().fill(Theme.border).frame(height: 1)
    }

    private func toggle(_ title: String, detail: String?, isOn: Binding<Bool>) -> some View {
        Toggle(isOn: isOn) {
            VStack(alignment: .leading, spacing: Space.xs) {
                Text(title).font(Typo.body).foregroundStyle(Theme.textPrimary)
                if let detail {
                    Text(detail).font(Typo.secondary).foregroundStyle(Theme.textSecondary)
                }
            }
        }
        .tint(Theme.keep)
        .frame(minHeight: 44)
    }

    private func actionRow(_ title: String, symbol: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            SettingsRow(title: title) {
                Image(systemName: symbol)
                    .foregroundStyle(Theme.textSecondary)
                    .accessibilityHidden(true)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(PressStyle())
    }

    private func section<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: Space.m) {
            Text(title)
                .font(Typo.label)
                .foregroundStyle(Theme.textPrimary)
                .accessibilityAddTraits(.isHeader)
            VStack(alignment: .leading, spacing: Space.m) { content() }
                .surfaceCard()
        }
    }
}
