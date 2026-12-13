import CoreGraphics

enum Tool: String, CaseIterable, Identifiable {
    case pencil, crayon, marker, glitter, rainbow, eraser, sticker

    var id: String { rawValue }

    var symbol: String {
        switch self {
        case .pencil: return "pencil"
        case .crayon: return "scribble.variable"
        case .marker: return "highlighter"
        case .glitter: return "sparkles"
        case .rainbow: return "rainbow"
        case .eraser: return "eraser.fill"
        case .sticker: return "star.fill"
        }
    }

    /// Line width in canvas pixels (the canvas is about 2048 px wide).
    var width: CGFloat {
        switch self {
        case .pencil: return 10
        case .crayon: return 36
        case .marker: return 48
        case .glitter: return 40
        case .rainbow: return 42
        case .eraser: return 64
        case .sticker: return 0
        }
    }

    /// The tool rail for a mode. Tap fill has no pencil: a thin pencil fill looks like the marker.
    static func tools(for mode: GameMode) -> [Tool] {
        mode == .tapFill ? [.marker, .crayon, .glitter, .rainbow, .eraser, .sticker] : allCases
    }

    /// Tools that paint with the colour picked in the colour panel.
    var usesColour: Bool {
        switch self {
        case .pencil, .crayon, .marker, .glitter: return true
        default: return false
        }
    }
}

enum GameMode: String, Codable, CaseIterable, Hashable {
    case free, tapFill, assisted, dots

    /// Modes built so far. The mode picker appears once there is more than one.
    static let available: [GameMode] = [.tapFill, .assisted, .free]

    /// The tool a new picture starts with.
    var startTool: Tool { self == .tapFill ? .marker : .crayon }

    var symbol: String {
        switch self {
        case .free: return "hand.draw.fill"
        case .tapFill: return "drop.fill"
        case .assisted: return "paintbrush.pointed.fill"
        case .dots: return "point.3.connected.trianglepath.dotted"
        }
    }
}

enum Stickers {
    static let all: [String] = [
        "⭐️", "❤️", "🌸", "🦋", "🌈", "🦄",
        "🐶", "🐱", "🐰", "🐞", "🐠", "🌻",
        "🍦", "🍭", "🎈", "👑", "☀️", "🚗",
    ]
}
