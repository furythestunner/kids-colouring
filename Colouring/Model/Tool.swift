import CoreGraphics

enum Tool: String, CaseIterable, Identifiable {
    case pencil, crayon, marker, brush, roller, spray, glitter, rainbow, stamp, bucket, pattern, eraser, sticker

    var id: String { rawValue }

    var symbol: String {
        switch self {
        case .pencil: return "pencil"
        case .crayon: return "scribble.variable"
        case .marker: return "highlighter"
        case .brush: return "paintbrush.pointed.fill"
        case .roller: return "paintbrush.fill" // drawn by hand in the tool rail
        case .spray: return "aqi.medium" // drawn by hand in the tool rail
        case .glitter: return "sparkles"
        case .rainbow: return "rainbow"
        case .stamp: return "pawprint.fill"
        case .bucket: return "drop.fill"
        case .pattern: return "square.grid.3x3.fill"
        case .eraser: return "eraser.fill"
        case .sticker: return "star.fill"
        }
    }

    /// Short Hungarian label under the icon, for the parent.
    var label: String {
        switch self {
        case .pencil: return "Ceruza"
        case .crayon: return "Zsírkréta"
        case .marker: return "Filc"
        case .brush: return "Ecset"
        case .roller: return "Henger"
        case .spray: return "Spray"
        case .glitter: return "Csillám"
        case .rainbow: return "Szivárvány"
        case .stamp: return "Nyomda"
        case .bucket: return "Vödör"
        case .pattern: return "Minta"
        case .eraser: return "Radír"
        case .sticker: return "Matrica"
        }
    }

    /// Line width in canvas pixels (the canvas is about 2048 px wide).
    var width: CGFloat {
        switch self {
        case .pencil: return 10
        case .crayon: return 36
        case .marker: return 48
        case .brush: return 44
        case .roller: return 90
        case .spray: return 90
        case .glitter: return 40
        case .rainbow: return 42
        case .stamp: return 60
        case .bucket: return 0
        case .pattern: return 0
        case .eraser: return 64
        case .sticker: return 0
        }
    }

    /// Tools that draw strokes, so the brush size matters.
    var hasSize: Bool { self != .sticker && self != .pattern && self != .bucket }

    /// Tools that act on a tap, not a stroke: the finger lifts first, so a pinch never fills or places.
    var actsOnTap: Bool { self == .sticker || self == .bucket }

    /// The tool rail for a mode. Tap fill has no pencil: a thin pencil fill looks like the marker.
    /// The drawing modes have 12 tools, shown in two columns.
    static func tools(for mode: GameMode) -> [Tool] {
        mode.fillsByTap ? [.marker, .crayon, .glitter, .rainbow, .pattern, .eraser, .sticker]
            : allCases.filter { $0 != .pattern }
    }

    /// Tools that paint with the colour picked in the colour panel.
    var usesColour: Bool {
        switch self {
        case .pencil, .crayon, .marker, .brush, .roller, .spray, .bucket, .glitter, .pattern: return true
        default: return false
        }
    }
}

enum GameMode: String, Codable, CaseIterable, Hashable {
    case free, tapFill, assisted, dots, parts, numbers

    /// Modes for every sheet. The part game is added only on simple sheets (see PartsCheck).
    static let available: [GameMode] = [.tapFill, .numbers, .assisted, .dots, .free]

    /// Modes where a tap fills a whole area (no strokes).
    var fillsByTap: Bool { self == .tapFill || self == .numbers }

    /// Short Hungarian label under the mode button, for the parent.
    var label: String {
        switch self {
        case .free: return "Szabad rajz"
        case .tapFill: return "Kitöltés"
        case .assisted: return "Vonalon belül"
        case .dots: return "Pontösszekötő"
        case .parts: return "Részenként"
        case .numbers: return "Számos színező"
        }
    }

    /// The tool a new picture starts with.
    var startTool: Tool { fillsByTap ? .marker : .crayon }

    var symbol: String {
        switch self {
        case .free: return "hand.draw.fill"
        case .tapFill: return "drop.fill"
        case .assisted: return "paintbrush.pointed.fill"
        case .dots: return "point.3.connected.trianglepath.dotted"
        case .parts: return "plus.magnifyingglass"
        case .numbers: return "number.circle.fill"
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

/// Brush size, chosen by the child: scales every drawing tool's width.
enum BrushSize: Int, CaseIterable {
    case small, medium, large

    var scale: CGFloat {
        switch self {
        case .small: return 0.45
        case .medium: return 1
        case .large: return 1.9
        }
    }

    var label: String {
        switch self {
        case .small: return "Vékony"
        case .medium: return "Közepes"
        case .large: return "Vastag"
        }
    }

    /// Diameter of the dot on the size button, in points.
    var dot: CGFloat {
        switch self {
        case .small: return 8
        case .medium: return 18
        case .large: return 32
        }
    }

    var next: BrushSize { BrushSize(rawValue: (rawValue + 1) % BrushSize.allCases.count) ?? .medium }
}
