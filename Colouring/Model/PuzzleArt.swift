import UIKit

/// A picture cut into jigsaw pieces with knobs. Made once per puzzle, off the main thread.
struct PuzzleArt {
    let cols: Int
    let rows: Int
    /// The whole picture, its pale copy with the cut lines (the guide on the board), the cut lines alone (the
    /// helper is off), and the pieces, row by row.
    let full: UIImage
    let guide: UIImage
    let blank: UIImage
    let pieces: [UIImage]
    /// Room around a piece's cell for its knobs, as a share of the picture's width.
    let margin: CGFloat

    /// Width over height of the picture.
    var aspect: CGFloat { full.size.width / max(full.size.height, 1) }

    /// Pieces along the short and the long side, one entry per level: 9 to 24 pieces (Balázs, 2026-12-29).
    static let levels: [(short: Int, long: Int)] = [(3, 3), (3, 4), (4, 4), (4, 5), (4, 6)]

    static func make(_ picture: UIImage, level: Int) async -> PuzzleArt {
        await Task.detached(priority: .userInitiated) { cut(picture, level: level) }.value
    }

    private static func cut(_ picture: UIImage, level: Int) -> PuzzleArt {
        let size = picture.size
        let grid = levels[min(max(level, 0), levels.count - 1)]
        let wide = size.width >= size.height
        let cols = wide ? grid.long : grid.short, rows = wide ? grid.short : grid.long
        let w = size.width / CGFloat(cols), h = size.height / CGFloat(rows)
        let knob = min(w, h) * 0.24
        // Which way each inner edge bulges: +1 to the right or down, -1 to the left or up.
        let sides = (0..<rows).map { _ in (0..<cols).map { _ in Bool.random() ? CGFloat(1) : -1 } }
        let bottoms = (0..<rows).map { _ in (0..<cols).map { _ in Bool.random() ? CGFloat(1) : -1 } }

        func outline(_ c: Int, _ r: Int) -> UIBezierPath {
            let x0 = CGFloat(c) * w, x1 = x0 + w, y0 = CGFloat(r) * h, y1 = y0 + h
            let path = UIBezierPath()
            path.move(to: CGPoint(x: x0, y: y0))
            addEdge(path, to: CGPoint(x: x1, y: y0), out: CGVector(dx: 0, dy: -1), side: r == 0 ? 0 : -bottoms[r - 1][c], knob: knob)
            addEdge(path, to: CGPoint(x: x1, y: y1), out: CGVector(dx: 1, dy: 0), side: c == cols - 1 ? 0 : sides[r][c], knob: knob)
            addEdge(path, to: CGPoint(x: x0, y: y1), out: CGVector(dx: 0, dy: 1), side: r == rows - 1 ? 0 : bottoms[r][c], knob: knob)
            addEdge(path, to: CGPoint(x: x0, y: y0), out: CGVector(dx: -1, dy: 0), side: c == 0 ? 0 : -sides[r][c - 1], knob: knob)
            path.close()
            path.lineJoinStyle = .round
            return path
        }

        let ink = UIColor(Cartoon.ink)
        let line = max(size.width, size.height) * 0.0045
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let whole = CGRect(origin: .zero, size: size)
        var pieces: [UIImage] = []
        for r in 0..<rows {
            for c in 0..<cols {
                let box = CGSize(width: w + 2 * knob, height: h + 2 * knob)
                pieces.append(UIGraphicsImageRenderer(size: box, format: format).image { ctx in
                    let cg = ctx.cgContext
                    cg.translateBy(x: knob - CGFloat(c) * w, y: knob - CGFloat(r) * h)
                    let path = outline(c, r)
                    cg.saveGState()
                    path.addClip()
                    picture.draw(in: whole)
                    cg.restoreGState()
                    ink.setStroke()
                    path.lineWidth = line
                    path.stroke()
                })
            }
        }
        func board(showing alpha: CGFloat) -> UIImage {
            UIGraphicsImageRenderer(size: size, format: format).image { ctx in
                UIColor.white.setFill()
                ctx.fill(whole)
                if alpha > 0 { picture.draw(in: whole, blendMode: .normal, alpha: alpha) }
                ink.withAlphaComponent(0.3).setStroke()
                for r in 0..<rows {
                    for c in 0..<cols {
                        let path = outline(c, r)
                        path.lineWidth = line * 0.7
                        path.stroke()
                    }
                }
            }
        }
        return PuzzleArt(cols: cols, rows: rows, full: picture, guide: board(showing: 0.25), blank: board(showing: 0), pieces: pieces,
                         margin: knob / size.width)
    }

    /// One side of a piece from the path's current point to `end`. `side` 0: straight (the picture's rim);
    /// 1: the knob points outwards; -1: a hole. The curve is symmetric, so neighbours fit exactly.
    /// `shift` moves the knob along the side, away from the middle (the grown-up puzzle, `JigsawArt`).
    static func addEdge(_ path: UIBezierPath, to end: CGPoint, out: CGVector, side: CGFloat, knob k: CGFloat, shift: CGFloat = 0) {
        let start = path.currentPoint
        guard side != 0 else {
            path.addLine(to: end)
            return
        }
        let length = hypot(end.x - start.x, end.y - start.y)
        let dx = (end.x - start.x) / length, dy = (end.y - start.y) / length
        // `along`: from the middle of the side, in knobs. `away`: out of the side, in knobs.
        func p(_ along: CGFloat, _ away: CGFloat) -> CGPoint {
            let a = length / 2 + shift + along * k, b = away * k * side
            return CGPoint(x: start.x + dx * a + out.dx * b, y: start.y + dy * a + out.dy * b)
        }
        path.addLine(to: p(-0.5, 0))
        path.addCurve(to: p(-0.52, 0.55), controlPoint1: p(-0.15, 0.02), controlPoint2: p(-0.5, 0.25))
        path.addCurve(to: p(0, 0.96), controlPoint1: p(-0.54, 0.82), controlPoint2: p(-0.28, 0.96))
        path.addCurve(to: p(0.52, 0.55), controlPoint1: p(0.28, 0.96), controlPoint2: p(0.54, 0.82))
        path.addCurve(to: p(0.5, 0), controlPoint1: p(0.5, 0.25), controlPoint2: p(0.15, 0.02))
        path.addLine(to: end)
    }
}
