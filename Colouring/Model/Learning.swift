import CoreGraphics
import Foundation
import UIKit

// MARK: Letters and words

/// One letter of the Hungarian alphabet: how the voice says it, and a word with a picture.
struct Letter: Identifiable, Hashable {
    /// The letter as written: "A", "Á", "CS", "DZS".
    let text: String
    /// Its name aloud: "á", "bé", "csé". "áá", "éé", "íí", "óó", "úú", "őő" and "űű" are doubled so the voice says the long vowel and not "kis hosszú ő".
    let name: String
    /// A word with this letter (mostly at the start) and its picture; nil for Q and Y.
    let word: String?
    let emoji: String?

    var id: String { text }

    /// What the voice says after the letter is traced: "em, mint maci".
    var spoken: String {
        guard let word else { return name }
        return "\(name), mint \(Words.spoken(word))"
    }
}

enum Alphabet {
    /// The 44 letters, in Hungarian ABC order.
    static let all: [Letter] = [
        Letter(text: "A", name: "a", word: "ALMA", emoji: "🍎"),
        Letter(text: "Á", name: "áá", word: "ÁGY", emoji: "🛏️"),
        Letter(text: "B", name: "bé", word: "BANÁN", emoji: "🍌"),
        Letter(text: "C", name: "cé", word: "CICA", emoji: "🐱"),
        Letter(text: "CS", name: "csé", word: "CSIGA", emoji: "🐌"),
        Letter(text: "D", name: "dé", word: "DINÓ", emoji: "🦕"),
        Letter(text: "DZ", name: "dzé", word: "BODZA", emoji: "🌼"),
        Letter(text: "DZS", name: "dzsé", word: "DZSEKI", emoji: "🧥"),
        Letter(text: "E", name: "e", word: "EGÉR", emoji: "🐭"),
        Letter(text: "É", name: "éé", word: "ÉJJEL", emoji: "🌙"),
        Letter(text: "F", name: "eff", word: "FA", emoji: "🌳"),
        Letter(text: "G", name: "gé", word: "GOMBA", emoji: "🍄"),
        Letter(text: "GY", name: "gyé", word: "GYERTYA", emoji: "🕯️"),
        Letter(text: "H", name: "há", word: "HAL", emoji: "🐟"),
        Letter(text: "I", name: "i", word: "ING", emoji: "👕"),
        Letter(text: "Í", name: "íí", word: "ÍJ", emoji: "🏹"),
        Letter(text: "J", name: "jé", word: "JÉG", emoji: "🧊"),
        Letter(text: "K", name: "ká", word: "KUTYA", emoji: "🐶"),
        Letter(text: "L", name: "ell", word: "LÓ", emoji: "🐴"),
        Letter(text: "LY", name: "ejj", word: "LYUK", emoji: "🕳️"),
        Letter(text: "M", name: "emm", word: "MACI", emoji: "🧸"),
        Letter(text: "N", name: "enn", word: "NAP", emoji: "☀️"),
        Letter(text: "NY", name: "enny", word: "NYUSZI", emoji: "🐰"),
        Letter(text: "O", name: "o", word: "OROSZLÁN", emoji: "🦁"),
        Letter(text: "Ó", name: "óó", word: "ÓRA", emoji: "⏰"),
        Letter(text: "Ö", name: "ö", word: "ÖLELÉS", emoji: "🤗"),
        Letter(text: "Ő", name: "őő", word: "ŐZ", emoji: "🦌"),
        Letter(text: "P", name: "pé", word: "PILLANGÓ", emoji: "🦋"),
        Letter(text: "Q", name: "kú", word: nil, emoji: nil),
        Letter(text: "R", name: "err", word: "RÓKA", emoji: "🦊"),
        Letter(text: "S", name: "ess", word: "SÜNI", emoji: "🦔"),
        Letter(text: "SZ", name: "essz", word: "SZÍV", emoji: "❤️"),
        Letter(text: "T", name: "té", word: "TEHÉN", emoji: "🐄"),
        Letter(text: "TY", name: "tyé", word: "TYÚK", emoji: "🐔"),
        Letter(text: "U", name: "u", word: "UBORKA", emoji: "🥒"),
        Letter(text: "Ú", name: "úú", word: "ÚT", emoji: "🛣️"),
        Letter(text: "Ü", name: "ü", word: "ÜVEG", emoji: "🫙"),
        Letter(text: "Ű", name: "űű", word: "ŰRHAJÓ", emoji: "🚀"),
        Letter(text: "V", name: "vé", word: "VONAT", emoji: "🚂"),
        Letter(text: "W", name: "dupla vé", word: "WC", emoji: "🚽"),
        Letter(text: "X", name: "iksz", word: "TAXI", emoji: "🚕"),
        Letter(text: "Y", name: "ipszilon", word: nil, emoji: nil),
        Letter(text: "Z", name: "zé", word: "ZEBRA", emoji: "🦓"),
        Letter(text: "ZS", name: "zsé", word: "ZSIRÁF", emoji: "🦒"),
    ]

    static func letter(_ text: String) -> Letter? { all.first { $0.text == text } }

    /// Splits a word into Hungarian letters: "CSIGA" is CS, I, G, A.
    static func split(_ word: String) -> [String] {
        let multi = ["DZS", "CS", "DZ", "GY", "LY", "NY", "SZ", "TY", "ZS"]
        var out: [String] = []
        var rest = Substring(word.uppercased())
        while !rest.isEmpty {
            if let m = multi.first(where: { rest.hasPrefix($0) }) {
                out.append(m)
                rest = rest.dropFirst(m.count)
            } else {
                out.append(String(rest.removeFirst()))
            }
        }
        return out
    }
}

/// A word under a finished picture: big letters to look at, read aloud.
struct Word: Identifiable, Hashable {
    let text: String
    var id: String { text }
    var letters: [String] { Alphabet.split(text) }
}

enum Words {
    /// Sheet id parts (split at "-") and the Hungarian word for that picture.
    private static let bySheetPart: [String: String] = [
        // Built-in themes Háziállatok and Vadállatok (generated art, 2026-12-14)
        "cica": "CICA", "malac": "MALAC", "tehen": "TEHÉN", "lo": "LÓ", "birka": "BIRKA", "kecske": "KECSKE", "kacsa": "KACSA", "tyuk": "TYÚK", "kakas": "KAKAS", "szamar": "SZAMÁR", "pulyka": "PULYKA", "horcsog": "HÖRCSÖG", "csibe": "CSIBE", "barany": "BÁRÁNY", "poni": "PÓNI", "aranyhal": "ARANYHAL", "zsiraf": "ZSIRÁF", "majom": "MAJOM", "medve": "MEDVE", "zebra": "ZEBRA", "vizilo": "VÍZILÓ", "orrszarvu": "ORRSZARVÚ", "tigris": "TIGRIS", "farkas": "FARKAS", "szarvas": "SZARVAS", "koala": "KOALA", "kenguru": "KENGURU", "teve": "TEVE", "mosomedve": "MOSÓMEDVE", "beka": "BÉKA",
        // Built-in themes Gyümölcs, Otthon, Kert (generated art)
        "alma": "ALMA", "korte": "KÖRTE", "repa": "RÉPA", "eper": "EPER", "szolo": "SZŐLŐ", "cseresznye": "CSERESZNYE", "ananasz": "ANANÁSZ", "dinnye": "DINNYE", "paradicsom": "PARADICSOM", "tok": "TÖK", "kukorica": "KUKORICA", "paprika": "PAPRIKA", "gomba": "GOMBA", "uborka": "UBORKA", "krumpli": "KRUMPLI", "hagyma": "HAGYMA", "retek": "RETEK", "kosar": "KOSÁR", "brokkoli": "BROKKOLI", "haz": "HÁZ", "maci": "MACI", "baba": "BABA", "lufi": "LUFI", "sarkany": "SÁRKÁNY", "torony": "TORONY", "hinta": "HINTA", "agy": "ÁGY", "szek": "SZÉK", "bogre": "BÖGRE", "lampa": "LÁMPA", "esernyo": "ESERNYŐ", "csizma": "CSIZMA", "kalap": "KALAP", "ajandek": "AJÁNDÉK", "hintalo": "HINTALÓ", "vodor": "VÖDÖR", "robot": "ROBOT", "virag": "VIRÁG", "fa": "FA", "katica": "KATICA", "meh": "MÉH", "csiga": "CSIGA", "pillango": "PILLANGÓ", "napraforgo": "NAPRAFORGÓ", "tulipan": "TULIPÁN", "hernyo": "HERNYÓ", "szitakoto": "SZITAKÖTŐ", "hangya": "HANGYA", "kanna": "KANNA", "feszek": "FÉSZEK", "madar": "MADÁR", "szivarvany": "SZIVÁRVÁNY", "nap": "NAP", "level": "LEVÉL", "pok": "PÓK", "saska": "SÁSKA", "talicska": "TALICSKA", "torpe": "TÖRPE",
        // Built-in themes Tenger and Járművek (generated art)
        "hal": "HAL", "teknos": "TEKNŐS", "csikohal": "CSIKÓHAL", "kagylo": "KAGYLÓ", "siraly": "SIRÁLY", "hattyu": "HATTYÚ", "capa": "CÁPA", "auto": "AUTÓ", "hajo": "HAJÓ", "bicikli": "BICIKLI", "helikopter": "HELIKOPTER", "raketa": "RAKÉTA", "teherauto": "TEHERAUTÓ", "mento": "MENTŐ", "motor": "MOTOR", "kotro": "KOTRÓ", "villamos": "VILLAMOS", "roller": "ROLLER", "billenos": "BILLENŐS", "gozmozdony": "GŐZMOZDONY", "iskolabusz": "ISKOLABUSZ",
        // Old built-in starter sheets (kept: downloaded themes may still use the words)
        "sun": "NAP", "house": "HÁZ", "flowers": "VIRÁG", "fish": "HAL", "car": "AUTÓ",
        "butterfly": "PILLANGÓ", "cat": "CICA", "balloons": "LUFI", "rocket": "RAKÉTA",
        "snail": "CSIGA", "icecream": "FAGYI", "rainbow": "SZIVÁRVÁNY",
        // Downloaded simple themes (animals, vehicles, fairy tale, sea)
        "macska": "CICA", "kutya": "KUTYA", "nyuszi": "NYUSZI", "elefant": "ELEFÁNT",
        "oroszlan": "OROSZLÁN", "bagoly": "BAGOLY", "busz": "BUSZ", "vonat": "VONAT",
        "repulo": "REPÜLŐ", "traktor": "TRAKTOR", "tuzolto": "TŰZOLTÓ", "ballon": "LÉGGÖMB",
        "kastely": "KASTÉLY", "korona": "KORONA", "unikornis": "UNIKORNIS", "gombahaz": "GOMBAHÁZ",
        "hercegno": "HERCEGNŐ", "torta": "TORTA", "balna": "BÁLNA", "polip": "POLIP", "rak": "RÁK",
        "medusza": "MEDÚZA", "tengericsillag": "CSILLAG", "vitorlas": "HAJÓ",
    ]

    /// The word for a sheet, when the app knows one.
    static func forSheet(_ sheetID: String) -> Word? {
        for part in sheetID.lowercased().split(separator: "-") {
            if let text = bySheetPart[String(part)] { return Word(text: text) }
        }
        return nil
    }

    /// How the voice reads a written word ("WC" is "vécé").
    static func spoken(_ text: String) -> String {
        text == "WC" ? "vécé" : text.lowercased()
    }
}

// MARK: Tracing shapes

/// A digit or letter to trace: strokes in order, each a list of points along the stroke.
/// Coordinates: a box `width` wide and 160 high; the shape sits from y 30 to y 150, accents above.
struct Glyph {
    let width: CGFloat
    let strokes: [[CGPoint]]
    static let height: CGFloat = 160
}

enum Glyphs {
    /// Path words: "M x,y" moves, "L x,y" draws a line, "A cx,cy,rx,ry,from,to" draws an arc
    /// (angles in degrees, 0 = right, 90 = down). "|" starts the next stroke.
    private static let base: [String: (CGFloat, String)] = [
        "A": (100, "M8,150 L50,30 L92,150 | M24,108 L76,108"),
        "B": (90, "M15,30 L15,150 | M15,30 L52,30 A52,59,28,29,-90,90 L15,88 | M15,88 L56,88 A56,119,31,31,-90,90 L15,150"),
        "C": (100, "A55,90,42,60,-40,-320"),
        "D": (95, "M15,30 L15,150 | M15,30 L40,30 A40,90,45,60,-90,90 L15,150"),
        "E": (85, "M15,30 L15,150 | M15,30 L78,30 | M15,90 L68,90 | M15,150 L78,150"),
        "F": (80, "M15,30 L15,150 | M15,30 L75,30 | M15,90 L65,90"),
        "G": (105, "A57,90,44,60,-40,-360 L62,90"),
        "H": (100, "M15,30 L15,150 | M85,30 L85,150 | M15,90 L85,90"),
        "I": (40, "M20,30 L20,150"),
        "J": (80, "M62,30 L62,112 A36,112,26,30,0,180"),
        "K": (90, "M15,30 L15,150 | M80,30 L15,98 | M38,80 L84,150"),
        "L": (80, "M15,30 L15,150 L75,150"),
        "M": (120, "M12,150 L12,30 L60,112 L108,30 L108,150"),
        "N": (100, "M15,150 L15,30 L85,150 L85,30"),
        "O": (110, "A55,90,44,60,-90,270"),
        "P": (88, "M15,30 L15,150 | M15,30 L52,30 A52,61,31,31,-90,90 L15,92"),
        "Q": (110, "A55,90,44,60,-90,270 | M64,118 L100,158"),
        "R": (92, "M15,30 L15,150 | M15,30 L52,30 A52,61,31,31,-90,90 L15,92 | M45,92 L86,150"),
        "S": (90, "A50,60,34,30,-20,-270 A50,120,36,30,-90,160"),
        "T": (100, "M10,30 L90,30 | M50,30 L50,150"),
        "U": (100, "M15,30 L15,110 A50,110,35,40,180,0 L85,30"),
        "V": (100, "M8,30 L50,150 L92,30"),
        "W": (124, "M6,30 L34,150 L62,62 L90,150 L118,30"),
        "X": (96, "M12,30 L84,150 | M84,30 L12,150"),
        "Y": (100, "M10,30 L50,92 | M90,30 L50,92 L50,150"),
        "Z": (96, "M12,30 L84,30 L12,150 L84,150"),
        "0": (90, "A45,90,36,60,-30,-390"),
        "1": (70, "M18,58 L46,30 L46,150"),
        "2": (95, "A48,64,34,34,200,400 L14,150 L84,150"),
        "3": (90, "A46,60,32,30,200,450 A46,120,36,30,270,520"),
        "4": (95, "M58,30 L10,110 L88,110 | M66,62 L66,150"),
        "5": (90, "M24,30 L20,86 A46,114,36,36,235,515 | M24,30 L80,30"),
        "6": (90, "M72,32 L44,56 L24,92 L18,114 A48,114,30,34,180,-180"),
        "7": (90, "M12,30 L80,30 L34,150"),
        "8": (90, "A45,60,28,30,315,90 A45,120,34,30,-90,270 A45,60,28,30,90,-45"),
        "9": (90, "A44,62,32,32,0,-360 L76,150"),
    ]

    /// Accented vowels: the plain letter and the mark above it.
    private static let accents: [Character: (Character, String)] = [
        "Á": ("A", "acute"), "É": ("E", "acute"), "Í": ("I", "acute"), "Ó": ("O", "acute"),
        "Ö": ("O", "umlaut"), "Ő": ("O", "double"), "Ú": ("U", "acute"), "Ü": ("U", "umlaut"),
        "Ű": ("U", "double"),
    ]

    private static func accentPath(_ kind: String, cx: CGFloat) -> String {
        func n(_ v: CGFloat) -> String { String(format: "%.0f", v) }
        switch kind {
        case "acute": return "M\(n(cx - 8)),22 L\(n(cx + 12)),2"
        case "umlaut": return "M\(n(cx - 17)),14 L\(n(cx - 15)),16 | M\(n(cx + 15)),14 L\(n(cx + 17)),16"
        default: return "M\(n(cx - 26)),22 L\(n(cx - 8)),2 | M\(n(cx - 2)),22 L\(n(cx + 16)),2"
        }
    }

    /// The shape for a digit ("7") or a letter ("CS"), letters of a digraph side by side.
    static func glyph(_ text: String) -> Glyph? {
        var strokes: [[CGPoint]] = []
        var x: CGFloat = 0
        let gap: CGFloat = 16
        for ch in text.uppercased() {
            let path: String
            let width: CGFloat
            if let accent = accents[ch], let plain = base[String(accent.0)] {
                width = plain.0
                path = plain.1 + " | " + accentPath(accent.1, cx: plain.0 / 2)
            } else if let plain = base[String(ch)] {
                width = plain.0
                path = plain.1
            } else {
                return nil
            }
            if x > 0 { x += gap }
            strokes += parse(path).map { $0.map { CGPoint(x: $0.x + x, y: $0.y) } }
            x += width
        }
        return Glyph(width: x, strokes: strokes.map { resample($0, step: 3) })
    }

    /// Reads the path words into strokes of points (arcs as points every 5 degrees).
    private static func parse(_ path: String) -> [[CGPoint]] {
        path.split(separator: "|").map { stroke in
            var points: [CGPoint] = []
            for token in stroke.split(separator: " ") {
                guard let kind = token.first else { continue }
                let nums = token.dropFirst().split(separator: ",").compactMap { Double($0) }.map { CGFloat($0) }
                switch kind {
                case "M", "L":
                    guard nums.count == 2 else { continue }
                    points.append(CGPoint(x: nums[0], y: nums[1]))
                case "A":
                    guard nums.count == 6 else { continue }
                    let (cx, cy, rx, ry, a0, a1) = (nums[0], nums[1], nums[2], nums[3], nums[4], nums[5])
                    let steps = max(2, Int(abs(a1 - a0) / 5))
                    for k in 0...steps {
                        let a = (a0 + (a1 - a0) * CGFloat(k) / CGFloat(steps)) * .pi / 180
                        points.append(CGPoint(x: cx + rx * cos(a), y: cy + ry * sin(a)))
                    }
                default:
                    continue
                }
            }
            return points
        }
    }

    /// Points at an even spacing along the stroke, so the finger moves along them smoothly.
    private static func resample(_ points: [CGPoint], step: CGFloat) -> [CGPoint] {
        guard step > 0, var last = points.first else { return [] }
        var out = [last]
        var carry: CGFloat = 0
        for p in points.dropFirst() {
            var len = hypot(p.x - last.x, p.y - last.y)
            while carry + len >= step, len > 0 {
                let t = (step - carry) / len
                last = CGPoint(x: last.x + (p.x - last.x) * t, y: last.y + (p.y - last.y) * t)
                out.append(last)
                len = hypot(p.x - last.x, p.y - last.y)
                carry = 0
            }
            carry += len
            last = p
        }
        if let end = points.last, out.last != end { out.append(end) }
        return out
    }
}

// MARK: Done list

/// What the child has finished, once each ("trace:A" = the letter A, shown as a tick in the learning lists).
/// The name is from the old sticker book (removed 2026-12-14); the stored key stays, so ticks are kept.
enum StickerBook {
    private static let key = "book.items"

    static var items: [String] { UserDefaults.standard.stringArray(forKey: key) ?? [] }

    static func add(_ id: String) {
        var list = items
        guard !list.contains(id) else { return }
        list.append(id)
        UserDefaults.standard.set(list, forKey: key)
    }

    /// Removes the stickers whose id starts with a prefix ("trace:" = traced digits and letters).
    /// Returns how many went.
    @discardableResult
    static func remove(prefix: String) -> Int {
        let list = items
        let kept = list.filter { !$0.hasPrefix(prefix) }
        guard kept.count != list.count else { return 0 }
        UserDefaults.standard.set(kept, forKey: key)
        return list.count - kept.count
    }
}

// MARK: Blank paper

/// Drawing on blank paper of a colour: no line art, free drawing.
enum BlankPaper {
    static let themeID = "paper"
    /// Sheet id and paper colour.
    struct Paper: Identifiable {
        let id: String
        let hex: UInt32
    }
    static let papers: [Paper] = [
        Paper(id: "white", hex: 0xFFFFFF), Paper(id: "black", hex: 0x15151F), Paper(id: "blue", hex: 0xCFE8FF),
        Paper(id: "pink", hex: 0xFFD6E7), Paper(id: "yellow", hex: 0xFFF3B0),
    ]

    static func paper(themeID: String, sheetID: String) -> UInt32? {
        guard themeID == Self.themeID else { return nil }
        return papers.first { $0.id == sheetID }?.hex ?? 0xFFFFFF
    }

    /// An empty, see-through sheet the size of the line art pictures.
    static let lineArt: CGImage = {
        let w = 2048, h = 1536
        let ctx = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
                            space: CGColorSpace(name: CGColorSpace.sRGB)!,
                            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        ctx.clear(CGRect(x: 0, y: 0, width: w, height: h))
        return ctx.makeImage()!
    }()
}
