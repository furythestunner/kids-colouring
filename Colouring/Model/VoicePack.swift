import CryptoKit
import Foundation

/// ElevenLabs storyteller voice packs for numbers, letters, colours, shapes, words, praise and built-in stories (#232).
/// Their licence forbids placing them in this public repo, so the app downloads them from the private themes repo
/// (`voices.json` lists the packs, `voices/<id>.pack` holds `index.json` + `.m4a` clips in a simple binary bundle).
/// Supports switching between the default female voice ("female") and male voice ("male") in the parent area.
struct VoicePack: Codable {
    struct Entry: Codable {
        let id: String
        let label: String
        let file: String
        let sha256: String
    }

    let version: Int
    let voices: [Entry]

    static let choiceKey = "voice.gender"
    static let defaultVoice = "female"

    static var selectedVoice: String {
        UserDefaults.standard.string(forKey: choiceKey) ?? defaultVoice
    }

    static let root = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        .appendingPathComponent("Voices", isDirectory: true)
    private static let manifestName = "voices.json"

    private static let lock = NSLock()
    private static var cache: [String: [String: String]] = [:]
    private static var loaded = false

    static func reload() {
        lock.lock()
        defer { lock.unlock() }
        loadUnlocked()
    }

    private static func loadUnlocked() {
        cache.removeAll()
        loaded = true
        let fm = FileManager.default
        guard let dirs = try? fm.contentsOfDirectory(at: root, includingPropertiesForKeys: nil, options: .skipsHiddenFiles) else { return }
        for dir in dirs {
            let id = dir.lastPathComponent
            let idxURL = dir.appendingPathComponent("index.json")
            guard let data = try? Data(contentsOf: idxURL),
                  let map = try? JSONDecoder().decode([String: String].self, from: data) else { continue }
            cache[id] = map
        }
    }

    static func url(for text: String) -> URL? {
        lock.lock()
        defer { lock.unlock() }
        if !loaded { loadUnlocked() }
        let pref = selectedVoice
        let order = pref == defaultVoice ? [defaultVoice, "male"] : [pref, defaultVoice]
        for id in order {
            if let name = cache[id]?[text], ThemeDownloader.isValidFileName(name) {
                let u = root.appendingPathComponent(id, isDirectory: true).appendingPathComponent(name)
                if FileManager.default.fileExists(atPath: u.path) { return u }
            }
        }
        return nil
    }

    private func isComplete(id: String) -> Bool {
        let dir = Self.root.appendingPathComponent(id, isDirectory: true)
        guard let data = try? Data(contentsOf: dir.appendingPathComponent("index.json")),
              let map = try? JSONDecoder().decode([String: String].self, from: data),
              !map.isEmpty else { return false }
        return Set(map.values).allSatisfy { FileManager.default.fileExists(atPath: dir.appendingPathComponent($0).path) }
    }

    /// Fetches updated voice packs when there is a new version. true: at least one voice pack updated.
    static func sync(with downloader: ThemeDownloader) async throws -> Bool {
        let data: Data
        do {
            data = try await downloader.fetch(manifestName)
        } catch SyncError.http(404) {
            return false // no voice packs published yet
        }
        let remote = try JSONDecoder().decode(VoicePack.self, from: data)
        let localURL = root.appendingPathComponent(manifestName)
        let local = (try? Data(contentsOf: localURL)).flatMap { try? JSONDecoder().decode(VoicePack.self, from: $0) }
        let localHashes = Dictionary((local?.voices ?? []).map { ($0.id, $0.sha256) }, uniquingKeysWith: { _, last in last })

        var changed = false
        let fm = FileManager.default
        try fm.createDirectory(at: root, withIntermediateDirectories: true)

        for entry in remote.voices {
            try Task.checkCancellation()
            guard ThemeDownloader.isValidThemeID(entry.id) else { throw SyncError.badFileName(entry.id) }
            if localHashes[entry.id] == entry.sha256, remote.isComplete(id: entry.id) { continue }
            let packData = try await downloader.fetch("voices/\(entry.id).pack")
            let digest = SHA256.hash(data: packData).map { String(format: "%02x", $0) }.joined()
            guard digest == entry.sha256 else { throw SyncError.unchecked("Mesélő hang") }
            try unpack(packData, id: entry.id)
            changed = true
        }

        if changed || local?.version != remote.version {
            try JSONEncoder().encode(remote).write(to: localURL, options: .atomic)
        }
        if changed {
            await MainActor.run { VoicePack.reload() }
        }
        return changed
    }

    private static func unpack(_ data: Data, id: String) throws {
        let fm = FileManager.default
        let tmp = root.appendingPathComponent(".tmp-\(id)", isDirectory: true)
        try? fm.removeItem(at: tmp)
        try fm.createDirectory(at: tmp, withIntermediateDirectories: true)
        defer { try? fm.removeItem(at: tmp) }

        var offset = data.startIndex
        func readUInt32() throws -> Int {
            guard offset + 4 <= data.endIndex else { throw SyncError.unchecked("Mesélő hang") }
            let v = (UInt32(data[offset]) << 24)
                | (UInt32(data[offset + 1]) << 16)
                | (UInt32(data[offset + 2]) << 8)
                | UInt32(data[offset + 3])
            offset += 4
            return Int(v)
        }

        while offset < data.endIndex {
            let nameLen = try readUInt32()
            guard nameLen > 0, nameLen <= 255, offset + nameLen <= data.endIndex else {
                throw SyncError.unchecked("Mesélő hang")
            }
            guard let name = String(data: data[offset..<(offset + nameLen)], encoding: .utf8),
                  ThemeDownloader.isValidFileName(name) else {
                throw SyncError.badFileName("voice")
            }
            offset += nameLen
            let bodyLen = try readUInt32()
            guard bodyLen >= 0, offset + bodyLen <= data.endIndex else {
                throw SyncError.unchecked("Mesélő hang")
            }
            let body = data[offset..<(offset + bodyLen)]
            offset += bodyLen
            try Data(body).write(to: tmp.appendingPathComponent(name), options: .atomic)
        }

        let target = root.appendingPathComponent(id, isDirectory: true)
        if fm.fileExists(atPath: target.path) {
            _ = try fm.replaceItemAt(target, withItemAt: tmp)
        } else {
            try fm.moveItem(at: tmp, to: target)
        }
    }
}
