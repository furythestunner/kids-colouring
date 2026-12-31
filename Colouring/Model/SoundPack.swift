import CryptoKit
import Foundation

/// The sound effects made with ElevenLabs (picked by Balázs, 2026-12-25). Their licence allows them inside the app but not as
/// separate files in public, so they never go into this repo: the app downloads them from the private themes repo with the
/// themes (sounds.json lists them, the files are in sounds/). tools/publish_sounds.py writes them there.
/// While a sound is not on the iPad, the app plays its own older sound.
enum PackSound: String, CaseIterable {
    // Drawing tools. The first two lines are loops that play while the finger moves.
    case pencil = "tool_pencil", crayon = "tool_crayon", roller = "tool_roller", glitter = "tool_glitter"
    case marker = "tool_marker", brush = "tool_brush", spray = "tool_spray", rainbow = "tool_rainbow", eraser = "tool_eraser"
    case stamp = "tool_stamp", sticker = "tool_sticker", bucket = "tool_bucket", pattern = "tool_pattern", eraseTap = "tool_erase_tap"
    // Aquarium. The water is a loop.
    case water = "aqua_water", splash = "aqua_splash", eat = "aqua_eat", food = "aqua_food", jump = "aqua_jump"
    // Railway. The rolling train is a loop.
    case chug = "train_chug", whistle = "train_whistle", brake = "train_brake", wagon = "train_wagon"
    case bunny = "animal_bunny", cow = "animal_cow", hen = "animal_hen", teddy = "animal_teddy", dino = "animal_dino"
    // Quiet loops behind a game.
    case forest = "bg_forest", sea = "bg_sea", room = "bg_room", meadow = "pet_meadow", garden = "hunt_garden"
    // Firkalény, letter hunt, balloons.
    case petSteps = "pet_steps", petJump = "pet_jump", petBabble = "pet_babble", petWake = "pet_wake"
    case leaves = "hunt_leaves", cookie = "hunt_cookie", happyCat = "hunt_cat"
    case balloonPop = "balloon_pop", chick = "balloon_chick", balloonHen = "balloon_hen"
    // Puzzles, memory, maze, matching, colour mixing, lanterns, stories, scratch picture (a loop).
    case pieceUp = "puzzle_lift", pieceIn = "puzzle_click", pieceWrong = "puzzle_wrong", card = "card_flip", pair = "pair_found"
    case meow = "maze_meow", joined = "line_joined", pour = "mix_pour", swirl = "mix_swirl"
    case lantern = "lantern_hang", lanternsLit = "lantern_light", page = "story_page", hop = "story_hop", storyFill = "story_fill", scratch
    // Buttons and the party at the end. The first line replaces the older sounds of the app everywhere (`Sound.newer`).
    case tap = "ui_tap", pop = "ui_pop", colour = "ui_colour", undo = "ui_undo", bin = "ui_bin", twinkle = "ui_twinkle", fanfare = "party_fanfare"
    case heart = "ui_heart", tab = "ui_tab", back = "ui_back"
    case fireworks = "party_fireworks", balloons = "party_balloons", cheer = "party_cheer"
    // Hangfelismerő sound game and finished colouring sheets.
    case quizAirplane = "quiz_airplane", quizBee = "quiz_bee", quizCar = "quiz_car", quizDog = "quiz_dog"
    case quizDolphin = "quiz_dolphin", quizDrum = "quiz_drum", quizDuck = "quiz_duck", quizElephant = "quiz_elephant"
    case quizFiretruck = "quiz_firetruck", quizFlute = "quiz_flute", quizFrog = "quiz_frog", quizGuitar = "quiz_guitar"
    case quizHelicopter = "quiz_helicopter", quizHorse = "quiz_horse", quizLion = "quiz_lion", quizMotorbike = "quiz_motorbike"
    case quizOwl = "quiz_owl", quizPiano = "quiz_piano", quizPig = "quiz_pig", quizSheep = "quiz_sheep"
    case quizShip = "quiz_ship", quizViolin = "quiz_violin", quizWolf = "quiz_wolf", quizXylophone = "quiz_xylophone"

    var url: URL? {
        let url = SoundPack.folder.appendingPathComponent("\(rawValue).wav")
        return FileManager.default.fileExists(atPath: url.path) ? url : nil
    }

    /// Plays it, or the older sound while the new one is not on the iPad. false: the new one is not here.
    @discardableResult
    func play(else older: Sound? = nil, volume: Float = 1) -> Bool {
        if SoundBank.shared.play(self, volume: volume) { return true }
        older?.play()
        return false
    }
}

struct SoundPack: Codable {
    let version: Int
    /// Every file and its SHA-256 in hex.
    let files: [String: String]

    static let folder = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        .appendingPathComponent("Sounds", isDirectory: true)
    private static let list = "pack.json"

    static func dotURL(_ index: Int) -> URL? {
        let url = folder.appendingPathComponent("dot_\(index).wav")
        return FileManager.default.fileExists(atPath: url.path) ? url : nil
    }

    private var isComplete: Bool {
        files.keys.allSatisfy { FileManager.default.fileExists(atPath: Self.folder.appendingPathComponent($0).path) }
    }

    /// Fetches the sounds when there is a new version. true: new sounds came.
    static func sync(with downloader: ThemeDownloader) async throws -> Bool {
        let data: Data
        do {
            data = try await downloader.fetch("sounds.json")
        } catch SyncError.http(404) {
            return false // no sounds were ever published
        }
        let pack = try JSONDecoder().decode(SoundPack.self, from: data)
        let here = (try? Data(contentsOf: folder.appendingPathComponent(list))).flatMap { try? JSONDecoder().decode(SoundPack.self, from: $0) }
        if let here, here.version == pack.version, here.isComplete { return false }
        guard pack.files.keys.allSatisfy({ ThemeDownloader.isValidFileName($0) && $0 != list }) else { throw SyncError.badFileName("sounds.json") }
        try await pack.download(with: downloader)
        await MainActor.run { SoundBank.shared.packChanged() }
        return true
    }

    /// Into a hidden folder first, then swapped in: a broken download never replaces good sounds.
    private func download(with downloader: ThemeDownloader) async throws {
        let fm = FileManager.default
        let tmp = Self.folder.deletingLastPathComponent().appendingPathComponent(".tmp-sounds", isDirectory: true)
        try? fm.removeItem(at: tmp)
        try fm.createDirectory(at: tmp, withIntermediateDirectories: true)
        defer { try? fm.removeItem(at: tmp) }
        for (name, hash) in files.sorted(by: { $0.key < $1.key }) {
            try Task.checkCancellation()
            let data = try await downloader.fetch("sounds/\(name)")
            guard SHA256.hash(data: data).map({ String(format: "%02x", $0) }).joined() == hash else { throw SyncError.unchecked("Hangok") }
            try data.write(to: tmp.appendingPathComponent(name), options: .atomic)
        }
        try JSONEncoder().encode(self).write(to: tmp.appendingPathComponent(Self.list), options: .atomic)
        if fm.fileExists(atPath: Self.folder.path) {
            _ = try fm.replaceItemAt(Self.folder, withItemAt: tmp)
        } else {
            try fm.moveItem(at: tmp, to: Self.folder)
        }
    }
}
