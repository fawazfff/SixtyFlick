import AVFoundation
import Foundation

/// Short generated tones. The ambient category respects the silent switch and mixes with music.
@MainActor
final class SoundService {
    enum Effect: CaseIterable {
        case flick, tick, success
    }

    private let store: StatsStore
    private var players: [Effect: AVAudioPlayer] = [:]

    init(store: StatsStore) {
        self.store = store
        try? AVAudioSession.sharedInstance().setCategory(.ambient)
    }

    func play(_ effect: Effect) {
        guard store.settings.sound else { return }
        if players[effect] == nil {
            players[effect] = try? AVAudioPlayer(data: Self.wave(for: effect))
        }
        guard let player = players[effect] else { return }
        player.currentTime = 0
        player.play()
    }

    private static func wave(for effect: Effect) -> Data {
        switch effect {
        case .flick: return wave(notes: [420], noteSeconds: 0.05, volume: 0.16)
        case .tick: return wave(notes: [880], noteSeconds: 0.05, volume: 0.12)
        case .success: return wave(notes: [523, 659, 784], noteSeconds: 0.13, volume: 0.18)
        }
    }

    /// A mono 16 bit WAV with a quick fade on every note.
    private static func wave(notes: [Double], noteSeconds: Double, volume: Double) -> Data {
        let rate = 44_100
        let perNote = Int(noteSeconds * Double(rate))
        var samples: [Int16] = []
        samples.reserveCapacity(perNote * notes.count)
        for note in notes {
            for index in 0..<perNote {
                let time = Double(index) / Double(rate)
                let position = Double(index) / Double(perNote)
                let attack = min(1.0, position / 0.05)
                let envelope = attack * (1.0 - position)
                let value = sin(2.0 * Double.pi * note * time) * envelope * volume
                samples.append(Int16(value * Double(Int16.max)))
            }
        }

        let byteCount = UInt32(samples.count * 2)
        var data = Data()
        func append32(_ value: UInt32) {
            withUnsafeBytes(of: value.littleEndian) { data.append(contentsOf: $0) }
        }
        func append16(_ value: UInt16) {
            withUnsafeBytes(of: value.littleEndian) { data.append(contentsOf: $0) }
        }
        data.append(contentsOf: Array("RIFF".utf8))
        append32(36 + byteCount)
        data.append(contentsOf: Array("WAVEfmt ".utf8))
        append32(16)
        append16(1)
        append16(1)
        append32(UInt32(rate))
        append32(UInt32(rate * 2))
        append16(2)
        append16(16)
        data.append(contentsOf: Array("data".utf8))
        append32(byteCount)
        for sample in samples { append16(UInt16(bitPattern: sample)) }
        return data
    }
}
