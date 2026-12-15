import AVFoundation

/// The Hungarian voice: numbers, letters, colour and shape names, words.
/// Uses the iPad's built-in Hungarian voice (the best quality one installed).
/// The parent can turn it off in the parent area ("voice.on"). The silent switch mutes it too,
/// because the app's audio session is ambient.
final class Speech: NSObject, AVSpeechSynthesizerDelegate {
    static let shared = Speech()

    static var isOn: Bool { UserDefaults.standard.object(forKey: "voice.on") as? Bool ?? true }

    /// The speaker button on the drawing screen mutes everything ("audio.muted"); this is its voice part.
    /// Learning screens (tracing, word card) do not use it.
    static var drawingOn: Bool { !Sound.muted }

    private let synth = AVSpeechSynthesizer()
    private let voice: AVSpeechSynthesisVoice?
    private var done: [ObjectIdentifier: () -> Void] = [:]
    private var waiting = 0          // texts queued or being said
    private var lastCue = ""         // the last drawing cue and when it was said
    private var lastCueAt = Date.distantPast

    private override init() {
        _ = SoundBank.shared // sets up the ambient audio session first
        let hungarian = AVSpeechSynthesisVoice.speechVoices().filter { $0.language.hasPrefix("hu") }
        voice = hungarian.max { $0.quality.rawValue < $1.quality.rawValue } ?? AVSpeechSynthesisVoice(language: "hu-HU")
        super.init()
        synth.usesApplicationAudioSession = true
        synth.delegate = self
    }

    /// Says a text. `interrupt` stops what is being said first (quick taps never queue up).
    /// `then` runs when this text is finished (or right away when the voice is off).
    static func say(_ text: String, interrupt: Bool = true, then: (() -> Void)? = nil) {
        shared.speak(text, interrupt: interrupt, then: then)
    }

    static func number(_ n: Int, interrupt: Bool = true) { say(word(for: n), interrupt: interrupt) }

    static func stop() { shared.synth.stopSpeaking(at: .immediate) }

    /// A number or name while drawing: never cuts off the one being said, at most one waits in line,
    /// and the same text is not said again within 2 seconds. Off when the drawing speaker is off.
    static func cue(_ text: String) {
        guard drawingOn else { return }
        let s = shared
        if text == s.lastCue, Date().timeIntervalSince(s.lastCueAt) < 2 { return }
        guard s.waiting < 2 else { return }
        s.lastCue = text
        s.lastCueAt = Date()
        s.speak(text, interrupt: false, then: nil)
    }

    static func cueNumber(_ n: Int) { cue(word(for: n)) }

    private func speak(_ text: String, interrupt: Bool, then: (() -> Void)?) {
        guard Self.isOn, !text.isEmpty else {
            then?()
            return
        }
        if interrupt, synth.isSpeaking { synth.stopSpeaking(at: .immediate) }
        waiting += 1
        let u = AVSpeechUtterance(string: text)
        u.voice = voice
        u.rate = AVSpeechUtteranceDefaultSpeechRate * 0.85 // a little slower, for a small child
        u.pitchMultiplier = 1.0 // a raised pitch made the voice sound more robotic
        u.volume = 1
        if let then { done[ObjectIdentifier(u)] = then }
        Music.duck(true)
        synth.speak(u)
    }

    func speechSynthesizer(_ s: AVSpeechSynthesizer, didFinish u: AVSpeechUtterance) { finished(u) }
    func speechSynthesizer(_ s: AVSpeechSynthesizer, didCancel u: AVSpeechUtterance) { finished(u) }

    private func finished(_ u: AVSpeechUtterance) {
        let key = ObjectIdentifier(u)
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            let then = self.done.removeValue(forKey: key)
            self.waiting = max(0, self.waiting - 1)
            if !self.synth.isSpeaking { Music.duck(false) }
            then?()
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
            guard n < 100 else { return "\(n)" }
            return tens[n / 10] + ones[n % 10]
        }
    }
}

/// Quiet background music: 18 soft tracks (40 to 90 seconds, piano, harp, guitar, kalimba, flute) made with
/// Stable Audio 3 Medium (see tools/music-sources.md). They play one after the other. Each start of the app begins with the next song.
/// The parent turns it on or off and sets the volume ("music.on", "music.volume"); the speaker button on the
/// drawing screen mutes music, sound effects and the drawing voice at once ("audio.muted").
/// It goes quieter while the voice speaks, and stops when the app goes to the background.
enum Music {
    private static var player: AVAudioPlayer?
    private static let tracks = (1...18).map { "music\($0)" }
    private static var current = UserDefaults.standard.integer(forKey: "music.track")
    private static var loader = Loader()

    static var isOn: Bool {
        !Sound.muted && (UserDefaults.standard.object(forKey: "music.on") as? Bool ?? true)
    }
    static var volume: Float { Float(UserDefaults.standard.object(forKey: "music.volume") as? Double ?? 0.18) }

    /// Starts the music if it is on and not already playing.
    static func start() {
        guard isOn else {
            Sound.muted ? pause() : stop()
            return
        }
        if let player, player.isPlaying { return }
        if player == nil {
            _ = SoundBank.shared
            load(tracks[current % tracks.count])
            current += 1
            UserDefaults.standard.set(current, forKey: "music.track")
        }
        player?.volume = 0
        player?.play()
        player?.setVolume(volume, fadeDuration: 2)
    }

    private static func load(_ name: String) {
        guard let url = Bundle.main.url(forResource: name, withExtension: "m4a"),
              let p = try? AVAudioPlayer(contentsOf: url) else { return }
        p.delegate = loader
        p.prepareToPlay()
        player = p
    }

    /// The song ended: the next one starts.
    fileprivate static func songEnded() {
        player = nil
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
            player?.setVolume(volume, fadeDuration: 0.3)
        } else if Sound.muted {
            pause()
        } else {
            stop()
        }
    }

    /// Quieter while the voice speaks, so the child hears the words.
    static func duck(_ on: Bool) {
        guard let player, player.isPlaying else { return }
        player.setVolume(on ? volume * 0.3 : volume, fadeDuration: 0.25)
    }

    private final class Loader: NSObject, AVAudioPlayerDelegate {
        func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
            DispatchQueue.main.async { Music.songEnded() }
        }
    }
}
