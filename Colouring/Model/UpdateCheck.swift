import Foundation
import UIKit

/// Reads the public AltStore feed and tells whether a newer app version is out.
/// The app cannot update itself; the parent installs the update in AltStore.
@MainActor
final class UpdateCheck: ObservableObject {
    struct Latest {
        let version: String
        let build: Int
        let notes: String
    }

    enum State {
        case idle, checking, upToDate, available(Latest), failed
    }

    @Published private(set) var state: State = .idle

    static let feed = URL(string: "https://raw.githubusercontent.com/furythestunner/kids-colouring-releases/main/apps.json")!
    static let altStore = URL(string: "altstore://")!

    static var installedBuild: Int {
        Int(Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "") ?? 0
    }

    private struct Feed: Decodable {
        struct App: Decodable { let versions: [Version] }
        struct Version: Decodable {
            let version: String
            let buildVersion: String
            let localizedDescription: String?
        }
        let apps: [App]
    }

    func run() {
        if case .checking = state { return }
        state = .checking
        Task {
            do {
                var request = URLRequest(url: Self.feed)
                request.cachePolicy = .reloadIgnoringLocalCacheData
                request.timeoutInterval = 20
                let (data, response) = try await URLSession.shared.data(for: request)
                guard (response as? HTTPURLResponse)?.statusCode == 200,
                      let top = try JSONDecoder().decode(Feed.self, from: data).apps.first?.versions.first,
                      let build = Int(top.buildVersion)
                else { state = .failed; return }
                state = build > Self.installedBuild
                    ? .available(Latest(version: top.version, build: build, notes: top.localizedDescription ?? ""))
                    : .upToDate
            } catch {
                state = .failed
            }
        }
    }
}
