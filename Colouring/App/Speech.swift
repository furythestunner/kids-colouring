import AVFoundation

/// The voice of the app. The stories and the praise are recordings of a storyteller (Colouring/Voice, made by
/// tools/make_voice.py; Balázs, 2026-12-24). Numbers, letters, colour and shape names and words, and every text without
/// a recording, use the iPad's built-in Hungarian voice (the best quality one installed).
/// The parent can turn it off in the parent area ("voice.on"). The silent switch mutes it too,
/// because the app's audio session is ambient.
final class Speech: NSObject, AVSpeechSynthesizerDelegate, AVAudioPlayerDelegate {
    static let shared = Speech()

    static var isOn: Bool { UserDefaults.standard.object(forKey: "voice.on") as? Bool ?? true }

    /// The Hang panel on the drawing screen mutes effects and voice ("audio.effectsMuted"); this is its voice part.
    /// Learning screens (tracing, word card) do not use it.
    static var drawingOn: Bool { !Sound.muted }

    private let synth = AVSpeechSynthesizer()
    private var voice: AVSpeechSynthesisVoice?
    private var englishVoice: AVSpeechSynthesisVoice?
    private var lastPraise = ""
    private struct Line {
        let text: String
        let english: Bool
        let then: (() -> Void)?
    }
    private var current: Line?       // being said now, by `player` or as `utterance`
    private var waiting: [Line] = []
    private var player: AVAudioPlayer?
    private var utterance: AVSpeechUtterance?
    /// The texts that have a recording, and the name of its file.
    private let recordings: [String: String] = {
        guard let url = Bundle.main.url(forResource: "voice", withExtension: "json"),
              let data = try? Data(contentsOf: url) else { return [:] }
        return (try? JSONDecoder().decode([String: String].self, from: data)) ?? [:]
    }()
    private var lastCue = ""         // the last drawing cue and when it was said
    private var lastCueAt = Date.distantPast
    private var isDucked = false

    static var hasHungarianVoice: Bool {
        shared.voice != nil && (shared.voice?.language.hasPrefix("hu") == true)
    }

    private override init() {
        _ = SoundBank.shared // sets up the ambient audio session first
        super.init()
        voice = Self.findHungarianVoice()
        synth.usesApplicationAudioSession = true
        synth.delegate = self
        // A recording cut off by a phone call never reports its end: forget it, so that nothing waits for it.
        NotificationCenter.default.addObserver(forName: AVAudioSession.interruptionNotification, object: nil, queue: .main) { [weak self] note in
            guard self?.player != nil,
                  note.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt == AVAudioSession.InterruptionType.began.rawValue else { return }
            Speech.stop()
        }
    }

    private static func findHungarianVoice() -> AVSpeechSynthesisVoice? {
        let hungarian = AVSpeechSynthesisVoice.speechVoices().filter { $0.language.hasPrefix("hu") }
        return hungarian.max { $0.quality.rawValue < $1.quality.rawValue } ?? AVSpeechSynthesisVoice(language: "hu-HU")
    }

    static func refreshVoice() {
        shared.voice = findHungarianVoice()
        shared.englishVoice = findEnglishVoice()
    }

    private static func findEnglishVoice() -> AVSpeechSynthesisVoice? {
        let english = AVSpeechSynthesisVoice.speechVoices().filter { $0.language.hasPrefix("en-US") }
        return english.max { $0.quality.rawValue < $1.quality.rawValue } ?? AVSpeechSynthesisVoice(language: "en-US")
    }

    /// The parent can turn the English praise off in the parent area ("voice.english"). Default on.
    static var englishPraiseOn: Bool { UserDefaults.standard.object(forKey: "voice.english") as? Bool ?? true }

    /// What was finished. "Nagyon szép!" and the like praise a picture, so only a drawing gets them (Balázs, 2026-12-22).
    enum Finished { case drawing, task }

    private static let praiseHU = ["Ügyes vagy!", "Szuper!", "Bravó!"]
    private static let praiseEN = ["Good job!", "You've done well!", "Well done!", "Great job!"]
    private static let pictureHU = ["Nagyon szép!", "Gyönyörű!"]
    private static let pictureEN = ["Beautiful!", "Wonderful!"]

    /// Praise when a drawing or task is finished: about one time in three in English, else Hungarian.
    /// Never the same line twice in a row. `then` runs when it has been said (or at once when the voice is off).
    static func praise(_ finished: Finished = .task, interrupt: Bool = true, then: (() -> Void)? = nil) {
        let s = shared
        let useEnglish = englishPraiseOn && Int.random(in: 0..<3) == 0
        var lines = useEnglish ? praiseEN : praiseHU
        if finished == .drawing { lines += useEnglish ? pictureEN : pictureHU }
        let pool = lines.filter { $0 != s.lastPraise }
        let line = pool.randomElement() ?? "Ügyes vagy!"
        s.lastPraise = line
        s.speak(line, interrupt: interrupt, then: then, english: useEnglish)
    }

    /// Says a text. `interrupt` stops what is being said first (quick taps never queue up).
    /// `then` runs when this text finishes normally (or right away when the voice is off).
    /// `Speech.stop()` clears `then` so navigation away never triggers delayed callbacks.
    static func say(_ text: String, interrupt: Bool = true, then: (() -> Void)? = nil) {
        shared.speak(text, interrupt: interrupt, then: then)
    }

    static func number(_ n: Int, interrupt: Bool = true) { say(word(for: n), interrupt: interrupt) }

    static func stop() {
        let s = shared
        s.silence()
        s.isDucked = false
        Music.duck(false)
    }

    static var isDucking: Bool { shared.isDucked }

    /// A number or name while drawing: never cuts off the one being said, at most one waits in line,
    /// and the same text is not said again within 2 seconds. Off when the drawing speaker is off.
    static func cue(_ text: String) {
        guard drawingOn else { return }
        let s = shared
        if text == s.lastCue, Date().timeIntervalSince(s.lastCueAt) < 2 { return }
        guard s.current == nil || s.waiting.isEmpty else { return }
        s.lastCue = text
        s.lastCueAt = Date()
        s.speak(text, interrupt: false, then: nil)
    }

    static func cueNumber(_ n: Int) { cue(word(for: n)) }

    private func speak(_ text: String, interrupt: Bool, then: (() -> Void)?, english: Bool = false) {
        guard Self.isOn, !text.isEmpty else {
            then?()
            return
        }
        if interrupt { silence() }
        waiting.append(Line(text: text, english: english, then: then))
        if current == nil { sayNext() }
    }

    /// Stops the voice and forgets what was waiting; no `then` runs.
    private func silence() {
        waiting.removeAll()
        current = nil
        utterance = nil
        player?.delegate = nil
        player?.stop()
        player = nil
        if synth.isSpeaking { synth.stopSpeaking(at: .immediate) }
    }

    private func sayNext() {
        guard !waiting.isEmpty else {
            isDucked = false
            Music.duck(false)
            return
        }
        let line = waiting.removeFirst()
        current = line
        isDucked = true
        Music.duck(true)
        if playRecording(of: line.text) { return }
        if voice == nil { voice = Self.findHungarianVoice() }
        if line.english && englishVoice == nil { englishVoice = Self.findEnglishVoice() }
        let u = AVSpeechUtterance(string: line.text)
        u.voice = line.english ? englishVoice : voice
        u.rate = AVSpeechUtteranceDefaultSpeechRate * (line.english ? 0.9 : 0.94) // natural Hungarian cadence for a small child
        u.pitchMultiplier = 1.0 // a raised pitch made the voice sound more robotic
        u.volume = 1
        u.postUtteranceDelay = 0.08
        utterance = u
        synth.speak(u)
    }

    private func playRecording(of text: String) -> Bool {
        let url: URL?
        if let packURL = VoicePack.url(for: text) {
            url = packURL
        } else if let name = recordings[text] {
            url = Bundle.main.url(forResource: name, withExtension: "m4a")
        } else {
            url = nil
        }
        guard let url, let p = try? AVAudioPlayer(contentsOf: url) else { return false }
        p.delegate = self
        guard p.play() else { return false }
        player = p
        return true
    }

    func audioPlayerDidFinishPlaying(_ p: AVAudioPlayer, successfully flag: Bool) {
        DispatchQueue.main.async { [weak self] in
            guard let self, p === self.player else { return }
            self.player = nil
            self.finished(cancelled: false)
        }
    }

    func speechSynthesizer(_ s: AVSpeechSynthesizer, didFinish u: AVSpeechUtterance) { finished(u, cancelled: false) }
    func speechSynthesizer(_ s: AVSpeechSynthesizer, didCancel u: AVSpeechUtterance) { finished(u, cancelled: true) }

    private func finished(_ u: AVSpeechUtterance, cancelled: Bool) {
        DispatchQueue.main.async { [weak self] in
            guard let self, u === self.utterance else { return }
            self.utterance = nil
            self.finished(cancelled: cancelled)
        }
    }

    private func finished(cancelled: Bool) {
        let then = current?.then
        current = nil
        sayNext()
        if !cancelled { then?() }
    }

    /// Hungarian number words, for counting aloud ("kettő", not "két").
    static func word(for n: Int) -> String {
        let ones = ["", "egy", "kettő", "három", "négy", "öt", "hat", "hét", "nyolc", "kilenc"]
        switch n {
        case 0: return "nulla"
        case 1...9: return ones[n]
        case 10: return "tíz"
        case 11...19: return "tizen" + ones[n - 10]
        case 20: return "húsz"
        case 21...29: return "huszon" + ones[n - 20]
        default:
            let tens = ["", "", "", "harminc", "negyven", "ötven", "hatvan", "hetven", "nyolcvan", "kilencven"]
            if n == 100 { return "száz" }
            guard n >= 30, n < 100 else { return "\(n)" }
            return tens[n / 10] + ones[n % 10]
        }
    }
}

/// Quiet background music: 18 soft tracks (40 to 90 seconds, piano, harp, guitar, kalimba, flute) made with
/// Stable Audio 3 Medium (see tools/music-sources.md). They play in random order: every song plays once before any repeats, and the same tune (Boci boci, Twinkle) never
/// plays twice in a row, even on another instrument.
/// The parent turns it on or off and sets the volume ("music.on", "music.volume"); the speaker button on the
/// drawing screen has its own music switch ("audio.musicMuted").
/// It goes quieter while the voice speaks, and stops when the app goes to the background.
enum Music {
    private static var player: AVAudioPlayer?
    private static let tracks = (1...18).map { "music\($0)" }
    /// Tunes that exist on several instruments (track numbers). They must not follow each other.
    private static let families: [Set<Int>] = [[3, 9, 15, 16], [6, 12, 17, 18]]
    private static var last = UserDefaults.standard.integer(forKey: "music.last") // 0 = none
    private static var bag: [Int] = []
    private static var failedStreak = 0

    private static func sameTune(_ a: Int, _ b: Int) -> Bool {
        a == b || families.contains { $0.contains(a) && $0.contains(b) }
    }

    /// Next track number (1 to 18): random from the songs not yet played in this round, never the same tune as the last.
    private static func nextTrack() -> Int {
        if bag.isEmpty { bag = Array(1...tracks.count) }
        let ok = bag.filter { last == 0 || !sameTune($0, last) }
        var pick = (ok.isEmpty ? bag : ok).randomElement() ?? 1
        if ok.isEmpty { // only the same tune is left: start a new round without it
            bag = Array(1...tracks.count)
            pick = bag.filter { !sameTune($0, last) }.randomElement() ?? pick
        }
        bag.removeAll { $0 == pick }
        last = pick
        UserDefaults.standard.set(last, forKey: "music.last")
        return pick
    }
    private static var loader = Loader()

    static var isOn: Bool {
        !Sound.musicMuted && (UserDefaults.standard.object(forKey: "music.on") as? Bool ?? true)
    }
    static var volume: Float { Float(UserDefaults.standard.object(forKey: "music.volume") as? Double ?? 0.18) }
    private static var targetVolume: Float { Speech.isDucking ? volume * 0.3 : volume }

    /// A book reads itself aloud: no music until it stops, also when headphones are plugged in meanwhile.
    static var held = false {
        didSet { held ? pause() : start() }
    }

    /// Starts the music if it is on and not already playing.
    static func start() {
        guard isOn else {
            Sound.musicMuted ? pause() : stop()
            return
        }
        if held { return }
        if let player, player.isPlaying { return }
        if player == nil {
            _ = SoundBank.shared
            load(tracks[nextTrack() - 1])
        }
        player?.volume = 0
        player?.play()
        player?.setVolume(targetVolume, fadeDuration: 2)
    }

    private static func load(_ name: String) {
        guard let url = Bundle.main.url(forResource: name, withExtension: "m4a"),
              let p = try? AVAudioPlayer(contentsOf: url) else { return }
        p.delegate = loader
        p.prepareToPlay()
        player = p
    }

    /// The song ended: the next one starts (stop retrying after repeated decode errors).
    fileprivate static func songEnded(successfully: Bool) {
        player = nil
        if successfully {
            failedStreak = 0
            start()
        } else {
            failedStreak += 1
            if failedStreak < 3 { start() }
        }
    }

    static func resetAfterMediaReset() {
        player = nil
        failedStreak = 0
        start()
    }

    static func stop() {
        player?.delegate = nil
        player?.stop()
        player = nil
    }

    static func pause() { player?.pause() }

    /// Applies a new on/off, mute or volume (parent area, speaker button).
    static func settingsChanged() {
        if isOn {
            start()
            player?.setVolume(targetVolume, fadeDuration: 0.3)
        } else if Sound.musicMuted {
            pause()
        } else {
            stop()
        }
    }

    /// Quieter while the voice speaks, so the child hears the words.
    static func duck(_ on: Bool) {
        SoundBank.shared.refreshBackground()
        guard let player, player.isPlaying else { return }
        player.setVolume(on ? volume * 0.3 : volume, fadeDuration: 0.25)
    }

    private final class Loader: NSObject, AVAudioPlayerDelegate {
        func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
            DispatchQueue.main.async { Music.songEnded(successfully: flag) }
        }
    }
}
