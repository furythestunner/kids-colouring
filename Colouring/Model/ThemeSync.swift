import CryptoKit
import Foundation
import Security

/// The read-only GitHub key for the private themes repo. Kept in the Keychain and, as a backup, in
/// the app's own data folder (excluded from backups): a reinstall signed differently loses the Keychain
/// item, but the local data folder survives updates.
enum TokenStore {
    private static let service = "hu.family.colouring.themes"
    private static let account = "github"

    private static var backupURL: URL {
        let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        return dir.appendingPathComponent("theme-key")
    }

    static func save(_ token: String) {
        saveToKeychain(token)
        writeBackup(token)
    }

    private static func writeBackup(_ token: String) {
        var url = backupURL
        try? FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? Data(token.utf8).write(to: url, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
        var values = URLResourceValues()
        values.isExcludedFromBackup = true
        try? url.setResourceValues(values)
    }

    static func load() -> String? {
        if let token = loadFromKeychain(), !token.isEmpty {
            let backupData = try? Data(contentsOf: backupURL)
            if backupData == nil || backupData?.isEmpty == true || String(data: backupData ?? Data(), encoding: .utf8) != token {
                writeBackup(token)
            }
            return token
        }
        guard let data = try? Data(contentsOf: backupURL),
              let token = String(data: data, encoding: .utf8), !token.isEmpty else { return nil }
        saveToKeychain(token)
        return token
    }

    static func delete() {
        deleteFromKeychain()
        try? FileManager.default.removeItem(at: backupURL)
    }

    private static func saveToKeychain(_ token: String) {
        deleteFromKeychain()
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly,
            kSecValueData as String: Data(token.utf8),
        ]
        SecItemAdd(query as CFDictionary, nil)
    }

    private static func loadFromKeychain() -> String? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne,
        ]
        var item: CFTypeRef?
        guard SecItemCopyMatching(query as CFDictionary, &item) == errSecSuccess,
              let data = item as? Data else { return nil }
        return String(data: data, encoding: .utf8)
    }

    private static func deleteFromKeychain() {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
        ]
        SecItemDelete(query as CFDictionary)
    }
}

struct RemoteIndex: Codable {
    struct Entry: Codable {
        let id: String
        let name: String
        let version: Int
        /// Written by tools/publish_themes.py when every picture passed the picture gate.
        var gate: String?
    }
    let themes: [Entry]
}

enum SyncError: LocalizedError {
    case http(Int)
    case badResponse
    case badFileName(String)
    case unchecked(String)

    var errorDescription: String? {
        switch self {
        case .http(401), .http(403): return "A kulcs nem érvényes vagy lejárt (HTTP 401/403)."
        case .http(404): return "A téma tároló nem található (HTTP 404). Jó a kulcs tárolója?"
        case .http(let code): return "Szerver hiba (HTTP \(code))."
        case .badResponse: return "Érthetetlen válasz a szervertől."
        case .badFileName(let name): return "Hibás fájlnév a témában: \(name)"
        case .unchecked(let name): return "Ellenőrizetlen téma, a régi marad: \(name)"
        }
    }
}

/// Checks the private themes repo when the app opens and downloads new or changed themes.
/// Rules agreed: no message to the child on failure; old themes stay; retry next time.
@MainActor
final class ThemeSync: ObservableObject {
    @Published private(set) var running = false
    @Published private(set) var status = ""
    @Published private(set) var lastSync: Date? = UserDefaults.standard.object(forKey: "themes.lastSync") as? Date
    @Published private(set) var hasToken = TokenStore.load()?.isEmpty == false
    private var syncTask: Task<Void, Never>?

    func setToken(_ token: String) {
        let clean = token.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clean.isEmpty else { return }
        TokenStore.save(clean)
        hasToken = true
        status = "Kulcs elmentve."
    }

    func removeToken() {
        syncTask?.cancel()
        syncTask = nil
        running = false
        TokenStore.delete()
        hasToken = false
        status = "Kulcs törölve."
    }

    /// `force` skips the 10-minute pause between automatic checks.
    func run(library: ThemeLibrary, force: Bool = false) {
        guard !running else { return }
        guard let token = TokenStore.load(), !token.isEmpty else {
            if force { status = "Nincs kulcs. Előbb illeszd be a kulcsot." }
            return
        }
        if !force, VoicePack.hasAnyVoice, let last = lastSync, Date().timeIntervalSince(last) < 600 { return }
        running = true
        status = "Témák ellenőrzése…"
        syncTask = Task {
            let (changed, failure) = await ThemeDownloader(token: token).sync()
            if !changed.isEmpty {
                ThumbView.clearCache() // an updated sheet keeps its file name: drop the old small pictures
                library.reload()
            }
            // The key was removed meanwhile: its message stays, and a newer check keeps its own state.
            guard !Task.isCancelled else { return }
            running = false
            syncTask = nil
            if let error = failure {
                status = "Hiba: \(error.localizedDescription)"
            } else {
                let now = Date()
                lastSync = now
                UserDefaults.standard.set(now, forKey: "themes.lastSync")
                status = changed.isEmpty ? "Minden téma friss." : "Letöltve: \(changed.joined(separator: ", "))"
            }
        }
    }
}

/// Network and file work, off the main thread.
struct ThemeDownloader {
    static let owner = "furythestunner"
    static let repo = "kids-colouring-themes"

    let token: String

    private static let session: URLSession = {
        let config = URLSessionConfiguration.ephemeral
        config.requestCachePolicy = .reloadIgnoringLocalCacheData
        config.timeoutIntervalForRequest = 30
        config.timeoutIntervalForResource = 300
        return URLSession(configuration: config)
    }()

    static func isValidThemeID(_ id: String) -> Bool {
        guard !id.isEmpty, id.count <= 64, let first = id.unicodeScalars.first else { return false }
        let isLeadOK = (first.value >= 97 && first.value <= 122) || (first.value >= 48 && first.value <= 57)
        guard isLeadOK else { return false }
        return id.unicodeScalars.allSatisfy { s in
            (s.value >= 97 && s.value <= 122) || (s.value >= 48 && s.value <= 57) || s == "_" || s == "-"
        }
    }

    static func isValidFileName(_ name: String) -> Bool {
        guard !name.isEmpty,
              name != ".",
              name != "..",
              name != "theme.json",
              name != ".version",
              !name.contains("/"),
              !name.contains("\\"),
              name == URL(fileURLWithPath: name).lastPathComponent,
              !name.unicodeScalars.contains(where: { $0.value < 32 }) else { return false }
        return true
    }

    private static func insideRoot(_ url: URL, root: URL) -> Bool {
        let rootPath = root.standardizedFileURL.path
        let targetPath = url.standardizedFileURL.path
        return targetPath.hasPrefix(rootPath + "/")
    }

    func sync() async -> ([String], Error?) {
        var changed: [String] = []
        var firstError: Error?
        do {
            let index = try JSONDecoder().decode(RemoteIndex.self, from: try await fetch("index.json"))
            for entry in index.themes {
                try Task.checkCancellation()
                guard Self.isValidThemeID(entry.id) else { throw SyncError.badFileName(entry.id) }
                guard !ThemeLibrary.retiredIDs.contains(entry.id),
                      (Self.localVersion(entry.id) < entry.version || !Self.hasAllFiles(entry.id)) else { continue }
                do {
                    try await download(entry)
                    changed.append(entry.name)
                } catch let error where Self.affectsOneThemeOnly(error) {
                    // One broken theme must not keep the themes after it from arriving.
                    firstError = firstError ?? error
                }
            }
            // Sync voice packs first (before large audiobooks and 100+ sound files) so storyteller voices arrive right away.
            do {
                let (voiceChanged, voiceError) = try await VoicePack.sync(with: self)
                if voiceChanged { changed.append("Mesélő hang") }
                firstError = firstError ?? voiceError
            } catch let error where !Self.stopsWholeSync(error) {
                firstError = firstError ?? error
            }
            do {
                let (books, bookError) = try await AudioBook.sync(with: self)
                changed += books
                firstError = firstError ?? bookError
            } catch let error where !Self.stopsWholeSync(error) {
                firstError = firstError ?? error
            }
            do {
                if try await SoundPack.sync(with: self) { changed.append("Hangok") }
            } catch let error where !Self.stopsWholeSync(error) {
                firstError = firstError ?? error
            }
            do {
                if try await MusicPack.sync(with: self) { changed.append("Zene") }
            } catch let error where !Self.stopsWholeSync(error) {
                firstError = firstError ?? error
            }
            return (changed, firstError)
        } catch {
            return (changed, error)
        }
    }

    /// Auth failure, rate limit, offline or cancellation stops the whole sync; a single file timeout or bad pack does not block the rest.
    static func stopsWholeSync(_ error: Error) -> Bool {
        if error is CancellationError { return true }
        if let url = error as? URLError, url.code == .cancelled || url.code == .notConnectedToInternet { return true }
        switch error {
        case SyncError.http(401), SyncError.http(403), SyncError.http(429): return true
        default: return false
        }
    }

    /// A missing or broken file belongs to one theme. A refused key, a lost network or a cancel stops the whole check.
    static func affectsOneThemeOnly(_ error: Error) -> Bool {
        switch error {
        case SyncError.http(401), SyncError.http(403), SyncError.http(429): return false
        case is SyncError, is DecodingError: return true
        default: return false
        }
    }

    static func localVersion(_ id: String) -> Int {
        guard isValidThemeID(id) else { return 0 }
        let root = ThemeLibrary.downloadedRoot
        let dir = root.appendingPathComponent(id, isDirectory: true)
        guard insideRoot(dir, root: root) else { return 0 }
        let url = dir.appendingPathComponent(".version")
        guard let text = try? String(contentsOf: url, encoding: .utf8) else { return 0 }
        return Int(text.trimmingCharacters(in: .whitespacesAndNewlines)) ?? 0
    }

    static func hasAllFiles(_ id: String) -> Bool {
        guard isValidThemeID(id) else { return false }
        let fm = FileManager.default
        let root = ThemeLibrary.downloadedRoot
        let dir = root.appendingPathComponent(id, isDirectory: true)
        guard insideRoot(dir, root: root) else { return false }
        let manifestURL = dir.appendingPathComponent("theme.json")
        guard let data = try? Data(contentsOf: manifestURL),
              let manifest = try? JSONDecoder().decode(ThemeManifest.self, from: data),
              !manifest.sheets.isEmpty else { return false }
        var files = Set(manifest.sheets.flatMap { [$0.image, $0.thumb] + [$0.barrier, $0.vector].compactMap { $0 } })
        if !manifest.cover.isEmpty { files.insert(manifest.cover) }
        return files.allSatisfy { name in
            guard isValidFileName(name) else { return false }
            let target = dir.appendingPathComponent(name)
            return insideRoot(target, root: dir) && fm.fileExists(atPath: target.path)
        }
    }

    func fetch(_ path: String) async throws -> Data {
        let encoded = path.split(separator: "/")
            .map { String($0).addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? String($0) }
            .joined(separator: "/")
        guard let url = URL(string: "https://api.github.com/repos/\(Self.owner)/\(Self.repo)/contents/\(encoded)?ref=main")
        else { throw SyncError.badResponse }
        var request = URLRequest(url: url)
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        request.setValue("application/vnd.github.raw+json", forHTTPHeaderField: "Accept")
        request.setValue("2022-11-28", forHTTPHeaderField: "X-GitHub-Api-Version")
        let (data, response) = try await Self.session.data(for: request)
        guard let http = response as? HTTPURLResponse else { throw SyncError.badResponse }
        guard http.statusCode == 200 else { throw SyncError.http(http.statusCode) }
        return data
    }

    /// The gate stamp over the files of a theme (name: SHA-256 in hex). Same recipe as `stamp` in tools/picture_gate.py.
    static func gateStamp(_ hashes: [String: String]) -> String {
        let lines = hashes.keys.sorted().map { "\($0) \(hashes[$0]!)\n" }.joined()
        return String(sha256(Data("gate1\n\(lines)".utf8)).prefix(32))
    }

    private static func sha256(_ data: Data) -> String {
        SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
    }

    /// Downloads into a hidden temp folder, writes theme.json last, then swaps it in.
    /// A theme whose files do not match its gate stamp is refused: the old version stays.
    private func download(_ entry: RemoteIndex.Entry) async throws {
        guard Self.isValidThemeID(entry.id) else { throw SyncError.badFileName(entry.id) }
        guard let gate = entry.gate else { throw SyncError.unchecked(entry.name) } // before any download
        let fm = FileManager.default
        let root = ThemeLibrary.downloadedRoot
        try fm.createDirectory(at: root, withIntermediateDirectories: true)
        let tmp = root.appendingPathComponent(".tmp-\(entry.id)", isDirectory: true)
        let dest = root.appendingPathComponent(entry.id, isDirectory: true)
        guard Self.insideRoot(tmp, root: root), Self.insideRoot(dest, root: root) else {
            throw SyncError.badFileName(entry.id)
        }
        try? fm.removeItem(at: tmp)
        try fm.createDirectory(at: tmp, withIntermediateDirectories: true)
        defer { try? fm.removeItem(at: tmp) }

        let manifestData = try await fetch("themes/\(entry.id)/theme.json")
        let manifest = try JSONDecoder().decode(ThemeManifest.self, from: manifestData)
        guard manifest.id == entry.id, !manifest.sheets.isEmpty else { throw SyncError.badResponse }
        var files = Set(manifest.sheets.flatMap { [$0.image, $0.thumb] + [$0.barrier, $0.vector].compactMap { $0 } })
        if !manifest.cover.isEmpty { files.insert(manifest.cover) }
        var hashes = ["theme.json": Self.sha256(manifestData)]
        for name in files.sorted() {
            try Task.checkCancellation()
            guard Self.isValidFileName(name) else { throw SyncError.badFileName(name) }
            let target = tmp.appendingPathComponent(name)
            guard Self.insideRoot(target, root: tmp) else { throw SyncError.badFileName(name) }
            let data = try await fetch("themes/\(entry.id)/\(name)")
            hashes[name] = Self.sha256(data)
            try data.write(to: target, options: .atomic)
        }
        guard Self.gateStamp(hashes) == gate else { throw SyncError.unchecked(entry.name) }
        try "\(entry.version)".write(to: tmp.appendingPathComponent(".version"), atomically: true, encoding: .utf8)
        try manifestData.write(to: tmp.appendingPathComponent("theme.json"), options: .atomic)

        if fm.fileExists(atPath: dest.path) {
            _ = try fm.replaceItemAt(dest, withItemAt: tmp)
        } else {
            try fm.moveItem(at: tmp, to: dest)
        }
    }
}
