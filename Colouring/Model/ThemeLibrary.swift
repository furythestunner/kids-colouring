import UIKit

/// One point of a sheet's colour map: `at` is (fx, fy) as fractions of the sheet (y from the top),
/// `hex` is the character's real colour there (RRGGBB, no "#").
/// `eye`: true on a part of an eye: the white (hex FFFFFF) or the iris (the eye colour). That area keeps its own
/// place on the sheet even when it is very small, so a tap on the face leaves the eye alone. Missing: an ordinary area.
/// `iris`: the radius of a circle around `at`, as a share of the sheet's width. For an iris so small that its ring has
/// no area of its own: a finished picture paints the light pixels of the circle in `hex`. Such a point names no area.
struct MapColour: Codable, Hashable {
    let at: [Double]
    let hex: String
    var eye: Bool?
    var iris: Double?
}

struct SheetInfo: Codable, Hashable, Identifiable {
    let id: String
    let image: String
    let thumb: String
    /// Optional colour map for colour by number. Missing in older packs and built-in themes.
    let colours: [MapColour]?
    /// Optional fill barrier, a picture the size of the sheet: black pixels stop the fill like a drawn line
    /// but are never shown (closes open outlines). Missing: only the drawn lines stop the fill.
    let barrier: String?
    /// Optional vector copy of the line art (a one-page PDF with the sheet's proportions), drawn
    /// instead of the picture so the lines stay sharp when zoomed. The picture still gives the areas.
    let vector: String?
    /// Optional, hidden pictures of colour by number (`tools/hidden_mosaic.py`): the coloured drawing, the size of the
    /// sheet. The lines of such a sheet do not show the figure; this picture takes the place of the paint at the end.
    let reveal: String?
}

struct ThemeManifest: Codable {
    let id: String
    let name: String
    let cover: String
    let sheets: [SheetInfo]
    /// Optional: "basic", "characters" or "mascots". Missing: worked out from the id (see ThemeGroup).
    let group: String?
    /// Optional brand folder name for character themes (e.g. "Disney"). Missing: a built-in map, else none.
    let family: String?
    /// Optional: "numbers" is a theme for colour by number only; "saved" is in no menu and only opens her old drawings.
    let only: String?
}

/// Where a theme sits on the home screen.
enum ThemeGroup: String, Hashable {
    /// Simple shapes and animals drawn for the app.
    case basic
    /// Cartoon and film characters, downloaded.
    case characters
    /// The app's own two mascots (the cat and the winter princess), built in.
    case mascots

    private static let basicIDs: Set<String> = ["starter", "hazi", "vad"]

    init(manifest: ThemeManifest) {
        switch manifest.group {
        case "basic": self = .basic
        case "characters": self = .characters
        case "mascots": self = .mascots
        default: self = Self.basicIDs.contains(manifest.id) ? .basic : .characters
        }
    }
}

struct Theme: Identifiable, Hashable {
    let id: String
    let name: String
    let folder: URL
    let cover: String
    let sheets: [SheetInfo]
    let group: ThemeGroup
    /// Brand folder inside the characters folder (e.g. "Disney"); nil: the theme has a folder of its own.
    let family: String?

    static func familyName(for manifest: ThemeManifest) -> String? {
        manifest.family
    }

    /// The cover of each theme folder: the most recognisable character of the theme (Balázs's rule, 2026-12-15).
    /// Sheet id per theme id; a theme not listed here uses the `cover` of its theme.json.
    static let coverSheets: [String: String] = [
        "jegvarazs": "jegvarazs-08",  // Elsa
        "hercegnok": "hercegnok-02",  // Belle
        "bluey": "bluey-04",          // Bluey
    ]

    /// The brand folders show the cover of one theme: the most recognisable theme of the brand.
    static let brandCoverTheme: [String: String] = ["Disney": "jegvarazs"]

    /// The cover picture file of this theme (a thumb).
    var coverFile: String {
        if let sheetID = Self.coverSheets[id], let sheet = sheet(id: sheetID) { return sheet.thumb }
        return cover
    }

    func url(for file: String) -> URL {
        let candidate = folder.appendingPathComponent(file).standardizedFileURL
        let rootPath = folder.standardizedFileURL.path
        if candidate.path.hasPrefix(rootPath + "/") { return candidate }
        return folder.appendingPathComponent(URL(fileURLWithPath: file).lastPathComponent)
    }
    func sheet(id: String) -> SheetInfo? { sheets.first { $0.id == id } }
}

/// Finds themes in two places: downloaded themes (Application Support/Themes) first,
/// then the themes built into the app (Resources/Themes folder reference).
final class ThemeLibrary: ObservableObject {
    /// The themes every menu and game may use.
    @Published private(set) var themes: [Theme] = []
    /// Hidden pictures: only colour by number shows them (Balázs, 2026-12-29).
    @Published private(set) var hiddenPictures: [Theme] = []
    /// In no menu any more; her saved drawings still open.
    private var savedOnly: [Theme] = []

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

    /// The old simple themes (hand-drawn Állatok, Tenger, Járművek, Mesevilág), retired 2026-12-14 for the
    /// AI-made built-in themes. Their downloaded folders are deleted, and the sync never fetches them again.
    static let retiredIDs: Set<String> = ["allatok", "jarmuvek", "mesevilag", "tenger"]

    private static func removeRetired() {
        let fm = FileManager.default
        for id in retiredIDs {
            for name in [id, ".tmp-\(id)"] {
                let url = downloadedRoot.appendingPathComponent(name, isDirectory: true)
                if fm.fileExists(atPath: url.path) { try? fm.removeItem(at: url) }
            }
        }
    }

    func reload() {
        Self.removeRetired()
        var found: [Theme] = []
        var use: [String: String] = [:]
        let decoder = JSONDecoder()
        for root in Self.roots() {
            let folders = (try? FileManager.default.contentsOfDirectory(
                at: root, includingPropertiesForKeys: nil, options: .skipsHiddenFiles)) ?? []
            for folder in folders.sorted(by: { $0.lastPathComponent < $1.lastPathComponent }) {
                guard let data = try? Data(contentsOf: folder.appendingPathComponent("theme.json")),
                      let manifest = try? decoder.decode(ThemeManifest.self, from: data),
                      !manifest.sheets.isEmpty,
                      !found.contains(where: { $0.id == manifest.id }) else { continue }
                use[manifest.id] = manifest.only
                found.append(Theme(id: manifest.id, name: manifest.name, folder: folder,
                                   cover: manifest.cover, sheets: manifest.sheets,
                                   group: ThemeGroup(manifest: manifest),
                                   family: Theme.familyName(for: manifest)))
            }
        }
        themes = found.filter { use[$0.id] == nil }
        hiddenPictures = found.filter { use[$0.id] == "numbers" }
        savedOnly = found.filter { use[$0.id] != nil && use[$0.id] != "numbers" }
    }

    func theme(id: String) -> Theme? { (themes + hiddenPictures + savedOnly).first { $0.id == id } }
}
