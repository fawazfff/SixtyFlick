import SwiftUI
import UIKit

// MARK: Buttons

struct PressStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .opacity(isEnabled ? 1 : 0.4)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}

struct PrimaryButton: View {
    let title: String
    var subtitle: String? = nil
    var badge: Int? = nil
    var isDestructive = false
    var isLoading = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: Space.xs) {
                HStack(spacing: Space.s) {
                    if isLoading { ProgressView().tint(Theme.onFill) }
                    Text(title).font(Typo.label)
                    if let badge { badgeView(badge) }
                }
                if let subtitle { Text(subtitle).font(Typo.secondary) }
            }
            .multilineTextAlignment(.center)
            .foregroundStyle(Theme.onFill)
            .padding(.horizontal, Space.l)
            .padding(.vertical, Space.m)
            .frame(maxWidth: .infinity, minHeight: 56)
            .background(
                isDestructive ? Theme.destructiveFill : Theme.primaryFill,
                in: RoundedRectangle(cornerRadius: Radius.button, style: .continuous)
            )
        }
        .buttonStyle(PressStyle())
        .disabled(isLoading)
    }

    private func badgeView(_ count: Int) -> some View {
        Text(count.formatted())
            .font(Typo.chip.monospacedDigit())
            .foregroundStyle(Theme.primaryFill)
            .padding(.horizontal, Space.s)
            .padding(.vertical, Space.xs)
            .background(Theme.onFill, in: Capsule())
    }
}

struct SecondaryLabel: View {
    let title: String
    var symbol: String? = nil

    var body: some View {
        HStack(spacing: Space.s) {
            if let symbol { Image(systemName: symbol).accessibilityHidden(true) }
            Text(title)
        }
        .font(Typo.label)
        .multilineTextAlignment(.center)
        .foregroundStyle(Theme.textPrimary)
        .padding(.horizontal, Space.l)
        .padding(.vertical, Space.m)
        .frame(maxWidth: .infinity, minHeight: 48)
        .background(Theme.surface, in: RoundedRectangle(cornerRadius: Radius.button, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: Radius.button, style: .continuous)
                .strokeBorder(Theme.border, lineWidth: 1)
        )
    }
}

struct SecondaryButton: View {
    let title: String
    var symbol: String? = nil
    let action: () -> Void

    var body: some View {
        Button(action: action) { SecondaryLabel(title: title, symbol: symbol) }
            .buttonStyle(PressStyle())
    }
}

struct QuietButton: View {
    let title: String
    var tint: Color = Theme.textPrimary
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(Typo.label)
                .foregroundStyle(tint)
                .padding(.horizontal, Space.m)
                .frame(minWidth: 44, minHeight: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(PressStyle())
    }
}

struct IconButton: View {
    let symbol: String
    let label: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(Typo.label)
                .foregroundStyle(Theme.textPrimary)
                .frame(width: 44, height: 44)
                .background(Theme.surface, in: Circle())
                .overlay(Circle().strokeBorder(Theme.border, lineWidth: 1))
        }
        .buttonStyle(PressStyle())
        .accessibilityLabel(label)
    }
}

struct DeckChip: View {
    let title: String
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(Typo.chip)
                .foregroundStyle(isSelected ? Theme.onChipSelected : Theme.textPrimary)
                .padding(.horizontal, Space.l)
                .frame(minHeight: 40)
                .background(isSelected ? Theme.chipSelected : Color.clear, in: Capsule())
                .overlay(Capsule().strokeBorder(isSelected ? Color.clear : Theme.textSecondary, lineWidth: 1))
                .frame(minHeight: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(PressStyle())
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

struct ActionDockButton: View {
    let decision: Decision
    let action: () -> Void

    private var hint: String {
        switch decision {
        case .bin: return "Puts this card in the review bin"
        case .keep: return "Keeps this card"
        case .favourite: return "Adds this card to your favourites"
        }
    }

    var body: some View {
        Button(action: action) {
            VStack(spacing: Space.xs) {
                Image(systemName: decision.symbol)
                    .font(.title2.bold())
                    .foregroundStyle(decision.onTint)
                    .frame(width: 60, height: 60)
                    .background(decision.tint, in: Circle())
                Text(decision.title)
                    .font(Typo.chip)
                    .foregroundStyle(Theme.textPrimary)
            }
            .frame(minWidth: 80)
            .contentShape(Rectangle())
        }
        .buttonStyle(PressStyle())
        .accessibilityLabel(decision.title)
        .accessibilityHint(hint)
    }
}

// MARK: Tiles and cards

struct StampView: View {
    let decision: Decision

    var body: some View {
        Text(decision.stamp)
            .font(.title.weight(.heavy))
            .lineLimit(1)
            .minimumScaleFactor(0.6)
            .foregroundStyle(decision.stampInk)
            .padding(.horizontal, Space.l)
            .padding(.vertical, Space.s)
            .background(Theme.stampBacking, in: RoundedRectangle(cornerRadius: Radius.thumbnail, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: Radius.thumbnail, style: .continuous)
                    .strokeBorder(decision.tint, lineWidth: 4)
            )
            .rotationEffect(.degrees(-12))
            .accessibilityHidden(true)
    }
}

struct StatTile: View {
    let value: String
    let label: String

    var body: some View {
        VStack(alignment: .leading, spacing: Space.xs) {
            Text(value)
                .font(Typo.number)
                .foregroundStyle(Theme.textPrimary)
            Text(label)
                .font(Typo.secondary)
                .foregroundStyle(Theme.textSecondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}

struct ScoreTile: View {
    let decision: Decision
    let label: String
    let count: Int
    var detail: String? = nil

    var body: some View {
        VStack(spacing: Space.xs) {
            Image(systemName: decision.symbol)
                .font(Typo.label)
                .foregroundStyle(decision.tint)
                .accessibilityHidden(true)
            Text(count.formatted())
                .font(Typo.hero)
                .foregroundStyle(Theme.textPrimary)
            Text(label)
                .font(Typo.secondary)
                .foregroundStyle(Theme.textSecondary)
            if let detail {
                Text(detail)
                    .font(Typo.chip)
                    .foregroundStyle(Theme.textPrimary)
            }
        }
        .multilineTextAlignment(.center)
        .padding(Space.m)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(Theme.surface, in: RoundedRectangle(cornerRadius: Radius.button, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: Radius.button, style: .continuous)
                .strokeBorder(Theme.border, lineWidth: 1)
        )
        .accessibilityElement(children: .combine)
    }
}

struct BannerCard: View {
    let symbol: String
    let title: String
    let message: String
    let buttonTitle: String
    let action: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: Space.m) {
            HStack(alignment: .top, spacing: Space.m) {
                Image(systemName: symbol)
                    .font(Typo.label)
                    .foregroundStyle(Theme.accent)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: Space.xs) {
                    Text(title).font(Typo.label).foregroundStyle(Theme.textPrimary)
                    Text(message).font(Typo.secondary).foregroundStyle(Theme.textSecondary)
                }
            }
            SecondaryButton(title: buttonTitle, action: action)
        }
        .surfaceCard()
    }
}

struct EmptyStateView: View {
    let symbol: String
    let heading: String
    let message: String
    let buttonTitle: String
    let action: () -> Void

    var body: some View {
        VStack(spacing: Space.l) {
            Image(systemName: symbol)
                .font(.largeTitle)
                .foregroundStyle(Theme.accent)
                .frame(width: 88, height: 88)
                .background(Theme.surfaceMuted, in: Circle())
                .accessibilityHidden(true)
            Text(heading)
                .font(.title2.bold())
                .foregroundStyle(Theme.textPrimary)
            Text(message)
                .font(Typo.body)
                .foregroundStyle(Theme.textSecondary)
            PrimaryButton(title: buttonTitle, action: action)
                .padding(.top, Space.s)
        }
        .multilineTextAlignment(.center)
        .padding(.vertical, Space.xxxl)
        .frame(maxWidth: .infinity)
    }
}

struct SettingsRow<Trailing: View>: View {
    let title: String
    var detail: String? = nil
    @ViewBuilder let trailing: Trailing

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: Space.m) {
                words
                Spacer(minLength: Space.m)
                trailing
            }
            VStack(alignment: .leading, spacing: Space.s) {
                words
                trailing
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .frame(minHeight: 44)
    }

    private var words: some View {
        VStack(alignment: .leading, spacing: Space.xs) {
            Text(title).font(Typo.body).foregroundStyle(Theme.textPrimary)
            if let detail {
                Text(detail).font(Typo.secondary).foregroundStyle(Theme.textSecondary)
            }
        }
    }
}

// MARK: Small pieces

/// Placeholder block. Stays hidden for 300ms so quick loads never flash.
struct Skeleton: View {
    var radius: CGFloat = Radius.thumbnail
    @State private var isShown = false

    var body: some View {
        RoundedRectangle(cornerRadius: radius, style: .continuous)
            .fill(Theme.surfaceMuted)
            .opacity(isShown ? 1 : 0)
            .task {
                try? await Task.sleep(nanoseconds: 300_000_000)
                withAnimation(Motion.gentle) { isShown = true }
            }
            .accessibilityLabel("Loading")
    }
}

/// A number that counts through every value on the way to its target.
struct CountUpText: View, Animatable {
    var value: Double

    var animatableData: Double {
        get { value }
        set { value = newValue }
    }

    var body: some View {
        Text(Int(value.rounded()).formatted())
    }
}

struct PhotoChip: View {
    let text: String
    var symbol: String? = nil

    var body: some View {
        HStack(spacing: Space.xs) {
            if let symbol { Image(systemName: symbol) }
            Text(text)
        }
        .font(Typo.chip.monospacedDigit())
        .lineLimit(1)
        .minimumScaleFactor(0.7)
        .foregroundStyle(Theme.onFill)
        .padding(.horizontal, Space.s)
        .padding(.vertical, Space.xs)
        .background(Theme.scrim, in: Capsule())
    }
}

struct LogoMark: View {
    var size: CGFloat = 120

    var body: some View {
        ZStack {
            Circle()
                .trim(from: 0, to: 0.3)
                .stroke(Theme.accent, style: StrokeStyle(lineWidth: size * 0.06, lineCap: .round))
                .rotationEffect(.degrees(-80))
                .frame(width: size * 0.94, height: size * 0.94)
            RoundedRectangle(cornerRadius: size * 0.1, style: .continuous)
                .fill(Theme.textPrimary)
                .frame(width: size * 0.42, height: size * 0.56)
                .rotationEffect(.degrees(-10))
                .offset(x: -size * 0.1)
            RoundedRectangle(cornerRadius: size * 0.1, style: .continuous)
                .fill(Theme.accent)
                .overlay(
                    FlickArrow()
                        .stroke(Theme.onFill, style: StrokeStyle(lineWidth: size * 0.045, lineCap: .round, lineJoin: .round))
                        .padding(size * 0.1)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: size * 0.1, style: .continuous)
                        .stroke(Theme.background, lineWidth: size * 0.03)
                )
                .frame(width: size * 0.42, height: size * 0.56)
                .rotationEffect(.degrees(12))
                .offset(x: size * 0.1, y: size * 0.02)
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

private struct FlickArrow: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        let tip = CGPoint(x: rect.maxX, y: rect.minY + rect.height * 0.2)
        path.move(to: CGPoint(x: rect.minX, y: rect.maxY))
        path.addQuadCurve(to: tip, control: CGPoint(x: rect.minX, y: rect.minY + rect.height * 0.3))
        path.move(to: CGPoint(x: tip.x - rect.width * 0.4, y: tip.y - rect.height * 0.18))
        path.addLine(to: tip)
        path.addLine(to: CGPoint(x: tip.x - rect.width * 0.35, y: tip.y + rect.height * 0.24))
        return path
    }
}

struct Wordmark: View {
    var font: Font = .title2.bold()

    var body: some View {
        HStack(spacing: 0) {
            Text("Sixty").foregroundStyle(Theme.textPrimary)
            Text("Flick").foregroundStyle(Theme.accent)
        }
        .font(font)
        .lineLimit(1)
        .minimumScaleFactor(0.6)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("SixtyFlick")
        .accessibilityAddTraits(.isHeader)
    }
}

@MainActor
enum SystemSettings {
    static let url = URL(string: UIApplication.openSettingsURLString)!
}
