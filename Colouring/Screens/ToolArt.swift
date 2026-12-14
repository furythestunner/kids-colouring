import SwiftUI

/// The tool rail's pictures (#26): each tool drawn as a real object, standing in a pocket of a canvas pouch.
/// Own art, drawn in code (no copied pictures). The parts that paint show the current colour.
/// Drawn in a 40 x 58 box, tip up; the pocket covers about the lowest third.
struct ToolArt: View {
    let tool: Tool
    let colour: Color
    let sticker: String
    let patternIndex: Int

    private static let ink = Color.black.opacity(0.4)
    private static let wood = Color(red: 0.96, green: 0.84, blue: 0.62)
    private static let metal = Color(white: 0.80)
    private static let pink = Color(red: 1.0, green: 0.62, blue: 0.70)

    var body: some View {
        if tool == .pattern {
            // A small fabric swatch with the current pattern.
            PatternSwatch(index: patternIndex, colour: colour)
                .frame(width: 26, height: 34)
                .clipShape(RoundedRectangle(cornerRadius: 3, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 3, style: .continuous).stroke(Color.white, lineWidth: 3))
                .overlay(RoundedRectangle(cornerRadius: 4, style: .continuous).stroke(Self.ink, lineWidth: 1).padding(-1.5))
                .rotationEffect(.degrees(-6))
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                .padding(.top, 3)
        } else {
            Canvas { ctx, size in
                ctx.scaleBy(x: size.width / 40, y: size.height / 58)
                draw(ctx)
            }
        }
    }

    // MARK: The tools

    private func draw(_ ctx: GraphicsContext) {
        switch tool {
        case .pencil:
            let wood = poly([(17.3, 9), (22.7, 9), (27, 20), (13, 20)])
            let lead = poly([(20, 2), (22.7, 9), (17.3, 9)])
            let body = Path(rect(13, 20, 27, 48))
            ctx.fill(wood, with: .color(Self.wood))
            ctx.fill(lead, with: .color(colour))
            ctx.fill(body, with: .color(colour))
            shade(ctx, body)
            line(ctx, (17.7, 20), (17.7, 48), .black.opacity(0.12))
            line(ctx, (22.3, 20), (22.3, 48), .black.opacity(0.12))
            ctx.fill(Path(rect(13, 48, 27, 52)), with: .color(Self.metal))
            ctx.fill(Path(roundedRect: rect(13, 52, 27, 57), cornerRadius: 2.5), with: .color(Self.pink))
            ctx.stroke(poly([(20, 2), (27, 20), (27, 57), (13, 57), (13, 20)]), with: .color(Self.ink), lineWidth: 1)
            line(ctx, (13, 20), (27, 20), Self.ink)

        case .crayon:
            let shape = crayonShape()
            ctx.fill(shape, with: .color(colour))
            wrapper(ctx, tint: .black.opacity(0.22))
            shade(ctx, shape)
            line(ctx, (14, 13), (26, 13), .black.opacity(0.15))
            ctx.stroke(shape, with: .color(Self.ink), lineWidth: 1)

        case .rainbow:
            // A crayon made of rainbow stripes.
            let shape = crayonShape()
            let bands: [Color] = [
                Color(red: 0.93, green: 0.26, blue: 0.26), Color(red: 1.0, green: 0.60, blue: 0.15),
                Color(red: 1.0, green: 0.86, blue: 0.20), Color(red: 0.30, green: 0.75, blue: 0.35),
                Color(red: 0.25, green: 0.55, blue: 0.95), Color(red: 0.60, green: 0.35, blue: 0.85),
            ]
            ctx.drawLayer { layer in
                layer.clip(to: shape)
                for (i, band) in bands.enumerated() {
                    let x = 14 + CGFloat(i) * 2
                    layer.fill(Path(rect(x, 0, x + 2.05, 58)), with: .color(band))
                }
            }
            wrapper(ctx, tint: .white.opacity(0.35))
            shade(ctx, shape)
            ctx.stroke(shape, with: .color(Self.ink), lineWidth: 1)

        case .marker:
            let nib = poly([(17.5, 4), (22.5, 7), (22.5, 13), (17.5, 13)])
            let holder = Path(roundedRect: rect(15.5, 12, 24.5, 18), cornerRadius: 1.5)
            let body = Path(roundedRect: rect(13, 17, 27, 56), cornerRadius: 4)
            ctx.fill(nib, with: .color(colour))
            ctx.stroke(nib, with: .color(Self.ink), lineWidth: 1)
            ctx.fill(holder, with: .color(Color(white: 0.86)))
            ctx.stroke(holder, with: .color(Self.ink), lineWidth: 1)
            ctx.fill(body, with: .color(Color(white: 0.97)))
            ctx.drawLayer { layer in
                layer.clip(to: body)
                layer.fill(Path(rect(13, 34, 27, 43)), with: .color(colour))
                layer.fill(Path(rect(13, 49, 27, 56)), with: .color(colour))
            }
            shade(ctx, body)
            ctx.stroke(body, with: .color(Self.ink), lineWidth: 1)

        case .brush:
            var bristles = Path()
            bristles.move(to: pt(20, 1.5))
            bristles.addQuadCurve(to: pt(25, 14), control: pt(25.5, 6))
            bristles.addLine(to: pt(15, 14))
            bristles.addQuadCurve(to: pt(20, 1.5), control: pt(14.5, 6))
            let ferrule = Path(rect(15, 13.5, 25, 22))
            let handle = poly([(15.5, 22), (24.5, 22), (22.5, 55), (17.5, 55)])
            ctx.fill(handle, with: .color(Color(red: 0.88, green: 0.36, blue: 0.28)))
            shade(ctx, handle)
            ctx.stroke(handle, with: .color(Self.ink), lineWidth: 1)
            ctx.fill(ferrule, with: .color(Self.metal))
            shade(ctx, ferrule)
            line(ctx, (15, 16.5), (25, 16.5), .black.opacity(0.2))
            line(ctx, (15, 19.5), (25, 19.5), .black.opacity(0.2))
            ctx.stroke(ferrule, with: .color(Self.ink), lineWidth: 1)
            ctx.fill(bristles, with: .color(colour))
            for (top, bottom) in [((18.5, 6.0), (17.5, 13.0)), ((20.0, 4.0), (20.0, 13.0)), ((21.5, 6.0), (22.5, 13.0))]
                as [((CGFloat, CGFloat), (CGFloat, CGFloat))] {
                line(ctx, top, bottom, .black.opacity(0.15))
            }
            ctx.stroke(bristles, with: .color(Self.ink), lineWidth: 1)

        case .roller:
            var wire = Path()
            wire.move(to: pt(33, 10))
            wire.addLine(to: pt(36.5, 10))
            wire.addLine(to: pt(36.5, 22))
            wire.addLine(to: pt(20, 27))
            wire.addLine(to: pt(20, 34))
            ctx.stroke(wire, with: .color(Color(white: 0.55)),
                       style: StrokeStyle(lineWidth: 2.2, lineCap: .round, lineJoin: .round))
            let roll = Path(roundedRect: rect(5, 3, 34, 17), cornerRadius: 5)
            ctx.fill(roll, with: .color(colour))
            ctx.drawLayer { layer in
                layer.clip(to: roll)
                layer.fill(Path(rect(5, 5, 34, 7.5)), with: .color(.white.opacity(0.35)))
                layer.fill(Path(rect(5, 13, 34, 17)), with: .color(.black.opacity(0.16)))
            }
            ctx.stroke(roll, with: .color(Self.ink), lineWidth: 1)
            let handle = Path(roundedRect: rect(16.5, 33, 23.5, 57), cornerRadius: 3.5)
            ctx.fill(handle, with: .color(Color(white: 0.32)))
            shade(ctx, handle)
            ctx.stroke(handle, with: .color(Self.ink), lineWidth: 1)

        case .spray:
            for (x, y, r) in [(25.5, 3.5, 1.2), (28.5, 1.8, 1.0), (29.0, 5.5, 1.3), (32.0, 3.0, 1.0),
                              (33.0, 7.0, 0.9), (26.5, 7.0, 0.8), (35.0, 4.5, 0.8)] as [(CGFloat, CGFloat, CGFloat)] {
                ctx.fill(Path(ellipseIn: rect(x - r, y - r, x + r, y + r)), with: .color(colour))
            }
            let nozzle = Path(roundedRect: rect(18, 3, 23.5, 7), cornerRadius: 1)
            let cap = Path(roundedRect: rect(14.5, 6.5, 25.5, 14), cornerRadius: 3)
            let body = Path(roundedRect: rect(12, 13, 28, 56), cornerRadius: 5)
            ctx.fill(nozzle, with: .color(Color(white: 0.88)))
            ctx.stroke(nozzle, with: .color(Self.ink), lineWidth: 1)
            ctx.fill(cap, with: .color(colour))
            shade(ctx, cap)
            ctx.stroke(cap, with: .color(Self.ink), lineWidth: 1)
            ctx.fill(body, with: .color(Self.metal))
            ctx.drawLayer { layer in
                layer.clip(to: body)
                layer.fill(Path(rect(12, 21, 28, 47)), with: .color(colour))
                layer.fill(Path(rect(12, 30, 28, 32)), with: .color(.white.opacity(0.5)))
            }
            shade(ctx, body)
            ctx.stroke(body, with: .color(Self.ink), lineWidth: 1)

        case .glitter:
            // A glitter shaker: glass bottle, glitter in the current colour, sparkles around it.
            let cap = Path(roundedRect: rect(15, 3, 25, 11), cornerRadius: 2)
            let bottle = Path(roundedRect: rect(12, 11, 28, 56), cornerRadius: 6)
            ctx.fill(cap, with: .color(Color(white: 0.93)))
            for x in [17.5, 20.0, 22.5] as [CGFloat] {
                ctx.fill(Path(ellipseIn: rect(x - 0.8, 6.2, x + 0.8, 7.8)), with: .color(Color(white: 0.5)))
            }
            ctx.stroke(cap, with: .color(Self.ink), lineWidth: 1)
            ctx.fill(bottle, with: .color(.white.opacity(0.6)))
            ctx.drawLayer { layer in
                layer.clip(to: bottle)
                layer.fill(Path(rect(12, 24, 28, 56)), with: .color(colour))
                for k in 0..<16 {
                    let x = 13.5 + CGFloat((k * 37) % 13)
                    let y = 26 + CGFloat((k * 53) % 29)
                    let r: CGFloat = k % 3 == 0 ? 1.1 : 0.7
                    layer.fill(Path(ellipseIn: rect(x - r, y - r, x + r, y + r)),
                               with: .color(k % 2 == 0 ? .white.opacity(0.9) : .black.opacity(0.18)))
                }
            }
            shade(ctx, bottle)
            ctx.stroke(bottle, with: .color(Self.ink), lineWidth: 1)
            let gold = Color(red: 1.0, green: 0.82, blue: 0.18)
            sparkle(ctx, at: (6, 9), size: 4, gold)
            sparkle(ctx, at: (34, 18), size: 3.2, gold)
            sparkle(ctx, at: (6, 27), size: 2.6, gold)

        case .stamp:
            // A wooden stamp; its side shows the chosen sticker.
            let knob = Path(ellipseIn: rect(14, 2, 26, 12))
            let neck = Path(rect(17.5, 10, 22.5, 22))
            let base = Path(roundedRect: rect(8, 21, 32, 42), cornerRadius: 3)
            ctx.fill(neck, with: .color(Self.wood))
            shade(ctx, neck)
            ctx.stroke(neck, with: .color(Self.ink), lineWidth: 1)
            ctx.fill(knob, with: .color(Color(red: 0.90, green: 0.35, blue: 0.35)))
            shade(ctx, knob)
            ctx.stroke(knob, with: .color(Self.ink), lineWidth: 1)
            ctx.fill(base, with: .color(Self.wood))
            shade(ctx, base)
            ctx.stroke(base, with: .color(Self.ink), lineWidth: 1)
            ctx.fill(Path(rect(9, 42, 31, 45)), with: .color(Color(white: 0.35)))
            ctx.draw(Text(sticker).font(.system(size: 13)), at: pt(20, 31.5))

        case .sticker:
            // A sticker on its sheet, with a peeling corner.
            let sheet = poly([(5, 8), (35, 8), (35, 44), (25, 54), (5, 54)])
            ctx.fill(sheet.offsetBy(dx: 1.2, dy: 1.5), with: .color(.black.opacity(0.12)))
            ctx.fill(sheet, with: .color(.white))
            ctx.stroke(sheet, with: .color(Self.ink), lineWidth: 1)
            ctx.draw(Text(sticker).font(.system(size: 19)), at: pt(20, 28))
            let fold = poly([(35, 44), (25, 54), (27.5, 46.5)])
            ctx.fill(fold, with: .color(Color(white: 0.85)))
            ctx.stroke(fold, with: .color(Self.ink), lineWidth: 1)

        case .bucket:
            // An open paint tin, full of the current colour, with a drip down its side.
            var handle = Path()
            handle.move(to: pt(7, 30))
            handle.addQuadCurve(to: pt(33, 30), control: pt(20, 4))
            ctx.stroke(handle, with: .color(Color(white: 0.5)), style: StrokeStyle(lineWidth: 1.8, lineCap: .round))
            let body = Path(roundedRect: rect(7, 28, 33, 56), cornerRadius: 3)
            ctx.fill(body, with: .color(Self.metal))
            ctx.drawLayer { layer in
                layer.clip(to: body)
                layer.fill(Path(rect(7, 37, 33, 50)), with: .color(colour))
            }
            shade(ctx, body)
            ctx.stroke(body, with: .color(Self.ink), lineWidth: 1)
            var drip = Path()
            drip.move(to: pt(9.5, 28))
            drip.addLine(to: pt(9.5, 39))
            drip.addArc(center: pt(11.5, 39), radius: 2, startAngle: .degrees(180), endAngle: .degrees(0), clockwise: true)
            drip.addLine(to: pt(13.5, 28))
            drip.closeSubpath()
            ctx.fill(drip, with: .color(colour))
            let top = Path(ellipseIn: rect(7, 24, 33, 32))
            ctx.fill(top, with: .color(colour))
            ctx.fill(Path(ellipseIn: rect(11, 25.5, 22, 28.5)), with: .color(.white.opacity(0.3)))
            ctx.stroke(top, with: .color(Color(white: 0.6)), lineWidth: 1.8)

        case .eraser:
            let block = Path(roundedRect: rect(12, 5, 28, 55), cornerRadius: 4)
            let sleeve = Path(roundedRect: rect(11, 24, 29, 55), cornerRadius: 2)
            ctx.fill(block, with: .color(Self.pink))
            shade(ctx, block)
            ctx.stroke(block, with: .color(Self.ink), lineWidth: 1)
            ctx.fill(sleeve, with: .color(Color(red: 0.30, green: 0.56, blue: 0.95)))
            ctx.fill(Path(rect(11, 32, 29, 35)), with: .color(.white.opacity(0.8)))
            shade(ctx, sleeve)
            ctx.stroke(sleeve, with: .color(Self.ink), lineWidth: 1)

        case .pattern:
            break // drawn as a SwiftUI view in body
        }
    }

    // MARK: Helpers

    /// A crayon: blunt tip on top, round end at the bottom.
    private func crayonShape() -> Path {
        var p = Path()
        p.move(to: pt(17, 3.5))
        p.addQuadCurve(to: pt(23, 3.5), control: pt(20, 1.5))
        p.addLine(to: pt(26, 13))
        p.addLine(to: pt(26, 55))
        p.addQuadCurve(to: pt(14, 55), control: pt(20, 58))
        p.addLine(to: pt(14, 13))
        p.closeSubpath()
        return p
    }

    /// The crayon's paper wrapper: a band with two thin lines and a zigzag.
    private func wrapper(_ ctx: GraphicsContext, tint: Color) {
        let band = Path(rect(13.5, 18, 26.5, 50))
        ctx.fill(band, with: .color(tint))
        line(ctx, (13.5, 21), (26.5, 21), .white.opacity(0.7))
        line(ctx, (13.5, 47), (26.5, 47), .white.opacity(0.7))
        var zigzag = Path()
        zigzag.move(to: pt(14.5, 34))
        for k in 1...6 { zigzag.addLine(to: pt(14.5 + CGFloat(k) * 1.9, k % 2 == 0 ? 34 : 31)) }
        ctx.stroke(zigzag, with: .color(.white.opacity(0.6)), lineWidth: 1)
        ctx.stroke(band, with: .color(Self.ink.opacity(0.6)), lineWidth: 0.8)
    }

    /// Round-object light: a dark strip on the right, a light strip on the left.
    private func shade(_ ctx: GraphicsContext, _ shape: Path) {
        let b = shape.boundingRect
        ctx.drawLayer { layer in
            layer.clip(to: shape)
            layer.fill(Path(CGRect(x: b.maxX - b.width * 0.3, y: b.minY, width: b.width * 0.3, height: b.height)),
                       with: .color(.black.opacity(0.16)))
            layer.fill(Path(CGRect(x: b.minX + b.width * 0.12, y: b.minY, width: b.width * 0.14, height: b.height)),
                       with: .color(.white.opacity(0.3)))
        }
    }

    /// A four-point sparkle.
    private func sparkle(_ ctx: GraphicsContext, at c: (CGFloat, CGFloat), size s: CGFloat, _ colour: Color) {
        let m = pt(c.0, c.1)
        var p = Path()
        p.move(to: pt(c.0, c.1 - s))
        p.addQuadCurve(to: pt(c.0 + s, c.1), control: m)
        p.addQuadCurve(to: pt(c.0, c.1 + s), control: m)
        p.addQuadCurve(to: pt(c.0 - s, c.1), control: m)
        p.addQuadCurve(to: pt(c.0, c.1 - s), control: m)
        ctx.fill(p, with: .color(colour))
    }

    private func line(_ ctx: GraphicsContext, _ a: (CGFloat, CGFloat), _ b: (CGFloat, CGFloat), _ colour: Color) {
        var p = Path()
        p.move(to: pt(a.0, a.1))
        p.addLine(to: pt(b.0, b.1))
        ctx.stroke(p, with: .color(colour), lineWidth: 1)
    }

    private func pt(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x, y: y) }

    private func rect(_ x0: CGFloat, _ y0: CGFloat, _ x1: CGFloat, _ y1: CGFloat) -> CGRect {
        CGRect(x: x0, y: y0, width: x1 - x0, height: y1 - y0)
    }

    private func poly(_ p: [(CGFloat, CGFloat)]) -> Path {
        var path = Path()
        path.addLines(p.map { CGPoint(x: $0.0, y: $0.1) })
        path.closeSubpath()
        return path
    }
}

/// The pouch's colours: undyed canvas with brown stitching.
enum Pouch {
    static let canvas = Color(red: 0.93, green: 0.86, blue: 0.72)
    static let canvasDark = Color(red: 0.87, green: 0.78, blue: 0.62)
    static let pocket = Color(red: 0.84, green: 0.73, blue: 0.55)
    static let stitch = Color(red: 0.55, green: 0.40, blue: 0.25).opacity(0.7)
}

/// The canvas pouch behind the tools, with a stitched seam.
struct ToolPouch: View {
    var body: some View {
        RoundedRectangle(cornerRadius: 22, style: .continuous)
            .fill(LinearGradient(colors: [Pouch.canvas, Pouch.canvasDark], startPoint: .top, endPoint: .bottom))
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .stroke(Pouch.stitch, style: StrokeStyle(lineWidth: 1.5, dash: [5, 4]))
                    .padding(6)
            )
            .shadow(color: .black.opacity(0.15), radius: 4, y: 2)
    }
}

/// The front of one pocket: it covers the lower part of its tool. The chosen tool is marked by `ToolSelectionFrame` around its whole cell.
struct ToolPocket: View {
    let selected: Bool

    var body: some View {
        RoundedRectangle(cornerRadius: 7, style: .continuous)
            .fill(Pouch.pocket)
            .overlay(
                RoundedRectangle(cornerRadius: 5, style: .continuous)
                    .stroke(Pouch.stitch, style: StrokeStyle(lineWidth: 1.4, dash: [4, 3]))
                    .padding(3)
            )
            .shadow(color: .black.opacity(0.18), radius: 1.5, y: -1)
    }
}

/// Orange rounded frame with a light fill around the chosen tool (icon and name). It draws outside the cell's
/// layout (negative padding), so the cell size does not change and nothing shifts.
struct ToolSelectionFrame: View {
    let selected: Bool

    var body: some View {
        RoundedRectangle(cornerRadius: 12, style: .continuous)
            .fill(selected ? Color.orange.opacity(0.16) : Color.clear)
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .stroke(selected ? Color.orange : Color.clear, lineWidth: 3)
            )
            .padding(.horizontal, -3)
            .padding(.vertical, -2)
    }
}
