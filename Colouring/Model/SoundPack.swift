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
    case stamp = "tool_stamp", sticker = "tool_sticker", bucket = "tool_bucket", pattern = "tool_pattern"
    // Aquarium. The water is a loop.
    case water = "aqua_water", splash = "aqua_splash", eat = "aqua_eat", food = "aqua_food", jump = "aqua_jump"
    // Railway. The rolling train is a loop.
    case chug = "train_chug", whistle = "train_whistle", brake = "train_brake", wagon = "train_wagon"
    case bunny = "animal_bunny", cow = "animal_cow", hen = "animal_hen"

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
