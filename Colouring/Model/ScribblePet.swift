import UIKit

/// The eight parts of the tray. Eyes may come any number of times, of the others there is one of each place.
enum PetPart: String, Codable, CaseIterable {
    case eye, eyes, smile, teeth, boots, bird, arms, horns

    enum Place { case eyes, mouth, legs, arms, horns }

    var place: Place {
        switch self {
        case .eye, .eyes: return .eyes
        case .smile, .teeth: return .mouth
        case .boots, .bird: return .legs
        case .arms: return .arms
        case .horns: return .horns
        }
    }

    var label: String {
        switch self {
        case .eye: return "Egy szem"
        case .eyes: return "Két szem"
        case .smile: return "Mosoly"
        case .teeth: return "Fogas száj"
        case .boots: return "Csizma"
        case .bird: return "Madárláb"
        case .arms: return "Kar"
        case .horns: return "Szarv"
        }
    }
}

struct PetStroke: Codable {
    var colour: UInt32
    var points: [CGPoint]
}

struct PlacedPart: Codable {
    var part: PetPart
    var at: CGPoint
}

/// What is on the paper: her lines and the parts. All places are in points of a paper of `PetDrawing.paper`.
struct PetDrawing: Codable {
    var strokes: [PetStroke] = []
    var parts: [PlacedPart] = []

    static let paper = CGSize(width: 808, height: 590)
    static let pen: CGFloat = 24
    var isEmpty: Bool { strokes.isEmpty && parts.isEmpty }
}

/// A finished creature of the meadow. `lane`: how far in front it walks (0 to 2).
struct ScribblePet: Codable, Identifiable {
    var id = UUID()
    var drawing: PetDrawing
    var lane: Int
}

/// The body made of her lines: closed holes get a light tint of the line around them, a white rim comes, and it knows
/// where it is solid, so legs, arms and eyes find a hold also on a thin open scribble.
final class PetBody {
    /// Where the solid part is, on the paper.
    let box: CGRect
    /// The colour she used most.
    let colour: UInt32
    let image: UIImage
    /// Where `image` goes on the paper.
    let imageBox: CGRect

    // Half the size of the paper.
    private static let w = Int(PetDrawing.paper.width) / 2, h = Int(PetDrawing.paper.height) / 2
    private let solid: [Bool]

    /// `detail`: pixels for one point of the paper.
    init?(_ strokes: [PetStroke], detail: CGFloat) {
        guard !strokes.isEmpty else { return nil }
        let w = Self.w, h = Self.h, n = w * h
        var colours: [UInt32] = [], counts: [Int] = []
        for stroke in strokes {
            if let i = colours.firstIndex(of: stroke.colour) {
                counts[i] += stroke.points.count
            } else {
                colours.append(stroke.colour)
                counts.append(stroke.points.count)
            }
        }
        colour = colours[counts.indices.max { counts[$0] < counts[$1] } ?? 0]
        let paths = strokes.map { Self.path($0.points) }

        // Every pixel under a line holds the number of its colour (from 1), 20 apart so that no rounding mixes them.
        var ink = [UInt8](repeating: 0, count: n)
        ink.withUnsafeMutableBytes { raw in
            guard let ctx = CGContext(data: raw.baseAddress, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w,
                                      space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.none.rawValue) else { return }
            ctx.translateBy(x: 0, y: CGFloat(h))
            ctx.scaleBy(x: 0.5, y: -0.5)
            ctx.setShouldAntialias(false)
            ctx.setLineCap(.round)
            ctx.setLineJoin(.round)
            ctx.setLineWidth(PetDrawing.pen)
            for (stroke, path) in zip(strokes, paths) {
                let number = (colours.firstIndex(of: stroke.colour) ?? 0) + 1
                ctx.setStrokeColor(gray: CGFloat(number * 20) / 255, alpha: 1)
                ctx.addPath(path)
                ctx.strokePath()
            }
        }
        for i in 0..<n where ink[i] > 0 { ink[i] = (ink[i] + 10) / 20 }

        // What the edge of the paper reaches is outside.
        var out = [Bool](repeating: false, count: n), stack: [Int] = []
        func push(_ i: Int) {
            guard !out[i], ink[i] == 0 else { return }
            out[i] = true
            stack.append(i)
        }
        for x in 0..<w { push(x); push(n - w + x) }
        for y in 0..<h { push(y * w); push(y * w + w - 1) }
        while let i = stack.popLast() {
            let x = i % w
            if x > 0 { push(i - 1) }
            if x < w - 1 { push(i + 1) }
            if i >= w { push(i - w) }
            if i < n - w { push(i + w) }
        }

        // Every closed hole takes the colour that is longest on its edge. No hole touches the edge of the paper.
        var fill = [UInt8](repeating: 0, count: n)
        var seen = [Bool](repeating: false, count: n)
        for start in 0..<n where !out[start] && ink[start] == 0 && !seen[start] {
            var hole = [start], votes = [Int](repeating: 0, count: colours.count + 1), edge: [Int] = [], at = 0
            seen[start] = true
            while at < hole.count {
                let i = hole[at]
                at += 1
                for j in [i - 1, i + 1, i - w, i + w] {
                    if ink[j] > 0 {
                        votes[Int(ink[j])] += 1
                        edge.append(j)
                    } else if !seen[j] {
                        seen[j] = true
                        hole.append(j)
                    }
                }
            }
            let winner = UInt8(votes.indices.max { votes[$0] < votes[$1] } ?? 1)
            for i in hole { fill[i] = winner }
            // A few pixels under the lines too, so no gap shows between the line and the tint.
            for _ in 0..<3 {
                var next: [Int] = []
                for i in edge where fill[i] == 0 {
                    fill[i] = winner
                    let x = i % w
                    if x > 0, ink[i - 1] > 0 { next.append(i - 1) }
                    if x < w - 1, ink[i + 1] > 0 { next.append(i + 1) }
                    if i >= w, ink[i - w] > 0 { next.append(i - w) }
                    if i < n - w, ink[i + w] > 0 { next.append(i + w) }
                }
                edge = next
            }
        }

        var x0 = w, x1 = -1, y0 = h, y1 = -1
        for i in 0..<n where !out[i] {
            let x = i % w, y = i / w
            x0 = min(x0, x); x1 = max(x1, x); y0 = min(y0, y); y1 = max(y1, y)
        }
        guard x1 >= x0, y1 >= y0 else { return nil }
        solid = out.map { !$0 }
        box = CGRect(x: x0 * 2, y: y0 * 2, width: (x1 - x0) * 2, height: (y1 - y0) * 2)
        imageBox = box.insetBy(dx: -20, dy: -20)

        let tint = Self.tint(fill, colours: colours)
        let format = UIGraphicsImageRendererFormat()
        format.scale = detail
        format.opaque = false
        let place = imageBox
        image = UIGraphicsImageRenderer(size: place.size, format: format).image { renderer in
            let ctx = renderer.cgContext
            ctx.translateBy(x: -place.minX, y: -place.minY)
            ctx.setLineCap(.round)
            ctx.setLineJoin(.round)
            // The white rim is the same lines, wider.
            ctx.setStrokeColor(UIColor.white.cgColor)
            ctx.setLineWidth(PetDrawing.pen + 14)
            for path in paths { ctx.addPath(path); ctx.strokePath() }
            tint?.draw(in: CGRect(origin: .zero, size: CGSize(width: w * 2, height: h * 2)))
            ctx.setLineWidth(PetDrawing.pen)
            for (stroke, path) in zip(strokes, paths) {
                ctx.setStrokeColor(UIColor(hex: stroke.colour).cgColor)
                ctx.addPath(path)
                ctx.strokePath()
            }
        }
    }

    private static func tint(_ fill: [UInt8], colours: [UInt32]) -> UIImage? {
        let light = colours.map { mix($0, 0xFFFFFF, 0.45) }
        var pixels = [UInt8](repeating: 0, count: fill.count * 4)
        for (i, number) in fill.enumerated() where number > 0 {
            let c = light[Int(number) - 1]
            pixels[i * 4] = UInt8((c >> 16) & 0xFF)
            pixels[i * 4 + 1] = UInt8((c >> 8) & 0xFF)
            pixels[i * 4 + 2] = UInt8(c & 0xFF)
            pixels[i * 4 + 3] = 255
        }
        let picture = pixels.withUnsafeMutableBytes { raw in
            CGContext(data: raw.baseAddress, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
                      space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)?.makeImage()
        }
        return picture.map { UIImage(cgImage: $0) }
    }

    /// `t` = 0 is the first colour, 1 the second.
    static func mix(_ a: UInt32, _ b: UInt32, _ t: Double) -> UInt32 {
        func part(_ shift: UInt32) -> UInt32 {
            let x = Double((a >> shift) & 0xFF), y = Double((b >> shift) & 0xFF)
            return UInt32((x + (y - x) * t).rounded()) << shift
        }
        return part(16) | part(8) | part(0)
    }

    /// A smooth line through the points; one point alone is a dot.
    static func path(_ points: [CGPoint]) -> CGPath {
        let path = CGMutablePath()
        guard let first = points.first, let last = points.last else { return path }
        path.move(to: first)
        if points.count > 2 {
            for i in 1..<(points.count - 1) {
                let a = points[i], b = points[i + 1]
                path.addQuadCurve(to: CGPoint(x: (a.x + b.x) / 2, y: (a.y + b.y) / 2), control: a)
            }
        }
        path.addLine(to: CGPoint(x: last.x + 0.01, y: last.y))
        return path
    }

    // MARK: Where parts hold

    /// The lowest (or highest) solid point at this x; the nearest column that has one.
    func column(_ x: CGFloat, lowest: Bool) -> CGPoint {
        let start = Int(min(max(x, box.minX), box.maxX)) / 2
        for d in 0..<Self.w {
            for c in [start - d, start + d] where c >= 0 && c < Self.w {
                for k in 0..<Self.h {
                    let y = lowest ? Self.h - 1 - k : k
                    if solid[y * Self.w + c] { return CGPoint(x: c * 2, y: y * 2) }
                }
            }
        }
        return CGPoint(x: x, y: box.midY)
    }

    /// The solid point furthest to the left (or right) at this y; the nearest row that has one.
    func row(_ y: CGFloat, right: Bool) -> CGPoint {
        let start = Int(min(max(y, box.minY), box.maxY)) / 2
        for d in 0..<Self.h {
            for r in [start - d, start + d] where r >= 0 && r < Self.h {
                for k in 0..<Self.w {
                    let x = right ? Self.w - 1 - k : k
                    if solid[r * Self.w + x] { return CGPoint(x: x * 2, y: r * 2) }
                }
            }
        }
        return CGPoint(x: box.midX, y: y)
    }

    /// `x` kept so far inside the body that something on both sides of it still fits.
    private func inside(_ x: CGFloat, _ room: CGFloat) -> CGFloat {
        min(max(x, box.minX + room), max(box.minX + room, box.maxX - room))
    }

    /// Where the left and the right leg, arm and horn hold on to the body.
    func hips(_ x: CGFloat) -> [CGPoint] {
        let spread = min(max(box.width * 0.2, 22), 75), middle = inside(x, spread)
        return [column(middle - spread, lowest: true), column(middle + spread, lowest: true)]
    }
    func shoulders(_ y: CGFloat) -> [CGPoint] { [row(y, right: false), row(y, right: true)] }
    func hornRoots(_ x: CGFloat) -> [CGPoint] {
        let middle = inside(x, 40)
        return [column(middle - 34, lowest: false), column(middle + 34, lowest: false)]
    }

    /// Where a finger finds a placed part: a pair is where its two drawn halves are.
    func spots(_ placed: PlacedPart) -> [CGPoint] {
        switch placed.part.place {
        case .eyes, .mouth: return [placed.at]
        case .legs: return hips(placed.at.x).map { CGPoint(x: $0.x, y: box.maxY + 40) }
        case .arms: return zip(shoulders(placed.at.y), [-44, 44] as [CGFloat]).map { CGPoint(x: $0.x + $1, y: $0.y - 10) }
        case .horns: return zip(hornRoots(placed.at.x), [-12, 12] as [CGFloat]).map { CGPoint(x: $0.x + $1, y: $0.y - 26) }
        }
    }

    /// The point itself on the body, else the nearest one that is on it.
    func nearest(_ p: CGPoint) -> CGPoint {
        let x = min(max(Int(p.x) / 2, 0), Self.w - 1), y = min(max(Int(p.y) / 2, 0), Self.h - 1)
        if solid[y * Self.w + x] { return p }
        var best = p, least = Int.max
        for v in stride(from: 0, to: Self.h, by: 2) {
            for u in stride(from: 0, to: Self.w, by: 2) where solid[v * Self.w + u] {
                let d = (u - x) * (u - x) + (v - y) * (v - y)
                if d < least { least = d; best = CGPoint(x: u * 2, y: v * 2) }
            }
        }
        return best
    }
}

/// The paper, the creatures of the meadow, and what is on the screen now. Kept on the iPad.
@MainActor final class ScribblePetModel: ObservableObject {
    enum Mode { case draw, meadow }

    static let colours: [UInt32] = [0xEF7C78, 0xF9AE62, 0xFBD562, 0x9AD493, 0x79C9C0, 0x79B4EC, 0xB99AE6, 0xF9B9CB]
    static let most = 5

    @Published private(set) var mode = Mode.draw
    @Published var colour = colours[3]
    @Published private(set) var drawing = PetDrawing()
    @Published private(set) var body: PetBody?
    @Published private(set) var pets: [ScribblePet] = []
    /// The bodies of the creatures; one that was kept from last time comes a moment later.
    @Published private(set) var bodies: [UUID: PetBody] = [:]
    /// The creature that was finished just now: it hops down from the paper.
    private(set) var newborn: UUID?

    /// The bin of the meadow was tapped: the screen asks before all creatures go.
    @Published var askClear = false

    /// A part is in the finger. The buttons wait: undo or done would lose or double it.
    @Published var carrying = false

    private var history: [PetDrawing] = []

    private struct Kept: Codable {
        var pets: [ScribblePet]
        var drawing: PetDrawing
    }
    private static var file: URL { URL.applicationSupportDirectory.appendingPathComponent("ScribblePets.json") }

    init() {
        guard let data = try? Data(contentsOf: Self.file), let kept = try? JSONDecoder().decode(Kept.self, from: data) else { return }
        pets = kept.pets
        drawing = kept.drawing
        body = PetBody(drawing.strokes, detail: 2)
        mode = pets.isEmpty || !drawing.isEmpty ? .draw : .meadow
        for pet in pets {
            Task {
                let made = await Task.detached(priority: .userInitiated) { PetBody(pet.drawing.strokes, detail: 2) }.value
                if let made { bodies[pet.id] = made }
            }
        }
    }

    func save() {
        try? FileManager.default.createDirectory(at: .applicationSupportDirectory, withIntermediateDirectories: true)
        guard let data = try? JSONEncoder().encode(Kept(pets: pets, drawing: drawing)) else { return }
        try? data.write(to: Self.file, options: .atomic)
    }

    // MARK: The paper

    var canUndo: Bool { !history.isEmpty }

    private func remember() {
        history.append(drawing)
        if history.count > 60 { history.removeFirst() }
    }

    func add(_ stroke: PetStroke) {
        remember()
        drawing.strokes.append(stroke)
        body = PetBody(drawing.strokes, detail: 2)
    }

    func undo() {
        guard let last = history.popLast() else { return }
        drawing = last
        body = PetBody(drawing.strokes, detail: 2)
    }

    func clear() {
        guard !drawing.isEmpty else { return }
        remember()
        drawing = PetDrawing()
        body = nil
    }

    /// The placed part under a finger.
    func partIndex(at p: CGPoint) -> Int? {
        drawing.parts.lastIndex { placed in
            (body?.spots(placed) ?? [placed.at]).contains { hypot($0.x - p.x, $0.y - p.y) < 40 }
        }
    }

    /// Takes a placed part off the paper, into the finger.
    func pickUp(_ index: Int) -> PlacedPart {
        remember()
        return drawing.parts.remove(at: index)
    }

    /// `again`: the part was on the paper a moment ago, so undo already knows the paper before.
    func put(_ part: PetPart, at point: CGPoint, again: Bool) {
        if !again { remember() }
        var at = point
        if let body, part.place == .eyes || part.place == .mouth { at = body.nearest(at) }
        if part.place != .eyes { drawing.parts.removeAll { $0.part.place == part.place } }
        drawing.parts.append(PlacedPart(part: part, at: at))
    }

    /// A tap on a part of the tray puts it where such a part usually is.
    func putAtHome(_ part: PetPart) {
        guard let box = body?.box else { return }
        var at = CGPoint(x: box.midX, y: box.midY)
        switch part.place {
        case .eyes:
            let n = drawing.parts.filter { $0.part.place == .eyes }.count
            at = CGPoint(x: box.midX + [0, -70, 70, -35, 35][n % 5], y: box.minY + box.height * 0.35 - (n % 5 > 2 ? 60 : 0))
        case .mouth:
            at.y = (drawing.parts.first { $0.part.place == .eyes }?.at.y ?? box.minY + box.height * 0.35) + 56
        case .legs: at.y = box.maxY
        case .horns: at.y = box.minY
        case .arms: break
        }
        put(part, at: at, again: false)
    }

    // MARK: The meadow

    /// The green button. Eyes, a smile and boots come by themselves when they are missing, so it always works.
    func finish() {
        guard mode == .draw, let body else { return }
        var done = drawing
        let box = body.box
        // Parts that were on the paper before the scribble may be beside it.
        for i in done.parts.indices where done.parts[i].part.place == .eyes || done.parts[i].part.place == .mouth {
            done.parts[i].at = body.nearest(done.parts[i].at)
        }
        let eyes: CGPoint
        if let first = done.parts.first(where: { $0.part.place == .eyes }) {
            eyes = first.at
        } else {
            eyes = body.nearest(CGPoint(x: box.midX, y: box.minY + box.height * 0.35))
            done.parts.append(PlacedPart(part: .eyes, at: eyes))
        }
        if !done.parts.contains(where: { $0.part.place == .mouth }) {
            done.parts.append(PlacedPart(part: .smile, at: CGPoint(x: eyes.x, y: eyes.y + 56)))
        }
        if !done.parts.contains(where: { $0.part.place == .legs }) {
            done.parts.append(PlacedPart(part: .boots, at: CGPoint(x: box.midX, y: box.maxY)))
        }
        let pet = ScribblePet(drawing: done, lane: ((pets.last?.lane ?? -1) + 1) % 3)
        newborn = pet.id
        bodies[pet.id] = body
        pets.append(pet)
        while pets.count > Self.most { bodies[pets.removeFirst().id] = nil }
        drawing = PetDrawing()
        self.body = nil
        history = []
        mode = .meadow
        save()
    }

    /// A creature dragged onto the bin of the meadow goes for good.
    func remove(_ id: UUID) {
        pets.removeAll { $0.id == id }
        bodies[id] = nil
        if newborn == id { newborn = nil }
        save()
    }

    /// The bin of the meadow, after the question: every creature goes, and a new paper comes.
    func clearPets() {
        pets = []
        bodies = [:]
        newborn = nil
        mode = .draw
        save()
    }

    func newPaper() {
        newborn = nil
        mode = .draw
    }

    /// The Back button on the paper goes to the creatures first. False: there are none, leave the game.
    func backToMeadow() -> Bool {
        guard mode == .draw, !pets.isEmpty else { return false }
        newborn = nil
        mode = .meadow
        return true
    }
}
