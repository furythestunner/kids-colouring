import SwiftUI
import UIKit

/// Where things are on the Firkalény screen, lying and standing. The screen's buttons and the board both read it.
struct PetLayout {
    let size: CGSize
    /// Points of the screen for one point of the paper.
    let scale: CGFloat
    let paper: CGRect
    let dots: [CGPoint]
    let tray: CGRect
    let slots: [CGPoint]
    let undo: CGPoint
    let bin: CGPoint
    let done: CGPoint

    init(_ size: CGSize) {
        self.size = size
        let sheet = PetDrawing.paper, wide = size.width > size.height
        let trayHeight: CGFloat = wide ? 120 : 220
        tray = CGRect(x: 18, y: size.height - trayHeight - 14, width: max(1, size.width - 174), height: trayHeight)
        done = CGPoint(x: size.width - 70, y: size.height - 78)
        // The free place for the paper, between the colours and the buttons.
        let room = wide ? CGRect(x: 108, y: 20, width: size.width - 216, height: tray.minY - 44)
            : CGRect(x: 20, y: 108, width: size.width - 40, height: tray.minY - 108 - 96)
        scale = max(0.1, min(room.width / sheet.width, room.height / sheet.height))
        let w = sheet.width * scale, h = sheet.height * scale
        let paper = CGRect(x: room.midX - w / 2, y: room.midY - h / 2, width: w, height: h)
        self.paper = paper
        let n = CGFloat(ScribblePetModel.colours.count)
        let dotsY = (paper.maxY + size.height - trayHeight - 14) / 2
        dots = ScribblePetModel.colours.indices.map { i in
            let share = (CGFloat(i) + 0.5) / n
            return wide ? CGPoint(x: 54, y: paper.minY + h * share) : CGPoint(x: paper.minX + w * share, y: dotsY)
        }
        let columns = wide ? 8 : 4, rows = wide ? 1 : 2, band = tray
        slots = PetPart.allCases.indices.map { i in
            CGPoint(x: band.minX + band.width * (CGFloat(i % columns) + 0.5) / CGFloat(columns),
                    y: band.minY + band.height * (CGFloat(i / columns) + 0.5) / CGFloat(rows))
        }
        undo = wide ? CGPoint(x: size.width - 64, y: 150) : CGPoint(x: 64, y: 56)
        bin = wide ? CGPoint(x: size.width - 64, y: 244) : CGPoint(x: 158, y: 56)
    }
}

/// The part of the screen that fingers touch: the paper, the tray of parts and the meadow. UIKit, because a line and a
/// carried part must follow the finger without a delay.
struct ScribblePetBoard: UIViewRepresentable {
    @ObservedObject var model: ScribblePetModel

    func makeUIView(context: Context) -> ScribblePetBoardView { ScribblePetBoardView(model: model) }
    func updateUIView(_ view: ScribblePetBoardView, context: Context) { view.update() }
    static func dismantleUIView(_ view: ScribblePetBoardView, coordinator: ()) { view.stop() }
}

/// The calm meadow behind the creatures.
private final class MeadowView: UIView {
    override init(frame: CGRect) {
        super.init(frame: frame)
        contentMode = .redraw
        isOpaque = true
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    override func draw(_ rect: CGRect) {
        guard let ctx = UIGraphicsGetCurrentContext() else { return }
        ctx.setLineJoin(.round)
        let kx = bounds.width / 1024, ky = bounds.height / 768
        func at(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x * kx, y: y * ky) }
        ctx.setFillColor(UIColor(hex: 0xCFE8FA).cgColor)
        ctx.fill(bounds)
        let sun = at(760, 120)
        PetArt.shape(ctx, PetArt.circle(sun.x, sun.y, 46), fill: UIColor(hex: 0xFBD562), line: 3.5)
        let far = PetArt.path {
            $0.move(to: at(-20, 470))
            $0.addCurve(to: at(620, 450), control1: at(250, 330), control2: at(420, 380))
            $0.addCurve(to: at(1050, 400), control1: at(800, 500), control2: at(930, 430))
            $0.addLine(to: at(1050, 800))
            $0.addLine(to: at(-20, 800))
            $0.closeSubpath()
        }
        PetArt.shape(ctx, far, fill: UIColor(hex: 0xC9E9BE), line: 3.5)
        let near = PetArt.path {
            $0.move(to: at(-20, 560))
            $0.addCurve(to: at(1050, 500), control1: at(300, 500), control2: at(600, 540))
            $0.addLine(to: at(1050, 800))
            $0.addLine(to: at(-20, 800))
            $0.closeSubpath()
        }
        PetArt.shape(ctx, near, fill: UIColor(hex: 0xAEDCA3), line: 3.5)
        for (x, y, colour) in [(90, 700, 0xF9B9CB), (430, 735, 0xFFFFFF), (770, 728, 0xF9B9CB)] as [(CGFloat, CGFloat, UInt32)] {
            let middle = at(x, y)
            for i in 0..<5 {
                let a = CGFloat(i) * 2 * .pi / 5
                PetArt.shape(ctx, PetArt.circle(middle.x + 9 * cos(a), middle.y + 9 * sin(a), 7), fill: UIColor(hex: colour), line: 2.5)
            }
            PetArt.shape(ctx, PetArt.circle(middle.x, middle.y, 5), fill: UIColor(hex: 0xFBD562), line: 2.5)
        }
    }
}

/// Lets every touch through to the board, but its views stay visible to the screen test.
private final class LetThroughView: UIView {
    override func point(inside point: CGPoint, with event: UIEvent?) -> Bool { false }
}

final class ScribblePetBoardView: UIView {
    private let model: ScribblePetModel
    private let meadow = MeadowView()
    private let paper = LetThroughView()
    /// Everything on the paper, in points of the paper.
    private let sheet = UIView()
    private let hint = CAShapeLayer()
    private let field = LetThroughView()
    private let tray = LetThroughView()
    private var icons: [UIImageView] = []
    private let carried = UIImageView()
    private var iconColour: UInt32?

    /// The scribble on the paper as the creature it will be, and what it was made of.
    private var preview: PetView?
    private var loose: [UIImageView] = []
    private var shown = ""
    private var mode: ScribblePetModel.Mode?

    private struct Line {
        let colour: UInt32
        var points: [CGPoint]
        /// The last layer grows; a long line gets a new one now and then, so a move never draws all of it again.
        var layers: [CAShapeLayer]
        var from = 0
    }
    private var lines: [UITouch: Line] = [:]

    private struct Drag {
        let touch: UITouch
        let part: PetPart
        let start: CGPoint
        /// Where it was on the paper; nil for a new one from the tray.
        let home: CGPoint?
        var moved = false
    }
    private var drag: Drag?

    /// A creature of the meadow, and what it does now.
    private final class Walker {
        let view: PetView
        let shadow = CAShapeLayer()
        let small: CGFloat
        let lane: Int
        var x: CGFloat
        var goal: CGFloat = 0
        var facing: CGFloat = 1
        var phase: CGFloat = 0, walk: CGFloat = 0, wait: CGFloat = 1.2, jump: CGFloat = 0, laugh: CGFloat = 0
        /// 0 to 1 while it hops down from the paper.
        var born: CGFloat = 1
        var taps = 0
        /// Where its feet are while a finger carries it.
        var held: CGPoint?

        init(view: PetView, lane: Int, x: CGFloat) {
            self.view = view
            self.lane = lane
            self.x = x
            let box = view.creature.box
            small = min(max(230 / max(box.width, box.height, 1), 0.3), 1.1)
        }
    }
    private var walkers: [UUID: Walker] = [:]
    private var lastSteps: CFTimeInterval = 0

    /// A creature of the meadow under a finger: a tap makes it jump, a drag carries it, and the bin takes it.
    private struct Grab {
        let touch: UITouch
        let id: UUID
        let start: CGPoint
        /// From the finger to the feet.
        let offset: CGVector
        var moved = false
    }
    private var grab: Grab?
    /// The bin of the meadow. A creature dropped on it goes.
    private let bin = LetThroughView()

    private var link: CADisplayLink?
    private var last: CFTimeInterval = 0
    private var time: CGFloat = 0

    init(model: ScribblePetModel) {
        self.model = model
        super.init(frame: .zero)
        isMultipleTouchEnabled = true
        meadow.isUserInteractionEnabled = false
        addSubview(meadow)

        paper.backgroundColor = .white
        paper.layer.cornerRadius = 30
        paper.layer.cornerCurve = .continuous
        paper.layer.borderWidth = 4
        paper.layer.borderColor = PetArt.ink.cgColor
        paper.isAccessibilityElement = true
        paper.accessibilityIdentifier = "pet-paper"
        paper.accessibilityLabel = "Rajzlap"
        sheet.bounds = CGRect(origin: .zero, size: PetDrawing.paper)
        paper.addSubview(sheet)
        hint.path = PetArt.path {
            $0.move(to: CGPoint(x: 400, y: 130))
            $0.addCurve(to: CGPoint(x: 430, y: 420), control1: CGPoint(x: 640, y: 90), control2: CGPoint(x: 660, y: 400))
            $0.addCurve(to: CGPoint(x: 400, y: 130), control1: CGPoint(x: 200, y: 440), control2: CGPoint(x: 200, y: 170))
        }
        hint.fillColor = nil
        hint.strokeColor = UIColor(hex: 0xD9CFC4).cgColor
        hint.lineWidth = 11
        hint.lineCap = .round
        hint.lineDashPattern = [0.1, 26]
        sheet.layer.addSublayer(hint)
        addSubview(paper)

        bin.backgroundColor = UIColor(hex: 0xFBA09C)
        bin.layer.cornerRadius = 24
        bin.layer.cornerCurve = .continuous
        bin.layer.borderWidth = 4
        bin.layer.borderColor = PetArt.ink.cgColor
        bin.bounds.size = CGSize(width: 72, height: 72)
        let can = UIImageView(image: UIImage(named: "fn_trash"))
        can.contentMode = .scaleAspectFit
        can.frame = CGRect(x: 11, y: 11, width: 50, height: 50)
        bin.addSubview(can)
        bin.isAccessibilityElement = true
        bin.accessibilityIdentifier = "pet-bin"
        bin.accessibilityLabel = "Törlés"
        bin.isHidden = true
        // Under the meadow's creatures, so a carried one shows over it.
        addSubview(bin)
        addSubview(field)

        tray.backgroundColor = UIColor(hex: 0xFFFDF8)
        tray.layer.cornerRadius = 28
        tray.layer.cornerCurve = .continuous
        tray.layer.borderWidth = 3
        tray.layer.borderColor = PetArt.ink.cgColor
        for part in PetPart.allCases {
            let icon = UIImageView()
            icon.isAccessibilityElement = true
            icon.accessibilityTraits = .button
            icon.accessibilityIdentifier = "pet-part-\(part.rawValue)"
            icon.accessibilityLabel = part.label
            icons.append(icon)
            tray.addSubview(icon)
        }
        addSubview(tray)
        carried.isHidden = true
        addSubview(carried)
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    private var layout: PetLayout { PetLayout(bounds.size) }

    override func layoutSubviews() {
        super.layoutSubviews()
        guard bounds.width > 0 else { return }
        let l = layout
        meadow.frame = bounds
        field.frame = bounds
        paper.frame = l.paper
        sheet.transform = CGAffineTransform(scaleX: l.scale, y: l.scale)
        sheet.center = CGPoint(x: l.paper.width / 2, y: l.paper.height / 2)
        tray.frame = l.tray
        bin.center = l.bin
        for (icon, slot) in zip(icons, l.slots) {
            icon.bounds.size = CGSize(width: PetArt.iconSize.width * 0.88, height: PetArt.iconSize.height * 0.88)
            icon.center = CGPoint(x: slot.x - l.tray.minX, y: slot.y - l.tray.minY)
        }
        carried.bounds.size = CGSize(width: PetArt.iconSize.width * 1.1 * l.scale, height: PetArt.iconSize.height * 1.1 * l.scale)
        for walker in walkers.values {
            walker.x = min(max(walker.x, range.lowerBound), range.upperBound)
            walker.goal = min(max(walker.goal, range.lowerBound), range.upperBound)
        }
        update()
    }

    // MARK: In line with the model

    func update() {
        guard bounds.width > 0 else { return }
        if mode != model.mode { changeMode() }
        if iconColour != model.colour {
            iconColour = model.colour
            for (icon, part) in zip(icons, PetPart.allCases) { icon.image = PetArt.icon(part, colour: model.colour) }
        }
        showDrawing()
        showPets()
        bin.isHidden = mode != .meadow || model.pets.isEmpty
    }

    private func changeMode() {
        let first = mode == nil
        mode = model.mode
        dropTouches()
        let draw = model.mode == .draw
        meadow.isHidden = draw
        field.isHidden = draw
        tray.isHidden = !draw
        paper.layer.removeAllAnimations()
        paper.isAccessibilityElement = draw
        paper.alpha = 1
        paper.isHidden = !draw
        if !draw, !first, model.newborn != nil {
            // The paper fades while the creature hops down from it.
            paper.isHidden = false
            UIView.animate(withDuration: 1.1, animations: { self.paper.alpha = 0 }, completion: { [weak self] _ in
                guard let self, self.mode == .meadow else { return }
                self.paper.isHidden = true
            })
        }
    }

    private func showDrawing() {
        let drawing = model.drawing
        hint.isHidden = !drawing.isEmpty || !lines.isEmpty
        paper.accessibilityValue = "\(drawing.strokes.count) \(drawing.parts.count)"
        // The body is a new object after every change of the lines.
        let now = "\(model.body.map { "\(ObjectIdentifier($0).hashValue)" } ?? "-")"
            + drawing.parts.map { "|\($0.part.rawValue) \($0.at.x) \($0.at.y)" }.joined()
        guard now != shown else { return }
        shown = now
        preview?.removeFromSuperview()
        preview = nil
        loose.forEach { $0.removeFromSuperview() }
        loose = []
        if let body = model.body {
            let view = PetView(body, parts: drawing.parts)
            sheet.insertSubview(view, at: 0)
            preview = view
        } else {
            for placed in drawing.parts {
                let icon = UIImageView(image: PetArt.icon(placed.part, colour: model.colour))
                icon.bounds.size = PetArt.iconSize
                icon.center = placed.at
                sheet.addSubview(icon)
                loose.append(icon)
            }
        }
    }

    /// Where the creatures walk: not under the pencil button.
    private var range: ClosedRange<CGFloat> { 150...max(151, bounds.width - 254) }
    /// The size of the creatures follows the iPad.
    private var unit: CGFloat { min(bounds.width, bounds.height) / 768 }
    private func ground(_ walker: Walker) -> CGFloat { bounds.height * 0.78 + CGFloat(walker.lane) * 28 * unit }

    private func showPets() {
        let known = Set(model.pets.map(\.id))
        for (id, walker) in walkers where !known.contains(id) {
            walker.view.removeFromSuperview()
            walker.shadow.removeFromSuperlayer()
            walkers[id] = nil
        }
        for (i, pet) in model.pets.enumerated() {
            if walkers[pet.id] == nil, let body = model.bodies[pet.id] { addWalker(pet, body, i) }
            guard let view = walkers[pet.id]?.view else { continue }
            view.accessibilityIdentifier = "pet-figure-\(i)"
            view.accessibilityLabel = "Firkalény \(i + 1)"
        }
    }

    private func addWalker(_ pet: ScribblePet, _ body: PetBody, _ i: Int) {
        let view = PetView(body, parts: pet.drawing.parts)
        view.isAccessibilityElement = true
        view.accessibilityTraits = .image
        view.accessibilityValue = "0"
        // Everything turns and grows around the feet.
        view.layer.anchorPoint = CGPoint(x: body.box.midX / PetDrawing.paper.width, y: (body.box.maxY + 66) / PetDrawing.paper.height)
        let span = range.upperBound - range.lowerBound
        let walker = Walker(view: view, lane: pet.lane, x: range.lowerBound + span * CGFloat([0.17, 0.55, 0.9, 0.35, 0.72][i % 5]))
        walker.goal = CGFloat.random(in: range)
        if pet.id == model.newborn {
            walker.born = 0
        } else {
            walker.wait = CGFloat.random(in: 0.3...2.5)
        }
        walker.shadow.fillColor = PetArt.ink.withAlphaComponent(0.13).cgColor
        walker.shadow.path = CGPath(ellipseIn: CGRect(x: -0.5, y: -0.5, width: 1, height: 1), transform: nil)
        field.layer.addSublayer(walker.shadow)
        field.addSubview(view)
        view.layer.zPosition = CGFloat(walker.lane) + 1
        walker.shadow.zPosition = CGFloat(walker.lane) + 0.5
        walkers[pet.id] = walker
        move(walker, 0)
    }

    // MARK: Time

    override func didMoveToWindow() {
        super.didMoveToWindow()
        if window == nil { return stop() }
        guard link == nil else { return }
        let link = CADisplayLink(target: self, selector: #selector(tick))
        link.add(to: .main, forMode: .common)
        self.link = link
        last = 0
    }

    /// The link holds the board, so it must stop when the screen closes.
    func stop() {
        link?.invalidate()
        link = nil
    }

    @objc private func tick(_ link: CADisplayLink) {
        let dt = last == 0 ? 0 : CGFloat(min(0.05, link.timestamp - last))
        last = link.timestamp
        time += dt
        if mode == .meadow {
            for walker in walkers.values { move(walker, dt) }
        } else {
            var pose = PetView.Pose()
            pose.shut = time.truncatingRemainder(dividingBy: 4) < 0.14
            preview?.pose(pose)
            if !hint.isHidden, !UIAccessibility.isReduceMotionEnabled {
                CATransaction.begin()
                CATransaction.setDisableActions(true)
                hint.lineDashPhase = -time * 30
                CATransaction.commit()
            }
        }
    }

    private func move(_ w: Walker, _ dt: CGFloat) {
        guard bounds.width > 0 else { return }
        w.born = min(1, w.born + dt / 1.3)
        let e = w.born < 0.5 ? 2 * w.born * w.born : 1 - 2 * (1 - w.born) * (1 - w.born)
        if w.born >= 1 {
            if w.wait > 0 {
                w.wait -= dt
                w.walk = max(0, w.walk - dt * 4)
                // A few steps when one sets off, not all the time: up to five creatures walk here.
                if w.wait <= 0, CACurrentMediaTime() - lastSteps > 6 {
                    lastSteps = CACurrentMediaTime()
                    PackSound.petSteps.play(volume: 0.4)
                }
            } else {
                let way = w.goal - w.x
                w.facing = way < 0 ? -1 : 1
                w.walk = min(1, w.walk + dt * 3)
                w.x += w.facing * 62 * unit * dt * w.walk
                w.phase += dt * 7
                if abs(way) < 6 {
                    w.wait = CGFloat.random(in: 1...3.5)
                    w.goal = CGFloat.random(in: range)
                }
            }
        }
        w.jump = max(0, w.jump - dt * 1.5)
        w.laugh = max(0, w.laugh - dt)

        let l = layout, box = w.view.creature.box, own = CGFloat(w.lane) * 1.7
        let end = w.small * unit, size = l.scale + (end - l.scale) * e
        let start = CGPoint(x: l.paper.minX + box.midX * l.scale, y: l.paper.minY + (box.maxY + 66) * l.scale)
        var x = start.x + (w.x - start.x) * e, y = start.y + (ground(w) - start.y) * e
        var hop = sin(e * .pi) * 90 + abs(sin(w.jump * 2 * .pi)) * 70 * w.jump
        if let feet = w.held {
            x = feet.x
            y = feet.y
            hop = 0
        }
        let squash = 1 + sin(time * 2.6 + own) * 0.012
        let lean = sin(w.phase) * 0.045 * w.walk + (w.laugh > 0 || w.held != nil ? sin(time * 22) * 0.05 : 0)
        w.view.center = CGPoint(x: x, y: y - hop * unit)
        w.view.transform = CGAffineTransform(rotationAngle: lean).scaledBy(x: size * squash, y: size / squash)

        CATransaction.begin()
        CATransaction.setDisableActions(true)
        w.shadow.position = CGPoint(x: x, y: (w.held == nil ? y : ground(w)) + 6 * unit)
        w.shadow.setAffineTransform(CGAffineTransform(scaleX: max(1, box.width * size * 0.84), y: 22 * unit))
        CATransaction.commit()

        var pose = PetView.Pose()
        pose.walk = w.walk
        pose.phase = w.phase
        pose.look = CGPoint(x: w.facing * (w.walk > 0 ? 0.9 : sin(time * 0.8 + own)), y: 0.1)
        pose.shut = e < 0.35 || (time + own).truncatingRemainder(dividingBy: 3.7) < 0.14
        pose.laugh = w.laugh > 0
        pose.up = min(max(e * 1.6, 0.35), 1)
        w.view.pose(pose)
    }

    // MARK: Fingers

    private func onPaper(_ p: CGPoint) -> CGPoint {
        let l = layout
        return CGPoint(x: (p.x - l.paper.minX) / l.scale, y: (p.y - l.paper.minY) / l.scale)
    }

    /// Lines stay on the paper, and over its lower edge, so the legs have room.
    private func penPoint(_ p: CGPoint) -> CGPoint {
        let q = onPaper(p), size = PetDrawing.paper
        return CGPoint(x: (min(max(q.x, 14), size.width - 14) * 2).rounded() / 2, y: (min(max(q.y, 14), size.height - 60) * 2).rounded() / 2)
    }

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        for touch in touches {
            let p = touch.location(in: self)
            guard mode == .draw else {
                if grab == nil, !bin.isHidden, overBin(p) {
                    // A tap on the bin asks before all creatures go; a creature dragged onto it goes alone.
                    Sound.tap.play()
                    model.askClear = true
                    continue
                }
                guard let found = petAt(p) else { continue }
                let (id, w) = found
                if grab == nil {
                    grab = Grab(touch: touch, id: id, start: p, offset: CGVector(dx: w.x - p.x, dy: ground(w) - p.y))
                } else {
                    cheer(w)
                }
                continue
            }
            let l = layout
            if l.tray.contains(p) {
                let near = l.slots.indices.min { hypot(l.slots[$0].x - p.x, l.slots[$0].y - p.y) < hypot(l.slots[$1].x - p.x, l.slots[$1].y - p.y) }
                if drag == nil, let near { carry(PetPart.allCases[near], touch, p, home: nil) }
            } else if l.paper.contains(p) {
                if drag == nil, lines.isEmpty, let i = model.partIndex(at: onPaper(p)) {
                    let placed = model.pickUp(i)
                    carry(placed.part, touch, p, home: placed.at)
                } else {
                    let layer = lineLayer(model.colour)
                    lines[touch] = Line(colour: model.colour, points: [penPoint(p)], layers: [layer])
                    drawLine(touch)
                    hint.isHidden = true
                }
            }
        }
    }

    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
        for touch in touches {
            if lines[touch] != nil {
                for step in event?.coalescedTouches(for: touch) ?? [touch] {
                    let q = penPoint(step.location(in: self))
                    if let end = lines[touch]?.points.last, hypot(end.x - q.x, end.y - q.y) > 5 { lines[touch]?.points.append(q) }
                }
                drawLine(touch)
            } else if let now = grab, now.touch === touch {
                carryPet(now, touch.location(in: self))
            } else if let now = drag, now.touch === touch {
                let p = touch.location(in: self)
                if hypot(p.x - now.start.x, p.y - now.start.y) > 10 { drag?.moved = true }
                placeCarried(p)
            }
        }
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) { lifted(touches, cancelled: false) }
    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) { lifted(touches, cancelled: true) }

    private func lifted(_ touches: Set<UITouch>, cancelled: Bool) {
        for touch in touches {
            if let now = grab, now.touch === touch {
                dropPet(now, touch.location(in: self), cancelled: cancelled)
                continue
            }
            if let line = lines.removeValue(forKey: touch) {
                // A touch that the iPad took away (the palm, a swipe from the edge) leaves no dot.
                if !cancelled || line.points.count > 10 { model.add(PetStroke(colour: line.colour, points: line.points)) }
                update()
                line.layers.forEach { $0.removeFromSuperlayer() }
            } else if let now = drag, now.touch === touch {
                endDrag()
                let p = touch.location(in: self), l = layout
                // The picture is a little above the finger, and it goes where it shows.
                let at = onPaper(CGPoint(x: p.x, y: p.y - 20 * l.scale))
                if let home = now.home, cancelled || !now.moved {
                    model.put(now.part, at: home, again: true)
                } else if cancelled {
                    // Stays in the tray.
                } else if !now.moved {
                    Sound.pop.play()
                    model.putAtHome(now.part)
                } else if l.paper.insetBy(dx: 0, dy: -20).contains(CGPoint(x: p.x, y: p.y - 20 * l.scale)) {
                    Sound.pop.play()
                    model.put(now.part, at: at, again: now.home != nil)
                } else if now.home != nil {
                    Sound.clear.play()
                }
                update()
            }
        }
    }

    /// The mode changes under a finger.
    private func dropTouches() {
        for line in lines.values { line.layers.forEach { $0.removeFromSuperlayer() } }
        lines = [:]
        if drag != nil { endDrag() }
        if let now = grab {
            walkers[now.id]?.held = nil
            walkers[now.id]?.view.layer.zPosition = CGFloat(walkers[now.id]?.lane ?? 0) + 1
            grab = nil
            binOver(false)
        }
    }

    private func endDrag() {
        drag = nil
        carried.isHidden = true
        model.carrying = false
    }

    private func lineLayer(_ colour: UInt32) -> CAShapeLayer {
        let layer = CAShapeLayer()
        layer.fillColor = nil
        layer.strokeColor = UIColor(hex: colour).cgColor
        layer.lineWidth = PetDrawing.pen
        layer.lineCap = .round
        layer.lineJoin = .round
        layer.contentsScale = traitCollection.displayScale
        sheet.layer.addSublayer(layer)
        return layer
    }

    private func drawLine(_ touch: UITouch) {
        guard var line = lines[touch] else { return }
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        line.layers.last?.path = PetBody.path(Array(line.points[line.from...]))
        CATransaction.commit()
        if line.points.count - line.from > 80 {
            line.from = line.points.count - 3 // a few points twice, so the pieces meet
            line.layers.append(lineLayer(line.colour))
        }
        lines[touch] = line
    }

    private func carry(_ part: PetPart, _ touch: UITouch, _ p: CGPoint, home: CGPoint?) {
        drag = Drag(touch: touch, part: part, start: p, home: home)
        model.carrying = true
        Sound.tap.play()
        carried.image = PetArt.icon(part, colour: model.body?.colour ?? model.colour)
        carried.isHidden = false
        placeCarried(p)
        update()
    }

    private func placeCarried(_ p: CGPoint) { carried.center = CGPoint(x: p.x, y: p.y - 20 * layout.scale) }

    /// The creature under a finger, the front one if they stand behind each other.
    private func petAt(_ p: CGPoint) -> (UUID, Walker)? {
        walkers.filter { _, w in
            let box = w.view.creature.box, size = w.small * unit, feet = ground(w)
            return w.born >= 1 && w.held == nil && abs(p.x - w.x) < max(60, box.width * size / 2 + 20)
                && p.y < feet + 30 && p.y > feet - (box.height + 70) * size - 20
        }.max { $0.value.lane < $1.value.lane }.map { ($0.key, $0.value) }
    }

    private func binOver(_ on: Bool) {
        let grow: CGFloat = on ? 1.25 : 1
        guard bin.transform.a != grow else { return }
        UIView.animate(withDuration: 0.15) { self.bin.transform = CGAffineTransform(scaleX: grow, y: grow) }
    }

    private func overBin(_ p: CGPoint) -> Bool { hypot(p.x - layout.bin.x, p.y - layout.bin.y) < 80 }

    private func carryPet(_ now: Grab, _ p: CGPoint) {
        guard let w = walkers[now.id] else { return }
        if !now.moved {
            guard hypot(p.x - now.start.x, p.y - now.start.y) > 12 else { return }
            grab?.moved = true
            Sound.tap.play()
            w.view.layer.zPosition = 10
            w.shadow.zPosition = 9.5
        }
        w.held = CGPoint(x: p.x + now.offset.dx, y: p.y + now.offset.dy)
        w.walk = 0
        binOver(overBin(p))
    }

    private func dropPet(_ now: Grab, _ p: CGPoint, cancelled: Bool) {
        grab = nil
        binOver(false)
        guard let w = walkers[now.id] else { return }
        guard now.moved else {
            if !cancelled { cheer(w) }
            return
        }
        if !cancelled, overBin(p) {
            // It shrinks into the bin, then it is gone, also from the iPad.
            walkers[now.id] = nil
            Sound.clear.play()
            UIView.animate(withDuration: 0.35, animations: {
                w.view.transform = w.view.transform.scaledBy(x: 0.05, y: 0.05)
                w.view.center = self.layout.bin
                w.view.alpha = 0
            }, completion: { _ in w.view.removeFromSuperview() })
            w.shadow.removeFromSuperlayer()
            model.remove(now.id)
            return
        }
        // It lands where it was let go and walks on from there.
        w.held = nil
        w.x = min(max(p.x + now.offset.dx, range.lowerBound), range.upperBound)
        w.goal = CGFloat.random(in: range)
        w.wait = 1
        w.jump = 0.6
        w.view.layer.zPosition = CGFloat(w.lane) + 1
        w.shadow.zPosition = CGFloat(w.lane) + 0.5
        PackSound.petJump.play(else: .pop)
    }

    /// A creature that is touched jumps, giggles and sends hearts.
    private func cheer(_ front: Walker) {
        front.jump = 1
        front.laugh = 1.4
        front.wait = 1.5
        front.taps += 1
        front.view.accessibilityValue = "\(front.taps)"
        PackSound.petBabble.play(else: .giggle)
        let top = ground(front) - (front.view.creature.box.height + 70) * front.small * unit
        for i in 0..<4 {
            let heart = UIImageView(image: UIImage(named: "fn_heart"))
            heart.frame = CGRect(x: front.x + (CGFloat(i) - 1.5) * 28 - 17, y: top - 17, width: 34, height: 34)
            heart.isUserInteractionEnabled = false
            addSubview(heart)
            UIView.animate(withDuration: 1.3, delay: 0, options: .curveEaseOut, animations: {
                heart.center.x += CGFloat.random(in: -22...22)
                heart.center.y -= CGFloat.random(in: 50...100)
                heart.alpha = 0
            }, completion: { _ in heart.removeFromSuperview() })
        }
    }
}
