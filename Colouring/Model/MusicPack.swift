import CryptoKit
import Foundation

/// The background music made with ElevenLabs (picked by Balázs, 2026-12-29). Like the sound effects (SoundPack.swift) it never
/// goes into this public repo: the app downloads it from the private themes repo (music.json lists it, the files are in music/).
/// tools/publish_music.py writes it there. A new track needs no app release.
/// `Music` plays these together with the older tracks in the app, except the older ones that a new track replaces.
struct MusicPack: Codable {
    let version: Int
    /// Every file and its SHA-256 in hex.
    let files: [String: String]
    /// Numbers of the older tracks (music1.m4a ...) that no longer play while this pack is on the iPad.
    let replaces: [Int]

    static let folder = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        .appendingPathComponent("Music", isDirectory: true)
    private static let list = "pack.json"

    /// The pack on the iPad. nil: none yet, or a file is missing.
    static func installed() -> MusicPack? {
        guard let data = try? Data(contentsOf: folder.appendingPathComponent(list)),
              let pack = try? JSONDecoder().decode(MusicPack.self, from: data),
              pack.files.keys.allSatisfy({ FileManager.default.fileExists(atPath: folder.appendingPathComponent($0).path) })
        else { return nil }
        return pack
    }

    /// Fetches the music when there is a new version. true: new music came.
    static func sync(with downloader: ThemeDownloader) async throws -> Bool {
        let data: Data
        do {
            data = try await downloader.fetch("music.json")
        } catch SyncError.http(404) {
            return false // no music was ever published
        }
        let pack = try JSONDecoder().decode(MusicPack.self, from: data)
        let here = installed()
        if let here, here.version == pack.version { return false }
        guard pack.files.keys.allSatisfy({ ThemeDownloader.isValidFileName($0) && $0 != list }) else { throw SyncError.badFileName("music.json") }
        try await pack.download(with: downloader, here: here)
        await MainActor.run { Music.packChanged() }
        return true
    }

    /// Into a hidden folder first, then swapped in: a broken download never replaces good music. Unchanged tracks are copied.
    private func download(with downloader: ThemeDownloader, here: MusicPack?) async throws {
        let fm = FileManager.default
        let tmp = Self.folder.deletingLastPathComponent().appendingPathComponent(".tmp-music", isDirectory: true)
        try? fm.removeItem(at: tmp)
        try fm.createDirectory(at: tmp, withIntermediateDirectories: true)
        defer { try? fm.removeItem(at: tmp) }
        for (name, hash) in files.sorted(by: { $0.key < $1.key }) {
            try Task.checkCancellation()
            let target = tmp.appendingPathComponent(name)
            if here?.files[name] == hash {
                try fm.copyItem(at: Self.folder.appendingPathComponent(name), to: target)
                continue
            }
            let data = try await downloader.fetch("music/\(name)")
            guard SHA256.hash(data: data).map({ String(format: "%02x", $0) }).joined() == hash else { throw SyncError.unchecked("Zene") }
            try data.write(to: target, options: .atomic)
        }
        try JSONEncoder().encode(self).write(to: tmp.appendingPathComponent(Self.list), options: .atomic)
        if fm.fileExists(atPath: Self.folder.path) {
            _ = try fm.replaceItemAt(Self.folder, withItemAt: tmp)
        } else {
            try fm.moveItem(at: tmp, to: Self.folder)
        }
    }
}
