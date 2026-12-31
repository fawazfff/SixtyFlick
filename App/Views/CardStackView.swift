import SwiftUI

@MainActor
struct CardStackView: View {
    let model: RoundViewModel

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var drag: CGSize = .zero
    @State private var hasCrossed = false

    var body: some View {
        GeometryReader { geometry in
            ZStack {
                ForEach(model.stack) { entry in
                    card(entry, size: geometry.size)
                }
            }
            .frame(width: geometry.size.width, height: geometry.size.height)
        }
        .onChange(of: model.top?.id) { _, _ in
            drag = .zero
            hasCrossed = false
        }
        .onChange(of: model.phase) { _, _ in
            guard !model.acceptsInput, drag != .zero else { return }
            withAnimation(Motion.settle(reduceMotion: reduceMotion)) { drag = .zero }
        }
    }

    // MARK: One card

    private func card(_ entry: RoundViewModel.StackEntry, size: CGSize) -> some View {
        let isTop = entry.flight == nil && entry.depth == 0
        let pose = self.pose(entry, size: size)
        return CardView(
            item: entry.item,
            isBoss: entry.item.id == model.bossID,
            art: model.art[entry.item.id],
            player: model.players[entry.item.id],
            onSkip: skipAction(isTop: isTop)
        )
        .overlay { stamps(entry, isTop: isTop) }
        .overlay {
            RoundedRectangle(cornerRadius: Radius.card, style: .continuous)
                .fill(Color.black.opacity(pose.dim))
                .allowsHitTesting(false)
        }
        .softShadow()
        .scaleEffect(pose.scale, anchor: .bottom)
        .rotationEffect(.degrees(pose.angle), anchor: .bottom)
        .offset(pose.offset)
        .opacity(pose.opacity)
        .animation(Motion.fling(reduceMotion: reduceMotion), value: entry.flight?.token)
        .animation(Motion.settle(reduceMotion: reduceMotion), value: entry.depth)
        .gesture(dragGesture(entry.item))
        .allowsHitTesting(isTop)
        .zIndex(entry.flight == nil ? -Double(entry.depth) : 1)
        .transition(.asymmetric(insertion: insertion(size), removal: .identity))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(spokenLabel(entry.item))
        .accessibilityActions {
            Button("Bin") { model.decide(.bin) }
            Button("Keep") { model.decide(.keep) }
            Button("Favourite") { model.decide(.favourite) }
            if model.canSkip {
                Button("Skip") { model.skip() }
            }
        }
        .accessibilityHidden(!isTop)
    }

    private func skipAction(isTop: Bool) -> (() -> Void)? {
        guard isTop, model.canSkip else { return nil }
        return { model.skip() }
    }

    private func spokenLabel(_ item: GalleryItem) -> String {
        item.id == model.bossID ? "Boss card, \(item.spokenLabel)" : item.spokenLabel
    }

    @ViewBuilder
    private func stamps(_ entry: RoundViewModel.StackEntry, isTop: Bool) -> some View {
        if let decision = entry.flight?.decision {
            StampView(decision: decision).padding(Space.xl)
        } else if isTop, let stamp = dragStamp {
            StampView(decision: stamp.decision)
                .padding(Space.xl)
                .opacity(stamp.opacity)
        }
    }

    /// The stamp follows the same directions as the commit rule.
    private struct DragStamp {
        let decision: Decision
        let opacity: Double
    }

    private var dragStamp: DragStamp? {
        let width = Double(drag.width)
        let height = Double(drag.height)
        if height < 0, abs(width) < 60, -height > abs(width) {
            return DragStamp(decision: .favourite, opacity: min(1, -height / 90))
        }
        if width == 0 { return nil }
        let decision: Decision = width < 0 ? .bin : .keep
        return DragStamp(decision: decision, opacity: min(1, abs(width) / 110))
    }

    // MARK: Position

    private struct Pose {
        var offset: CGSize = .zero
        var angle: Double = 0
        var scale: CGFloat = 1
        var dim: Double = 0
        var opacity: Double = 1
    }

    private func pose(_ entry: RoundViewModel.StackEntry, size: CGSize) -> Pose {
        var pose = Pose()
        if let flight = entry.flight {
            pose.offset = exitOffset(flight.decision, drift: flight.drift, size: size)
            pose.angle = exitAngle(flight.decision)
            pose.opacity = reduceMotion || flight.decision == nil ? 0 : 1
        } else if entry.depth == 0 {
            pose.offset = drag
            pose.angle = reduceMotion ? 0 : max(-14, min(14, Double(drag.width) / 24))
        } else {
            let pull = max(abs(drag.width) / 110, max(0, -drag.height) / 90)
            let level = CGFloat(entry.depth) - min(1, pull)
            pose.scale = 1 - 0.04 * level
            pose.offset = CGSize(width: 0, height: 10 * level)
            pose.dim = 0.1 * Double(level)
        }
        return pose
    }

    private func exitOffset(_ decision: Decision?, drift: CGFloat, size: CGSize) -> CGSize {
        let across: CGFloat = reduceMotion ? 60 : size.width * 1.6
        let up: CGFloat = reduceMotion ? 60 : size.height * 1.8
        switch decision {
        case .bin: return CGSize(width: -across, height: drift * 1.6)
        case .keep: return CGSize(width: across, height: drift * 1.6)
        case .favourite: return CGSize(width: 0, height: -up)
        case nil: return CGSize(width: 0, height: 40)
        }
    }

    private func exitAngle(_ decision: Decision?) -> Double {
        if reduceMotion { return 0 }
        switch decision {
        case .bin: return -18
        case .keep: return 18
        case .favourite, nil: return 0
        }
    }

    /// Only an undone card flies in. New cards simply appear at the back.
    private func insertion(_ size: CGSize) -> AnyTransition {
        guard let decision = model.returningFrom else { return .identity }
        if reduceMotion { return .opacity }
        let from = exitOffset(decision, drift: 0, size: size)
        return .offset(x: from.width, y: from.height)
    }

    // MARK: Drag

    private func dragGesture(_ item: GalleryItem) -> some Gesture {
        DragGesture(minimumDistance: 2)
            .onChanged { value in
                guard model.acceptsInput, model.top?.id == item.id else { return }
                model.beginIfReady()
                drag = value.translation
                let isPast = GameEngine.swipe(
                    width: value.translation.width,
                    height: value.translation.height,
                    predictedWidth: 0
                ) != nil
                if isPast && !hasCrossed {
                    hasCrossed = true
                    model.crossedThreshold()
                }
            }
            .onEnded { value in
                guard model.acceptsInput, model.top?.id == item.id else { return }
                hasCrossed = false
                let decision = GameEngine.swipe(
                    width: value.translation.width,
                    height: value.translation.height,
                    predictedWidth: value.predictedEndTranslation.width
                )
                if let decision {
                    model.decide(decision, drift: value.translation.height)
                    drag = .zero
                } else {
                    withAnimation(Motion.settle(reduceMotion: reduceMotion)) { drag = .zero }
                }
            }
    }
}
