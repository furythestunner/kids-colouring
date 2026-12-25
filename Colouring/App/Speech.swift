import AVFoundation

/// The Hungarian voice: numbers, letters, colour and shape names, words.
/// Uses the iPad's built-in Hungarian voice (the best quality one installed).
/// The parent can turn it off in the parent area ("voice.on"). The silent switch mutes it too,
/// because the app's audio session is ambient.
final class Speech: NSObject, AVSpeechSynthesizerDelegate {
    static let shared = Speech()

    static var isOn: Bool { UserDefaults.standard.object(forKey: "voice.on") as? Bool ?? true }

    /// The Hang panel on the drawing screen mutes effects and voice ("audio.effectsMuted"); this is its voice part.
    /// Learning screens (tracing, word card) do not use it.
    static var drawingOn: Bool { !Sound.muted }

    private let synth = AVSpeechSynthesizer()
    private var voice: AVSpeechSynthesisVoice?
    private var englishVoice: AVSpeechSynthesisVoice?
    private var lastPraise = ""
    private var done: [ObjectIdentifier: () -> Void] = [:]
    private var active: Set<ObjectIdentifier> = [] // texts queued or being said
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
        s.done.removeAll()
        s.active.removeAll()
        s.isDucked = false
        if s.synth.isSpeaking { s.synth.stopSpeaking(at: .immediate) }
        Music.duck(false)
    }

    static var isDucking: Bool { shared.isDucked }

    /// A number or name while drawing: never cuts off the one being said, at most one waits in line,
    /// and the same text is not said again within 2 seconds. Off when the drawing speaker is off.
    static func cue(_ text: String) {
        guard drawingOn else { return }
        let s = shared
        if text == s.lastCue, Date().timeIntervalSince(s.lastCueAt) < 2 { return }
        guard s.active.count < 2 else { return }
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
        if voice == nil { voice = Self.findHungarianVoice() }
        if english && englishVoice == nil { englishVoice = Self.findEnglishVoice() }
        if interrupt, synth.isSpeaking {
            done.removeAll()
            active.removeAll()
            synth.stopSpeaking(at: .immediate)
        }
        let u = AVSpeechUtterance(string: text)
        let key = ObjectIdentifier(u)
        active.insert(key)
        u.voice = english ? englishVoice : voice
        u.rate = AVSpeechUtteranceDefaultSpeechRate * (english ? 0.9 : 0.94) // natural Hungarian cadence for a small child
        u.pitchMultiplier = 1.0 // a raised pitch made the voice sound more robotic
        u.volume = 1
        u.postUtteranceDelay = 0.08
        if let then { done[key] = then }
        isDucked = true
        Music.duck(true)
        synth.speak(u)
    }

    func speechSynthesizer(_ s: AVSpeechSynthesizer, didFinish u: AVSpeechUtterance) { finished(u, cancelled: false) }
    func speechSynthesizer(_ s: AVSpeechSynthesizer, didCancel u: AVSpeechUtterance) { finished(u, cancelled: true) }

    private func finished(_ u: AVSpeechUtterance, cancelled: Bool) {
        let key = ObjectIdentifier(u)
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            let then = self.done.removeValue(forKey: key)
            self.active.remove(key)
            if self.active.isEmpty && !self.synth.isSpeaking {
                self.isDucked = false
                Music.duck(false)
            }
            if !cancelled { then?() }
        }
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
