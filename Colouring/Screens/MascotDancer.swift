import SwiftUI

/// The mascots as drawn moves: every cell of a sheet is one whole picture of the mascot, so it can turn around and
/// lift its arms, which the sliced puppet (`MascotPuppetView`) cannot. Sheets: `Assets.xcassets/mascot_*_dance`, `_jump`
/// (8 drawings with 3 computed pictures after each, 32 cells) and `_turn` (16 drawings). `_toss` throws the brush up: the brush in the air is a picture of its own (`_brush`). `tools/mascot_moves/` makes them.
enum MascotMove: String, CaseIterable {
    case dance, jump, turn, toss

    static let columns = 8
    var rows: Int { self == .turn ? 2 : 4 }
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

    /// Steps from side to side, one full sway a second. `phase` 0.5 starts to the other side.
    static func dance(_ t: Double, phase: Double = 0) -> MascotStep {
        let p = (max(0, t) + phase).truncatingRemainder(dividingBy: 1)
        let middle = abs(sin(p * 2 * .pi))
        return MascotStep(move: .dance, cell: Int(p * 32) % 32, lift: CGFloat(middle) * 10, squash: 0.975 + CGFloat(middle) * 0.025)
    }

    /// Full turns: `u` goes from 0 to 1, slow at both ends.
    static func turn(_ u: Double, times: Int = 1, hop: CGFloat = 45, backwards: Bool = false) -> MascotStep {
        let v = min(1, max(0, u))
        let eased = (0.5 - 0.5 * cos(v * .pi)) * 0.5 + v * 0.5
        let i = Int((eased * Double(16 * times)).rounded()) % 16
        return MascotStep(move: .turn, cell: backwards ? (16 - i) % 16 : i, lift: hop * CGFloat(sin(v * .pi)))
    }

    /// One jump: crouch, fly with the arms up, land. `u` goes from 0 to 1.
    static func jump(_ u: Double, height: CGFloat = 120) -> MascotStep {
        let v = min(1, max(0, u))
        let keys: [(Double, Double)] = [(0, 1), (0.1, 2), (0.3, 3), (0.48, 4), (0.72, 5), (0.85, 6), (1, 6)]
        var drawing = 6.0
        for (a, b) in zip(keys, keys.dropFirst()) where v >= a.0 && v < b.0 {
            drawing = a.1 + (b.1 - a.1) * (v - a.0) / (b.0 - a.0)
        }
        let cell = Int(drawing * 4)
        if v < 0.8 {
            let a = v / 0.8
            return MascotStep(move: .jump, cell: cell, lift: height * CGFloat(4 * a * (1 - a)), squash: 1 + 0.05 * CGFloat(abs(1 - 2 * a)))
        }
        return MascotStep(move: .jump, cell: cell, squash: 1 - 0.07 * CGFloat(sin((v - 0.8) / 0.2 * .pi)))
    }

    /// The free hand goes up and down beside the head: hello.
    static func wave(_ t: Double) -> MascotStep {
        let up = 0.5 - 0.5 * cos(max(0, t) * 2 * .pi * 1.4)
        return MascotStep(move: .dance, cell: 16 + Int((up * 8).rounded()))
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
    /// The height of the mascot on the screen, as with `MascotPuppetView`.
    let size: CGFloat
    let step: MascotStep
    var tilt: Double = 0
    var scale: CGFloat = 1

    var body: some View {
        let w = size * 491 / 466
        Color.clear
            .frame(width: w, height: size)
            .overlay(alignment: .topLeading) {
                if let sheet = MascotSheets.image(mascot, step.move) {
                    // The whole sheet is moved behind a window of one cell: nothing is decoded or cut while it plays.
                    Image(uiImage: sheet)
                        .resizable()
                        .frame(width: w * CGFloat(MascotMove.columns), height: size * CGFloat(step.move.rows))
                        .offset(x: -w * CGFloat(step.cell % MascotMove.columns), y: -size * CGFloat(step.cell / MascotMove.columns))
                }
            }
            .clipped()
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

/// The decoded sheets of the running party (or the welcome screen). They are big (a dance sheet is about 29 MB in memory), so they are decoded
/// in the background when the party is made and thrown away when no view uses them any more: the welcome screen and the menu
/// greeting change places in one update, in either order.
@MainActor
enum MascotSheets {
    private static var ready: [String: UIImage] = [:]
    private static var loading: Set<String> = []
    private static var users: [String: Int] = [:]

    static func preload(_ mascots: [Mascot], _ moves: [MascotMove]) {
        for m in mascots {
            for v in moves {
                users[name(m, v), default: 0] += 1
                _ = image(m, v)
            }
        }
    }

    /// Nil until it is decoded (about a tenth of a second); the party draws again at every frame, so it then shows.
    static func image(_ mascot: Mascot, _ move: MascotMove) -> UIImage? {
        let name = Self.name(mascot, move)
        if let image = ready[name] { return image }
        if loading.insert(name).inserted {
            Task {
                let image = await Task.detached(priority: .userInitiated) { UIImage(named: name)?.preparingForDisplay() }.value
                // Not in `loading` any more: the party ended meanwhile.
                if loading.remove(name) != nil, let image { ready[name] = image }
            }
        }
        return nil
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
