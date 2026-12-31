import SwiftUI

@main
@MainActor
struct SixtyFlickApp: App {
    @State private var container = AppContainer()
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(container)
                .preferredColorScheme(colorScheme)
                .tint(Theme.textPrimary)
        }
        .onChange(of: scenePhase) { _, phase in
            if phase != .active { container.store.saveNow() }
        }
    }

    private var colorScheme: ColorScheme? {
        switch container.store.settings.appearance {
        case .system: return nil
        case .light: return .light
        case .dark: return .dark
        }
    }
}

@MainActor
struct RootView: View {
    @Environment(AppContainer.self) private var container
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack {
            Theme.background.ignoresSafeArea()
            screen
        }
    }

    @ViewBuilder
    private var screen: some View {
        switch container.screen {
        case .welcome:
            WelcomeView().transition(.opacity)
        case .tutorial:
            HowItWorksView().transition(.opacity)
        case .home:
            HomeStack().transition(.opacity)
        case .round(let model):
            RoundView(model: model)
                .id(ObjectIdentifier(model))
                .transition(.opacity)
        case .score(let summary, binned: let binned):
            ScoreView(summary: summary, binned: binned)
                .transition(reduceMotion ? .opacity : .move(edge: .bottom))
        }
    }
}

@MainActor
private struct HomeStack: View {
    @Environment(AppContainer.self) private var container

    var body: some View {
        @Bindable var container = container
        NavigationStack(path: $container.path) {
            HomeView(model: container.home)
                .navigationDestination(for: AppContainer.Page.self) { page in
                    destination(page)
                }
        }
    }

    @ViewBuilder
    private func destination(_ page: AppContainer.Page) -> some View {
        switch page {
        case .stats: StatsView(model: container.makeStats())
        case .settings: SettingsView(model: container.makeSettings())
        case .review: ReviewView(model: container.makeReview(sample: nil))
        case .sampleReview(let items): ReviewView(model: container.makeReview(sample: items))
        }
    }
}
