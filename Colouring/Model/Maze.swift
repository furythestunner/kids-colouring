import Foundation

/// A random maze with exactly one way between any two cells.
struct Maze {
    struct Cell: Hashable {
        var col: Int
        var row: Int
    }

    /// Tells two mazes apart, and gives the scenery the same random places at every drawing.
    let id = UUID()
    let seed = UInt64.random(in: 1...UInt64.max)
    let cols: Int
    let rows: Int
    let start: Cell
    private(set) var goal: Cell
    /// Openings: from a cell to its right neighbour, and to the one below.
    private var right: Set<Cell> = []
    private var down: Set<Cell> = []

    init(cols: Int, rows: Int) {
        self.cols = cols
        self.rows = rows
        // Walk at random, and step back from every dead end until all cells are visited.
        let first = Cell(col: Int.random(in: 0..<cols), row: Int.random(in: 0..<rows))
        var seen: Set<Cell> = [first]
        var stack = [first]
        var right: Set<Cell> = [], down: Set<Cell> = []
        while let cell = stack.last {
            let around = [Cell(col: cell.col + 1, row: cell.row), Cell(col: cell.col - 1, row: cell.row),
                          Cell(col: cell.col, row: cell.row + 1), Cell(col: cell.col, row: cell.row - 1)]
            let free = around.filter { (0..<cols).contains($0.col) && (0..<rows).contains($0.row) && !seen.contains($0) }
            guard let next = free.randomElement() else {
                stack.removeLast()
                continue
            }
            if next.row == cell.row {
                right.insert(next.col > cell.col ? cell : next)
            } else {
                down.insert(next.row > cell.row ? cell : next)
            }
            seen.insert(next)
            stack.append(next)
        }
        self.right = right
        self.down = down
        // The start is a corner; the goal is the corner with the longest way to it.
        let corners = [Cell(col: 0, row: 0), Cell(col: cols - 1, row: 0),
                       Cell(col: 0, row: rows - 1), Cell(col: cols - 1, row: rows - 1)]
        let from = corners.randomElement() ?? first
        start = from
        goal = from // `way` works only when every value is set
        goal = corners.max { way(from: from, to: $0).count < way(from: from, to: $1).count } ?? first
    }

    func isOpenRight(_ c: Cell) -> Bool { right.contains(c) }
    func isOpenDown(_ c: Cell) -> Bool { down.contains(c) }

    func neighbours(_ c: Cell) -> [Cell] {
        var out: [Cell] = []
        if right.contains(c) { out.append(Cell(col: c.col + 1, row: c.row)) }
        if down.contains(c) { out.append(Cell(col: c.col, row: c.row + 1)) }
        let left = Cell(col: c.col - 1, row: c.row), up = Cell(col: c.col, row: c.row - 1)
        if right.contains(left) { out.append(left) }
        if down.contains(up) { out.append(up) }
        return out
    }

    /// The cells with only one way out, without the start and the goal.
    var deadEnds: [Cell] {
        (0..<rows).flatMap { row in (0..<cols).map { Cell(col: $0, row: row) } }
            .filter { $0 != start && $0 != goal && neighbours($0).count == 1 }
    }

    /// The cells after `from`, up to and with `to`. Empty when they are the same.
    func way(from: Cell, to: Cell) -> [Cell] {
        var cameFrom: [Cell: Cell] = [:]
        var queue = [from]
        var i = 0
        while i < queue.count, queue[i] != to {
            for next in neighbours(queue[i]) where next != from && cameFrom[next] == nil {
                cameFrom[next] = queue[i]
                queue.append(next)
            }
            i += 1
        }
        var way: [Cell] = []
        var cell = to
        while cell != from, let previous = cameFrom[cell] {
            way.append(cell)
            cell = previous
        }
        return way.reversed()
    }
}
