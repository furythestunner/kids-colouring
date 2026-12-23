import AVFoundation

/// Short sound effects. The files are made by tools/make_sounds.py.
/// Ambient audio: the iPad's silent switch mutes them, and other audio keeps playing.
/// The parent can turn them off in the parent area ("sound.on").
enum Sound: String {
    case tap, colour, undo, fill, erase, clear, twinkle, sticker, pop, fanfare, wake, giggle, toot

    /// The Hang panel on the drawing screen has two switches: effects (with the drawing voice) and music.
    /// Kept in "audio.effectsMuted" and "audio.musicMuted". The old single switch ("audio.muted") is copied to both once.
    static var effectsMuted: Bool { _ = Self.migrated; return UserDefaults.standard.bool(forKey: "audio.effectsMuted") }
    static var musicMuted: Bool { _ = Self.migrated; return UserDefaults.standard.bool(forKey: "audio.musicMuted") }
    /// Kept for the code that asks about the effects and the voice.
    static var muted: Bool { effectsMuted }

    static func setEffectsMuted(_ on: Bool) { UserDefaults.standard.set(on, forKey: "audio.effectsMuted") }
    static func setMusicMuted(_ on: Bool) { UserDefaults.standard.set(on, forKey: "audio.musicMuted") }

    private static let migrated: Void = {
        let d = UserDefaults.standard
        guard let old = d.object(forKey: "audio.muted") as? Bool else { return }
        d.set(old, forKey: "audio.effectsMuted")
        d.set(old, forKey: "audio.musicMuted")
        d.removeObject(forKey: "audio.muted")
    }()

    static var isOn: Bool { !effectsMuted && (UserDefaults.standard.object(forKey: "sound.on") as? Bool ?? true) }

    func play() { SoundBank.shared.play(rawValue) }

    /// The eraser's scrubbing: plays only while the finger moves on the screen, stops at once when it lifts.
    static func scrubMoving() { SoundBank.shared.scrubMoving() }
    static func scrubEnd() { SoundBank.shared.scrubEnd() }

    /// One note of the dot game; each new dot is a higher note.
    static func dot(_ index: Int) { SoundBank.shared.play("dot\(min(max(index, 0), 19))") }

    /// One note of a long way (the maze): the notes go up 7 steps and down again, so they never stay high.
    static func step(_ index: Int) {
        let i = max(index, 0) % 14
        dot(i <= 7 ? i : 14 - i)
    }
}

/// Keeps a few ready players per sound so quick repeats can overlap.
final class SoundBank {
    static let shared = SoundBank()

    private var players: [String: [AVAudioPlayer]] = [:]
    private var next: [String: Int] = [:]

    private init() {
        configureSession()
        let nc = NotificationCenter.default
        nc.addObserver(self, selector: #selector(handleInterruption(_:)),
                       name: AVAudioSession.interruptionNotification, object: nil)
        nc.addObserver(self, selector: #selector(handleRouteChange(_:)),
                       name: AVAudioSession.routeChangeNotification, object: nil)
        nc.addObserver(self, selector: #selector(handleMediaReset(_:)),
                       name: AVAudioSession.mediaServicesWereResetNotification, object: nil)
    }

    private func configureSession() {
        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.ambient, options: [.mixWithOthers])
        try? session.setActive(true)
    }

    func reactivateSession() {
        configureSession()
        Music.start()
    }

    @objc private func handleInterruption(_ note: Notification) {
        guard let raw = note.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt,
              let type = AVAudioSession.InterruptionType(rawValue: raw) else { return }
        DispatchQueue.main.async { [weak self] in
            if type == .began {
                self?.scrubEnd()
                Music.pause()
            } else {
                self?.reactivateSession()
            }
        }
    }

    @objc private func handleRouteChange(_ note: Notification) {
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            self.configureSession()
            if Music.isOn { Music.start() }
        }
    }

    @objc private func handleMediaReset(_ note: Notification) {
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            self.players.removeAll()
            self.next.removeAll()
            self.scrub?.stop()
            self.scrub = nil
            self.scrubUp = false
            self.configureSession()
            Music.resetAfterMediaReset()
        }
    }

    func play(_ name: String) {
        guard Sound.isOn else { return }
        if players[name] == nil {
            guard let url = Bundle.main.url(forResource: name, withExtension: "wav") else { return }
            let loaded = (0..<3).compactMap { _ -> AVAudioPlayer? in
                let p = try? AVAudioPlayer(contentsOf: url)
                p?.prepareToPlay()
                return p
            }
            guard !loaded.isEmpty else { return } // do not cache transient load failure forever
            players[name] = loaded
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
    private var scrubStop: DispatchWorkItem?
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
        scrubStop?.cancel()
        scrubStop = nil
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
        // Already fading out: the stop that is on its way must stay, or the loop would run on silently.
        guard let p = scrub, p.isPlaying, scrubUp else { return }
        scrubStop?.cancel()
        scrubUp = false
        p.setVolume(0, fadeDuration: 0.05)
        let stop = DispatchWorkItem { [weak self] in
            guard let self, !self.scrubUp else { return }
            p.pause()
            self.scrubStop = nil
        }
        scrubStop = stop
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.07, execute: stop)
    }
}
