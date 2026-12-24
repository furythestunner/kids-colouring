import SwiftUI
import UIKit

/// The puzzle for grown-ups (Balázs, 2026-12-22): 48, 108 or 192 pieces. This file holds the cut pieces, the state of
/// one puzzle and its saved file. The screens are in `Screens/JigsawView.swift`, the board in `Screens/JigsawBoard.swift`.
enum Jigsaw {
    /// Pieces along the short and the long side. The sheets are 4:3, so the pieces are square.
    static let levels: [(short: Int, long: Int)] = [(6, 8), (9, 12), (12, 16)]

    static func count(_ level: Int) -> Int { levels[level].short * levels[level].long }

    /// The puzzle's own pictures, 1344 x 1008 (Balázs, 2026-12-23: they need not look like a child's drawing). Made with
    /// FLUX.2 klein; the prompts are in `tools/jigsaw_pictures.txt`. A new one = an asset jigsaw_<name> and its name here.
    static let ownTheme = "jigsaw"
    static let ownPictures = ["alps", "bookshop", "reef", "harbour", "tulips", "christmas", "garden", "lanterns",
                              "balloons", "jungle", "canal", "spices", "flowers", "winter", "castle"]

    /// As large as a sheet, so the pieces get the same smooth cut.
    static func ownPicture(_ name: String) async -> UIImage? {
        await Task.detached(priority: .userInitiated) { () -> UIImage? in
            guard let picture = UIImage(named: "jigsaw_\(name)") else { return nil }
            let size = CGSize(width: 2048, height: 1536)
            let format = UIGraphicsImageRendererFormat()
            format.scale = 1
            format.opaque = true
            return UIGraphicsImageRenderer(size: size, format: format).image { ctx in
                ctx.cgContext.interpolationQuality = .high
                picture.draw(in: CGRect(origin: .zero, size: size))
            }
        }.value
    }

    /// Sheets that have a drawn background of their own, the fullest first.
    private static let fullSheets = ["jegvarazs-03", "mesehosok-08", "mesehosok-11", "jegvarazs-04", "mesehosok-06",
                                     "jegvarazs-06", "jegvarazs-02", "jegvarazs-13", "jegvarazs-05"]

    /// The pictures: first the sheets with a background of their own, then the sheets with the most areas of every
    /// theme, at most 8 per theme. The first ones do not count in the 8, so no started puzzle drops off the list.
    static func sheets(library: ThemeLibrary) -> [(theme: Theme, sheet: SheetInfo)] {
        func areas(_ sheet: SheetInfo) -> Int { (sheet.colours ?? []).filter { $0.eye != true }.count }
        var found: [(theme: Theme, sheet: SheetInfo)] = []
        for group in [ThemeGroup.characters, .mascots, .basic] {
            for theme in library.themes where theme.group == group {
                let detailed = theme.sheets.filter { areas($0) >= 60 }.sorted { areas($0) > areas($1) }
                let full = detailed.filter { fullSheets.contains($0.id) }
                let others = detailed.filter { !fullSheets.contains($0.id) }.prefix(8)
                for sheet in full + others { found.append((theme: theme, sheet: sheet)) }
            }
        }
        func rank(_ item: (theme: Theme, sheet: SheetInfo)) -> Int { fullSheets.firstIndex(of: item.sheet.id) ?? fullSheets.count }
        return found.filter { rank($0) < fullSheets.count }.sorted { rank($0) < rank($1) } + found.filter { rank($0) == fullSheets.count }
    }
}

/// Random numbers that repeat for the same seed, so a saved puzzle gets the same cut again (SplitMix64).
struct SeededRandom: RandomNumberGenerator {
    private var state: UInt64
    init(seed: UInt64) { state = seed }
    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}

/// A picture cut into many pieces. The knobs differ in size and place, so pieces with the same colour still differ.
struct JigsawArt {
    let cols: Int
    let rows: Int
    let full: UIImage
    /// The small picture in the corner.
    let small: UIImage
    /// Row by row.
    let pieces: [UIImage]
    /// Room around a piece's cell for its knobs, as a share of the picture's width.
    let margin: CGFloat

    var aspect: CGFloat { full.size.width / max(full.size.height, 1) }

    func isEdge(_ i: Int) -> Bool {
        let c = i % cols, r = i / cols
        return c == 0 || r == 0 || c == cols - 1 || r == rows - 1
    }

    func isCorner(_ i: Int) -> Bool {
        let c = i % cols, r = i / cols
        return (c == 0 || c == cols - 1) && (r == 0 || r == rows - 1)
    }

    /// The pieces that share a side with this one.
    func neighbours(_ i: Int) -> [Int] {
        let c = i % cols, r = i / cols
        return [r > 0 ? i - cols : nil, r < rows - 1 ? i + cols : nil, c > 0 ? i - 1 : nil, c < cols - 1 ? i + 1 : nil].compactMap { $0 }
    }

    static func make(_ picture: UIImage, source: PuzzleSource, level: Int, seed: UInt64) async -> JigsawArt {
        await Task.detached(priority: .userInitiated) {
            cut(source.themeID == Jigsaw.ownTheme ? picture : JigsawScene.fillPaper(of: picture, sheetID: source.sheetID), level: level, seed: seed)
        }.value
    }

    private struct Edge {
        var side: CGFloat = 0
        var shift: CGFloat = 0
        var knob: CGFloat = 0
        /// The same edge seen from the neighbour, walked the other way.
        var turned: Edge { Edge(side: -side, shift: -shift, knob: knob) }
        /// The same edge from the same piece, walked the other way.
        var reversed: Edge { Edge(side: side, shift: -shift, knob: knob) }
    }

    private static func cut(_ picture: UIImage, level: Int, seed: UInt64) -> JigsawArt {
        let size = picture.size
        let grid = Jigsaw.levels[min(max(level, 0), Jigsaw.levels.count - 1)]
        let wide = size.width >= size.height
        let cols = wide ? grid.long : grid.short, rows = wide ? grid.short : grid.long
        let w = size.width / CGFloat(cols), h = size.height / CGFloat(rows)
        let small = min(w, h), room = small * 0.27
        var random = SeededRandom(seed: seed)
        func edges() -> [[Edge]] {
            (0..<rows).map { _ in
                (0..<cols).map { _ in
                    Edge(side: Bool.random(using: &random) ? 1 : -1,
                         shift: CGFloat.random(in: -0.1...0.1, using: &random) * small,
                         knob: CGFloat.random(in: 0.19...0.25, using: &random) * small)
                }
            }
        }
        // The right and the bottom edge of each piece, walked to the right or down.
        let rights = edges(), bottoms = edges()

        func outline(_ c: Int, _ r: Int) -> UIBezierPath {
            let x0 = CGFloat(c) * w, x1 = x0 + w, y0 = CGFloat(r) * h, y1 = y0 + h
            let top = r == 0 ? Edge() : bottoms[r - 1][c].turned.reversed
            let right = c == cols - 1 ? Edge() : rights[r][c]
            let bottom = r == rows - 1 ? Edge() : bottoms[r][c].reversed
            let left = c == 0 ? Edge() : rights[r][c - 1].turned
            let path = UIBezierPath()
            path.move(to: CGPoint(x: x0, y: y0))
            func add(_ edge: Edge, to end: CGPoint, out: CGVector) {
                PuzzleArt.addEdge(path, to: end, out: out, side: edge.side, knob: edge.knob, shift: edge.shift)
            }
            add(top, to: CGPoint(x: x1, y: y0), out: CGVector(dx: 0, dy: -1))
            add(right, to: CGPoint(x: x1, y: y1), out: CGVector(dx: 1, dy: 0))
            add(bottom, to: CGPoint(x: x0, y: y1), out: CGVector(dx: 0, dy: 1))
            add(left, to: CGPoint(x: x0, y: y0), out: CGVector(dx: -1, dy: 0))
            path.close()
            path.lineJoinStyle = .round
            return path
        }

        let ink = UIColor(Cartoon.ink).withAlphaComponent(0.7)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let box = CGSize(width: w + 2 * room, height: h + 2 * room)
        let whole = CGRect(origin: .zero, size: size)
        var pieces: [UIImage] = []
        for r in 0..<rows {
            for c in 0..<cols {
                let corner = CGPoint(x: CGFloat(c) * w - room, y: CGFloat(r) * h - room)
                // Only the part under the piece is drawn: 192 times the whole picture would be slow.
                let part = CGRect(origin: corner, size: box).intersection(whole).integral.intersection(whole)
                pieces.append(UIGraphicsImageRenderer(size: box, format: format).image { ctx in
                    let cg = ctx.cgContext
                    cg.translateBy(x: -corner.x, y: -corner.y)
                    let path = outline(c, r)
                    cg.saveGState()
                    path.addClip()
                    if let crop = picture.cgImage?.cropping(to: part) { UIImage(cgImage: crop).draw(in: part) }
                    cg.restoreGState()
                    ink.setStroke()
                    path.lineWidth = max(1.5, small * 0.014)
                    path.stroke()
                })
            }
        }
        let thumb = picture.preparingThumbnail(of: CGSize(width: size.width / 8, height: size.height / 8)) ?? picture
        return JigsawArt(cols: cols, rows: rows, full: picture, small: thumb, pieces: pieces, margin: room / size.width)
    }
}

/// The background of a grown-up puzzle. The sheets have one plain paper colour around the drawing, and dozens of
/// pieces in one colour are no fun. So the paper becomes a colour run with stars, flowers and rings.
enum JigsawScene {
    private static let run: [UInt32] = [0xF9B4C4, 0xFDD99A, 0xB5E3B0, 0x9FD3F2, 0xC9B2EE]
    private static let shapes: [UInt32] = [0xFFFFFF, 0xF07F9B, 0xF7B24A, 0x6DBE7B, 0x5BA8E0, 0x9A79D3]

    /// Swaps the paper colour of `ColouredSheet` for the background. A pixel that is the paper colour made darker
    /// (the soft rim of a line) keeps its darkness. The same sheet always gets the same background.
    static func fillPaper(of picture: UIImage, sheetID: String) -> UIImage {
        guard let image = picture.cgImage else { return picture }
        let w = image.width, h = image.height
        func context() -> CGContext? {
            CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
                      space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
        }
        guard let front = context(), let back = context() else { return picture }
        front.draw(image, in: CGRect(x: 0, y: 0, width: w, height: h))
        paint(back, width: CGFloat(w), height: CGFloat(h), seed: UInt64(sheetID.unicodeScalars.reduce(0) { $0 + Int($1.value) }))
        guard let a = front.data?.assumingMemoryBound(to: UInt8.self),
              let b = back.data?.assumingMemoryBound(to: UInt8.self) else { return picture }
        let paper = ColouredSheet.paper(for: sheetID)
        let pr = 1 / Float((paper >> 16) & 255), pg = 1 / Float((paper >> 8) & 255), pb = 1 / Float(paper & 255)
        var i = 0
        while i < w * h * 4 {
            let r = Float(a[i]) * pr, g = Float(a[i + 1]) * pg, bl = Float(a[i + 2]) * pb
            if max(r, g, bl) - min(r, g, bl) < 0.03 {
                let k = min(1, (r + g + bl) / 3)
                a[i] = UInt8(Float(b[i]) * k)
                a[i + 1] = UInt8(Float(b[i + 1]) * k)
                a[i + 2] = UInt8(Float(b[i + 2]) * k)
            }
            i += 4
        }
        return front.makeImage().map { UIImage(cgImage: $0) } ?? picture
    }

    private static func paint(_ cg: CGContext, width w: CGFloat, height h: CGFloat, seed: UInt64) {
        var random = SeededRandom(seed: seed)
        let first = Int.random(in: 0..<run.count, using: &random)
        let colours = run.indices.map { UIColor(hex: run[($0 + first) % run.count]).cgColor }
        if let gradient = CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB), colors: colours as CFArray, locations: nil) {
            cg.drawLinearGradient(gradient, start: .zero, end: CGPoint(x: w, y: h),
                                  options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
        }
        // At least one shape on nearly every piece, also on the smallest (1/16 of the long side).
        let step = max(w, h) / 17
        for row in 0...Int(h / step) {
            for col in -1...Int(w / step) {
                func jitter() -> CGFloat { CGFloat.random(in: -0.22...0.22, using: &random) }
                let x = (CGFloat(col) + (row % 2 == 0 ? 0.5 : 1) + jitter()) * step
                let y = (CGFloat(row) + 0.5 + jitter()) * step
                let s = step * CGFloat.random(in: 0.2...0.36, using: &random)
                let turn = CGFloat.random(in: 0...(2 * .pi), using: &random)
                let colour = UIColor(hex: shapes[Int.random(in: 0..<shapes.count, using: &random)]).withAlphaComponent(0.6).cgColor
                cg.setFillColor(colour)
                cg.setStrokeColor(colour)
                func circle(_ cx: CGFloat, _ cy: CGFloat, _ r: CGFloat) -> CGRect {
                    CGRect(x: cx - r, y: cy - r, width: 2 * r, height: 2 * r)
                }
                switch Int.random(in: 0..<4, using: &random) {
                case 0:
                    cg.fillEllipse(in: circle(x, y, s * 0.8))
                case 1:
                    for i in 0..<10 {
                        let angle = turn + CGFloat(i) * .pi / 5, r = s * (i % 2 == 0 ? 1.1 : 0.5)
                        let p = CGPoint(x: x + cos(angle) * r, y: y + sin(angle) * r)
                        if i == 0 { cg.move(to: p) } else { cg.addLine(to: p) }
                    }
                    cg.closePath()
                    cg.fillPath()
                case 2:
                    for i in 0..<5 {
                        let angle = turn + CGFloat(i) * 2 * .pi / 5
                        cg.fillEllipse(in: circle(x + cos(angle) * s * 0.6, y + sin(angle) * s * 0.6, s * 0.42))
                    }
                    cg.setFillColor(UIColor.white.cgColor)
                    cg.fillEllipse(in: circle(x, y, s * 0.3))
                default:
                    cg.setLineWidth(s * 0.32)
                    cg.strokeEllipse(in: circle(x, y, s * 0.84))
                }
            }
        }
    }
}

/// A started puzzle on disk: one small file per picture and level.
struct JigsawSave: Codable {
    var seed: UInt64
    var placed: [Int]
    /// Pieces that lie beside or on the board, lowest first: number and middle, as a share of the board.
    var loose: [Loose]
    var tray: [Int]

    struct Loose: Codable {
        let piece: Int
        var x: Double
        var y: Double
    }

    private static var folder: URL { URL.applicationSupportDirectory.appendingPathComponent("Jigsaw", isDirectory: true) }

    private static func file(_ source: PuzzleSource, level: Int) -> URL {
        folder.appendingPathComponent("\(source.themeID)_\(source.sheetID)_\(level).json")
    }

    /// nil: nothing saved, or the file does not hold every piece exactly once.
    static func load(_ source: PuzzleSource, level: Int) -> JigsawSave? {
        guard let data = try? Data(contentsOf: file(source, level: level)),
              let save = try? JSONDecoder().decode(JigsawSave.self, from: data),
              (save.placed + save.loose.map(\.piece) + save.tray).sorted() == Array(0..<Jigsaw.count(level)) else { return nil }
        return save
    }

    func write(_ source: PuzzleSource, level: Int) {
        try? FileManager.default.createDirectory(at: Self.folder, withIntermediateDirectories: true)
        try? JSONEncoder().encode(self).write(to: Self.file(source, level: level), options: .atomic)
    }

    static func delete(_ source: PuzzleSource, level: Int) {
        try? FileManager.default.removeItem(at: file(source, level: level))
    }
}

/// One puzzle while it is played. Every change is saved at once.
@MainActor
final class JigsawGame: ObservableObject {
    let source: PuzzleSource
    let level: Int
    @Published private(set) var art: JigsawArt?
    @Published private(set) var placed: Set<Int> = []
    @Published private(set) var finished = false
    private(set) var loose: [JigsawSave.Loose] = []
    private(set) var tray: [Int] = []
    private(set) var seed: UInt64 = 0
    private var picture: UIImage?

    init(source: PuzzleSource, level: Int) {
        self.source = source
        self.level = level
    }

    /// Goes on with the saved puzzle, or cuts a new one. false: the picture is gone.
    func start(library: ThemeLibrary) async -> Bool {
        guard art == nil else { return true }
        if picture == nil, source.themeID == Jigsaw.ownTheme {
            picture = await Jigsaw.ownPicture(source.sheetID)
        } else if picture == nil {
            guard let theme = library.theme(id: source.themeID), let sheet = theme.sheet(id: source.sheetID) else { return false }
            picture = await ColouredSheet.picture(theme: theme, sheet: sheet, maxSide: 2048)
        }
        guard let picture else { return false }
        let save = JigsawSave.load(source, level: level)
            ?? JigsawSave(seed: .random(in: 0...UInt64.max), placed: [], loose: [], tray: Array(0..<Jigsaw.count(level)).shuffled())
        let cut = await JigsawArt.make(picture, source: source, level: level, seed: save.seed)
        guard !Task.isCancelled else { return true }
        seed = save.seed
        placed = Set(save.placed)
        loose = save.loose
        tray = save.tray
        finished = false
        art = cut
        return true
    }

    func restart(library: ThemeLibrary) async {
        JigsawSave.delete(source, level: level)
        art = nil
        _ = await start(library: library)
    }

    /// Edge and corner pieces find their place alone; an inner piece needs a neighbour that is in its place.
    func canSnap(_ piece: Int) -> Bool {
        guard let art else { return false }
        return art.isEdge(piece) || art.neighbours(piece).contains { placed.contains($0) }
    }

    /// The piece is in its place.
    func place(_ piece: Int) {
        take(piece)
        placed.insert(piece)
        if placed.count == Jigsaw.count(level) {
            JigsawSave.delete(source, level: level)
            finished = true
        } else {
            save()
        }
    }

    /// The piece stays where it was put down.
    func lay(_ piece: Int, x: Double, y: Double) {
        take(piece)
        loose.append(.init(piece: piece, x: x, y: y))
        save()
    }

    /// Back into the tray, before the piece `next` (nil: at the end).
    func putBack(_ piece: Int, before next: Int?) {
        take(piece)
        tray.insert(piece, at: next.flatMap { tray.firstIndex(of: $0) } ?? tray.count)
        save()
    }

    private func take(_ piece: Int) {
        tray.removeAll { $0 == piece }
        loose.removeAll { $0.piece == piece }
    }

    private func save() {
        JigsawSave(seed: seed, placed: placed.sorted(), loose: loose, tray: tray).write(source, level: level)
    }
}
