import UIKit

/// The drawn parts of a creature (eyes, mouths, legs, arms, horns). Everything is in points of the paper.
enum PetArt {
    static let ink = UIColor(hex: Cartoon.inkHex)

    /// A picture of what `draw` paints inside `box`.
    static func picture(_ box: CGRect, detail: CGFloat, _ draw: (CGContext) -> Void) -> UIImage {
        let format = UIGraphicsImageRendererFormat()
        format.scale = detail
        format.opaque = false
        return UIGraphicsImageRenderer(size: box.size, format: format).image { renderer in
            let ctx = renderer.cgContext
            ctx.translateBy(x: -box.minX, y: -box.minY)
            ctx.setLineCap(.round)
            ctx.setLineJoin(.round)
            draw(ctx)
        }
    }

    static func shape(_ ctx: CGContext, _ path: CGPath, fill: UIColor?, line: CGFloat) {
        if let fill {
            ctx.setFillColor(fill.cgColor)
            ctx.addPath(path)
            ctx.fillPath()
        }
        guard line > 0 else { return }
        ctx.setStrokeColor(ink.cgColor)
        ctx.setLineWidth(line)
        ctx.addPath(path)
        ctx.strokePath()
    }

    static func circle(_ x: CGFloat, _ y: CGFloat, _ r: CGFloat) -> CGPath {
        CGPath(ellipseIn: CGRect(x: x - r, y: y - r, width: 2 * r, height: 2 * r), transform: nil)
    }

    static func path(_ build: (CGMutablePath) -> Void) -> CGPath {
        let path = CGMutablePath()
        build(path)
        return path
    }

    /// A limb: a dark thick line, the colour on it.
    static func limb(_ ctx: CGContext, _ path: CGPath, outer: CGFloat, inner: CGFloat, colour: UIColor) {
        for (width, c) in [(outer, ink), (inner, colour)] {
            ctx.setStrokeColor(c.cgColor)
            ctx.setLineWidth(width)
            ctx.addPath(path)
            ctx.strokePath()
        }
    }

    // MARK: Parts around their own middle

    static func pupil(_ ctx: CGContext, _ r: CGFloat) {
        shape(ctx, circle(0, 0, r * 0.55), fill: ink, line: 0)
        shape(ctx, circle(-r * 0.18, -r * 0.2, r * 0.2), fill: .white, line: 0)
    }

    static func eye(_ ctx: CGContext, _ x: CGFloat, _ r: CGFloat) {
        shape(ctx, circle(x, 0, r), fill: .white, line: 4.5)
    }

    static func mouth(_ ctx: CGContext, teeth: Bool, open: Bool) {
        guard teeth || open else {
            let smile = path { $0.move(to: CGPoint(x: -30, y: -6)); $0.addQuadCurve(to: CGPoint(x: 30, y: -6), control: CGPoint(x: 0, y: 28)) }
            return shape(ctx, smile, fill: nil, line: 7)
        }
        let wide = path {
            $0.move(to: CGPoint(x: -32, y: -10))
            $0.addLine(to: CGPoint(x: 32, y: -10))
            $0.addQuadCurve(to: CGPoint(x: 0, y: 30), control: CGPoint(x: 28, y: 30))
            $0.addQuadCurve(to: CGPoint(x: -32, y: -10), control: CGPoint(x: -28, y: 30))
            $0.closeSubpath()
        }
        shape(ctx, wide, fill: UIColor(hex: 0xB5434B), line: 5)
        guard teeth else { return }
        for x in [-15, -1] as [CGFloat] {
            shape(ctx, CGPath(rect: CGRect(x: x, y: -9, width: 14, height: 13), transform: nil), fill: .white, line: 3)
        }
    }

    static func shaft(_ ctx: CGContext, length: CGFloat, bird: Bool, colour: UIColor) {
        let line = path { $0.move(to: CGPoint(x: 0, y: -8)); $0.addLine(to: CGPoint(x: 0, y: length)) }
        limb(ctx, line, outer: bird ? 15 : 25, inner: bird ? 8 : 17, colour: bird ? UIColor(hex: 0xF9AE62) : colour)
    }

    /// `ctx` has the end of the leg at 0, 0.
    static func foot(_ ctx: CGContext, bird: Bool) {
        if bird {
            let toes = path {
                $0.addLines(between: [(-6, -4), (-20, 9), (-2, 5), (8, 13), (13, 4), (31, 7), (7, -5)].map { CGPoint(x: $0.0, y: $0.1) })
                $0.closeSubpath()
            }
            shape(ctx, toes, fill: UIColor(hex: 0xF9AE62), line: 4)
        } else {
            let boot = path {
                $0.move(to: CGPoint(x: -15, y: -22))
                $0.addLine(to: CGPoint(x: 15, y: -22))
                $0.addLine(to: CGPoint(x: 16, y: -6))
                $0.addQuadCurve(to: CGPoint(x: 38, y: 12), control: CGPoint(x: 38, y: -6))
                $0.addLine(to: CGPoint(x: -15, y: 12))
                $0.closeSubpath()
            }
            shape(ctx, boot, fill: UIColor(hex: 0xEF7C78), line: 4)
        }
    }

    /// `side`: -1 the left arm, 1 the right one.
    static func arm(_ ctx: CGContext, side: CGFloat, colour: UIColor) {
        let line = path { $0.move(to: .zero); $0.addQuadCurve(to: CGPoint(x: side * 56, y: -6), control: CGPoint(x: side * 30, y: 8)) }
        limb(ctx, line, outer: 23, inner: 15, colour: colour)
        shape(ctx, circle(side * 60, -8, 14), fill: colour, line: 4)
    }

    static func horn(_ ctx: CGContext, side: CGFloat) {
        let horn = path {
            $0.move(to: CGPoint(x: -side * 20, y: 16))
            $0.addQuadCurve(to: CGPoint(x: side * 22, y: -54), control: CGPoint(x: -side * 8, y: -32))
            $0.addQuadCurve(to: CGPoint(x: side * 22, y: 16), control: CGPoint(x: side * 34, y: -14))
            $0.closeSubpath()
        }
        shape(ctx, horn, fill: UIColor(hex: 0xFFF1C9), line: 4.5)
    }

    /// The part as the tray shows it, and as the finger carries it.
    static let iconSize = CGSize(width: 130, height: 110)

    static func icon(_ part: PetPart, colour: UInt32) -> UIImage {
        let skin = UIColor(hex: colour)
        let box = CGRect(x: -iconSize.width / 2, y: -iconSize.height / 2, width: iconSize.width, height: iconSize.height)
        return picture(box, detail: 3) { ctx in
            func at(_ x: CGFloat, _ y: CGFloat, _ draw: () -> Void) {
                ctx.saveGState()
                ctx.translateBy(x: x, y: y)
                draw()
                ctx.restoreGState()
            }
            switch part {
            case .eye:
                eye(ctx, 0, 34)
                pupil(ctx, 34)
            case .eyes:
                for x in [-27, 27] as [CGFloat] { at(x, 0) { eye(ctx, 0, 24); pupil(ctx, 24) } }
            case .smile, .teeth:
                at(0, -6) { mouth(ctx, teeth: part == .teeth, open: false) }
            case .boots, .bird:
                for x in [-30, 18] as [CGFloat] {
                    at(x, -32) { shaft(ctx, length: 58, bird: part == .bird, colour: skin) }
                    at(x, 26) { foot(ctx, bird: part == .bird) }
                }
            case .arms:
                for side in [-1, 1] as [CGFloat] {
                    let line = path {
                        $0.move(to: CGPoint(x: side * 12, y: 16))
                        $0.addQuadCurve(to: CGPoint(x: side * 38, y: -12), control: CGPoint(x: side * 30, y: 14))
                    }
                    limb(ctx, line, outer: 21, inner: 13, colour: skin)
                    shape(ctx, circle(side * 39, -16, 12), fill: skin, line: 4)
                }
            case .horns:
                for side in [-1, 1] as [CGFloat] { at(side * 22, 18) { horn(ctx, side: side) } }
            }
        }
    }
}

/// One creature: her body with its parts, each a layer of its own, so walking only moves layers and draws nothing new.
/// The bounds are the whole paper.
final class PetView: UIView {
    struct Pose {
        /// How much it walks (0 stands, 1 walks) and where in the step it is.
        var walk: CGFloat = 0
        var phase: CGFloat = 0
        /// Where the eyes look, -1 to 1.
        var look = CGPoint(x: 0, y: 0.1)
        var shut = false
        var laugh = false
        /// How far the legs are out, 0 to 1.
        var up: CGFloat = 1
    }

    private struct Leg { let root: CALayer, shaft: CALayer, foot: CALayer, length: CGFloat }
    private struct Eye { let open: CALayer, pupil: CALayer, shut: CALayer, radius: CGFloat }

    let creature: PetBody
    private var legs: [Leg] = []
    private var arms: [(layer: CALayer, side: CGFloat)] = []
    private var eyes: [Eye] = []
    private var mouths: [(calm: CALayer, laughing: CALayer)] = []

    /// The feet stand this much under the body.
    static let legRoom: CGFloat = 58

    init(_ body: PetBody, parts: [PlacedPart]) {
        creature = body
        super.init(frame: CGRect(origin: .zero, size: PetDrawing.paper))
        isUserInteractionEnabled = false
        let box = body.box, detail: CGFloat = 2
        let skin = UIColor(hex: PetBody.mix(body.colour, Cartoon.inkHex, 0.12))
        func part(_ place: PetPart.Place) -> PlacedPart? { parts.first { $0.part.place == place } }

        if let legs = part(.legs) {
            let bird = legs.part == .bird
            for hip in body.hips(legs.at.x) {
                let length = max(24, box.maxY + Self.legRoom - hip.y)
                let root = CALayer()
                root.position = CGPoint(x: hip.x, y: hip.y - 6)
                let shaft = Self.layer(CGRect(x: -15, y: -23, width: 30, height: length + 38), detail) {
                    PetArt.shaft($0, length: length, bird: bird, colour: skin)
                }
                let foot = Self.layer(CGRect(x: -26, y: -28, width: 70, height: 48), detail) { PetArt.foot($0, bird: bird) }
                root.addSublayer(shaft)
                root.addSublayer(foot)
                layer.addSublayer(root)
                self.legs.append(Leg(root: root, shaft: shaft, foot: foot, length: length))
            }
        }
        if let arms = part(.arms) {
            for (hold, side) in zip(body.shoulders(arms.at.y), [-1, 1] as [CGFloat]) {
                let arm = Self.layer(CGRect(x: -80, y: -30, width: 160, height: 60), detail) { PetArt.arm($0, side: side, colour: skin) }
                arm.position = CGPoint(x: hold.x - side * 8, y: hold.y)
                layer.addSublayer(arm)
                self.arms.append((arm, side))
            }
        }
        if let horns = part(.horns) {
            for (top, side) in zip(body.hornRoots(horns.at.x), [-1, 1] as [CGFloat]) {
                let horn = Self.layer(CGRect(x: -42, y: -62, width: 84, height: 84), detail) { PetArt.horn($0, side: side) }
                horn.position = top
                layer.addSublayer(horn)
            }
        }
        let main = CALayer()
        main.contents = body.image.cgImage
        main.frame = body.imageBox
        layer.addSublayer(main)
        for placed in parts {
            switch placed.part {
            case .eye: addEye(placed.at, 34, detail)
            case .eyes: for x in [-27, 27] as [CGFloat] { addEye(CGPoint(x: placed.at.x + x, y: placed.at.y), 24, detail) }
            case .smile, .teeth:
                let teeth = placed.part == .teeth, box = CGRect(x: -38, y: -18, width: 76, height: 56)
                let calm = Self.layer(box, detail) { PetArt.mouth($0, teeth: teeth, open: false) }
                let laughing = Self.layer(box, detail) { PetArt.mouth($0, teeth: teeth, open: true) }
                for one in [calm, laughing] { one.position = placed.at; layer.addSublayer(one) }
                mouths.append((calm, laughing))
            default: break
            }
        }
        pose(Pose())
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    /// A layer with the drawing of `box`; its position is the point 0, 0 of the drawing.
    private static func layer(_ box: CGRect, _ detail: CGFloat, _ draw: (CGContext) -> Void) -> CALayer {
        let layer = CALayer()
        layer.contents = PetArt.picture(box, detail: detail, draw).cgImage
        layer.bounds = CGRect(origin: .zero, size: box.size)
        layer.anchorPoint = CGPoint(x: -box.minX / box.width, y: -box.minY / box.height)
        layer.position = .zero
        return layer
    }

    private func addEye(_ at: CGPoint, _ r: CGFloat, _ detail: CGFloat) {
        let box = CGRect(x: -r - 4, y: -r - 4, width: 2 * r + 8, height: 2 * r + 8)
        let open = Self.layer(box, detail) { PetArt.eye($0, 0, r) }
        let pupil = Self.layer(box, detail) { PetArt.pupil($0, r) }
        let shut = Self.layer(box, detail) {
            PetArt.shape($0, PetArt.path { $0.move(to: CGPoint(x: -r * 0.8, y: 0)); $0.addQuadCurve(to: CGPoint(x: r * 0.8, y: 0), control: CGPoint(x: 0, y: r * 0.7)) },
                         fill: nil, line: 6)
        }
        open.position = at
        shut.position = at
        // The pupil sits in the white: its 0, 0 is the middle of the eye.
        pupil.position = CGPoint(x: box.width / 2, y: box.height / 2)
        open.addSublayer(pupil)
        layer.addSublayer(open)
        layer.addSublayer(shut)
        eyes.append(Eye(open: open, pupil: pupil, shut: shut, radius: r))
    }

    func pose(_ p: Pose) {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        for (i, leg) in legs.enumerated() {
            let f = p.phase + CGFloat(i) * .pi
            let lift = max(0, cos(f)) * 20 * p.walk
            let end = max(24, leg.length * p.up) - lift
            leg.root.setAffineTransform(CGAffineTransform(rotationAngle: -sin(f) * 0.34 * p.walk))
            leg.shaft.setAffineTransform(CGAffineTransform(scaleX: 1, y: end / leg.length))
            leg.foot.position = CGPoint(x: 0, y: end)
        }
        for arm in arms {
            let swing = sin(p.phase + (arm.side > 0 ? 3 : 0)) * 0.45 * p.walk
            arm.layer.setAffineTransform(CGAffineTransform(rotationAngle: arm.side * (-0.35 + (p.laugh ? -1 : 0) + swing)))
        }
        for eye in eyes {
            eye.open.isHidden = p.shut
            eye.shut.isHidden = !p.shut
            let middle = eye.open.bounds
            eye.pupil.position = CGPoint(x: middle.midX + p.look.x * eye.radius * 0.3, y: middle.midY + p.look.y * eye.radius * 0.3)
        }
        for mouth in mouths {
            mouth.calm.isHidden = p.laugh
            mouth.laughing.isHidden = !p.laugh
        }
        CATransaction.commit()
    }

    // The bounds are the whole paper: say where the creature itself is.
    override var accessibilityFrame: CGRect {
        get { UIAccessibility.convertToScreenCoordinates(creature.box, in: self) }
        set { super.accessibilityFrame = newValue }
    }
}
