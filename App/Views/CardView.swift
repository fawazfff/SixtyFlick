import AVFoundation
import SwiftUI
import UIKit

struct CardView: View {
    let item: GalleryItem
    let isBoss: Bool
    var art: RoundViewModel.CardArt? = nil
    var player: AVPlayer? = nil
    var onSkip: (() -> Void)? = nil

    private var shape: RoundedRectangle {
        RoundedRectangle(cornerRadius: Radius.card, style: .continuous)
    }

    var body: some View {
        picture
            .overlay(alignment: .bottom) { details }
            .overlay(alignment: .top) { chips }
            .overlay { loadState }
            .clipShape(shape)
            .overlay {
                shape.strokeBorder(isBoss ? Theme.bossGold : Theme.border, lineWidth: isBoss ? 3 : 1)
            }
            .contentShape(shape)
    }

    @ViewBuilder
    private var picture: some View {
        if let scene = item.sampleScene {
            SampleSceneView(scene: scene)
        } else {
            Theme.surfaceMuted
                .overlay {
                    if let image = art?.image {
                        Image(uiImage: image).resizable().scaledToFill()
                    }
                }
                .overlay {
                    if let player { PlayerLayerView(player: player) }
                }
                .clipped()
        }
    }

    private var chips: some View {
        HStack(alignment: .top) {
            if isBoss {
                Text("BOSS")
                    .font(Typo.chip.weight(.heavy))
                    .foregroundStyle(Theme.ink)
                    .padding(.horizontal, Space.m)
                    .padding(.vertical, Space.xs)
                    .background(Theme.bossGold, in: Capsule())
            }
            Spacer()
            if item.kind == .video {
                PhotoChip(text: Format.duration(item.duration), symbol: "play.fill")
            }
        }
        .padding(Space.l)
    }

    private var details: some View {
        HStack(alignment: .center, spacing: Space.s) {
            VStack(alignment: .leading, spacing: Space.xs) {
                Text(item.heading)
                    .font(Typo.label)
                    .lineLimit(2)
                    .minimumScaleFactor(0.7)
                HStack(spacing: Space.s) {
                    PhotoChip(text: item.sizeText)
                    if item.kind == .screenshot || item.kind == .livePhoto {
                        PhotoChip(text: item.kind.title)
                    }
                }
            }
            Spacer(minLength: 0)
        }
        .foregroundStyle(Theme.onFill)
        .padding(Space.l)
        .frame(maxWidth: .infinity)
        .background(Theme.scrim)
    }

    @ViewBuilder
    private var loadState: some View {
        if let art, art.isDownloading || art.failed {
            VStack(spacing: Space.s) {
                if art.failed {
                    Text("This one did not load. It is safe in Photos.")
                } else {
                    ProgressView().tint(Theme.onFill)
                    Text("Downloading from iCloud")
                }
                if let onSkip {
                    Button(action: onSkip) {
                        Text("Skip")
                            .font(Typo.label)
                            .foregroundStyle(Theme.ink)
                            .padding(.horizontal, Space.xxl)
                            .frame(minHeight: 44)
                            .background(Theme.stampBacking, in: Capsule())
                    }
                    .buttonStyle(PressStyle())
                }
            }
            .font(Typo.secondary)
            .multilineTextAlignment(.center)
            .foregroundStyle(Theme.onFill)
            .padding(Space.l)
            .background(Theme.scrim, in: RoundedRectangle(cornerRadius: Radius.button, style: .continuous))
            .padding(Space.xl)
        }
    }
}

struct PlayerLayerView: UIViewRepresentable {
    let player: AVPlayer

    final class PlayerView: UIView {
        override class var layerClass: AnyClass { AVPlayerLayer.self }
        var playerLayer: AVPlayerLayer { layer as! AVPlayerLayer }
    }

    func makeUIView(context: Context) -> PlayerView {
        let view = PlayerView()
        view.isUserInteractionEnabled = false
        view.playerLayer.videoGravity = .resizeAspectFill
        view.playerLayer.player = player
        return view
    }

    func updateUIView(_ view: PlayerView, context: Context) {
        if view.playerLayer.player !== player { view.playerLayer.player = player }
    }

    static func dismantleUIView(_ view: PlayerView, coordinator: ()) {
        view.playerLayer.player = nil
    }
}
