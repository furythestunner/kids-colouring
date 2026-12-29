import AVFoundation

/// Short sound effects, always in the app. The files are made by tools/make_sounds.py. The newer ones are in `PackSound`.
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

    static func setEffectsMuted(_ on: Bool) {
        UserDefaults.standard.set(on, forKey: "audio.effectsMuted")
        SoundBank.shared.refreshBackground()
    }
    static func setMusicMuted(_ on: Bool) { UserDefaults.standard.set(on, forKey: "audio.musicMuted") }

    private static let migrated: Void = {
        let d = UserDefaults.standard
        guard let old = d.object(forKey: "audio.muted") as? Bool else { return }
        d.set(old, forKey: "audio.effectsMuted")
        d.set(old, forKey: "audio.musicMuted")
        d.removeObject(forKey: "audio.muted")
    }()

    static var isOn: Bool { !effectsMuted && (UserDefaults.standard.object(forKey: "sound.on") as? Bool ?? true) }

    func play() {
        if let newer, newer.play() { return }
        SoundBank.shared.play(rawValue)
    }

    /// The sound of the pack that takes the place of this one everywhere, once it is on the iPad.
    private var newer: PackSound? {
        switch self {
        case .tap: return .tap
        case .pop: return .pop
        case .colour: return .colour
        case .undo: return .undo
        case .clear: return .bin
        case .twinkle: return .twinkle
        case .fill: return .storyFill
        case .erase: return .eraseTap
        case .sticker: return .sticker
        case .fanfare: return .fanfare
        default: return nil
        }
    }

    /// The scratch picture: like a drawing tool, each tool has its own. false: the sound is not on the iPad.
    static func rub(_ tool: ScratchTool, hold: Double = 0.15) -> Bool {
        SoundBank.shared.moving("rub_\(tool.rawValue)", tool.sound.url, hold: hold)
    }

    /// The sound of a drawing tool: plays only while the finger moves on the screen, stops at once when it lifts.
    /// false: this tool has no such sound.
    @discardableResult
    static func stroke(_ tool: Tool) -> Bool { SoundBank.shared.strokeMoving(tool) }

    /// The child picks a tool: a short piece of its own sound. false: it has none.
    static func picked(_ tool: Tool) -> Bool {
        SoundBank.shared.scrubEnd()
        return tool.tapSound?.play() ?? (tool.strokeSound?.url != nil && SoundBank.shared.strokeMoving(tool, hold: 0.6))
    }

    static func scrubEnd() { SoundBank.shared.scrubEnd() }

    /// One note of the dot game; each new dot is a higher note. Uses the kalimba sound pack when on the iPad.
    static func dot(_ index: Int) {
        let i = min(max(index, 0), 19)
        if let url = SoundPack.dotURL(i) {
            SoundBank.shared.playURL(url, key: "pack_dot_\(i)")
        } else {
            SoundBank.shared.play("dot\(i)")
        }
    }

    /// One note of a long way (the maze): the notes go up 7 steps and down again, so they never stay high.
    static func step(_ index: Int) {
        let i = max(index, 0) % 14
        dot(i <= 7 ? i : 14 - i)
    }
}

extension Tool {
    /// Plays while the finger draws.
    var strokeSound: PackSound? {
        switch self {
        case .pencil: return .pencil
        case .crayon: return .crayon
        case .marker: return .marker
        case .roller: return .roller
        case .glitter: return .glitter
        case .brush: return .brush
        case .spray: return .spray
        case .rainbow: return .rainbow
        case .eraser: return .eraser
        default: return nil
        }
    }

    /// Plays once for each tap.
    var tapSound: PackSound? {
        switch self {
        case .stamp: return .stamp
        case .sticker: return .sticker
        case .bucket: return .bucket
        case .pattern: return .pattern
        default: return nil
        }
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
        suspended = false
        refreshBackground()
    }

    @objc private func handleInterruption(_ note: Notification) {
        guard let raw = note.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt,
              let type = AVAudioSession.InterruptionType(rawValue: raw) else { return }
        DispatchQueue.main.async { [weak self] in
            if type == .began {
                self?.scrubEnd()
                self?.pauseBackground()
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
            self.refreshBackground()
        }
    }

    @objc private func handleMediaReset(_ note: Notification) {
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            self.players.removeAll()
            self.next.removeAll()
            self.dropLoops()
            self.configureSession()
            Music.resetAfterMediaReset()
            self.refreshBackground()
        }
    }

    func play(_ name: String) {
        guard Sound.isOn else { return }
        start(name, url: Bundle.main.url(forResource: name, withExtension: "wav"))
    }

    func playURL(_ url: URL, key: String) {
        guard Sound.isOn else { return }
        start(key, url: url)
    }

    /// false: this sound is not on the iPad.
    func play(_ sound: PackSound, volume: Float) -> Bool {
        guard players[sound.rawValue] != nil || sound.url != nil else { return false }
        guard Sound.isOn else { return true }
        return start(sound.rawValue, url: sound.url, volume: volume)
    }

    @discardableResult
    private func start(_ name: String, url: URL?, volume: Float = 1) -> Bool {
        if players[name] == nil {
            guard let url else { return false }
            let loaded = (0..<3).compactMap { _ -> AVAudioPlayer? in
                let p = try? AVAudioPlayer(contentsOf: url)
                p?.prepareToPlay()
                return p
            }
            guard !loaded.isEmpty else { return false } // do not cache transient load failure forever
            players[name] = loaded
        }
        guard let list = players[name], !list.isEmpty else { return false }
        let i = (next[name] ?? 0) % list.count
        next[name] = i + 1
        let p = list[i]
        p.volume = volume
        p.currentTime = 0
        p.play()
        return true
    }

    /// New sounds came from the themes repo: the old ones are let go, and what should sound now starts again.
    func packChanged() {
        for sound in PackSound.allCases { players[sound.rawValue] = nil }
        for i in 0..<20 { players["pack_dot_\(i)"] = nil }
        dropLoops()
        refreshBackground()
    }

    private func dropLoops() {
        scrubIdle?.cancel()
        scrubStop?.cancel()
        scrub?.stop()
        scrub = nil
        scrubURL = nil
        scrubName = nil
        scrubUp = false
        background.values.forEach { $0.stop() }
        background.removeAll()
    }

    // MARK: Background loops (the water, the rolling train)

    private var background: [PackSound: AVAudioPlayer] = [:]
    private var wanted: [PackSound: Float] = [:]
    private var suspended = false

    /// Turns a quiet background loop on or off. Safe to call on every frame. Nothing happens while the sound is not on the iPad.
    func background(_ sound: PackSound, on: Bool, volume: Float = 1) {
        guard on != (wanted[sound] != nil) else { return }
        wanted[sound] = on ? volume : nil
        refreshBackground()
    }

    /// After a new switch, an interruption or a return to the app: what is wanted plays, the rest fades out.
    func refreshBackground() {
        guard !suspended else { return }
        for (sound, volume) in wanted where Sound.isOn {
            if background[sound] == nil, let url = sound.url, let p = try? AVAudioPlayer(contentsOf: url) {
                p.numberOfLoops = -1
                p.prepareToPlay()
                background[sound] = p
            }
            guard let p = background[sound] else { continue }
            if !p.isPlaying {
                p.volume = 0
                p.play()
            }
            p.setVolume(Speech.isDucking ? volume * 0.3 : volume, fadeDuration: 0.4)
        }
        for (sound, p) in background where p.isPlaying && (wanted[sound] == nil || !Sound.isOn) {
            p.setVolume(0, fadeDuration: 0.3)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { [weak self] in
                guard let self, self.wanted[sound] == nil || !Sound.isOn else { return }
                p.pause()
            }
        }
    }

    /// The app goes away or something else takes the sound: nothing starts again until `reactivateSession`.
    func pauseBackground() {
        suspended = true
        background.values.forEach { $0.pause() }
    }

    // MARK: The loop of the drawing tool

    private var scrub: AVAudioPlayer?
    private var scrubURL: URL?
    private var scrubName: String?
    private var scrubIdle: DispatchWorkItem?
    private var scrubStop: DispatchWorkItem?
    private var scrubUp = false // our own flag: the player's volume reads are not reliable during a fade

    /// The new sound of the tool; the eraser and the spray have an older one in the app.
    private static func loop(of tool: Tool) -> URL? {
        tool.strokeSound?.url
            ?? (tool == .eraser || tool == .spray ? Bundle.main.url(forResource: "scrub", withExtension: "wav") : nil)
    }

    /// Called on touch down and on every move: the loop fades in, and fades out if no move comes for `hold` seconds.
    /// false: this tool has no loop.
    func strokeMoving(_ tool: Tool, hold: Double = 0.15) -> Bool { moving(tool.rawValue, Self.loop(of: tool), hold: hold) }

    func moving(_ name: String, _ url: @autoclosure () -> URL?, hold: Double = 0.15) -> Bool {
        if scrubName != name {
            // The file is looked for once for each loop, not on every move.
            scrubIdle?.cancel()
            scrubStop?.cancel()
            scrubStop = nil
            scrub?.stop()
            scrub = nil
            scrubUp = false
            scrubName = name
            scrubURL = url()
        }
        guard let url = scrubURL else { return false }
        guard Sound.isOn else { return true }
        if scrub == nil {
            scrub = try? AVAudioPlayer(contentsOf: url)
            scrub?.numberOfLoops = -1
            scrub?.prepareToPlay()
        }
        guard let p = scrub else { return false }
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
        DispatchQueue.main.asyncAfter(deadline: .now() + hold, execute: work)
        return true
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
