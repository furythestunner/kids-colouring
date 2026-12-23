import SwiftUI

/// The pixel game: each square shows a shape, each shape belongs to one colour.
/// The child picks a colour and taps the squares with its shape; at the end a pixel picture appears.
/// Pictures are original, drawn here as text: "." is an empty square, "a" to "l" are the colours in order.
struct PixelPicture: Identifiable {
    let id: String
    let colours: [UInt32]
    /// True: empty squares are left out, so the grid follows the picture's outline.
    var shaped: Bool = false
    /// Detailed pictures are larger (about 22 wide) and sit in their own group in the list.
    var detailed: Bool = false
    let rows: [String]

    /// Shaded pictures have 5 or more colours; they sit in their own group in the list.
    var isShaded: Bool { colours.count >= 5 && !detailed }

    var width: Int { rows.map(\.count).max() ?? 0 }
    var height: Int { rows.count }

    /// Colour slot of every square, row by row; nil for an empty square.
    var cells: [Int?] {
        rows.flatMap { row -> [Int?] in
            let chars = Array(row)
            return (0..<width).map { col in
                guard col < chars.count, let ascii = chars[col].asciiValue, chars[col] != "." else { return nil }
                let slot = Int(ascii) - 97 // "a" = 0
                return slot >= 0 && slot < colours.count ? slot : nil
            }
        }
    }

    /// A colour so light that its mark needs dark ink.
    static func isLight(_ hex: UInt32) -> Bool {
        let r = Double((hex >> 16) & 0xFF) / 255.0
        let g = Double((hex >> 8) & 0xFF) / 255.0
        let b = Double(hex & 0xFF) / 255.0
        return 0.2126 * r + 0.7152 * g + 0.0722 * b > 0.80
    }

    func colour(_ slot: Int) -> Color {
        guard colours.indices.contains(slot) else { return .clear }
        return Color(uiColor: UIColor(hex: colours[slot]))
    }
}

/// The shape that marks a colour, one per slot (up to 12 colours).
/// The parent picks the marks: shapes (default), numbers 1 to 12, or letters a to l.
enum PixelShape {
    private static let shapes = ["circle", "star", "square", "heart", "triangle", "diamond",
                                 "hexagon", "moon", "cloud", "drop", "bolt", "suit.club"]
    private static let shapeNames = ["kör", "csillag", "négyzet", "szív", "háromszög", "rombusz",
                                     "hatszög", "hold", "felhő", "csepp", "villám", "lóhere"]
    private static let letters = ["a", "b", "c", "d", "e", "f", "g", "h", "i", "j", "k", "l"]
    private static let letterNames = ["a", "bé", "cé", "dé", "e", "eff", "gé", "há", "i", "jé", "ká", "ell"]

    static func symbol(_ slot: Int, filled: Bool) -> String {
        let i = abs(slot) % shapes.count
        let name: String
        switch PixelKeys.current {
        case .shapes: name = shapes[i]
        case .numbers: name = "\(i + 1).circle"
        case .letters: name = "\(letters[i]).circle"
        }
        return filled ? name + ".fill" : name
    }

    /// What the voice says when the child picks this colour.
    static func spoken(_ slot: Int) -> String {
        let i = abs(slot) % shapes.count
        switch PixelKeys.current {
        case .shapes: return shapeNames[i]
        case .numbers: return Speech.word(for: i + 1)
        case .letters: return letterNames[i]
        }
    }
}

enum PixelKeys: String {
    case shapes, numbers, letters

    static var current: PixelKeys {
        PixelKeys(rawValue: UserDefaults.standard.string(forKey: "pixel.keys") ?? "") ?? .shapes
    }
}

enum PixelLibrary {
    private static let red: UInt32 = 0xE53935
    private static let pink: UInt32 = 0xF48FB1
    private static let rose: UInt32 = 0xEC407A
    private static let black: UInt32 = 0x212121
    private static let yellow: UInt32 = 0xFDD835
    private static let orange: UInt32 = 0xFB8C00
    private static let green: UInt32 = 0x43A047
    private static let blue: UInt32 = 0x1E88E5

    /// Every picture: the simple ones first, then shaded, then detailed (PixelArtShaded.swift, PixelArtDetailed.swift).
    static let all: [PixelPicture] = basic + shaded + detailed

    /// Easiest first: one or two colours, then three, then four.
    static let basic: [PixelPicture] = [
        PixelPicture(id: "heart", colours: [red, pink], rows: [
            "..........",
            ".aaa..aaa.",
            "abbaaaaaaa",
            "abaaaaaaaa",
            "aaaaaaaaaa",
            ".aaaaaaaa.",
            "..aaaaaa..",
            "...aaaa...",
            "....aa....",
            "..........",
        ]),
        PixelPicture(id: "ladybird", colours: [red, black], rows: [
            "...b..b...",
            "....bb....",
            "...bbbb...",
            ".aaabbaaa.",
            "aaaabbaaaa",
            "abaabbaaba",
            "aaaabbaaaa",
            ".baabbaab.",
            "..aabbaa..",
            "...abba...",
        ]),
        PixelPicture(id: "chick", colours: [yellow, orange, black], rows: [
            "....aa....",
            "...aaaa...",
            "..aaaaaa..",
            "..acaaca..",
            "..aabbaa..",
            ".aaaaaaaa.",
            "aaaaaaaaaa",
            ".aaaaaaaa.",
            "..aaaaaa..",
            "...b..b...",
        ]),
        PixelPicture(id: "icecream", colours: [pink, 0xE0AC69, red], rows: [
            "....cc....",
            "...aaaa...",
            "..aaaaaa..",
            ".aaaaaaaa.",
            ".aaaaaaaa.",
            ".bbbbbbbb.",
            "..bbbbbb..",
            "..bbbbbb..",
            "...bbbb...",
            "....bb....",
        ]),
        PixelPicture(id: "mushroom", colours: [red, 0xE0AC69, yellow], rows: [
            "...aaaa...",
            "..aacaaa..",
            ".acaaaaca.",
            "aaaaacaaaa",
            "acaaaaaaca",
            "aaaaaaaaaa",
            "...bbbb...",
            "...bbbb...",
            "...bbbb...",
            "..bbbbbb..",
        ]),
        PixelPicture(id: "fish", colours: [orange, blue, black], rows: [
            "........b.",
            "....aaa...",
            "...abaaa..",
            "b.aabaaaa.",
            "bbaabaacaa",
            "bbaabaaaaa",
            "b.aabaaaa.",
            "...abaaa..",
            "....aaa...",
            "..........",
        ]),
        PixelPicture(id: "cat", colours: [0xFFB74D, pink, black], rows: [
            ".a......a.",
            ".aa....aa.",
            ".abaaaaba.",
            ".aaaaaaaa.",
            "aacaaaacaa",
            "aacaaaacaa",
            "aaaabbaaaa",
            "caaaaaaaac",
            ".aaaccaaa.",
            "..aaaaaa..",
        ]),
        PixelPicture(id: "pig", colours: [pink, rose, black], rows: [
            ".bb....bb.",
            ".bbaaaabb.",
            ".aaaaaaaa.",
            "aacaaaacaa",
            "aaaaaaaaaa",
            "aabbbbbbaa",
            "aabcbbcbaa",
            "aabbbbbbaa",
            ".aaaaaaaa.",
            "..aaaaaa..",
        ]),
        PixelPicture(id: "bunny", colours: [0x9E9E9E, pink, black], rows: [
            ".aa....aa.",
            ".ab....ba.",
            ".ab....ba.",
            ".aa....aa.",
            ".aaaaaaaa.",
            "aacaaaacaa",
            "aaaaaaaaaa",
            "aaaabbaaaa",
            ".aaaccaaa.",
            "..aaaaaa..",
        ]),
        PixelPicture(id: "frog", colours: [green, pink, black], rows: [
            ".aaa..aaa.",
            ".aca..aca.",
            ".aaaaaaaa.",
            "aaaaaaaaaa",
            "aaaaaaaaaa",
            "abaaaaaaba",
            "aacaaaacaa",
            ".aaccccaa.",
            "..aaaaaa..",
            ".aa....aa.",
        ]),
        PixelPicture(id: "butterfly", colours: [0x8E24AA, rose, black], rows: [
            "...c..c...",
            "aa..cc..aa",
            "aaa.cc.aaa",
            "abaaccaaba",
            "aaaaccaaaa",
            ".aaaccaaa.",
            "..bbccbb..",
            ".bbbccbbb.",
            ".babccbab.",
            "..b.cc.b..",
        ]),
        PixelPicture(id: "owl", colours: [0x8D6E63, yellow, orange, black], rows: [
            ".a......a.",
            ".aa....aa.",
            ".aaaaaaaa.",
            "abbaaaabba",
            "abdbaabdba",
            "abbaccabba",
            "aaaaccaaaa",
            ".aaaaaaaa.",
            ".aaaaaaaa.",
            "..c....c..",
        ]),
    ]

    static func picture(id: String) -> PixelPicture? { all.first { $0.id == id } }
}

/// Which squares are coloured in, per picture, kept between visits.
enum PixelProgress {
    private static func key(_ id: String) -> String { "pixel.progress.\(id)" }

    static func load(_ picture: PixelPicture) -> [Bool] {
        let count = picture.width * picture.height
        let saved = UserDefaults.standard.string(forKey: key(picture.id)) ?? ""
        let flags = saved.map { $0 == "1" }
        return flags.count == count ? flags : Array(repeating: false, count: count)
    }

    static func save(_ picture: PixelPicture, filled: [Bool]) {
        UserDefaults.standard.set(String(filled.map { $0 ? "1" : "0" }), forKey: key(picture.id))
    }
}
