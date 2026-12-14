import Foundation

/// The sheets the child marked with a heart. Kept on the iPad only, as "theme/sheet" keys.
final class Favourites: ObservableObject {
    private static let storeKey = "favourites.sheets.v1"

    @Published private(set) var keys: Set<String>

    init() {
        keys = Set(UserDefaults.standard.stringArray(forKey: Self.storeKey) ?? [])
    }

    static func key(theme: String, sheet: String) -> String { theme + "/" + sheet }

    func contains(theme: String, sheet: String) -> Bool {
        keys.contains(Self.key(theme: theme, sheet: sheet))
    }

    func toggle(theme: String, sheet: String) {
        let key = Self.key(theme: theme, sheet: sheet)
        if keys.contains(key) { keys.remove(key) } else { keys.insert(key) }
        UserDefaults.standard.set(Array(keys).sorted(), forKey: Self.storeKey)
    }
}
