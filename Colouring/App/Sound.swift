import AVFoundation

/// Short sound effects. The files are made by tools/make_sounds.py.
/// Ambient audio: the iPad's silent switch mutes them, and other audio keeps playing.
/// The parent can turn them off in the parent area ("sound.on").
enum Sound: String {
    case tap, colour, undo, fill, erase, clear, twinkle, sticker, pop, fanfare

    /// The Hang panel on the drawing screen has two switches: effects (with the drawing voice) and music.
    /// Kept in "audio.effectsMuted" and "audio.musicMuted". The old single switch ("audio.muted") is copied to both once.
    static var effectsMuted: Bool { migrate(); return UserDefaults.standard.bool(forKey: "audio.effectsMuted") }
    static var musicMuted: Bool { migrate(); return UserDefaults.standard.bool(forKey: "audio.musicMuted") }
    /// Kept for the code that asks about the effects and the voice.
    static var muted: Bool { effectsMuted }

    static func setEffectsMuted(_ on: Bool) { UserDefaults.standard.set(on, forKey: "audio.effectsMuted") }
    static func setMusicMuted(_ on: Bool) { UserDefaults.standard.set(on, forKey: "audio.musicMuted") }

    private static func migrate() {
        let d = UserDefaults.standard
        guard let old = d.object(forKey: "audio.muted") as? Bool else { return }
        d.set(old, forKey: "audio.effectsMuted")
        d.set(old, forKey: "audio.musicMuted")
        d.removeObject(forKey: "audio.muted")
    }

    static var isOn: Bool { !effectsMuted && (UserDefaults.standard.object(forKey: "sound.on") as? Bool ?? true) }

    func play() { SoundBank.shared.play(rawValue) }

    /// The eraser's scrubbing: plays only while the finger moves on the screen, stops at once when it lifts.
    static func scrubMoving() { SoundBank.shared.scrubMoving() }
    static func scrubEnd() { SoundBank.shared.scrubEnd() }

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

    // MARK: Scrub loop (eraser)

    private var scrub: AVAudioPlayer?
    private var scrubIdle: DispatchWorkItem?
    private var scrubUp = false // our own flag: the player's volume reads are not reliable during a fade

    /// Called on touch down and on every move: the loop fades in, and fades out if no move comes for 0.15 s.
    func scrubMoving() {
        guard Sound.isOn else { return }
        if scrub == nil, let url = Bundle.main.url(forResource: "scrub", withExtension: "wav") {
            scrub = try? AVAudioPlayer(contentsOf: url)
            scrub?.numberOfLoops = -1
            scrub?.prepareToPlay()
        }
        guard let p = scrub else { return }
        scrubIdle?.cancel()
        if !p.isPlaying {
            p.volume = 0
            p.play()
            scrubUp = false
        }
        if !scrubUp {
            scrubUp = true
            p.setVolume(1, fadeDuration: 0.03)
        }
        let work = DispatchWorkItem { [weak self] in self?.scrubEnd() }
        scrubIdle = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.15, execute: work)
    }

    /// Finger lifted, stroke cancelled or finger still: fade out in 0.05 s and stop.
    func scrubEnd() {
        scrubIdle?.cancel()
        scrubIdle = nil
        guard let p = scrub, p.isPlaying, scrubUp else { return }
        scrubUp = false
        p.setVolume(0, fadeDuration: 0.05)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.07) { [weak self] in
            if self?.scrubUp == false { p.pause() }
        }
    }
}
