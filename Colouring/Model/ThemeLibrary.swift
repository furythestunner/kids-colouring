import UIKit

struct SheetInfo: Codable, Hashable, Identifiable {
    let id: String
    let image: String
    let thumb: String
}

struct ThemeManifest: Codable {
    let id: String
    let name: String
    let cover: String
    let sheets: [SheetInfo]
}

struct Theme: Identifiable, Hashable {
    let id: String
    let name: String
    let folder: URL
    let cover: String
    let sheets: [SheetInfo]

    func url(for file: String) -> URL { folder.appendingPathComponent(file) }
    func sheet(id: String) -> SheetInfo? { sheets.first { $0.id == id } }
}

/// Finds themes in two places: downloaded themes (Application Support/Themes) first,
/// then the themes built into the app (Resources/Themes folder reference).
final class ThemeLibrary: ObservableObject {
    @Published private(set) var themes: [Theme] = []

    init() { reload() }

    static var downloadedRoot: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        return base.appendingPathComponent("Themes", isDirectory: true)
    }

    static func roots() -> [URL] {
        var roots = [downloadedRoot]
        if let bundled = Bundle.main.url(forResource: "Themes", withExtension: nil) {
            roots.append(bundled)
        }
        return roots
    }

    func reload() {
        var found: [Theme] = []
        let decoder = JSONDecoder()
        for root in Self.roots() {
            let folders = (try? FileManager.default.contentsOfDirectory(
                at: root, includingPropertiesForKeys: nil, options: .skipsHiddenFiles)) ?? []
            for folder in folders.sorted(by: { $0.lastPathComponent < $1.lastPathComponent }) {
                guard let data = try? Data(contentsOf: folder.appendingPathComponent("theme.json")),
                      let manifest = try? decoder.decode(ThemeManifest.self, from: data),
                      !manifest.sheets.isEmpty,
                      !found.contains(where: { $0.id == manifest.id }) else { continue }
                found.append(Theme(id: manifest.id, name: manifest.name, folder: folder,
                                   cover: manifest.cover, sheets: manifest.sheets))
            }
        }
        themes = found
    }

    func theme(id: String) -> Theme? { themes.first { $0.id == id } }
}
