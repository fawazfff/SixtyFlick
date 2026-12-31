import SwiftUI

/// Explains access before the iOS prompt. `onAnswer` runs just before the sheet closes with a choice.
@MainActor
struct PermissionPrimerView: View {
    let onAnswer: () -> Void

    @Environment(AppContainer.self) private var container
    @Environment(\.dismiss) private var dismiss
    @State private var isAsking = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Space.xxl) {
                Text("SixtyFlick needs your photos to play.")
                    .font(.title.bold())
                    .foregroundStyle(Theme.textPrimary)
                VStack(alignment: .leading, spacing: Space.l) {
                    row("photo.on.rectangle", "It shows your photos and videos as cards.")
                    row("lock.fill", "Nothing is uploaded, ever.")
                    row("trash", "Nothing is deleted until you review and confirm.")
                }
                VStack(spacing: Space.s) {
                    PrimaryButton(title: "Continue", isLoading: isAsking, action: ask)
                    SecondaryButton(title: "Not now", action: close)
                        .disabled(isAsking)
                }
            }
            .padding(Space.xl)
            .padding(.top, Space.m)
        }
        .background(Theme.background)
        .presentationDetents([.medium, .large])
        .presentationCornerRadius(Radius.sheet)
        .presentationDragIndicator(.visible)
        .interactiveDismissDisabled(isAsking)
    }

    private func row(_ symbol: String, _ text: String) -> some View {
        HStack(spacing: Space.m) {
            Image(systemName: symbol)
                .font(Typo.label)
                .foregroundStyle(Theme.accent)
                .frame(width: 32)
                .accessibilityHidden(true)
            Text(text).font(Typo.body).foregroundStyle(Theme.textPrimary)
        }
    }

    private func ask() {
        isAsking = true
        Task {
            _ = await container.photos.requestPermission()
            isAsking = false
            close()
        }
    }

    private func close() {
        onAnswer()
        dismiss()
    }
}
