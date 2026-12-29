import SwiftUI

/// The mascots as drawn moves: every cell of a sheet is one whole picture of the mascot, so it can turn around and
/// lift its arms, which the sliced puppet (`MascotPuppetView`) cannot. Sheets: `Assets.xcassets/mascot_*_dance`, `_jump`
/// (8 drawings with 3 computed pictures after each, 32 cells) and `_turn` (16 drawings). `tools/mascot_moves/` makes them.
enum MascotMove: String, CaseIterable {
    case dance, jump, turn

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

    /// Hangs in the air with the free hand up, under the balloons.
    static func hang(_ t: Double) -> MascotStep {
        MascotStep(move: .jump, cell: 12 + Int(((0.5 + 0.5 * sin(t * 3)) * 4).rounded()))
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
            .scaleEffect(x: scale / step.squash.squareRoot(), y: scale * step.squash, anchor: .bottom)
            .rotationEffect(.degrees(tilt), anchor: .bottom)
            .offset(y: -step.lift)
    }
}

/// The decoded sheets of the running party (or the welcome screen). They are big (a dance sheet is about 29 MB in memory), so they are decoded
/// in the background when the party is made and thrown away when it ends.
@MainActor
enum MascotSheets {
    private static var ready: [String: UIImage] = [:]
    private static var loading: Set<String> = []

    static func preload(_ mascots: [Mascot], _ moves: [MascotMove]) {
        for m in mascots { for v in moves { _ = image(m, v) } }
    }

    /// Nil until it is decoded (about a tenth of a second); the party draws again at every frame, so it then shows.
    static func image(_ mascot: Mascot, _ move: MascotMove) -> UIImage? {
        let name = "\(mascot.rawValue)_\(move.rawValue)"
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

    static func clear() {
        ready = [:]
        loading = []
    }
}
