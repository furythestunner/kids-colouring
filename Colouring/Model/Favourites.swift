import Foundation

/// The sheets the child marked with a heart. Kept on the iPad (UserDefaults), no account, no network.
final class Favourites: ObservableObject {
    private static let key = "favourites.v1"
    @Published private(set) var keys: Set<String>

    init() {
        keys = Set(UserDefaults.standard.stringArray(forKey: Self.key) ?? [])
    }

    static func key(theme: String, sheet: String) -> String { theme + "/" + sheet }

    func contains(_ key: String) -> Bool { keys.contains(key) }

    func toggle(_ key: String) {
        if keys.contains(key) { keys.remove(key) } else { keys.insert(key) }
        UserDefaults.standard.set(Array(keys), forKey: Self.key)
    }
}
