import SwiftUI

enum ColouringRef: Hashable {
    case new(themeID: String, sheetID: String, mode: GameMode)
    case existing(UUID)
}

enum Route: Hashable {
    /// A home folder: every sheet of every theme in the group.
    case folder(ThemeGroup)
    /// The theme folders of one brand (e.g. "Disney") inside the characters folder.
    case family(String)
    /// One theme's sheets, by theme id.
    case theme(String)
    case menu(HomeSection)
    case gallery
    case colouring(ColouringRef)
    case pixelList
    case pixel(String)
    /// Numbers or letters to trace.
    case learn(LearnKind)
    case trace(String)
    case scratch
    case stickerBook
}

final class Router: ObservableObject {
    @Published var path: [Route] = []

    func go(_ route: Route) { path.append(route) }
    func back() { if !path.isEmpty { path.removeLast() } }
    func home() { path.removeAll() }

    /// Swaps the screen on top for another (the "next letter" button), so back still goes to the list.
    func replaceTop(_ route: Route) {
        if !path.isEmpty { path.removeLast() }
        path.append(route)
    }
}
