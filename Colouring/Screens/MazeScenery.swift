import SwiftUI

/// The look of a maze (Balázs, 2026-12-29: more playful than black lines). Every new maze takes another world: hedges
/// in a garden, corals in the sea, snowy walls, candy canes, or star posts in space. Small things stand in dead ends,
/// so places differ. The scenery never moves; the cat, the princess and the trail are drawn on top (`MazeView`).
enum MazeWorld: CaseIterable {
    case garden, sea, snow, candy, space

    /// Another world than the last one.
    static func next(after last: MazeWorld?) -> MazeWorld { allCases.filter { $0 != last }.randomElement() ?? .garden }

    var floor: Color { Color(rgb: colours.floor) }
    var spot: Color { Color(rgb: colours.spot) }
    /// The cat's trail, easy to see on the floor.
    var trail: Color { Color(rgb: colours.trail) }

    private var colours: (floor: UInt32, spot: UInt32, trail: UInt32) {
        switch self {
        case .garden: return (0xF6E2B0, 0xEBCF92, 0xFFB454)
        case .sea: return (0xBDE8F5, 0xA2DBEE, 0xFFE27A)
        case .snow: return (0xE4F1FC, 0xFFFFFF, 0xFFC94D)
        case .candy: return (0xFFE3EE, 0xFFCADD, 0xFFD23F)
        case .space: return (0x4B4486, 0xFFE58A, 0x9FE3F5)
        }
    }

    /// Pictures (`obj_*`) for the dead ends. No star: stars show the way (the hint).
    var things: [String] {
        switch self {
        case .garden: return ["mushroom", "tulip", "snail", "ladybug", "hedgehog", "daisy", "butterfly", "strawberry"]
        case .sea: return ["fish", "ball"]
        case .snow: return ["bunny", "deer", "fox", "jacket", "tree"]
        case .candy: return ["cookie", "ice", "strawberry", "heart", "balloon", "bow"]
        case .space: return ["rocket", "moon", "sun"]
        }
    }
}

/// Floor, walls and things of one maze. Equatable, so SwiftUI draws it once per maze and not at every step of the cat.
struct MazeScenery: View, Equatable {
    let maze: Maze
    let world: MazeWorld
    let cell: CGFloat

    static func == (a: MazeScenery, b: MazeScenery) -> Bool { a.maze.id == b.maze.id && a.world == b.world && a.cell == b.cell }

    /// Room around the maze for the outer half of its walls.
    static func margin(_ cell: CGFloat) -> CGFloat { cell * 0.18 }

    private struct Wall {
        let from: CGPoint
        let to: CGPoint
    }

    var body: some View {
        let margin = Self.margin(cell)
        ZStack {
            Canvas { context, _ in
                var context = context
                context.translateBy(x: margin, y: margin)
                var random = SeededRandom(seed: maze.seed)
                drawFloor(&context, &random)
                drawWalls(&context, &random)
            }
            .frame(width: width + 2 * margin, height: height + 2 * margin)
            ForEach(things, id: \.cell) { thing in
                Image("obj_\(thing.name)")
                    .resizable()
                    .scaledToFit()
                    .frame(width: cell * 0.52, height: cell * 0.52)
                    .position(x: (CGFloat(thing.cell.col) + 0.5) * cell, y: (CGFloat(thing.cell.row) + 0.5) * cell)
            }
        }
        .frame(width: width, height: height)
        .accessibilityHidden(true)
    }

    private var width: CGFloat { cell * CGFloat(maze.cols) }
    private var height: CGFloat { cell * CGFloat(maze.rows) }

    /// Two of three dead ends get a thing.
    private var things: [(cell: Maze.Cell, name: String)] {
        let names = world.things
        var random = SeededRandom(seed: maze.seed ^ 7)
        let start = Int.random(in: 0..<names.count, using: &random)
        return maze.deadEnds.enumerated().filter { $0.offset % 3 != 2 }
            .map { (cell: $0.element, name: names[(start + $0.offset) % names.count]) }
    }

    // MARK: Drawing

    private func drawFloor(_ context: inout GraphicsContext, _ random: inout SeededRandom) {
        context.fill(Path(CGRect(x: 0, y: 0, width: width, height: height)), with: .color(world.floor))
        var spots = Path()
        let round = world == .space
        for _ in 0..<(maze.cols * maze.rows * 2) {
            let size = CGFloat.random(in: 0.03...0.08, using: &random) * cell
            let w = size * (round ? 1.1 : 3), h = size * (round ? 1.1 : 2)
            spots.addEllipse(in: CGRect(x: CGFloat.random(in: 0...max(1, width - w), using: &random),
                                        y: CGFloat.random(in: 0...max(1, height - h), using: &random), width: w, height: h))
        }
        context.fill(spots, with: .color(world.spot))
    }

    private var walls: [Wall] {
        let a = CGPoint.zero, b = CGPoint(x: width, y: 0), c = CGPoint(x: width, y: height), d = CGPoint(x: 0, y: height)
        var out = [Wall(from: a, to: b), Wall(from: b, to: c), Wall(from: c, to: d), Wall(from: d, to: a)]
        for row in 0..<maze.rows {
            for col in 0..<maze.cols {
                let here = Maze.Cell(col: col, row: row)
                let x = CGFloat(col + 1) * cell, y = CGFloat(row + 1) * cell
                if col < maze.cols - 1, !maze.isOpenRight(here) {
                    out.append(Wall(from: CGPoint(x: x, y: y - cell), to: CGPoint(x: x, y: y)))
                }
                if row < maze.rows - 1, !maze.isOpenDown(here) {
                    out.append(Wall(from: CGPoint(x: x - cell, y: y), to: CGPoint(x: x, y: y)))
                }
            }
        }
        return out
    }

    private func drawWalls(_ context: inout GraphicsContext, _ random: inout SeededRandom) {
        let walls = self.walls
        let thick = cell * 0.17, outline = max(2.5, cell * 0.03)
        var lines = Path()
        for wall in walls {
            lines.move(to: wall.from)
            lines.addLine(to: wall.to)
        }
        func line(_ width: CGFloat, _ colour: UInt32, up: CGFloat = 0, dash: [CGFloat] = []) {
            context.stroke(lines.offsetBy(dx: 0, dy: -up), with: .color(Color(rgb: colour)),
                           style: StrokeStyle(lineWidth: width, lineCap: dash.isEmpty ? .round : .butt, lineJoin: .round, dash: dash))
        }
        switch world {
        case .garden:
            drawBalls(&context, &random, walls, thick, outline, fill: 0x6CBF6B, light: 0x93D67F,
                      petals: [0xFF8FB3, 0xFFFFFF, 0xFFD23F], hearts: [0xFFD23F, 0xFFD23F, 0xE8696B])
        case .sea:
            drawBalls(&context, &random, walls, thick, outline, fill: 0xF58F8A, light: 0xFFB3A6,
                      petals: [0xFFD98A, 0xC9A6F0], hearts: [0xFFFFFF, 0xFFFFFF])
        case .snow:
            line(thick + 2 * outline, Cartoon.inkHex)
            line(thick, 0x8CC8F0)
            line(thick * 0.5, 0xFFFFFF, up: thick * 0.2)
        case .candy:
            line(thick + 2 * outline, Cartoon.inkHex)
            line(thick, 0xFFFFFF)
            line(thick, 0xF2708F, dash: [thick * 0.8, thick * 0.8])
        case .space:
            line(thick + 2 * outline, 0x2B2550)
            line(thick, 0x8E7BE0)
            line(thick * 0.35, 0xC9BDFF, up: thick * 0.18)
            var posts = Path()
            for p in walls.flatMap({ [$0.from, $0.to] }) {
                posts.addPath(Path(ellipseIn: CGRect(x: p.x - thick * 0.42, y: p.y - thick * 0.42, width: thick * 0.84, height: thick * 0.84)))
            }
            context.fill(posts, with: .color(Color(rgb: 0xFFD23F)))
            context.stroke(posts, with: .color(Color(rgb: 0x2B2550)), lineWidth: outline * 0.8)
        }
    }

    /// Bushes or corals: round balls along the walls, with a flower on some. All outlines first, then all fills, so the
    /// balls grow together into one shape.
    private func drawBalls(_ context: inout GraphicsContext, _ random: inout SeededRandom, _ walls: [Wall],
                           _ thick: CGFloat, _ outline: CGFloat, fill: UInt32, light: UInt32, petals: [UInt32], hearts: [UInt32]) {
        var balls: [(at: CGPoint, r: CGFloat)] = []
        for wall in walls {
            let dx = wall.to.x - wall.from.x, dy = wall.to.y - wall.from.y
            let n = max(1, Int((hypot(dx, dy) / (cell / 5)).rounded()))
            for i in 0...n {
                let t = CGFloat(i) / CGFloat(n)
                balls.append((at: CGPoint(x: wall.from.x + dx * t, y: wall.from.y + dy * t),
                              r: thick * CGFloat.random(in: 0.62...0.82, using: &random)))
            }
        }
        func disc(_ centre: CGPoint, _ r: CGFloat) -> CGRect { CGRect(x: centre.x - r, y: centre.y - r, width: 2 * r, height: 2 * r) }
        func all(_ colour: Color, _ rect: (CGPoint, CGFloat) -> CGRect) {
            // One by one: overlapping circles in one path could leave holes, and one fill per ball is still fast.
            for ball in balls { context.fill(Path(ellipseIn: rect(ball.at, ball.r)), with: .color(colour)) }
        }
        all(Cartoon.ink) { disc($0, $1 + outline) }
        all(Color(rgb: fill)) { disc($0, $1) }
        all(Color(rgb: light)) { disc(CGPoint(x: $0.x - thick * 0.12, y: $0.y - thick * 0.16), $1 * 0.55) }
        for (i, ball) in balls.enumerated() where i % 7 == 3 {
            let q = thick * 0.2, kind = (i / 7) % petals.count
            for k in 0..<5 {
                let angle = CGFloat(k) * 2 * .pi / 5
                context.fill(Path(ellipseIn: disc(CGPoint(x: ball.at.x + q * cos(angle), y: ball.at.y + q * sin(angle)), q * 0.75)),
                             with: .color(Color(rgb: petals[kind])))
            }
            context.fill(Path(ellipseIn: disc(ball.at, q * 0.6)), with: .color(Color(rgb: hearts[kind])))
        }
    }
}
