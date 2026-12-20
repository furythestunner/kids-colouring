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
    private var task: Task<Void, Never>?

    static let feed = URL(string: "https://raw.githubusercontent.com/furythestunner/kids-colouring-releases/main/apps.json")!
    static let altStore = URL(string: "altstore://")!

    static var installedBuild: Int? {
        Int(Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "")
    }

    private struct Feed: Decodable {
        struct App: Decodable {
            let bundleIdentifier: String?
            let versions: [Version]
        }
        struct Version: Decodable {
            let version: String
            let buildVersion: String
            let localizedDescription: String?
        }
        let apps: [App]
    }

    func cancel() {
        task?.cancel()
        task = nil
        if case .checking = state { state = .idle }
    }

    func run() {
        if case .checking = state { return }
        guard let installed = Self.installedBuild else { state = .failed; return }
        state = .checking
        task = Task {
            defer { task = nil }
            do {
                var request = URLRequest(url: Self.feed)
                request.cachePolicy = .reloadIgnoringLocalCacheData
                request.timeoutInterval = 20
                let (data, response) = try await URLSession.shared.data(for: request)
                try Task.checkCancellation()
                guard (response as? HTTPURLResponse)?.statusCode == 200 else { state = .failed; return }
                let feed = try JSONDecoder().decode(Feed.self, from: data)
                let bundleID = Bundle.main.bundleIdentifier
                let app = feed.apps.first { $0.bundleIdentifier == bundleID } ?? feed.apps.first
                guard let best = app?.versions.compactMap({ v -> Latest? in
                    guard let build = Int(v.buildVersion) else { return nil }
                    return Latest(version: v.version, build: build, notes: v.localizedDescription ?? "")
                }).max(by: { $0.build < $1.build }) else { state = .failed; return }
                state = best.build > installed ? .available(best) : .upToDate
            } catch is CancellationError {
                state = .idle
            } catch {
                state = .failed
            }
        }
    }
}
