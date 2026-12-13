import SwiftUI

enum ColouringRef: Hashable {
    case new(themeID: String, sheetID: String, mode: GameMode)
    case existing(UUID)
}

enum Route: Hashable {
    case theme(String)
    case gallery
    case colouring(ColouringRef)
    case pixelList
    case pixel(String)
}

final class Router: ObservableObject {
    @Published var path: [Route] = []

    func go(_ route: Route) { path.append(route) }
    func back() { if !path.isEmpty { path.removeLast() } }
    func home() { path.removeAll() }
}
