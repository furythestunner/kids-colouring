import SwiftUI

/// A small example picture per game mode in the mode picker, so it is easy to see what each game does.
/// Every mode shows the same star; only the way of colouring it changes (Balázs, 2026-12-14).
struct ModePreview: View {
    let mode: GameMode

    private static let ink = Color(white: 0.22)
    private static let yellow = Color(red: 0.99, green: 0.84, blue: 0.20)
    private static let pink = Color(red: 0.96, green: 0.42, blue: 0.62)
    private static let blue = Color(red: 0.25, green: 0.60, blue: 0.95)
    private static let green = Color(red: 0.26, green: 0.70, blue: 0.36)
    private static let purple = Color(red: 0.62, green: 0.32, blue: 0.85)

    var body: some View {
        Canvas { ctx, size in
            let s = min(size.width, size.height)
            let c = CGPoint(x: size.width / 2, y: size.height / 2 + s * 0.04)
            let v = Self.starPoints(center: c, outer: s * 0.44, inner: s * 0.19)
            let star = Self.polygon(v)
            let lineWidth = max(2, s * 0.035)
            let line = StrokeStyle(lineWidth: lineWidth, lineCap: .round, lineJoin: .round)

            switch mode {
            case .free:
                // Free drawing: colourful scribbles on empty paper.
                let scribbles: [(Color, [CGPoint])] = [
                    (Self.pink, [CGPoint(x: 0.12, y: 0.30), CGPoint(x: 0.35, y: 0.05), CGPoint(x: 0.55, y: 0.45), CGPoint(x: 0.85, y: 0.20)]),
                    (Self.blue, [CGPoint(x: 0.10, y: 0.62), CGPoint(x: 0.40, y: 0.40), CGPoint(x: 0.60, y: 0.85), CGPoint(x: 0.90, y: 0.55)]),
                    (Self.green, [CGPoint(x: 0.20, y: 0.90), CGPoint(x: 0.45, y: 0.70), CGPoint(x: 0.70, y: 1.00), CGPoint(x: 0.88, y: 0.82)]),
                ]
                for (colour, p) in scribbles {
                    let q = p.map { CGPoint(x: $0.x * size.width, y: $0.y * size.height) }
                    var path = Path()
                    path.move(to: q[0])
                    path.addCurve(to: q[3], control1: q[1], control2: q[2])
                    ctx.stroke(path, with: .color(colour), style: StrokeStyle(lineWidth: s * 0.07, lineCap: .round))
                }

            case .tapFill:
                // Tap fill: one tap, the whole star is full; a finger and rings show the tap.
                ctx.fill(star, with: .color(Self.yellow))
                ctx.stroke(star, with: .color(Self.ink), style: line)
                let tap = CGPoint(x: c.x + s * 0.02, y: c.y + s * 0.02)
                for k in 1...2 {
                    let r = s * 0.06 * CGFloat(k)
                    ctx.stroke(Path(ellipseIn: CGRect(x: tap.x - r, y: tap.y - r, width: 2 * r, height: 2 * r)),
                               with: .color(Self.purple.opacity(0.7 / Double(k))), lineWidth: lineWidth * 0.8)
                }
                drawSymbol(ctx, "hand.point.up.left.fill", at: CGPoint(x: tap.x + s * 0.14, y: tap.y + s * 0.18),
                           size: s * 0.26, colour: Self.purple)

            case .assisted:
                // Inside the lines: a wild brush stroke, but the paint stays inside the star.
                var zigzag = Path()
                zigzag.move(to: CGPoint(x: size.width * 0.02, y: size.height * 0.35))
                zigzag.addLine(to: CGPoint(x: size.width * 0.35, y: size.height * 0.95))
                zigzag.addLine(to: CGPoint(x: size.width * 0.55, y: size.height * 0.10))
                zigzag.addLine(to: CGPoint(x: size.width * 0.75, y: size.height * 0.95))
                zigzag.addLine(to: CGPoint(x: size.width * 0.98, y: size.height * 0.40))
                ctx.drawLayer { layer in
                    layer.clip(to: star)
                    layer.stroke(zigzag, with: .color(Self.pink), style: StrokeStyle(lineWidth: s * 0.16, lineCap: .round, lineJoin: .round))
                }
                ctx.stroke(star, with: .color(Self.ink), style: line)

            case .dots:
                // Dot to dot: numbered dots on the star's tips, the first lines already joined.
                let tips = [v[0], v[4], v[8], v[2], v[6]] // star order: every second tip
                var joined = Path()
                joined.move(to: tips[0])
                joined.addLine(to: tips[1])
                joined.addLine(to: tips[2])
                ctx.stroke(joined, with: .color(Self.purple), style: line)
                for (i, p) in tips.enumerated() {
                    let r = s * 0.075
                    ctx.fill(Path(ellipseIn: CGRect(x: p.x - r, y: p.y - r, width: 2 * r, height: 2 * r)),
                             with: .color(i < 3 ? Self.purple : Self.ink))
                    ctx.draw(Text("\(i + 1)").font(.system(size: s * 0.10, weight: .heavy, design: .rounded))
                                .foregroundColor(.white), at: p)
                }

            case .parts:
                // One part at a time: the top tip is ready, the rest waits faded.
                ctx.stroke(star, with: .color(Self.ink.opacity(0.18)), style: line)
                let tip = Self.polygon([v[9], v[0], v[1]])
                ctx.fill(tip, with: .color(Self.yellow))
                ctx.stroke(tip, with: .color(Self.ink), style: line)
                drawSymbol(ctx, "plus.magnifyingglass", at: CGPoint(x: c.x + s * 0.24, y: c.y + s * 0.26),
                           size: s * 0.24, colour: Self.blue)

            case .numbers:
                // Colour by number: areas with digits; two are already coloured.
                let middle = Self.polygon([v[1], v[3], v[5], v[7], v[9]])
                ctx.fill(middle, with: .color(Self.yellow))
                ctx.fill(Self.polygon([v[9], v[0], v[1]]), with: .color(Self.pink))
                ctx.stroke(middle, with: .color(Self.ink), style: StrokeStyle(lineWidth: lineWidth * 0.7, lineJoin: .round))
                ctx.stroke(star, with: .color(Self.ink), style: line)
                let badges: [(Int, CGPoint, Color)] = [(2, Self.tipCentre(v, 2), Self.blue), (2, Self.tipCentre(v, 8), Self.blue),
                                                       (3, Self.tipCentre(v, 4), Self.green), (3, Self.tipCentre(v, 6), Self.green)]
                for (n, p, colour) in badges {
                    let r = s * 0.07
                    let ring = Path(ellipseIn: CGRect(x: p.x - r, y: p.y - r, width: 2 * r, height: 2 * r))
                    ctx.fill(ring, with: .color(.white))
                    ctx.stroke(ring, with: .color(colour), lineWidth: max(1.5, s * 0.018))
                    ctx.draw(Text("\(n)").font(.system(size: s * 0.09, weight: .heavy, design: .rounded))
                                .foregroundColor(Self.ink), at: p)
                }

            case .trace:
                // Tracing: a dashed star, half gone over with a solid line from the green start dot.
                ctx.stroke(star, with: .color(Self.ink.opacity(0.35)),
                           style: StrokeStyle(lineWidth: lineWidth, lineCap: .round, lineJoin: .round, dash: [s * 0.04, s * 0.05]))
                var done = Path()
                done.move(to: v[0])
                for k in 1...4 { done.addLine(to: v[k]) }
                ctx.stroke(done, with: .color(Self.purple), style: StrokeStyle(lineWidth: lineWidth * 1.6, lineCap: .round, lineJoin: .round))
                let r = s * 0.06
                ctx.fill(Path(ellipseIn: CGRect(x: v[0].x - r, y: v[0].y - r, width: 2 * r, height: 2 * r)), with: .color(Self.green))
            }
        }
    }

    private func drawSymbol(_ ctx: GraphicsContext, _ name: String, at p: CGPoint, size: CGFloat, colour: Color) {
        var image = ctx.resolve(Image(systemName: name))
        image.shading = .color(colour)
        let w = image.size.width, h = image.size.height
        guard w > 0, h > 0 else { return }
        let k = size / max(w, h)
        ctx.draw(image, in: CGRect(x: p.x - w * k / 2, y: p.y - h * k / 2, width: w * k, height: h * k))
    }

    /// The 10 corners of a five-point star, tip first (top), then inner, tip, inner... clockwise.
    private static func starPoints(center c: CGPoint, outer: CGFloat, inner: CGFloat) -> [CGPoint] {
        (0..<10).map { k in
            let a = -CGFloat.pi / 2 + CGFloat(k) * .pi / 5
            let r = k % 2 == 0 ? outer : inner
            return CGPoint(x: c.x + r * cos(a), y: c.y + r * sin(a))
        }
    }

    private static func polygon(_ p: [CGPoint]) -> Path {
        var path = Path()
        path.addLines(p)
        path.closeSubpath()
        return path
    }

    /// The middle of the tip at corner k (an even index).
    private static func tipCentre(_ v: [CGPoint], _ k: Int) -> CGPoint {
        let a = v[(k + 9) % 10], b = v[k], c = v[(k + 1) % 10]
        return CGPoint(x: (a.x + b.x + c.x) / 3, y: (a.y + b.y + c.y) / 3)
    }
}
