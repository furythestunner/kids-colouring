import Foundation
import Security

/// The read-only GitHub key for the private themes repo, kept in the Keychain.
/// The theme key. Kept in the Keychain and, as a backup, in the app's own data folder:
/// a reinstall signed differently (AltServer by cable vs AltStore) loses the Keychain item,
/// but the data folder survives updates.
enum TokenStore {
    private static let service = "hu.family.colouring.themes"
    private static let account = "github"

    private static var backupURL: URL {
        let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        return dir.appendingPathComponent("theme-key")
    }

    static func save(_ token: String) {
        saveToKeychain(token)
        let url = backupURL
        try? FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? Data(token.utf8).write(to: url, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
    }

    static func load() -> String? {
        if let token = loadFromKeychain(), !token.isEmpty {
            if (try? Data(contentsOf: backupURL)) == nil { save(token) }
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
            kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlock,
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
    }
    let themes: [Entry]
}

enum SyncError: LocalizedError {
    case http(Int)
    case badResponse
    case badFileName(String)

    var errorDescription: String? {
        switch self {
        case .http(401), .http(403): return "A kulcs nem érvényes vagy lejárt (HTTP 401/403)."
        case .http(404): return "A téma tároló nem található (HTTP 404). Jó a kulcs tárolója?"
        case .http(let code): return "Szerver hiba (HTTP \(code))."
        case .badResponse: return "Érthetetlen válasz a szervertől."
        case .badFileName(let name): return "Hibás fájlnév a témában: \(name)"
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

    func setToken(_ token: String) {
        let clean = token.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clean.isEmpty else { return }
        TokenStore.save(clean)
        hasToken = true
        status = "Kulcs elmentve."
    }

    func removeToken() {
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
        if !force, let last = lastSync, Date().timeIntervalSince(last) < 600 { return }
        running = true
        status = "Témák ellenőrzése…"
        Task {
            let result = await ThemeDownloader(token: token).sync()
            running = false
            switch result {
            case .success(let changed):
                let now = Date()
                lastSync = now
                UserDefaults.standard.set(now, forKey: "themes.lastSync")
                status = changed.isEmpty ? "Minden téma friss." : "Letöltve: \(changed.joined(separator: ", "))"
                if !changed.isEmpty { library.reload() }
            case .failure(let error):
                status = "Hiba: \(error.localizedDescription)"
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
        return URLSession(configuration: config)
    }()

    func sync() async -> Result<[String], Error> {
        do {
            let index = try JSONDecoder().decode(RemoteIndex.self, from: try await fetch("index.json"))
            var changed: [String] = []
            for entry in index.themes where !ThemeLibrary.retiredIDs.contains(entry.id) && Self.localVersion(entry.id) < entry.version {
                try await download(entry)
                changed.append(entry.name)
            }
            return .success(changed)
        } catch {
            return .failure(error)
        }
    }

    static func localVersion(_ id: String) -> Int {
        let url = ThemeLibrary.downloadedRoot.appendingPathComponent(id).appendingPathComponent(".version")
        guard let text = try? String(contentsOf: url, encoding: .utf8) else { return 0 }
        return Int(text.trimmingCharacters(in: .whitespacesAndNewlines)) ?? 0
    }

    private func fetch(_ path: String) async throws -> Data {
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

    /// Downloads into a hidden temp folder, writes theme.json last, then swaps it in.
    private func download(_ entry: RemoteIndex.Entry) async throws {
        let fm = FileManager.default
        let root = ThemeLibrary.downloadedRoot
        try fm.createDirectory(at: root, withIntermediateDirectories: true)
        let tmp = root.appendingPathComponent(".tmp-\(entry.id)", isDirectory: true)
        try? fm.removeItem(at: tmp)
        try fm.createDirectory(at: tmp, withIntermediateDirectories: true)

        let manifestData = try await fetch("themes/\(entry.id)/theme.json")
        let manifest = try JSONDecoder().decode(ThemeManifest.self, from: manifestData)
        var files = Set(manifest.sheets.flatMap { [$0.image, $0.thumb] + [$0.barrier, $0.vector].compactMap { $0 } })
        if !manifest.cover.isEmpty { files.insert(manifest.cover) }
        for name in files.sorted() {
            guard !name.contains("/"), !name.contains(".."), !name.isEmpty else { throw SyncError.badFileName(name) }
            let data = try await fetch("themes/\(entry.id)/\(name)")
            try data.write(to: tmp.appendingPathComponent(name), options: .atomic)
        }
        try "\(entry.version)".write(to: tmp.appendingPathComponent(".version"), atomically: true, encoding: .utf8)
        try manifestData.write(to: tmp.appendingPathComponent("theme.json"), options: .atomic)

        let dest = root.appendingPathComponent(entry.id, isDirectory: true)
        if fm.fileExists(atPath: dest.path) {
            _ = try fm.replaceItemAt(dest, withItemAt: tmp)
        } else {
            try fm.moveItem(at: tmp, to: dest)
        }
    }
}
