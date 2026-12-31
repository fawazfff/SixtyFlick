import SwiftUI
import UIKit

enum Theme {
    static let background = Color(light: 0xF7F3EC, dark: 0x121110)
    static let surface = Color(light: 0xFFFFFF, dark: 0x1E1C1A)
    static let surfaceMuted = Color(light: 0xEFE8DC, dark: 0x2A2724)
    static let textPrimary = Color(light: 0x171512, dark: 0xF5F1EA)
    static let textSecondary = Color(light: 0x6B645A, dark: 0xA79E92)
    static let border = Color(light: 0xE3DACB, dark: 0x35312C)

    static let accent = Color(light: 0xFF6B1A, dark: 0xFF6B1A)
    static let primaryFill = Color(light: 0xC2410C, dark: 0xC2410C)
    /// Darker delete red so white button text passes 4.5 to 1.
    static let destructiveFill = Color(light: 0xC62A2F, dark: 0xC62A2F)
    static let destructiveText = Color(light: 0xC62A2F, dark: 0xE5484D)
    static let onFill = Color.white

    static let delete = Color(light: 0xE5484D, dark: 0xE5484D)
    static let keep = Color(light: 0x30A46C, dark: 0x30A46C)
    static let favourite = Color(light: 0xF5A524, dark: 0xF5A524)
    static let bossGold = Color(light: 0xE8B93E, dark: 0xE8B93E)

    /// Ink and paper that sit on photos or vivid fills, so they do not flip in dark mode.
    static let ink = Color(light: 0x171512, dark: 0x171512)
    static let stampBacking = Color.white.opacity(0.92)
    static let scrim = Color.black.opacity(0.62)

    static let chipSelected = Color(light: 0x171512, dark: 0xF5F1EA)
    static let onChipSelected = Color(light: 0xFFFFFF, dark: 0x171512)
}

enum Space {
    static let xs: CGFloat = 4
    static let s: CGFloat = 8
    static let m: CGFloat = 12
    static let l: CGFloat = 16
    static let xl: CGFloat = 20
    static let xxl: CGFloat = 24
    static let xxxl: CGFloat = 32
}

enum Radius {
    static let thumbnail: CGFloat = 12
    static let button: CGFloat = 16
    static let card: CGFloat = 24
    static let sheet: CGFloat = 28
}

enum Typo {
    static let screenTitle = Font.largeTitle.bold()
    static let hero = Font.system(.title, design: .rounded, weight: .bold).monospacedDigit()
    static let bigScore = Font.system(.largeTitle, design: .rounded, weight: .heavy).monospacedDigit()
    static let number = Font.system(.headline, design: .rounded, weight: .bold).monospacedDigit()
    static let label = Font.headline.weight(.semibold)
    static let body = Font.body
    static let secondary = Font.subheadline
    static let chip = Font.caption.weight(.semibold)
}

enum Motion {
    static let flingSeconds: Double = 0.28
    static let springBack = Animation.spring(response: 0.42, dampingFraction: 0.72)
    static let gentle = Animation.easeInOut(duration: 0.25)

    static func fling(reduceMotion: Bool) -> Animation {
        .easeOut(duration: reduceMotion ? 0.2 : flingSeconds)
    }

    static func settle(reduceMotion: Bool) -> Animation {
        reduceMotion ? .easeOut(duration: 0.2) : springBack
    }
}

extension Decision {
    var tint: Color {
        switch self {
        case .bin: return Theme.delete
        case .keep: return Theme.keep
        case .favourite: return Theme.favourite
        }
    }

    /// Amber is too light for white symbols or amber words.
    var onTint: Color { self == .favourite ? Theme.ink : Theme.onFill }
    var stampInk: Color { self == .favourite ? Theme.ink : tint }
}

extension Color {
    init(light: UInt32, dark: UInt32) {
        self.init(uiColor: UIColor { traits in
            UIColor(hex: traits.userInterfaceStyle == .dark ? dark : light)
        })
    }
}

extension UIColor {
    convenience init(hex: UInt32) {
        self.init(
            red: CGFloat((hex >> 16) & 0xFF) / 255,
            green: CGFloat((hex >> 8) & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255,
            alpha: 1
        )
    }
}

struct SoftShadow: ViewModifier {
    @Environment(\.colorScheme) private var colorScheme

    func body(content: Content) -> some View {
        content.shadow(color: Color.black.opacity(colorScheme == .dark ? 0 : 0.12), radius: 12, x: 0, y: 8)
    }
}

struct SurfaceCard: ViewModifier {
    func body(content: Content) -> some View {
        content
            .padding(Space.l)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.surface, in: RoundedRectangle(cornerRadius: Radius.card, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: Radius.card, style: .continuous)
                    .strokeBorder(Theme.border, lineWidth: 1)
            )
    }
}

extension View {
    func softShadow() -> some View { modifier(SoftShadow()) }
    func surfaceCard() -> some View { modifier(SurfaceCard()) }
    func screenBackground() -> some View {
        background(Theme.background.ignoresSafeArea())
    }
}
