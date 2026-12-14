import AVFoundation

/// Short sound effects. The files are made by tools/make_sounds.py.
/// Ambient audio: the iPad's silent switch mutes them, and other audio keeps playing.
/// The parent can turn them off in the parent area ("sound.on").
enum Sound: String {
    case tap, colour, undo, fill, erase, clear, twinkle, sticker, pop, fanfare

    static var isOn: Bool { AudioMaster.isOn && (UserDefaults.standard.object(forKey: "sound.on") as? Bool ?? true) }

    func play() { SoundBank.shared.play(rawValue) }

    /// One note of the dot game; each new dot is a higher note.
    static func dot(_ index: Int) { SoundBank.shared.play("dot\(min(max(index, 0), 19))") }
}

/// Keeps a few ready players per sound so quick repeats can overlap.
final class SoundBank {
    static let shared = SoundBank()

    private var players: [String: [AVAudioPlayer]] = [:]
    private var next: [String: Int] = [:]

    private init() {
        try? AVAudioSession.sharedInstance().setCategory(.ambient, options: [.mixWithOthers])
        try? AVAudioSession.sharedInstance().setActive(true)
    }

    func play(_ name: String) {
        guard Sound.isOn else { return }
        if players[name] == nil {
            guard let url = Bundle.main.url(forResource: name, withExtension: "wav") else { return }
            players[name] = (0..<3).compactMap { _ in
                let p = try? AVAudioPlayer(contentsOf: url)
                p?.prepareToPlay()
                return p
            }
        }
        guard let list = players[name], !list.isEmpty else { return }
        let i = (next[name] ?? 0) % list.count
        next[name] = i + 1
        let p = list[i]
        p.currentTime = 0
        p.play()
    }
}

/// The speaker button's master switch ("audio.on", saved): off mutes music, effects and voice.
enum AudioMaster {
    static var isOn: Bool { UserDefaults.standard.object(forKey: "audio.on") as? Bool ?? true }
}
