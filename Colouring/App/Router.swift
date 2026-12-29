import SwiftUI

enum ColouringRef: Hashable {
    /// `mirror`: the mirror fold the picture starts with (1 = off; 2, 4 or 6 from the mirror drawing menu).
    /// `quiet`: the green "done" steps back at once, without the letter card and the party, and only the
    /// figure takes paint, not the background (from the aquarium).
    /// `easy`: colour by number with at most 4 colours on big areas only (from the "Könnyű képek" folder).
    case new(themeID: String, sheetID: String, mode: GameMode, mirror: Int = 1, quiet: Bool = false, easy: Bool = false)
    case existing(UUID)
}

enum Route: Hashable {
    /// A game was picked on the home screen: the folders (simple pictures, characters) for that game.
    case modeHome(GameMode)
    /// A home folder: every sheet of every theme in the group, for the picked game.
    case folder(ThemeGroup, GameMode)
    /// The theme folders of one brand (e.g. "Disney") inside the characters folder.
    case family(String, GameMode)
    /// One theme's sheets, by theme id.
    case theme(String, GameMode)
    /// The easy colour by number pictures of all themes ("Könnyű képek").
    case easyNumbers
    case colouring(ColouringRef)
    case pixelList
    case pixel(String)
    /// Numbers or letters to trace.
    case learn(LearnKind)
    case trace(String)
    case scratch
    /// Kincskeresés: five things under the cover of a scene.
    case treasure
    /// The letter hunt game (Betűvadászat).
    case letterHunt
    /// The "Mennyi van?" counting game.
    case countGame
    /// The matching game (Párosító): number and dots, letter and picture.
    case pairs
    /// The jigsaw game (Kirakó): pick a picture, then the puzzle.
    case puzzleList
    case puzzle(PuzzleSource)
    /// The puzzle for grown-ups: pick a picture and the number of pieces, then the puzzle (level: `Jigsaw.levels`).
    case jigsawList
    case jigsaw(PuzzleSource, level: Int)
    /// The memory card game (Memória).
    case memory
    /// The maze game (Labirintus).
    case maze
    /// The colour mixing game (Színkeverő).
    case colourMix
    /// The pattern game (Mi jön ezután?).
    case whatNext
    /// The balloon popping game (Lufipukkasztó).
    case balloons
    /// The dress-up game (Öltöztető).
    case dressUp
    /// The drawn railway (Rajzvasút).
    case railway
    /// The sticker scene (Matricás jelenet): her finished drawings on a background.
    case stickerScene
    /// The aquarium (Akvárium): her finished sea animals swim.
    case aquarium
    /// The shelf of picture stories (Mese), and one book of it by its id.
    case stories
    case story(String)
    /// A folder of the stories tab, by its title (`AudioBook.series`).
    case bookSeries(String)
    /// A book of that tab that reads itself aloud, by its id.
    case audioBook(String)
    /// Her scribble comes alive (Firkalény).
    case scribblePet
    /// The mirror drawing menu: X2, X4 and X6 cards that open white paper with that mirror on.
    case mirrorMenu
}

final class Router: ObservableObject {
    @Published var path: [Route] = []
    /// The panel of a level button is open: the Home button goes, so nothing shines through (`LevelPicker.swift`).
    @Published var levelsOpen = false

    /// While a screen still slides in or out, a second tap (two fingers, a quick double tap) must not open a second
    /// screen or step back twice.
    private static let slide = 0.4
    private var lastGo = -Double.infinity
    private var lastBack = -Double.infinity

    func go(_ route: Route) {
        let now = ProcessInfo.processInfo.systemUptime
        if path.last == route || now - lastGo < Self.slide { return }
        lastGo = now
        path.append(route)
    }
    /// The Back button.
    func tapBack() {
        let now = ProcessInfo.processInfo.systemUptime
        guard now - lastBack >= Self.slide else { return }
        lastBack = now
        back()
    }
    /// A screen that has nothing to show steps back with this one, at any time.
    func back() {
        Speech.stop()
        if !path.isEmpty { path.removeLast() }
    }
    func home() {
        Speech.stop()
        path.removeAll()
    }

    /// Swaps the screen on top for another (the "next letter" button), so back still goes to the list.
    func replaceTop(_ route: Route) {
        // No push animation: the old and the new screen would both show for a moment, so the
        // buttons in the top row look doubled (Balázs, 2026-12-16, letter screen).
        var transaction = Transaction()
        transaction.disablesAnimations = true
        withTransaction(transaction) {
            if !path.isEmpty { path.removeLast() }
            path.append(route)
        }
    }
}
