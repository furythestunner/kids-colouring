import SwiftUI
import UIKit

/// What the child takes the cover off with. Each tool has its own cover, mark and sound.
enum ScratchTool: String, CaseIterable, Identifiable {
    case night, sand, snow, mud, fog

    var id: String { rawValue }
    var icon: String { "rub_\(rawValue)" }
    var label: String {
        switch self {
        case .night: return "Kaparó"
        case .sand: return "Ecset"
        case .snow: return "Lapát"
        case .mud: return "Szivacs"
        case .fog: return "Porszívó"
        }
    }

    /// The picture that follows the finger, and the point of it (0 to 1) that touches the paper.
    var handIcon: String { self == .night ? "rub_pen" : icon }
    var tip: CGPoint {
        switch self {
        case .night: return CGPoint(x: 0.16, y: 0.86)
        case .sand: return CGPoint(x: 0.42, y: 0.80)
        case .snow: return CGPoint(x: 0.46, y: 0.84)
        case .mud: return CGPoint(x: 0.50, y: 0.55)
        case .fog: return CGPoint(x: 0.24, y: 0.74)
        }
    }

    /// Plays while the finger rubs.
    var sound: PackSound {
        switch self {
        case .night: return .scratch
        case .sand: return .brush
        case .snow: return .crayon
        case .mud: return .eraser
        case .fog: return .spray
        }
    }

    /// What falls off (the fog rises).
    var crumb: UIColor {
        switch self {
        case .night: return UIColor(red: 0.27, green: 0.20, blue: 0.42, alpha: 1)
        case .sand: return UIColor(red: 0.89, green: 0.70, blue: 0.38, alpha: 1)
        case .snow: return UIColor(red: 0.80, green: 0.90, blue: 0.97, alpha: 1)
        case .mud: return UIColor(red: 0.53, green: 0.35, blue: 0.22, alpha: 1)
        case .fog: return UIColor(white: 0.90, alpha: 1)
        }
    }
}

/// The settings of the scratch picture.
enum ScratchSettings {
    static let toolKey = "scratch.tool"
    static let sizeKey = "scratch.size"
    /// What lies under the cover (`ScratchMode`).
    static let modeKey = "scratch.mode"
    /// Share of the cover that must be gone before the picture counts as found (parent area).
    /// How fast the cover grows back: 0 not at all, 1 slowly, 2 faster.
    static let growthKey = "scratch.growth"
    static let shareKey = "scratch.share"
    static let defaultShare = 0.75
    static let shares: [(share: Double, label: String)] = [
        (0.5, "Félig"), (0.75, "Nagyrészt"), (0.9, "Majdnem egészen"), (0.97, "Egészen"),
    ]
    /// Half the width of the mark on the board, which is 1024 wide. The middle one is the first version's.
    static let radii: [CGFloat] = [14, 24, 42]
}

/// A thing that lies under the cover (Kincskeresés). `rect` is on the board, which is 1024 wide.
struct BuriedThing {
    let image: CGImage?
    let rect: CGRect
}

struct ScratchHost: UIViewRepresentable {
    let lineArt: CGImage
    let picture: CGImage?
    let tool: ScratchTool
    let radius: CGFloat
    let doneShare: Double
    let growth: Int
    var things: [BuriedThing] = []
    var onFound: (Int) -> Void = { _ in }
    let onReveal: () -> Void

    func makeUIView(context: Context) -> ScratchSurface {
        ScratchSurface(lineArt: lineArt, colouredPicture: picture, tool: tool, things: things, onFound: onFound, onReveal: onReveal)
    }
    func updateUIView(_ uiView: ScratchSurface, context: Context) {
        uiView.radius = radius
        uiView.doneShare = doneShare
        uiView.tool = tool
        uiView.growth = growth
    }
}

/// The picture underneath and a cover bitmap on top; the finger clears the cover.
final class ScratchSurface: UIView {
    private let onReveal: () -> Void
    private let picture = CALayer()
    private let cover = CALayer()
    private let ctx: CGContext?
    /// The sheet's own proportions, 1024 wide: the picture is never stretched.
    private let size: CGSize
    private var last: CGPoint?
    private var done = false
    private var movesSinceCheck = 0
    private var lastCoverUpdate: CFTimeInterval = 0
    private var coverDirty = false
    /// Share of the cover that must be gone before the picture counts as found.
    var doneShare = ScratchSettings.defaultShare
    /// Half the width of a mark.
    var radius: CGFloat = 24
    /// Another tool brings another cover; what is already gone stays gone.
    var tool: ScratchTool {
        didSet {
            guard tool != oldValue, !done, let ctx else { return }
            if last != nil { liftHand() }
            drawCover(ctx)
            flushCoverIfNeeded(force: true)
            dressHand()
        }
    }
    /// The way of the finger, smoothed, for the hairs of the brush.
    private var way = CGVector(dx: 1, dy: 0)
    private let hand = CALayer()
    private static let handSide: CGFloat = 104
    private let crumbs = CAEmitterLayer()

    /// Things to find. With things, the picture is found when all of them are; without, when enough of the cover is gone.
    private let things: [BuriedThing]
    private let thingLayers: [CALayer]
    private var found: Set<Int> = []
    private let onFound: (Int) -> Void

    /// How fast the cover grows back (`ScratchSettings.growthKey`).
    var growth = 0 {
        didSet { if growth != oldValue { startGrowing() } }
    }
    private var timer: Timer?
    private let falling = CAEmitterLayer()
    /// The whole cover, for the parts that grow back.
    private var wholeCover: CGImage?
    /// When each cell of the board was last rubbed (0: never).
    private var rubbed: [CFTimeInterval] = []
    private static let cell: CGFloat = 32
    private var cellsAcross: Int { Int((size.width / Self.cell).rounded(.up)) }
    private var cellsDown: Int { Int((size.height / Self.cell).rounded(.up)) }

    /// Height of the board bitmap for a sheet, 1024 wide.
    private static func boardHeight(of lineArt: CGImage) -> CGFloat {
        let ratio = CGFloat(lineArt.height) / CGFloat(max(lineArt.width, 1))
        return min(max((1024 * ratio).rounded(), 512), 1536)
    }

    /// Width over height of the board, for laying it out.
    static func aspect(of lineArt: CGImage) -> CGFloat { 1024 / boardHeight(of: lineArt) }

    init(lineArt: CGImage, colouredPicture: CGImage?, tool: ScratchTool, things: [BuriedThing] = [],
         onFound: @escaping (Int) -> Void = { _ in }, onReveal: @escaping () -> Void) {
        self.onReveal = onReveal
        self.onFound = onFound
        self.things = things
        thingLayers = things.map { thing in
            let layer = CALayer()
            layer.contents = thing.image
            layer.contentsGravity = .resizeAspect
            return layer
        }
        self.tool = tool
        let h = Self.boardHeight(of: lineArt)
        size = CGSize(width: 1024, height: h)
        ctx = CGContext(data: nil, width: 1024, height: Int(h), bitsPerComponent: 8, bytesPerRow: 1024 * 4,
                        space: CGColorSpace(name: CGColorSpace.sRGB)!,
                        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
        super.init(frame: .zero)
        backgroundColor = .clear
        isMultipleTouchEnabled = false
        picture.contents = colouredPicture ?? Self.rainbowPicture(lineArt: lineArt, size: size)
        picture.contentsGravity = .resizeAspect
        cover.contentsGravity = .resizeAspect
        layer.addSublayer(picture)
        thingLayers.forEach(layer.addSublayer)
        layer.addSublayer(cover)
        layer.addSublayer(falling)
        layer.addSublayer(crumbs)
        layer.addSublayer(hand)
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        if let ctx {
            // Top-left based, like the touches.
            ctx.translateBy(x: 0, y: size.height)
            ctx.scaleBy(x: 1, y: -1)
            ctx.setFillColor(UIColor.black.cgColor)
            ctx.fill(CGRect(origin: .zero, size: size))
            drawCover(ctx)
            cover.contents = ctx.makeImage()
        }
        // The picture stays hidden until the cover sits on top of it (first layout).
        picture.isHidden = true
        crumbs.birthRate = 0
        crumbs.emitterShape = .circle
        falling.birthRate = 0
        falling.emitterShape = .line
        hand.isHidden = true
        dressHand()
        CATransaction.commit()
        isAccessibilityElement = true
        accessibilityTraits = .allowsDirectInteraction
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    override func layoutSubviews() {
        super.layoutSubviews()
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        picture.frame = board
        cover.frame = board
        let scale = board.width / size.width
        for (thing, layer) in zip(things, thingLayers) {
            layer.frame = CGRect(x: board.minX + thing.rect.minX * scale, y: board.minY + thing.rect.minY * scale,
                                 width: thing.rect.width * scale, height: thing.rect.height * scale)
        }
        falling.frame = bounds
        falling.emitterPosition = CGPoint(x: bounds.midX, y: board.minY - 10)
        falling.emitterSize = CGSize(width: board.width, height: 1)
        crumbs.frame = bounds
        picture.isHidden = board.isEmpty
        thingLayers.forEach { $0.opacity = board.isEmpty ? 0 : 1 }
        CATransaction.commit()
    }

    /// The sheet, fitted into the view.
    private var board: CGRect {
        let s = min(bounds.width / size.width, bounds.height / size.height)
        let w = size.width * s, h = size.height * s
        return CGRect(x: (bounds.width - w) / 2, y: (bounds.height - h) / 2, width: w, height: h)
    }

    private func sheetPoint(_ touch: UITouch) -> CGPoint {
        let p = touch.location(in: self)
        let b = board
        guard b.width > 0 else { return .zero }
        return CGPoint(x: (p.x - b.minX) * size.width / b.width, y: (p.y - b.minY) * size.height / b.height)
    }

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard let t = touches.first, !done else { return }
        let p = sheetPoint(t)
        last = p
        scratch(from: p, to: p)
        moveHand(to: t.location(in: self))
        if !Sound.rub(tool) { Sound.erase.play() }
    }

    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard let t = touches.first, let a = last, !done else { return }
        let p = sheetPoint(t)
        scratch(from: a, to: p)
        last = p
        moveHand(to: t.location(in: self))
        _ = Sound.rub(tool)
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
        liftHand()
        flushCoverIfNeeded(force: true)
        checkDone()
    }

    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) {
        liftHand()
        flushCoverIfNeeded(force: true)
        checkDone()
    }

    // MARK: The tool under the finger

    private func dressHand() {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        hand.contents = UIImage(named: tool.handIcon)?.cgImage
        hand.contentsGravity = .resizeAspect
        hand.bounds = CGRect(x: 0, y: 0, width: Self.handSide, height: Self.handSide)
        hand.anchorPoint = tool.tip
        let bit = CAEmitterCell()
        bit.contents = Self.dot
        bit.color = tool.crumb.cgColor
        bit.birthRate = tool == .fog ? 14 : 34
        bit.lifetime = 0.8
        bit.velocity = 110
        bit.velocityRange = 70
        bit.emissionRange = .pi * 2
        bit.scale = tool == .fog ? 1.1 : 0.35
        bit.scaleRange = 0.2
        bit.yAcceleration = tool == .fog ? -120 : 520
        bit.alphaSpeed = -1.1
        crumbs.emitterCells = [bit]
        let flake = CAEmitterCell()
        flake.contents = Self.dot
        flake.color = tool.crumb.cgColor
        flake.birthRate = 6
        flake.lifetime = 6
        flake.velocity = 130
        flake.velocityRange = 40
        flake.emissionLongitude = .pi / 2
        flake.emissionRange = 0.3
        flake.scale = 0.6
        flake.scaleRange = 0.3
        falling.emitterCells = [flake]
        CATransaction.commit()
    }

    private func moveHand(to p: CGPoint) {
        guard !done else { return }
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        hand.position = p
        hand.isHidden = false
        crumbs.emitterPosition = p
        crumbs.emitterSize = CGSize(width: radius, height: radius)
        crumbs.birthRate = 1
        CATransaction.commit()
    }

    /// The finger is up, or the tool changes: no hand, no crumbs, no sound, and the next touch starts a new mark.
    private func liftHand() {
        last = nil
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        hand.isHidden = true
        crumbs.birthRate = 0
        CATransaction.commit()
        Sound.scrubEnd()
    }

    private static let dot: CGImage? = UIGraphicsImageRenderer(size: CGSize(width: 16, height: 16)).image { r in
        UIColor.white.setFill()
        r.cgContext.fillEllipse(in: CGRect(x: 1, y: 1, width: 14, height: 14))
    }.cgImage

    // MARK: The cover

    private func flushCoverIfNeeded(force: Bool) {
        guard let ctx, force || coverDirty else { return }
        let now = CACurrentMediaTime()
        guard force || now - lastCoverUpdate >= 0.033 else { return }
        lastCoverUpdate = now
        coverDirty = false
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        cover.contents = ctx.makeImage()
        CATransaction.commit()
    }

    private func scratch(from a: CGPoint, to b: CGPoint) {
        guard let ctx else { return }
        ctx.saveGState()
        ctx.setBlendMode(.destinationOut)
        rub(ctx, from: a, to: b)
        ctx.restoreGState()
        if growth > 0 { remember(from: a, to: b) }
        coverDirty = true
        flushCoverIfNeeded(force: false)
        movesSinceCheck += 1
        if movesSinceCheck >= 15 { checkDone() }
    }

    /// The mark of the tool. `destinationOut`: the more solid the colour, the more of the cover goes.
    private func rub(_ ctx: CGContext, from a: CGPoint, to b: CGPoint) {
        func line(_ a: CGPoint, _ b: CGPoint, width: CGFloat, alpha: CGFloat = 1, cap: CGLineCap = .round) {
            ctx.setStrokeColor(UIColor.black.withAlphaComponent(alpha).cgColor)
            ctx.setLineWidth(width)
            ctx.setLineCap(cap)
            ctx.move(to: a)
            ctx.addLine(to: b)
            ctx.strokePath()
        }
        let dx = b.x - a.x, dy = b.y - a.y, length = hypot(dx, dy)
        switch tool {
        case .night:
            line(a, b, width: radius * 2)
        case .sand:
            // Seven bundles of hairs: thin lines of sand stay between them until the next sweep.
            if length > 1 {
                // Back and forth is the same way for the hairs, so the average never gets close to zero.
                let turn: CGFloat = way.dx * dx + way.dy * dy < 0 ? -1 : 1
                way = CGVector(dx: way.dx * 0.5 + turn * dx / length * 0.5, dy: way.dy * 0.5 + turn * dy / length * 0.5)
            }
            let w = max(hypot(way.dx, way.dy), 0.01)
            let across = CGVector(dx: -way.dy / w, dy: way.dx / w)
            for i in -3...3 {
                let off = CGFloat(i) * radius / 3.2
                line(CGPoint(x: a.x + across.dx * off, y: a.y + across.dy * off),
                     CGPoint(x: b.x + across.dx * off, y: b.y + across.dy * off),
                     width: radius * (i.isMultiple(of: 2) ? 0.24 : 0.30))
            }
        case .snow:
            // A flat blade: square corners.
            line(a, b, width: radius * 2, cap: .square)
        case .mud:
            // Wet: one wipe leaves a thin smear, where wipes meet it is clean.
            line(a, b, width: radius * 2.1, alpha: 0.62)
        case .fog:
            // Soft edges, no line.
            guard let soft = Self.softSpot else { return }
            let reach = radius * 1.6, steps = max(1, Int(length / (radius * 0.4)))
            for i in 1...steps {
                let t = CGFloat(i) / CGFloat(steps), c = CGPoint(x: a.x + dx * t, y: a.y + dy * t)
                ctx.drawRadialGradient(soft, startCenter: c, startRadius: 0, endCenter: c, endRadius: reach, options: [])
            }
        }
    }

    private static let softSpot = CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB),
                                             colors: [UIColor(white: 0, alpha: 0.7).cgColor, UIColor(white: 0, alpha: 0).cgColor] as CFArray,
                                             locations: nil)

    /// Counts the cover pixels that are really gone (every 8th pixel each way) and shows the picture
    /// when enough of the cover is gone.
    private func checkDone() {
        movesSinceCheck = 0
        guard !done else { return }
        if things.isEmpty {
            // A cover that grows back is never gone at once: the parent's share has a limit then.
            let enough = growth > 0 ? min(doneShare, 0.7) : doneShare
            if goneShare(in: CGRect(origin: .zero, size: size), step: 8) >= enough { reveal() }
            return
        }
        for (i, thing) in things.enumerated() where !found.contains(i) && goneShare(in: thing.rect, step: 4) >= 0.6 {
            found.insert(i)
            thingLayers[i].isHidden = true
            onFound(i)
        }
        if found.count == things.count { reveal() }
    }

    /// Share of the cover that is gone in a part of the board.
    private func goneShare(in part: CGRect, step: Int) -> Double {
        guard let ctx, let data = ctx.data else { return 0 }
        let bytes = data.assumingMemoryBound(to: UInt8.self)
        let row = ctx.bytesPerRow
        var total = 0, clear = 0
        for y in stride(from: max(0, Int(part.minY)) + step / 2, to: min(ctx.height, Int(part.maxY)), by: step) {
            for x in stride(from: max(0, Int(part.minX)) + step / 2, to: min(ctx.width, Int(part.maxX)), by: step) {
                total += 1
                if bytes[y * row + x * 4 + 3] < 128 { clear += 1 }
            }
        }
        return total > 0 ? Double(clear) / Double(total) : 0
    }

    // MARK: The cover grows back

    override func didMoveToWindow() {
        super.didMoveToWindow()
        startGrowing()
    }

    /// Starts the clock, or stops it (not wanted, picture found, or the screen is gone).
    private func startGrowing() {
        timer?.invalidate()
        timer = nil
        rubbed = []
        let on = growth > 0 && !done && window != nil
        falling.birthRate = on ? Float(growth) : 0
        guard on else { return }
        // What is already gone grows back too, counted from now.
        rubbed = Array(repeating: CACurrentMediaTime(), count: cellsAcross * cellsDown)
        let clock = Timer(timeInterval: 0.1, repeats: true) { [weak self] _ in self?.grow() }
        RunLoop.main.add(clock, forMode: .common) // also while a finger is on the screen
        timer = clock
    }

    /// The cells under the mark start to wait again.
    private func remember(from a: CGPoint, to b: CGPoint) {
        guard !rubbed.isEmpty else { return }
        let now = CACurrentMediaTime(), reach = radius + Self.cell / 2
        let steps = max(1, Int(hypot(b.x - a.x, b.y - a.y) / Self.cell))
        for i in 0...steps {
            let t = CGFloat(i) / CGFloat(steps), x = a.x + (b.x - a.x) * t, y = a.y + (b.y - a.y) * t
            let left = max(0, Int((x - reach) / Self.cell)), right = min(cellsAcross - 1, Int((x + reach) / Self.cell))
            let top = max(0, Int((y - reach) / Self.cell)), bottom = min(cellsDown - 1, Int((y + reach) / Self.cell))
            guard left <= right, top <= bottom else { continue }
            for row in top...bottom {
                for column in left...right { rubbed[row * cellsAcross + column] = now }
            }
        }
    }

    /// Ten times a second: small spots of the cover come back where nobody rubbed for a while.
    /// Balázs, 2026-12-29: the fast one of the mockup (4.5 s, 6 cells of 10 in a second) was too fast.
    private func grow() {
        guard let ctx, let wholeCover, !done, !rubbed.isEmpty else { return }
        let wait: CFTimeInterval = growth == 1 ? 9 : 6.5, chance = growth == 1 ? 0.024 : 0.04
        let now = CACurrentMediaTime()
        let spots = CGMutablePath()
        for (i, time) in rubbed.enumerated() where now - time > wait && Double.random(in: 0..<1) < chance {
            let r = CGFloat.random(in: 10...25)
            let x = (CGFloat(i % cellsAcross) + .random(in: 0...1)) * Self.cell, y = (CGFloat(i / cellsAcross) + .random(in: 0...1)) * Self.cell
            spots.addEllipse(in: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2))
        }
        guard !spots.isEmpty else { return }
        ctx.saveGState()
        ctx.addPath(spots)
        ctx.clip()
        ctx.translateBy(x: 0, y: size.height) // an image is drawn from the bottom up
        ctx.scaleBy(x: 1, y: -1)
        ctx.draw(wholeCover, in: CGRect(origin: .zero, size: size))
        ctx.restoreGState()
        coverDirty = true
        flushCoverIfNeeded(force: false)
    }

    private func reveal() {
        guard !done else { return }
        done = true
        liftHand()
        startGrowing()
        CATransaction.begin()
        CATransaction.setAnimationDuration(0.8)
        cover.opacity = 0
        CATransaction.commit()
        onReveal()
    }

    /// Paints the cover of the tool over what is still covered (`sourceAtop`: holes stay holes).
    private func drawCover(_ ctx: CGContext) {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = true
        wholeCover = UIGraphicsImageRenderer(size: size, format: format).image { r in
            switch tool {
            case .night: drawNight(r.cgContext)
            case .sand: drawSand(r.cgContext)
            case .snow: drawSnow(r.cgContext)
            case .mud: drawMud(r.cgContext)
            case .fog: drawFog(r.cgContext)
            }
        }.cgImage
        guard let wholeCover else { return }
        ctx.saveGState()
        ctx.setBlendMode(.sourceAtop)
        ctx.translateBy(x: 0, y: size.height) // an image is drawn from the bottom up
        ctx.scaleBy(x: 1, y: -1)
        ctx.draw(wholeCover, in: CGRect(origin: .zero, size: size))
        ctx.restoreGState()
    }

    private static func rgb(_ hex: UInt32, _ alpha: CGFloat = 1) -> CGColor {
        UIColor(red: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255,
                blue: CGFloat(hex & 0xFF) / 255, alpha: alpha).cgColor
    }

    private func ground(_ ctx: CGContext, _ top: UInt32, _ bottom: UInt32) {
        ctx.setFillColor(Self.rgb(top))
        ctx.fill(CGRect(origin: .zero, size: size))
        if let g = CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB),
                              colors: [Self.rgb(top), Self.rgb(bottom)] as CFArray, locations: nil) {
            ctx.drawLinearGradient(g, start: .zero, end: CGPoint(x: size.width * 0.3, y: size.height), options: [])
        }
    }

    /// Spots all over the cover: `wide` over `high` is the shape of each.
    private func spots(_ ctx: CGContext, _ count: Int, _ colour: CGColor, wide: ClosedRange<CGFloat>, high: CGFloat = 1) {
        ctx.setFillColor(colour)
        for _ in 0..<count {
            let w = CGFloat.random(in: wide), h = w * high
            ctx.fillEllipse(in: CGRect(x: .random(in: 0..<size.width) - w / 2, y: .random(in: 0..<size.height) - h / 2, width: w, height: h))
        }
    }

    /// Dark blue night with little stars and dots, so rubbing it feels like scratch art.
    private func drawNight(_ ctx: CGContext) {
        ground(ctx, 0x1A1A38, 0x33144D)
        spots(ctx, 60, Self.rgb(0xFFFFFF, 0.35), wide: 3...6)
        spots(ctx, 60, Self.rgb(0xFFFFFF, 0.6), wide: 3...8)
        spots(ctx, 40, Self.rgb(0xFFFFFF, 0.9), wide: 4...9)
    }

    /// Beach sand with little waves and grains.
    private func drawSand(_ ctx: CGContext) {
        ground(ctx, 0xF9DE9A, 0xEFC777)
        ctx.setStrokeColor(Self.rgb(0xE3B765, 0.6))
        ctx.setLineWidth(6)
        ctx.setLineCap(.round)
        var y: CGFloat = 30, odd = false
        while y < size.height {
            var x: CGFloat = odd ? 60 : -60
            while x < size.width {
                let dy = CGFloat.random(in: -10...10)
                ctx.move(to: CGPoint(x: x, y: y + dy))
                ctx.addQuadCurve(to: CGPoint(x: x + 110, y: y + dy), control: CGPoint(x: x + 55, y: y + dy - 26))
                x += 240
            }
            y += 78
            odd.toggle()
        }
        ctx.strokePath()
        spots(ctx, 380, Self.rgb(0xD9A857, 0.8), wide: 3...6)
        spots(ctx, 380, Self.rgb(0xFFF2C9, 0.9), wide: 3...6)
        spots(ctx, 200, Self.rgb(0xB98660, 0.7), wide: 3...6)
    }

    /// Snow drifts with small snowflakes.
    private func drawSnow(_ ctx: CGContext) {
        ground(ctx, 0xFFFFFF, 0xDDEEF9)
        spots(ctx, 34, Self.rgb(0xCFE5F4, 0.45), wide: 80...220, high: 0.36)
        spots(ctx, 34, Self.rgb(0xFFFFFF, 0.6), wide: 80...220, high: 0.36)
        ctx.setStrokeColor(Self.rgb(0xA9CCE6))
        ctx.setLineWidth(4)
        ctx.setLineCap(.round)
        for _ in 0..<44 {
            let c = CGPoint(x: .random(in: 0..<size.width), y: .random(in: 0..<size.height)), r = CGFloat.random(in: 9...17)
            for k in 0..<3 {
                let t = CGFloat(k) * .pi / 3
                ctx.move(to: CGPoint(x: c.x - r * cos(t), y: c.y - r * sin(t)))
                ctx.addLine(to: CGPoint(x: c.x + r * cos(t), y: c.y + r * sin(t)))
            }
        }
        ctx.strokePath()
    }

    /// Mud with puddles and splashes.
    private func drawMud(_ ctx: CGContext) {
        ground(ctx, 0xA9774F, 0x8A5A3A)
        spots(ctx, 26, Self.rgb(0x7A4D30, 0.55), wide: 70...210, high: 0.5)
        spots(ctx, 22, Self.rgb(0xBF8D63, 0.5), wide: 50...150, high: 0.45)
        spots(ctx, 90, Self.rgb(0x6B4128, 0.8), wide: 8...22)
        spots(ctx, 60, Self.rgb(0xD0A37C, 0.8), wide: 5...12)
    }

    /// Thick, soft clouds of fog. Fully solid: nothing shows through.
    private func drawFog(_ ctx: CGContext) {
        ground(ctx, 0xE9EDF3, 0xD3DBE6)
        spots(ctx, 60, Self.rgb(0xFFFFFF, 0.35), wide: 120...320, high: 0.5)
        spots(ctx, 40, Self.rgb(0xC3CEDC, 0.28), wide: 100...260, high: 0.42)
        spots(ctx, 40, Self.rgb(0xFFFFFF, 0.4), wide: 60...180, high: 0.5)
    }

    /// Rainbow bands with the sheet's lines on top.
    private static func rainbowPicture(lineArt: CGImage, size: CGSize) -> CGImage? {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = true
        let image = UIGraphicsImageRenderer(size: size, format: format).image { r in
            let bands = 7
            for i in 0..<bands {
                UIColor(hue: CGFloat(i) / CGFloat(bands), saturation: 0.55, brightness: 1, alpha: 1).setFill()
                let h = size.height / CGFloat(bands)
                r.fill(CGRect(x: 0, y: CGFloat(i) * h, width: size.width, height: h + 1))
            }
            UIImage(cgImage: lineArt).draw(in: CGRect(origin: .zero, size: size))
        }
        return image.cgImage
    }
}
