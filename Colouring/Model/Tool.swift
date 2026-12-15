import UIKit
import CoreGraphics

enum Tool: String, CaseIterable, Identifiable {
    // The order is the rail order (two columns, row by row): stamp brush and stickers share a row,
    // bucket and eraser come last (Balázs, 2026-12-14: the eraser sat between stickers and stamp).
    case pencil, crayon, marker, brush, roller, spray, glitter, rainbow, stamp, sticker, bucket, pattern, eraser

    var id: String { rawValue }

    var symbol: String {
        switch self {
        case .pencil: return "pencil"
        case .crayon: return "scribble.variable"
        case .marker: return "highlighter"
        case .brush: return "paintbrush.pointed.fill"
        case .roller: return "paintbrush.fill"
        case .spray: return "aqi.medium"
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
        mode == .tapFill ? [.marker, .crayon, .glitter, .rainbow, .pattern, .eraser, .sticker]
            : mode.fillsByTap ? [.marker, .crayon, .glitter, .rainbow, .eraser, .sticker]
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
    case free, tapFill, assisted, dots, parts, numbers, trace

    /// Modes for every sheet. The part game is added only on simple sheets (see PartsCheck).
    static let available: [GameMode] = [.tapFill, .numbers, .assisted, .dots, .trace, .free]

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
        case .trace: return "Átrajzolás"
        }
    }

    /// The tool a new picture starts with.
    var startTool: Tool { fillsByTap ? .marker : self == .trace ? .rainbow : .crayon }

    var symbol: String {
        switch self {
        case .free: return "hand.draw.fill"
        case .tapFill: return "drop.fill"
        case .assisted: return "paintbrush.pointed.fill"
        case .dots: return "point.3.connected.trianglepath.dotted"
        case .parts: return "plus.magnifyingglass"
        case .numbers: return "number.circle.fill"
        case .trace: return "pencil.and.outline"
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

/// The stamp brush's families: each sticker brings friends that take turns with it along the garland,
/// and a soft ribbon colour.
enum StampFamilies {
    struct Family {
        let items: [String]
        let ribbon: UIColor
    }

    static func family(for emoji: String) -> Family {
        let f: ([String], UInt32)
        switch emoji {
        case "⭐️": f = (["✨", "🌟", "💫"], 0xFFE082)
        case "❤️": f = (["💖", "💗", "💕"], 0xF8BBD0)
        case "🌸": f = (["🌼", "🌷", "🌺"], 0xA5D6A7)
        case "🦋": f = (["🌸", "🌿", "🌼"], 0xA5D6A7)
        case "🌈": f = (["☁️", "⭐️", "☁️"], 0xB3E5FC)
        case "🦄": f = (["✨", "🌈", "💖"], 0xE1BEE7)
        case "🐶": f = (["🦴", "🐾", "🦴"], 0xD7CCC8)
        case "🐱": f = (["🐾", "🧶", "🐾"], 0xD7CCC8)
        case "🐰": f = (["🥕", "🐾", "🌱"], 0xC5E1A5)
        case "🐞": f = (["🍀", "🌿", "🍀"], 0xA5D6A7)
        case "🐠": f = (["🫧", "🐟", "🫧"], 0x81D4FA)
        case "🌻": f = (["🌼", "🌿", "🐝"], 0xA5D6A7)
        case "🍦": f = (["🍓", "🍒", "🍫"], 0xFFCCBC)
        case "🍭": f = (["🍬", "🍫", "🍬"], 0xF8BBD0)
        case "🎈": f = (["🎉", "🎈", "🎊"], 0xCFD8DC)
        case "👑": f = (["💎", "✨", "💎"], 0xFFE082)
        case "☀️": f = (["☁️", "🌈", "☁️"], 0xFFF59D)
        case "🚗": f = (["🚕", "🚙", "🚌"], 0xB0BEC5)
        default: f = (["✨"], 0xE0E0E0)
        }
        return Family(items: f.0, ribbon: UIColor(hex: f.1))
    }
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
        case .small: return 7
        case .medium: return 11
        case .large: return 16
        }
    }

    var next: BrushSize { BrushSize(rawValue: (rawValue + 1) % BrushSize.allCases.count) ?? .medium }
}
