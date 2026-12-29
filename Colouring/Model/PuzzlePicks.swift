import UIKit

/// The pictures of the puzzle list: the 15 best per level, all with a full background (Balázs, 2026-12-29: too many
/// unused and too simple pictures before). Most are own scenes (`scene_<name>` in the assets, 1344 x 1008, made with
/// FLUX.2 klein; prompts in `tools/scene_pictures.txt`); the rest are the theme sheets that have a drawn background.
/// A theme that is not on the iPad leaves its places empty.
enum PuzzlePicks {
    /// The theme id of the own scenes in a `PuzzleSource`.
    static let sceneTheme = "scene"

    /// Easy: one big subject. Medium: a subject in a richer scene. Hard: many small things everywhere.
    enum Level: Int, CaseIterable {
        case easy, medium, hard
    }

    /// Best first: the characters, then the scenes.
    private static let sheets: [Level: [(theme: String, sheet: String)]] = [
        .easy: [("mesehosok", "mesehosok-08"), ("mesehosok", "mesehosok-06")],
        .medium: [("mesehosok", "mesehosok-11"), ("jegvarazs", "jegvarazs-06"), ("jegvarazs", "jegvarazs-13")],
        .hard: [("jegvarazs", "jegvarazs-02"), ("jegvarazs", "jegvarazs-05")],
    ]
    private static let scenes: [Level: [String]] = [
        .easy: ["bunny", "lion", "cat", "dino", "duck", "snowman", "turtle", "tractor", "balloon", "hedgehog", "boat",
                "owl", "beach"],
        .medium: ["princess", "unicorn", "castle", "fairy", "dragon", "farm", "treehouse", "firetruck", "digger", "pond",
                  "picnic", "bakery"],
        .hard: ["fair", "forest", "sea", "jungle", "candy", "christmas", "toys", "city", "harbour", "kitchen", "room",
                "market", "garden"],
    ]

    static func sources(_ level: Level, library: ThemeLibrary) -> [PuzzleSource] {
        let found = (sheets[level] ?? []).filter { library.theme(id: $0.theme)?.sheet(id: $0.sheet)?.colours?.isEmpty == false }
        return found.map { PuzzleSource(themeID: $0.theme, sheetID: $0.sheet) }
            + (scenes[level] ?? []).map { PuzzleSource(themeID: sceneTheme, sheetID: $0) }
    }

    /// The level a picture belongs to.
    static func level(of source: PuzzleSource) -> Level {
        Level.allCases.first { level in
            source.themeID == sceneTheme
                ? scenes[level]?.contains(source.sheetID) == true
                : sheets[level]?.contains { $0.sheet == source.sheetID } == true
        } ?? .easy
    }

    /// The whole picture of a scene, read off the main thread.
    static func scene(_ name: String) async -> UIImage? {
        await Task.detached(priority: .userInitiated) { UIImage(named: "scene_\(name)")?.preparingForDisplay() }.value
    }

    /// The middle square of a scene for its tile.
    static func sceneTile(_ name: String) async -> UIImage? {
        await Task.detached(priority: .userInitiated) { () -> UIImage? in
            guard let whole = UIImage(named: "scene_\(name)")?.cgImage else { return nil }
            let side = min(whole.width, whole.height)
            let square = CGRect(x: (whole.width - side) / 2, y: (whole.height - side) / 2, width: side, height: side)
            return whole.cropping(to: square).flatMap { UIImage(cgImage: $0).preparingThumbnail(of: CGSize(width: 480, height: 480)) }
        }.value
    }
}
