import SwiftUI

/// Built in cards with made up sizes. They never touch the real library.
enum SampleDeck {
    static func cards(limit: Int) -> [GalleryItem] {
        Array(all.prefix(limit))
    }

    static let tutorialBin = make(100, "Old screenshot", .chat, .screenshot, 1.8)
    static let tutorialKeep = make(101, "Beach sunset", .beach, .photo, 4.2)
    static let tutorialFavourite = make(102, "Best dog", .pet, .photo, 3.6)

    static let all: [GalleryItem] = [
        make(0, "Beach sunset", .beach, .photo, 4.2),
        make(1, "Old screenshot", .chat, .screenshot, 1.8),
        make(2, "Blurry concert", .concert, .video, 86, seconds: 34),
        make(3, "Coffee receipt", .receipt, .photo, 2.4),
        make(4, "Mountain walk", .mountain, .photo, 5.1),
        make(5, "Map to the station", .map, .screenshot, 2.2),
        make(6, "Big video", .party, .video, 240, seconds: 142),
        make(7, "Lunch again", .plate, .photo, 3.3),
        make(8, "Best dog", .pet, .livePhoto, 6.8),
        make(9, "Wifi password", .note, .screenshot, 0.9),
        make(10, "City at night", .city, .photo, 4.9),
        make(11, "Same lunch, take two", .plate, .photo, 3.4),
        make(12, "Forest path", .forest, .livePhoto, 7.2),
        make(13, "Group chat joke", .chat, .screenshot, 1.4),
        make(14, "Birthday cake", .party, .video, 64, seconds: 21),
        make(15, "Parking ticket", .receipt, .photo, 2.1),
        make(16, "Morning swim", .beach, .photo, 4.4),
        make(17, "Shopping list", .note, .screenshot, 0.7),
        make(18, "Dog asleep", .pet, .photo, 3.9),
        make(19, "Summit view", .mountain, .photo, 5.6),
        make(20, "Rooftop view", .city, .photo, 4.1),
        make(21, "Encore, too loud", .concert, .video, 118, seconds: 58),
        make(22, "Wrong turn", .map, .screenshot, 2.0),
        make(23, "Autumn trees", .forest, .photo, 5.3),
        make(24, "Delivery update", .chat, .screenshot, 1.2),
        make(25, "Dinner plate", .plate, .photo, 3.1),
        make(26, "Old invoice", .receipt, .photo, 1.9),
        make(27, "Waves", .beach, .video, 47, seconds: 16),
        make(28, "Ridge at noon", .mountain, .livePhoto, 6.4),
        make(29, "Meeting notes", .note, .screenshot, 1.1)
    ]

    private static func make(
        _ index: Int,
        _ title: String,
        _ scene: SampleScene,
        _ kind: MediaKind,
        _ megabytes: Double,
        seconds: Double = 0
    ) -> GalleryItem {
        GalleryItem(
            id: "sample-\(index)",
            kind: kind,
            date: nil,
            duration: seconds,
            bytes: Int64(megabytes * Format.bytesPerMB),
            sampleTitle: title,
            sampleScene: scene
        )
    }
}

private enum Paint {
    static let sky = Color(light: 0x8FD3E8, dark: 0x8FD3E8)
    static let peach = Color(light: 0xFFC48C, dark: 0xFFC48C)
    static let sun = Color(light: 0xFF8A3D, dark: 0xFF8A3D)
    static let sea = Color(light: 0x2E7F9E, dark: 0x2E7F9E)
    static let sand = Color(light: 0xF2DDB0, dark: 0xF2DDB0)
    static let night = Color(light: 0x22263F, dark: 0x22263F)
    static let slate = Color(light: 0x4B5573, dark: 0x4B5573)
    static let stone = Color(light: 0x7C8797, dark: 0x7C8797)
    static let snow = Color(light: 0xFAFAF7, dark: 0xFAFAF7)
    static let paper = Color(light: 0xF3EFE6, dark: 0xF3EFE6)
    static let line = Color(light: 0xC9C1B2, dark: 0xC9C1B2)
    static let leaf = Color(light: 0x3E8E5A, dark: 0x3E8E5A)
    static let moss = Color(light: 0x24613C, dark: 0x24613C)
    static let mint = Color(light: 0xCDE8CF, dark: 0xCDE8CF)
    static let bark = Color(light: 0x7A4E2D, dark: 0x7A4E2D)
    static let fur = Color(light: 0xD99A5B, dark: 0xD99A5B)
    static let red = Color(light: 0xE2574C, dark: 0xE2574C)
    static let yellow = Color(light: 0xF6C445, dark: 0xF6C445)
    static let pink = Color(light: 0xF29CB7, dark: 0xF29CB7)
    static let blue = Color(light: 0x3D7DD8, dark: 0x3D7DD8)
    static let dark = Color(light: 0x171512, dark: 0x171512)
}

/// Positions run from 0 to 1 across the card. Circle radii are a share of the width.
private struct Painter {
    let context: GraphicsContext
    let size: CGSize

    func rect(_ x: Double, _ y: Double, _ w: Double, _ h: Double, _ color: Color, radius: Double = 0) {
        let frame = CGRect(x: x * size.width, y: y * size.height, width: w * size.width, height: h * size.height)
        context.fill(Path(roundedRect: frame, cornerRadius: radius * size.width), with: .color(color))
    }

    func circle(_ x: Double, _ y: Double, _ r: Double, _ color: Color) {
        let radius = r * size.width
        let frame = CGRect(x: x * size.width - radius, y: y * size.height - radius, width: radius * 2, height: radius * 2)
        context.fill(Path(ellipseIn: frame), with: .color(color))
    }

    func shape(_ points: [(Double, Double)], _ color: Color) {
        var path = Path()
        for (index, point) in points.enumerated() {
            let place = CGPoint(x: point.0 * size.width, y: point.1 * size.height)
            if index == 0 { path.move(to: place) } else { path.addLine(to: place) }
        }
        path.closeSubpath()
        context.fill(path, with: .color(color))
    }
}

struct SampleSceneView: View {
    let scene: SampleScene

    var body: some View {
        Canvas { context, size in
            Self.draw(scene, Painter(context: context, size: size))
        }
        .accessibilityHidden(true)
    }

    private static func draw(_ scene: SampleScene, _ p: Painter) {
        switch scene {
        case .beach: beach(p)
        case .mountain: mountain(p)
        case .chat: chat(p)
        case .map: map(p)
        case .receipt: receipt(p)
        case .plate: plate(p)
        case .city: city(p)
        case .concert: concert(p)
        case .forest: forest(p)
        case .note: note(p)
        case .pet: pet(p)
        case .party: party(p)
        }
    }

    private static func beach(_ p: Painter) {
        p.rect(0, 0, 1, 1, Paint.peach)
        p.circle(0.5, 0.46, 0.2, Paint.sun)
        p.rect(0, 0.48, 1, 0.3, Paint.sea)
        p.rect(0.36, 0.54, 0.28, 0.015, Paint.peach, radius: 0.01)
        p.rect(0.42, 0.6, 0.16, 0.015, Paint.peach, radius: 0.01)
        p.shape([(0, 0.76), (1, 0.7), (1, 1), (0, 1)], Paint.sand)
        p.shape([(0.18, 0.62), (0.4, 0.74), (0.02, 0.76)], Paint.red)
        p.rect(0.205, 0.7, 0.015, 0.14, Paint.bark)
    }

    private static func mountain(_ p: Painter) {
        p.rect(0, 0, 1, 1, Paint.sky)
        p.circle(0.78, 0.18, 0.1, Paint.yellow)
        p.shape([(0.35, 0.8), (0.75, 0.3), (1.2, 0.8)], Paint.slate)
        p.shape([(-0.2, 0.8), (0.32, 0.22), (0.8, 0.8)], Paint.stone)
        p.shape([(0.32, 0.22), (0.437, 0.36), (0.36, 0.34), (0.3, 0.39), (0.194, 0.36)], Paint.snow)
        p.rect(0, 0.72, 1, 0.28, Paint.leaf)
        p.shape([(0.44, 0.72), (0.5, 0.72), (0.7, 1), (0.36, 1)], Paint.sand)
    }

    private static func chat(_ p: Painter) {
        p.rect(0, 0, 1, 1, Paint.snow)
        p.rect(0, 0, 1, 0.13, Paint.paper)
        p.circle(0.14, 0.065, 0.055, Paint.pink)
        p.rect(0.24, 0.05, 0.3, 0.028, Paint.line, radius: 0.02)
        p.rect(0.06, 0.2, 0.56, 0.09, Paint.paper, radius: 0.05)
        p.rect(0.38, 0.33, 0.56, 0.13, Paint.blue, radius: 0.05)
        p.rect(0.06, 0.5, 0.42, 0.08, Paint.paper, radius: 0.05)
        p.rect(0.5, 0.62, 0.44, 0.08, Paint.blue, radius: 0.05)
        p.rect(0.44, 0.365, 0.42, 0.016, Paint.snow, radius: 0.01)
        p.rect(0.44, 0.405, 0.3, 0.016, Paint.snow, radius: 0.01)
        p.rect(0.12, 0.237, 0.38, 0.016, Paint.line, radius: 0.01)
        p.rect(0.12, 0.532, 0.26, 0.016, Paint.line, radius: 0.01)
        p.rect(0.56, 0.652, 0.3, 0.016, Paint.snow, radius: 0.01)
    }

    private static func map(_ p: Painter) {
        p.rect(0, 0, 1, 1, Paint.paper)
        p.rect(0.06, 0.06, 0.34, 0.24, Paint.mint, radius: 0.03)
        p.shape([(0.6, 0), (1, 0), (1, 0.34)], Paint.sky)
        p.rect(0, 0.36, 1, 0.05, Paint.snow)
        p.rect(0.46, 0, 0.07, 1, Paint.snow)
        p.rect(0, 0.68, 1, 0.05, Paint.snow)
        p.rect(0.6, 0.46, 0.32, 0.17, Paint.line, radius: 0.02)
        p.rect(0.08, 0.46, 0.3, 0.17, Paint.line, radius: 0.02)
        p.rect(0.48, 0.38, 0.03, 0.33, Paint.blue)
        p.rect(0.48, 0.69, 0.36, 0.025, Paint.blue)
        p.shape([(0.76, 0.62), (0.92, 0.62), (0.84, 0.71)], Paint.red)
        p.circle(0.84, 0.6, 0.085, Paint.red)
        p.circle(0.84, 0.6, 0.035, Paint.snow)
    }

    private static func receipt(_ p: Painter) {
        p.rect(0, 0, 1, 1, Paint.bark)
        p.rect(0.22, 0.1, 0.56, 0.74, Paint.snow, radius: 0.01)
        p.rect(0.36, 0.16, 0.28, 0.03, Paint.dark)
        for row in 0..<6 {
            let y = 0.26 + Double(row) * 0.06
            p.rect(0.28, y, 0.24, 0.014, Paint.line)
            p.rect(0.62, y, 0.1, 0.014, Paint.line)
        }
        p.rect(0.28, 0.64, 0.44, 0.006, Paint.dark)
        p.rect(0.28, 0.68, 0.16, 0.026, Paint.dark)
        p.rect(0.58, 0.68, 0.14, 0.026, Paint.dark)
    }

    private static func plate(_ p: Painter) {
        p.rect(0, 0, 1, 1, Paint.red)
        p.circle(0.5, 0.48, 0.38, Paint.snow)
        p.circle(0.5, 0.48, 0.29, Paint.paper)
        p.circle(0.42, 0.44, 0.13, Paint.yellow)
        p.circle(0.42, 0.44, 0.06, Paint.sun)
        p.circle(0.62, 0.45, 0.08, Paint.leaf)
        p.circle(0.58, 0.55, 0.09, Paint.moss)
        p.rect(0.32, 0.55, 0.18, 0.05, Paint.bark, radius: 0.03)
    }

    private static func city(_ p: Painter) {
        p.rect(0, 0, 1, 1, Paint.night)
        p.circle(0.76, 0.17, 0.09, Paint.sand)
        let towers: [(Double, Double, Double)] = [(0.02, 0.44, 0.2), (0.24, 0.3, 0.18), (0.44, 0.5, 0.22), (0.68, 0.36, 0.16), (0.86, 0.52, 0.14)]
        for (index, tower) in towers.enumerated() {
            p.rect(tower.0, tower.1, tower.2, 1 - tower.1, index % 2 == 0 ? Paint.slate : Paint.stone)
            for row in 0..<5 {
                for column in 0..<2 where (row + column + index) % 3 != 0 {
                    let x = tower.0 + tower.2 * (0.2 + Double(column) * 0.4)
                    p.rect(x, tower.1 + 0.04 + Double(row) * 0.07, tower.2 * 0.2, 0.026, Paint.yellow)
                }
            }
        }
    }

    private static func concert(_ p: Painter) {
        p.rect(0, 0, 1, 1, Paint.night)
        p.shape([(0.2, 0), (0.28, 0), (0.55, 0.7), (0.15, 0.7)], Paint.slate)
        p.shape([(0.72, 0), (0.8, 0), (0.88, 0.7), (0.48, 0.7)], Paint.slate)
        p.rect(0.12, 0.62, 0.76, 0.1, Paint.red)
        p.circle(0.5, 0.42, 0.055, Paint.peach)
        p.rect(0.44, 0.47, 0.12, 0.16, Paint.yellow, radius: 0.03)
        for index in 0..<7 {
            p.circle(0.04 + Double(index) * 0.155, index % 2 == 0 ? 0.84 : 0.81, 0.1, Paint.dark)
        }
        p.rect(0, 0.86, 1, 0.14, Paint.dark)
    }

    private static func forest(_ p: Painter) {
        p.rect(0, 0, 1, 1, Paint.mint)
        p.rect(0, 0.68, 1, 0.32, Paint.leaf)
        p.shape([(0.46, 0.68), (0.54, 0.68), (0.78, 1), (0.26, 1)], Paint.sand)
        let trees: [(Double, Double)] = [(0.14, 0.2), (0.34, 0.32), (0.68, 0.3), (0.88, 0.16)]
        for tree in trees {
            p.rect(tree.0 - 0.02, 0.6, 0.04, 0.14, Paint.bark)
            p.shape([(tree.0, tree.1), (tree.0 + 0.15, 0.48), (tree.0 - 0.15, 0.48)], Paint.moss)
            p.shape([(tree.0, tree.1 + 0.14), (tree.0 + 0.18, 0.64), (tree.0 - 0.18, 0.64)], Paint.moss)
        }
    }

    private static func note(_ p: Painter) {
        p.rect(0, 0, 1, 1, Paint.yellow)
        p.rect(0.1, 0.12, 0.8, 0.7, Paint.snow, radius: 0.04)
        p.rect(0.18, 0.19, 0.4, 0.035, Paint.dark, radius: 0.01)
        for row in 0..<6 {
            let y = 0.3 + Double(row) * 0.075
            p.circle(0.21, y + 0.01, 0.022, row < 3 ? Paint.leaf : Paint.line)
            p.rect(0.28, y, row % 2 == 0 ? 0.5 : 0.36, 0.02, Paint.line, radius: 0.01)
        }
    }

    private static func pet(_ p: Painter) {
        p.rect(0, 0, 1, 1, Paint.mint)
        p.rect(0.2, 0.68, 0.6, 0.4, Paint.fur, radius: 0.2)
        p.circle(0.5, 0.48, 0.27, Paint.fur)
        p.shape([(0.26, 0.3), (0.14, 0.56), (0.34, 0.46)], Paint.bark)
        p.shape([(0.74, 0.3), (0.86, 0.56), (0.66, 0.46)], Paint.bark)
        p.circle(0.5, 0.56, 0.13, Paint.snow)
        p.circle(0.4, 0.44, 0.032, Paint.dark)
        p.circle(0.6, 0.44, 0.032, Paint.dark)
        p.circle(0.5, 0.52, 0.042, Paint.dark)
        p.rect(0.46, 0.59, 0.08, 0.05, Paint.pink, radius: 0.04)
        p.rect(0.28, 0.7, 0.44, 0.035, Paint.red, radius: 0.02)
    }

    private static func party(_ p: Painter) {
        p.rect(0, 0, 1, 1, Paint.pink)
        p.circle(0.2, 0.2, 0.1, Paint.blue)
        p.circle(0.5, 0.14, 0.1, Paint.yellow)
        p.circle(0.8, 0.22, 0.1, Paint.red)
        p.rect(0.197, 0.27, 0.006, 0.18, Paint.snow)
        p.rect(0.497, 0.21, 0.006, 0.16, Paint.snow)
        p.rect(0.797, 0.29, 0.006, 0.16, Paint.snow)
        p.rect(0.28, 0.46, 0.44, 0.12, Paint.snow, radius: 0.03)
        p.rect(0.18, 0.57, 0.64, 0.15, Paint.bark, radius: 0.03)
        p.rect(0.18, 0.57, 0.64, 0.035, Paint.snow, radius: 0.02)
        for x in [0.38, 0.49, 0.6] {
            p.rect(x, 0.39, 0.02, 0.07, Paint.blue)
            p.circle(x + 0.01, 0.38, 0.018, Paint.sun)
        }
        p.rect(0, 0.72, 1, 0.28, Paint.slate)
    }
}
