import SwiftUI

/// The mascots as drawn moves: every cell of a sheet is one whole picture of the mascot, so it can turn around and
/// lift its arms. Sheets: `Assets.xcassets/mascot_*_dance` (8 drawings, 64 cells), `_jump` (8 drawings, 32 cells) and
/// `_turn` (16 drawings, 32 cells); the cells after a drawing are computed pictures on the way to the next one. `_toss`
/// throws the brush up: the brush in the air is a picture of its own (`_brush`). `tools/mascot_moves/` makes them.
/// Every move starts and ends with the arms out to the sides, so one move follows another without a cut: a dance ends at
/// a half or a full sway, a wave after full waves.
enum MascotMove: String, CaseIterable {
    case dance, jump, turn, toss

    static let columns = 8
    var rows: Int { self == .dance ? 8 : 4 }
    var cells: Int { rows * Self.columns }
}

/// One picture of a move, how high the mascot is, and its squash.
struct MascotStep {
    var move: MascotMove
    var cell: Int
    var lift: CGFloat = 0
    var squash: CGFloat = 1
    var brush: Brush = .drawn

    /// The brush of the toss: part of the drawing, in the air (0 to 1), or spinning on the open paw (degrees).
    enum Brush: Equatable {
        case drawn, flying(Double), twirling(Double)
    }

    /// Steps from side to side, one full sway a second. `phase` 0.5 starts to the other side. It hops at
    /// each step. Do not play it faster: a sway has 64 pictures, about one for each frame of the screen.
    static func dance(_ t: Double, phase: Double = 0, hop: CGFloat = 10) -> MascotStep {
        let p = (max(0, t) + phase).truncatingRemainder(dividingBy: 1)
        let middle = abs(sin(p * 2 * .pi))
        return MascotStep(move: .dance, cell: Int(p * 64) % 64, lift: CGFloat(middle) * hop, squash: 0.975 + CGFloat(middle) * 0.025)
    }

    /// Full turns: `u` goes from 0 to 1, slow at both ends.
    static func turn(_ u: Double, times: Int = 1, hop: CGFloat = 45, backwards: Bool = false) -> MascotStep {
        let v = min(1, max(0, u))
        let eased = (0.5 - 0.5 * cos(v * .pi)) * 0.5 + v * 0.5
        let i = Int((eased * Double(32 * times)).rounded()) % 32
        return MascotStep(move: .turn, cell: backwards ? (32 - i) % 32 : i, lift: hop * CGFloat(sin(v * .pi)))
    }

    /// One jump: crouch, fly with the arms up, land. `u` goes from 0 to 1.
    static func jump(_ u: Double, height: CGFloat = 120) -> MascotStep {
        let v = min(1, max(0, u))
        let keys: [(Double, Double)] = [(0, 2), (0.12, 1), (0.26, 2), (0.4, 3), (0.54, 4), (0.74, 5), (0.88, 6), (1, 5)]
        var drawing = 5.0
        for (a, b) in zip(keys, keys.dropFirst()) where v >= a.0 && v < b.0 {
            drawing = a.1 + (b.1 - a.1) * (v - a.0) / (b.0 - a.0)
        }
        let cell = Int(drawing * 4)
        let off = 0.14, down = 0.8
        if v < off {
            return MascotStep(move: .jump, cell: cell, squash: 1 - 0.05 * CGFloat(sin(v / off * .pi)))
        }
        if v < down {
            let a = (v - off) / (down - off)
            return MascotStep(move: .jump, cell: cell, lift: height * CGFloat(4 * a * (1 - a)), squash: 1 + 0.05 * CGFloat(sin(a * 2 * .pi) * sin(a * 2 * .pi)))
        }
        return MascotStep(move: .jump, cell: cell, squash: 1 - 0.07 * CGFloat(sin((v - down) / (1 - down) * .pi)))
    }

    static let waveLength = 1 / 1.4

    /// The free hand goes up and down beside the head: hello. One wave takes `waveLength` seconds.
    static func wave(_ t: Double) -> MascotStep {
        let up = 0.5 - 0.5 * cos(max(0, t) * 2 * .pi / waveLength)
        return MascotStep(move: .dance, cell: 32 + Int((up * 16).rounded()))
    }

    static let tossLength = 2.2
    static let twirlLength = 1.7
    private static let release = 0.6, caught = 1.5

    /// Crouches, throws the brush up, looks after it, catches it. `t` in seconds, 0 to `tossLength`.
    static func toss(_ t: Double) -> MascotStep {
        // Time and cell; a cell stays until the next time.
        let keys: [(Double, Int)] = [
            (0, 0), (0.15, 1), (0.21, 3), (0.28, 4), (release, 8), (0.76, 9), (0.82, 11), (0.88, 12),
            (1.2, 13), (1.26, 15), (1.32, 16), (caught, 20), (1.85, 21), (1.91, 23), (1.97, 0)
        ]
        var step = MascotStep(move: .toss, cell: keys.last { t >= $0.0 }?.1 ?? 0)
        if t >= release, t < caught {
            let u = (t - release) / (caught - release)
            step.brush = .flying(u)
            step.lift = CGFloat(max(0, sin(min(1, u * 3) * .pi))) * 14
            step.squash = 1 + 0.03 * CGFloat(max(0, 1 - u * 4))
        } else if t >= 0.28, t < release {
            step.squash = 1 - 0.03 * CGFloat(sin((t - 0.28) / (release - 0.28) * .pi / 2))
        } else if t >= caught, t < caught + 0.3 {
            step.squash = 1 - 0.05 * CGFloat(sin((t - caught) / 0.3 * .pi))
        }
        return step
    }

    /// The brush spins on the open paw. `t` in seconds, 0 to `twirlLength`.
    static func twirl(_ t: Double) -> MascotStep {
        let u = min(1, max(0, t / twirlLength))
        let keys: [(Double, Int)] = [(0, 24), (0.25, 25), (0.3, 27), (0.35, 28), (0.8, 27), (0.85, 25), (0.9, 24)]
        let eased = u * u * (3 - 2 * u)
        return MascotStep(move: .toss, cell: keys.last { u >= $0.0 }?.1 ?? 24, brush: .twirling(eased * 360 * 3))
    }

    /// Hangs in the air with the free hand up, under the balloons.
    static func hang(_ t: Double) -> MascotStep {
        MascotStep(move: .jump, cell: 12 + Int(((0.5 + 0.5 * sin(t * 3)) * 4).rounded()))
    }
}

/// Where the loose brush of the toss is, in pixels of the 800 px drawings (`tools/mascot_moves/toss.py` prints the paws).
private struct LooseBrush {
    var centre: CGPoint
    var degrees: Double

    init?(_ mascot: Mascot, _ step: MascotStep) {
        let cat = mascot == .cat
        // From the paw to the middle of the brush.
        let reach: Double = cat ? 46 : 60
        func middle(_ paw: CGPoint, _ degrees: Double, _ reach: Double) -> CGPoint {
            let a = degrees * .pi / 180
            return CGPoint(x: paw.x + CGFloat(sin(a) * reach), y: paw.y - CGFloat(cos(a) * reach))
        }
        func between(_ a: CGPoint, _ b: CGPoint, _ u: Double) -> CGPoint {
            CGPoint(x: a.x + (b.x - a.x) * CGFloat(u), y: a.y + (b.y - a.y) * CGFloat(u))
        }
        switch step.brush {
        case .drawn:
            return nil
        case .flying(let u):
            let start = middle(cat ? CGPoint(x: 597, y: 324) : CGPoint(x: 575, y: 276), 20, reach)
            let end = middle(cat ? CGPoint(x: 592, y: 422) : CGPoint(x: 569, y: 403), 12, reach)
            centre = between(start, end, u)
            centre.x += CGFloat(60 * 4 * u * (1 - u))
            centre.y -= CGFloat(560 * 4 * u * (1 - u))
            degrees = 20 + (720 - 8) * u
        case .twirling(let turned):
            let low = cat ? CGPoint(x: 625, y: 437) : CGPoint(x: 589, y: 370)
            let high = cat ? CGPoint(x: 657, y: 500) : CGPoint(x: 631, y: 383)
            degrees = 10 + turned
            // Around its middle: held lower, it would pass over the face.
            centre = middle(between(low, high, Double(step.cell - 24) / 4), degrees, 10)
        }
    }
}

struct MascotDancerView: View {
    let mascot: Mascot
    /// The height of the mascot on the screen, as with the still picture `mascot_*`.
    let size: CGFloat
    let step: MascotStep
    var tilt: Double = 0
    var scale: CGFloat = 1

    var body: some View {
        let w = size * 491 / 466
        Color.clear
            .frame(width: w, height: size)
            .overlay(alignment: .topLeading) {
                if let cell = MascotSheets.cell(mascot, step) {
                    Image(uiImage: cell.image)
                        .resizable()
                        .frame(width: w * cell.box.width, height: size * cell.box.height)
                        .offset(x: w * cell.box.minX, y: size * cell.box.minY)
                }
            }
            .overlay(alignment: .topLeading) {
                if let brush = LooseBrush(mascot, step) {
                    // One cell shows the pixels from (54, 96) on; 656 of them are as high as the mascot.
                    let pixel = size / 656
                    Image("\(mascot.rawValue)_brush")
                        .resizable()
                        .scaledToFit()
                        .frame(height: (mascot == .cat ? 331 : 265) * pixel)
                        .rotationEffect(.degrees(brush.degrees))
                        .position(x: (brush.centre.x - 54) * pixel, y: (brush.centre.y - 96) * pixel)
                }
            }
            .scaleEffect(x: scale / step.squash.squareRoot(), y: scale * step.squash, anchor: .bottom)
            .rotationEffect(.degrees(tilt), anchor: .bottom)
            .offset(y: -step.lift)
    }
}

/// One picture of a sheet without its empty edges, and where it is in the cell (0 to 1).
struct MascotCell {
    let image: UIImage
    let box: CGRect

    /// Decodes a sheet and cuts it. The screen then gets one small picture for each frame; a whole sheet (up to 58 MB)
    /// would stop the movement for a moment when it shows for the first time.
    static func cut(_ name: String, _ move: MascotMove) -> [MascotCell]? {
        guard let sheet = UIImage(named: name)?.cgImage else { return nil }
        let space = CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB()
        let info = CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue
        guard let all = CGContext(data: nil, width: sheet.width, height: sheet.height, bitsPerComponent: 8,
                                  bytesPerRow: sheet.width * 4, space: space, bitmapInfo: info) else { return nil }
        // `all` owns the pixels that the loop below reads.
        defer { withExtendedLifetime(all) {} }
        all.draw(sheet, in: CGRect(x: 0, y: 0, width: sheet.width, height: sheet.height))
        guard let data = all.data else { return nil }
        let line = all.bytesPerRow / 4
        let pixels = data.bindMemory(to: UInt32.self, capacity: line * sheet.height)
        let width = sheet.width / MascotMove.columns, height = sheet.height / move.rows

        var cells: [MascotCell] = []
        for i in 0..<move.cells {
            let first = pixels + (i / MascotMove.columns) * height * line + (i % MascotMove.columns) * width
            var left = width, right = -1, top = height, bottom = -1
            for y in 0..<height {
                let row = first + y * line
                guard let a = (0..<width).first(where: { row[$0] != 0 }),
                      let b = (0..<width).last(where: { row[$0] != 0 }) else { continue }
                left = min(left, a)
                right = max(right, b)
                top = min(top, y)
                bottom = y
            }
            guard right >= left, bottom >= top else { return nil }
            let w = right - left + 1, h = bottom - top + 1
            guard let one = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
                                      space: space, bitmapInfo: info), let to = one.data else { return nil }
            for y in 0..<h {
                memcpy(to + y * one.bytesPerRow, first + (top + y) * line + left, w * 4)
            }
            guard let image = one.makeImage() else { return nil }
            cells.append(MascotCell(image: UIImage(cgImage: image), box: CGRect(
                x: CGFloat(left) / CGFloat(width), y: CGFloat(top) / CGFloat(height),
                width: CGFloat(w) / CGFloat(width), height: CGFloat(h) / CGFloat(height)
            )))
        }
        return cells
    }
}

/// The decoded pictures of the running party (or the welcome screen). They are big (a dance is about 35 MB in memory), so
/// they are decoded in the background when the party is made and thrown away when no view uses them any more: the welcome
/// screen and the menu greeting change places in one update, in either order.
@MainActor
enum MascotSheets {
    private static var ready: [String: [MascotCell]] = [:]
    private static var loading: Set<String> = []
    private static var users: [String: Int] = [:]

    static func preload(_ mascots: [Mascot], _ moves: [MascotMove]) {
        for m in mascots {
            for v in moves {
                users[name(m, v), default: 0] += 1
                load(m, v)
            }
        }
    }

    /// Nil until the move is decoded; the party draws again at every frame, so it then shows.
    static func cell(_ mascot: Mascot, _ step: MascotStep) -> MascotCell? {
        guard let cells = ready[name(mascot, step.move)] else {
            load(mascot, step.move)
            return nil
        }
        return cells.indices.contains(step.cell) ? cells[step.cell] : nil
    }

    static func isReady(_ mascot: Mascot, _ moves: [MascotMove]) -> Bool {
        moves.allSatisfy { ready[name(mascot, $0)] != nil }
    }

    private static func load(_ mascot: Mascot, _ move: MascotMove) {
        let name = Self.name(mascot, move)
        guard ready[name] == nil, loading.insert(name).inserted else { return }
        Task {
            let cells = await Task.detached(priority: .userInitiated) { MascotCell.cut(name, move) }.value
            // Not in `loading` any more: the party ended meanwhile.
            if loading.remove(name) != nil, let cells { ready[name] = cells }
        }
    }

    /// With the same mascots and moves as `preload`, when the view goes away.
    static func release(_ mascots: [Mascot], _ moves: [MascotMove]) {
        for m in mascots {
            for v in moves {
                let name = Self.name(m, v)
                users[name] = users[name].flatMap { $0 > 1 ? $0 - 1 : nil }
            }
        }
        ready = ready.filter { users[$0.key] != nil }
        loading = loading.filter { users[$0] != nil }
    }

    private static func name(_ mascot: Mascot, _ move: MascotMove) -> String {
        "\(mascot.rawValue)_\(move.rawValue)"
    }
}
