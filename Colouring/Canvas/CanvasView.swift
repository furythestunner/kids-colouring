import UIKit

/// The drawing board: paint bitmap under the sheet's line art, stickers and sparkles on top.
/// All layers live in `container`, which uses canvas pixels and is scaled to fit the view.
final class CanvasView: UIView, UIGestureRecognizerDelegate {
    var tool: Tool = .crayon
    /// Brush size chosen by the child (1 = the tool's normal width).
    var widthScale: CGFloat = 1
    /// The whole current stroke. Pencil and marker are see-through: each new segment redraws the
    /// stroke in one go over the pre-stroke pixels, so the stroke does not darken where it joins itself.
    private var strokePath = CGMutablePath()
    var color: UIColor = Palette.uiColors[0]
    var stickerEmoji: String = Stickers.all[0]
    var onChange: (() -> Void)?
    let mode: GameMode
    /// The sheet's areas, built in the background for tap fill and assisted colouring.
    private var regions: RegionMap?

    let canvasSize: CGSize
    private let surface: PaintSurface
    private let grain: CGImage?

    private let container = CALayer()
    private let paperLayer = CALayer()
    private let paintLayer = CALayer()
    private let lineArtLayer = CALayer()
    private let stickerLayer = CALayer()
    private let twinkles = TwinkleField()
    private let emitter = CAEmitterLayer()

    private(set) var glitterPoints: [CGPoint] = []
    private(set) var stickers: [StickerItem] = []

    private enum UndoAction {
        /// A stroke or fill: old pixels, old glitter, and stickers the eraser took off (index, sticker).
        case paint(PaintPatch?, glitter: [CGPoint], removed: [(Int, StickerItem)])
        case sticker
        /// Clear all: everything as it was before.
        case clear(PaintPatch?, glitter: [CGPoint], stickers: [StickerItem])
    }
    private var undoStack: [UndoAction] = []
    var canUndo: Bool { !undoStack.isEmpty }

    // Stroke state
    private var lastPoint: CGPoint?
    private var strokeDistance: CGFloat = 0
    private var nextGlitterAt: CGFloat = 0
    private var dirtyRect: CGRect = .null
    private var glitterAtStart: [CGPoint] = []
    private var paintNeedsRefresh = false
    private var strokeClip: (rect: CGRect, image: CGImage)?
    private var strokeArea: Int32 = 0
    private var removedInStroke: [(Int, StickerItem)] = []

    // Touch and zoom state
    private var strokeTouch: UITouch?
    private var pendingTap: CGPoint?
    private(set) var zoom: CGFloat = 1
    private var pan: CGPoint = .zero
    private var pinchStart: (zoom: CGFloat, canvas: CGPoint)?
    /// Called with true when the picture is zoomed in, false when it fits again.
    var onZoomChange: ((Bool) -> Void)?
    private var displayLink: CADisplayLink?

    init?(lineArt: CGImage, paint: CGImage?, glitter: [Float], stickers: [StickerItem], mode: GameMode,
          dotCount: Int = 0) {
        guard let surface = PaintSurface(width: lineArt.width, height: lineArt.height) else { return nil }
        self.surface = surface
        self.mode = mode
        self.canvasSize = CGSize(width: lineArt.width, height: lineArt.height)
        self.grain = SparkleArt.makeGrain(width: lineArt.width, height: lineArt.height)
        super.init(frame: .zero)

        if let paint { surface.load(paint) }
        var points: [CGPoint] = []
        var i = 0
        while i + 1 < glitter.count {
            points.append(CGPoint(x: CGFloat(glitter[i]), y: CGFloat(glitter[i + 1])))
            i += 2
        }
        glitterPoints = points
        self.stickers = stickers

        setupLayers(lineArt: lineArt)
        for item in stickers { addStickerLayer(item, animated: false) }
        refreshPaint()

        backgroundColor = .clear
        isMultipleTouchEnabled = true
        clipsToBounds = true
        let pinch = UIPinchGestureRecognizer(target: self, action: #selector(pinched(_:)))
        let move = UIPanGestureRecognizer(target: self, action: #selector(moved(_:)))
        move.minimumNumberOfTouches = 2
        for g in [pinch, move] as [UIGestureRecognizer] {
            g.delegate = self
            addGestureRecognizer(g)
        }
        isAccessibilityElement = true
        accessibilityIdentifier = "canvas"
        accessibilityTraits = .allowsDirectInteraction

        if dotCount > 0 {
            // The picture stays hidden until the last dot: that is the surprise.
            dotsActive = true
            lineArtLayer.opacity = 0
        }
        if mode != .free {
            DispatchQueue.global(qos: .userInitiated).async { [weak self] in
                let map = RegionMap.build(lineArt: lineArt)
                let gap = min(130, Self.dotRadius(for: dotCount) * 2.8)
                let dots = dotCount > 0 ? map?.outlineDots(count: dotCount, minGap: gap) ?? [] : []
                DispatchQueue.main.async {
                    self?.regions = map
                    if dotCount > 0 { self?.startDots(dots) }
                }
            }
        }
    }

    /// True once tap fill and assisted colouring can work (used by UI tests).
    var areasReady: Bool { regions != nil }

    required init?(coder: NSCoder) { fatalError("not used") }

    /// The visible paper area, not the whole view, so UI tests can aim at the sheet.
    /// Cut to the view while zoomed, or it would cover the tool buttons for accessibility.
    override var accessibilityFrame: CGRect {
        get { UIAccessibility.convertToScreenCoordinates(container.frame.intersection(bounds), in: self) }
        set {}
    }

    // MARK: Layers

    private func setupLayers(lineArt: CGImage) {
        let bounds = CGRect(origin: .zero, size: canvasSize)
        container.bounds = bounds
        container.masksToBounds = true
        container.cornerRadius = 28
        for sub in [paperLayer, paintLayer, lineArtLayer, stickerLayer, twinkles.layer, emitter] {
            sub.frame = bounds
            container.addSublayer(sub)
        }
        paperLayer.backgroundColor = UIColor.white.cgColor
        paintLayer.contentsGravity = .resize
        lineArtLayer.contentsGravity = .resize
        lineArtLayer.contents = lineArt
        emitter.emitterShape = .point
        emitter.renderMode = .unordered
        emitter.birthRate = 0
        layer.addSublayer(container)
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        applyTransform(animated: false)
    }

    // MARK: Zoom (two fingers)

    private var fitScale: CGFloat { min(bounds.width / canvasSize.width, bounds.height / canvasSize.height) }

    /// Scales the sheet to fit, times the zoom, and keeps it from sliding off the screen.
    private func applyTransform(animated: Bool) {
        guard bounds.width > 0, bounds.height > 0 else { return }
        let s = fitScale * zoom
        let limitX = max(0, (canvasSize.width * s - bounds.width) / 2)
        let limitY = max(0, (canvasSize.height * s - bounds.height) / 2)
        pan.x = min(max(pan.x, -limitX), limitX)
        pan.y = min(max(pan.y, -limitY), limitY)
        CATransaction.begin()
        if animated {
            CATransaction.setAnimationDuration(0.25)
        } else {
            CATransaction.setDisableActions(true)
        }
        container.position = CGPoint(x: bounds.midX + pan.x, y: bounds.midY + pan.y)
        container.setAffineTransform(CGAffineTransform(scaleX: s, y: s))
        CATransaction.commit()
    }

    @objc private func pinched(_ g: UIPinchGestureRecognizer) {
        let v = g.location(in: self)
        switch g.state {
        case .began:
            cancelStroke()
            pinchStart = (zoom, container.convert(v, from: layer))
        case .changed:
            guard let start = pinchStart else { return }
            zoom = min(max(start.zoom * g.scale, 0.8), 4)
            // The spot of the picture that was under the fingers stays under them.
            let s = fitScale * zoom
            let x = v.x - (start.canvas.x - canvasSize.width / 2) * s
            let y = v.y - (start.canvas.y - canvasSize.height / 2) * s
            pan = CGPoint(x: x - bounds.midX, y: y - bounds.midY)
            applyTransform(animated: false)
        default:
            pinchStart = nil
            if zoom < 1.05 {
                zoom = 1
                pan = .zero
                applyTransform(animated: true)
            }
            onZoomChange?(zoom > 1)
        }
    }

    @objc private func moved(_ g: UIPanGestureRecognizer) {
        defer { g.setTranslation(.zero, in: self) }
        guard pinchStart == nil, zoom > 1 else { return }
        let t = g.translation(in: self)
        pan.x += t.x
        pan.y += t.y
        applyTransform(animated: false)
    }

    func resetZoom() {
        zoom = 1
        pan = .zero
        applyTransform(animated: true)
        onZoomChange?(false)
    }

    func gestureRecognizer(_ g: UIGestureRecognizer,
                           shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer) -> Bool { true }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        if window != nil {
            guard displayLink == nil else { return }
            let link = CADisplayLink(target: DisplayLinkProxy(self), selector: #selector(DisplayLinkProxy.tick))
            link.add(to: .main, forMode: .common)
            displayLink = link
        } else {
            displayLink?.invalidate()
            displayLink = nil
        }
    }

    fileprivate func tick() {
        if paintNeedsRefresh { refreshPaint() }
        twinkles.update(points: glitterPoints, now: CACurrentMediaTime())
    }

    private func refreshPaint() {
        paintNeedsRefresh = false
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        paintLayer.contents = surface.displayImage()
        CATransaction.commit()
    }

    // MARK: Touches

    private func canvasPoint(_ touch: UITouch) -> CGPoint {
        container.convert(touch.location(in: self), from: layer)
    }

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        // A second finger means zoom: drop whatever the first finger started.
        if strokeTouch != nil || touches.count > 1 || (event?.allTouches?.count ?? 1) > 1 {
            cancelStroke()
            pendingTap = nil
            strokeTouch = nil
            return
        }
        guard let touch = touches.first else { return }
        strokeTouch = touch
        let p = canvasPoint(touch)
        if dotsActive {
            dotTouch(p)
        } else if tool == .sticker || mode == .tapFill {
            pendingTap = p // done when the finger lifts, so a pinch never fills or places a sticker
        } else {
            beginStroke(at: p)
        }
    }

    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
        if dotsActive, let touch = strokeTouch, touches.contains(touch) {
            dotTouch(canvasPoint(touch))
            return
        }
        guard let touch = strokeTouch, touches.contains(touch), lastPoint != nil else { return }
        let all = event?.coalescedTouches(for: touch) ?? [touch]
        for t in all { continueStroke(to: canvasPoint(t)) }
        paintNeedsRefresh = true
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard let touch = strokeTouch, touches.contains(touch) else { return }
        strokeTouch = nil
        rubberBand.path = nil
        if dotsActive { return }
        if let p = pendingTap {
            pendingTap = nil
            tap(at: p)
        } else {
            endStroke()
        }
    }

    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) {
        rubberBand.path = nil
        cancelStroke()
        pendingTap = nil
        strokeTouch = nil
    }

    private func tap(at p: CGPoint) {
        if tool == .sticker {
            placeSticker(at: p)
        } else if tool == .eraser, let index = stickerIndex(at: p) {
            // In tap fill the eraser takes off a sticker it taps, before it clears an area.
            let item = removeSticker(at: index)
            Sound.pop.play()
            undoStack.append(.paint(nil, glitter: glitterPoints, removed: [(index, item)]))
            trimUndo()
            onChange?()
        } else {
            fill(at: p)
        }
    }

    /// Takes back a stroke that turned into a pinch: pixels, glitter and erased stickers.
    private func cancelStroke() {
        guard lastPoint != nil else { return }
        lastPoint = nil
        stopEmitter()
        if let patch = surface.patch(for: dirtyRect) { surface.restore(patch) }
        glitterPoints = glitterAtStart
        for (index, item) in removedInStroke.reversed() {
            stickers.insert(item, at: index)
            addStickerLayer(item, animated: false, at: index)
        }
        removedInStroke = []
        glitterAtStart = []
        strokeClip = nil
        strokeArea = 0
        paintNeedsRefresh = true
    }

    // MARK: Strokes

    private func beginStroke(at p: CGPoint) {
        strokeClip = nil
        strokeArea = 0
        if mode == .assisted, let map = regions {
            // Paint stays inside the area the finger started in. No area (a thick black part): no paint.
            let area = map.area(at: p)
            guard area != 0, let clip = map.mask(for: area) else { return }
            strokeArea = area
            strokeClip = clip
        }
        surface.beginStroke()
        removedInStroke = []
        lastPoint = p
        strokeDistance = 0
        nextGlitterAt = 0
        dirtyRect = .null
        glitterAtStart = glitterPoints
        strokePath = CGMutablePath()
        strokePath.move(to: p)
        drawSegment(from: p, to: p)
        paintNeedsRefresh = true
        if tool == .glitter || tool == .rainbow {
            startEmitter(at: p)
            Sound.twinkle.play()
        } else if tool == .eraser {
            Sound.erase.play()
        }
    }

    private func continueStroke(to p: CGPoint) {
        guard let last = lastPoint, hypot(p.x - last.x, p.y - last.y) >= 0.5 else { return }
        drawSegment(from: last, to: p)
        lastPoint = p
        if emitter.birthRate > 0 {
            CATransaction.begin()
            CATransaction.setDisableActions(true)
            emitter.emitterPosition = p
            CATransaction.commit()
        }
    }

    private func endStroke() {
        guard lastPoint != nil else { return }
        lastPoint = nil
        strokeClip = nil
        strokeArea = 0
        stopEmitter()
        undoStack.append(.paint(surface.patch(for: dirtyRect), glitter: glitterAtStart, removed: removedInStroke))
        glitterAtStart = []
        removedInStroke = []
        trimUndo()
        paintNeedsRefresh = true
        onChange?()
    }

    private func drawSegment(from a: CGPoint, to b: CGPoint) {
        let ctx = surface.context
        let w = tool.width * widthScale
        let len = hypot(b.x - a.x, b.y - a.y)
        let box = CGRect(x: min(a.x, b.x), y: min(a.y, b.y), width: abs(b.x - a.x), height: abs(b.y - a.y))
            .insetBy(dx: -w, dy: -w)
        dirtyRect = dirtyRect.union(box)

        ctx.saveGState()
        if let clip = strokeClip { ctx.clip(to: clip.rect, mask: clip.image) }
        ctx.setLineWidth(w)
        ctx.setLineCap(.round)
        ctx.setLineJoin(.round)
        switch tool {
        case .pencil, .marker:
            // Pencil: grainy and light, like a coloured pencil. Marker: bright but see-through,
            // so crossing strokes get darker, like a felt-tip pen.
            strokePath.addLine(to: b)
            let r = box.insetBy(dx: -2, dy: -2).integral.intersection(CGRect(origin: .zero, size: canvasSize))
            guard !r.isNull else { break }
            dirtyRect = dirtyRect.union(r)
            surface.restoreSnapshot(r)
            ctx.clip(to: r)
            if tool == .pencil, let mask = grainMask(for: r) {
                ctx.clip(to: mask.rect, mask: mask.image)
            }
            ctx.setStrokeColor(color.withAlphaComponent(tool == .pencil ? 0.62 : 0.72).cgColor)
            ctx.addPath(strokePath)
            ctx.strokePath()
        case .crayon:
            if let mask = grainMask(for: box) {
                ctx.clip(to: mask.rect, mask: mask.image)
            }
            ctx.setStrokeColor(color.withAlphaComponent(0.85).cgColor)
            strokeLine(ctx, a, b)
        case .brush:
            // Covering paint: going over the same place again does not make it darker.
            ctx.setStrokeColor(color.cgColor)
            strokeLine(ctx, a, b)
        case .rainbow:
            let hue = (strokeDistance / 520).truncatingRemainder(dividingBy: 1)
            ctx.setStrokeColor(UIColor(hue: hue, saturation: 0.85, brightness: 0.97, alpha: 1).cgColor)
            strokeLine(ctx, a, b)
        case .glitter:
            ctx.setStrokeColor(color.cgColor)
            strokeLine(ctx, a, b)
            speckles(ctx, a, b, len, w)
            addGlitterPoints(a, b, len, w)
        case .eraser:
            ctx.setBlendMode(.clear)
            strokeLine(ctx, a, b)
            eraseGlitter(near: a, b, radius: w / 2)
            eraseStickers(near: a, b, radius: w / 2)
        case .sticker:
            break
        }
        ctx.restoreGState()
        strokeDistance += len
    }

    private func strokeLine(_ ctx: CGContext, _ a: CGPoint, _ b: CGPoint) {
        ctx.beginPath()
        ctx.move(to: a)
        ctx.addLine(to: b)
        ctx.strokePath()
    }

    /// The grain crop for a box. The crop is flipped vertically because the context is flipped,
    /// so canvas pixel (x, y) always gets the same grain value and the paper texture stays put.
    private func grainMask(for box: CGRect) -> (rect: CGRect, image: CGImage)? {
        guard let grain else { return nil }
        let r = box.integral.intersection(CGRect(origin: .zero, size: canvasSize))
        guard !r.isNull, r.width >= 1, r.height >= 1 else { return nil }
        let crop = CGRect(x: r.minX, y: canvasSize.height - r.maxY, width: r.width, height: r.height)
        guard let image = grain.cropping(to: crop) else { return nil }
        return (r, image)
    }

    private func speckles(_ ctx: CGContext, _ a: CGPoint, _ b: CGPoint, _ len: CGFloat, _ w: CGFloat) {
        let count = max(2, Int(len / 2.5))
        for _ in 0..<count {
            let t = CGFloat.random(in: 0...1)
            let angle = CGFloat.random(in: 0..<(2 * .pi))
            let radius = CGFloat.random(in: 0...(w * 0.45))
            let x = a.x + (b.x - a.x) * t + cos(angle) * radius
            let y = a.y + (b.y - a.y) * t + sin(angle) * radius
            let s = CGFloat.random(in: 1.5...3.5)
            let light = CGFloat.random(in: 0...1) < 0.65
            ctx.setFillColor(light ? UIColor(white: 1, alpha: 0.85).cgColor : UIColor(white: 0, alpha: 0.22).cgColor)
            ctx.fillEllipse(in: CGRect(x: x - s, y: y - s, width: 2 * s, height: 2 * s))
        }
    }

    private func addGlitterPoints(_ a: CGPoint, _ b: CGPoint, _ len: CGFloat, _ w: CGFloat) {
        guard glitterPoints.count < 4000 else { return }
        while nextGlitterAt <= strokeDistance + len {
            let t = len > 0 ? min(max((nextGlitterAt - strokeDistance) / len, 0), 1) : 0
            let jitter = w * 0.4
            let p = CGPoint(x: a.x + (b.x - a.x) * t + CGFloat.random(in: -jitter...jitter),
                            y: a.y + (b.y - a.y) * t + CGFloat.random(in: -jitter...jitter))
            if strokeArea == 0 || regions?.label(at: p) == strokeArea { glitterPoints.append(p) }
            nextGlitterAt += 22
        }
    }

    private func eraseGlitter(near a: CGPoint, _ b: CGPoint, radius: CGFloat) {
        guard !glitterPoints.isEmpty else { return }
        let dx = b.x - a.x, dy = b.y - a.y
        let len2 = dx * dx + dy * dy
        let area = strokeArea
        let map = regions
        glitterPoints.removeAll { p in
            if area != 0, map?.label(at: p) != area { return false }
            var t: CGFloat = 0
            if len2 > 0 { t = min(max(((p.x - a.x) * dx + (p.y - a.y) * dy) / len2, 0), 1) }
            let cx = a.x + dx * t, cy = a.y + dy * t
            return hypot(p.x - cx, p.y - cy) <= radius
        }
    }

    // MARK: Dot game

    private let dotsLayer = CALayer()
    private let dotLines = CAShapeLayer()
    private let rubberBand = CAShapeLayer()
    private var dots: [CGPoint] = []
    private var dotLayers: [CALayer] = []
    private var reached = 0
    /// True while the dots are not all joined yet. Drawing tools wait until then.
    private(set) var dotsActive = false
    var onDotsFinished: (() -> Void)?
    private var dotRadius: CGFloat = 46
    private var dotHitRadius: CGFloat = 110

    /// Dots get smaller when there are many, so they do not overlap.
    static func dotRadius(for count: Int) -> CGFloat {
        count <= 20 ? 46 : max(30, 46 * (20 / CGFloat(count)).squareRoot())
    }
    private static let dotPurple = UIColor(red: 0.55, green: 0.25, blue: 0.85, alpha: 1)

    private func startDots(_ points: [CGPoint]) {
        guard points.count >= 3 else {
            finishDots(animated: false) // no usable outline: straight to colouring
            return
        }
        dots = points
        dotRadius = Self.dotRadius(for: points.count)
        dotHitRadius = dotRadius * 2.4
        dotsLayer.frame = CGRect(origin: .zero, size: canvasSize)
        container.insertSublayer(dotsLayer, below: emitter)
        for shape in [dotLines, rubberBand] {
            shape.frame = dotsLayer.bounds
            shape.fillColor = nil
            shape.lineCap = .round
            shape.lineJoin = .round
            dotsLayer.addSublayer(shape)
        }
        dotLines.strokeColor = Self.dotPurple.cgColor
        dotLines.lineWidth = 16
        rubberBand.strokeColor = Self.dotPurple.withAlphaComponent(0.45).cgColor
        rubberBand.lineWidth = 12
        rubberBand.lineDashPattern = [26, 20]
        let fontSize = (dotRadius * 0.95).rounded()
        let font = UIFont.systemFont(ofSize: fontSize, weight: .heavy)
        for (i, p) in points.enumerated() {
            let d = CALayer()
            d.bounds = CGRect(x: 0, y: 0, width: dotRadius * 2, height: dotRadius * 2)
            d.position = p
            d.cornerRadius = dotRadius
            d.borderWidth = 7
            d.borderColor = Self.dotPurple.cgColor
            d.backgroundColor = UIColor.white.cgColor
            let t = CATextLayer()
            t.string = "\(i + 1)"
            t.font = font
            t.fontSize = fontSize
            t.alignmentMode = .center
            t.foregroundColor = UIColor.black.cgColor
            t.contentsScale = 2
            t.frame = CGRect(x: 0, y: dotRadius - fontSize * 0.64, width: dotRadius * 2, height: fontSize * 1.28)
            d.addSublayer(t)
            dotsLayer.addSublayer(d)
            dotLayers.append(d)
        }
        // Dot 1 is the start: it is already joined, the first dot to find is 2.
        reached = 1
        updateDotStyles()
        // For UI tests: dot positions as fractions of the sheet, "x,y;x,y;..."
        accessibilityValue = points.map {
            String(format: "%.4f,%.4f", $0.x / canvasSize.width, $0.y / canvasSize.height)
        }.joined(separator: ";")
    }

    /// Joined dots turn green, the next one is orange and pulses, the rest stay white.
    private func updateDotStyles() {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        for (i, d) in dotLayers.enumerated() {
            let text = d.sublayers?.first as? CATextLayer
            d.removeAnimation(forKey: "pulse")
            if i < reached {
                d.backgroundColor = UIColor(red: 0.30, green: 0.75, blue: 0.40, alpha: 1).cgColor
                text?.foregroundColor = UIColor.white.cgColor
            } else if i == reached {
                d.backgroundColor = UIColor.orange.cgColor
                text?.foregroundColor = UIColor.white.cgColor
                let pulse = CABasicAnimation(keyPath: "transform.scale")
                pulse.fromValue = 1
                pulse.toValue = 1.25
                pulse.duration = 0.55
                pulse.autoreverses = true
                pulse.repeatCount = .infinity
                d.add(pulse, forKey: "pulse")
            } else {
                d.backgroundColor = UIColor.white.cgColor
                text?.foregroundColor = UIColor.black.cgColor
            }
        }
        CATransaction.commit()
    }

    /// A finger on the sheet: reaching the next dot joins it; a dashed line follows the finger.
    private func dotTouch(_ p: CGPoint) {
        guard dotsActive, reached < dots.count else { return }
        let target = dots[reached]
        if hypot(p.x - target.x, p.y - target.y) <= dotHitRadius {
            joinNextDot()
        }
        guard dotsActive, reached > 0 else {
            rubberBand.path = nil
            return
        }
        let path = UIBezierPath()
        path.move(to: dots[reached - 1])
        path.addLine(to: p)
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        rubberBand.path = path.cgPath
        CATransaction.commit()
    }

    private func joinNextDot() {
        let i = reached
        let path = dotLines.path.map { UIBezierPath(cgPath: $0) } ?? UIBezierPath()
        if i > 0 {
            path.move(to: dots[i - 1])
            path.addLine(to: dots[i])
        }
        reached += 1
        if reached == dots.count {
            // The last dot closes the shape back to dot 1.
            path.move(to: dots[i])
            path.addLine(to: dots[0])
        }
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        dotLines.path = path.cgPath
        CATransaction.commit()
        let pop = CASpringAnimation(keyPath: "transform.scale")
        pop.fromValue = 1.6
        pop.toValue = 1
        pop.damping = 8
        pop.duration = pop.settlingDuration
        dotLayers[i].add(pop, forKey: "pop")
        updateDotStyles()
        burst(at: dots[i], rainbow: true)
        Sound.dot(i % 20)
        if reached == dots.count { finishDots(animated: true) }
    }

    /// All dots joined: the picture fades in with sparkles, and the tools come out for colouring.
    private func finishDots(animated: Bool) {
        dotsActive = false
        accessibilityValue = nil
        rubberBand.path = nil
        CATransaction.begin()
        if animated {
            CATransaction.setAnimationDuration(1.2)
        } else {
            CATransaction.setDisableActions(true)
        }
        lineArtLayer.opacity = 1
        dotsLayer.opacity = 0
        CATransaction.commit()
        let layer = dotsLayer
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.4) { layer.removeFromSuperlayer() }
        if animated {
            let spots = [CGPoint(x: 0.5, y: 0.5), CGPoint(x: 0.25, y: 0.3), CGPoint(x: 0.75, y: 0.3),
                         CGPoint(x: 0.3, y: 0.75), CGPoint(x: 0.7, y: 0.75)]
            for (k, s) in spots.enumerated() {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.25 * Double(k)) { [weak self] in
                    guard let self else { return }
                    self.burst(at: CGPoint(x: s.x * self.canvasSize.width, y: s.y * self.canvasSize.height),
                               rainbow: true)
                }
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { Sound.fanfare.play() }
            onChange?() // the finished picture goes to the gallery
        }
        onDotsFinished?()
    }

    // MARK: Tap fill

    private func fill(at p: CGPoint) {
        guard let map = regions else { return }
        let area = map.area(at: p)
        guard area != 0, let clip = map.mask(for: area) else { return }
        let r = clip.rect
        surface.beginStroke()
        let glitterBefore = glitterPoints
        let ctx = surface.context
        ctx.saveGState()
        ctx.clip(to: r, mask: clip.image)
        // A new fill covers the old one, so old sparkles in this area go too.
        glitterPoints.removeAll { map.label(at: $0) == area }
        switch tool {
        case .eraser:
            ctx.setBlendMode(.clear)
            ctx.fill(r)
        case .rainbow:
            let colors = stride(from: 0.0, through: 0.85, by: 0.85 / 6).map {
                UIColor(hue: $0, saturation: 0.85, brightness: 0.97, alpha: 1).cgColor
            }
            if let gradient = CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB),
                                         colors: colors as CFArray, locations: nil) {
                ctx.drawLinearGradient(gradient, start: CGPoint(x: r.minX, y: r.minY),
                                       end: CGPoint(x: r.maxX, y: r.maxY), options: [])
            }
        case .crayon:
            if let mask = grainMask(for: r) { ctx.clip(to: mask.rect, mask: mask.image) }
            ctx.setFillColor(color.withAlphaComponent(0.85).cgColor)
            ctx.fill(r)
        case .glitter:
            ctx.setFillColor(color.cgColor)
            ctx.fill(r)
            let pixels = Int(map.pixelCount[Int(area)])
            for _ in 0..<min(pixels / 60, 8000) {
                let x = CGFloat.random(in: r.minX..<r.maxX), y = CGFloat.random(in: r.minY..<r.maxY)
                let s = CGFloat.random(in: 1.5...3.5)
                let light = CGFloat.random(in: 0...1) < 0.65
                ctx.setFillColor(light ? UIColor(white: 1, alpha: 0.85).cgColor : UIColor(white: 0, alpha: 0.22).cgColor)
                ctx.fillEllipse(in: CGRect(x: x - s, y: y - s, width: 2 * s, height: 2 * s))
            }
            let room = max(0, 4000 - glitterPoints.count)
            glitterPoints += map.randomPoints(in: area, count: min(pixels / 700, room, 600))
        default:
            ctx.setFillColor(color.cgColor)
            ctx.fill(r)
        }
        ctx.restoreGState()
        undoStack.append(.paint(surface.patch(for: r), glitter: glitterBefore, removed: []))
        trimUndo()
        refreshPaint()
        if tool != .eraser { burst(at: p) }
        (tool == .eraser ? Sound.erase : Sound.fill).play()
        onChange?()
    }

    // MARK: Stickers

    private func placeSticker(at p: CGPoint) {
        let item = StickerItem(emoji: stickerEmoji, x: Double(p.x), y: Double(p.y), size: 220)
        stickers.append(item)
        Sound.sticker.play()
        addStickerLayer(item, animated: true)
        undoStack.append(.sticker)
        trimUndo()
        burst(at: p)
        onChange?()
    }

    /// The top sticker under a point, if any.
    private func stickerIndex(at p: CGPoint) -> Int? {
        stickers.indices.last { i in
            let s = stickers[i]
            return hypot(p.x - CGFloat(s.x), p.y - CGFloat(s.y)) <= CGFloat(s.size) * 0.45
        }
    }

    /// Takes a sticker off with a small shrink, and returns it for undo.
    @discardableResult
    private func removeSticker(at index: Int) -> StickerItem {
        let item = stickers.remove(at: index)
        guard let l = stickerLayer.sublayers?[index] else { return item }
        l.removeFromSuperlayer()
        container.addSublayer(l)
        CATransaction.begin()
        CATransaction.setCompletionBlock { l.removeFromSuperlayer() }
        CATransaction.setAnimationDuration(0.2)
        l.opacity = 0
        l.transform = CATransform3DMakeScale(0.2, 0.2, 1)
        CATransaction.commit()
        return item
    }

    private func eraseStickers(near a: CGPoint, _ b: CGPoint, radius: CGFloat) {
        let dx = b.x - a.x, dy = b.y - a.y
        let len2 = dx * dx + dy * dy
        for i in stickers.indices.reversed() {
            let s = stickers[i]
            let p = CGPoint(x: s.x, y: s.y)
            var t: CGFloat = 0
            if len2 > 0 { t = min(max(((p.x - a.x) * dx + (p.y - a.y) * dy) / len2, 0), 1) }
            if hypot(p.x - (a.x + dx * t), p.y - (a.y + dy * t)) <= CGFloat(s.size) * 0.4 + radius {
                removedInStroke.append((i, removeSticker(at: i)))
                Sound.pop.play()
            }
        }
    }

    private func addStickerLayer(_ item: StickerItem, animated: Bool, at index: Int? = nil) {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        let l = CALayer()
        l.contents = SparkleArt.emojiImage(item.emoji).cgImage
        l.bounds = CGRect(x: 0, y: 0, width: item.size, height: item.size)
        l.position = CGPoint(x: item.x, y: item.y)
        if let index {
            stickerLayer.insertSublayer(l, at: UInt32(index))
        } else {
            stickerLayer.addSublayer(l)
        }
        CATransaction.commit()
        if animated {
            let pop = CASpringAnimation(keyPath: "transform.scale")
            pop.fromValue = 0.2
            pop.toValue = 1
            pop.damping = 9
            pop.initialVelocity = 8
            pop.duration = pop.settlingDuration
            l.add(pop, forKey: "pop")
        }
    }

    // MARK: Sparkle bursts

    private func makeCell(rainbow: Bool = false) -> CAEmitterCell {
        let c = CAEmitterCell()
        c.contents = SparkleArt.star
        c.birthRate = 40
        c.lifetime = 0.9
        c.lifetimeRange = 0.3
        c.velocity = 170
        c.velocityRange = 90
        c.emissionRange = .pi * 2
        c.scale = 0.75
        c.scaleRange = 0.35
        c.scaleSpeed = -0.5
        c.alphaSpeed = -1.0
        c.spinRange = 6
        if rainbow || tool == .rainbow || tool == .sticker {
            c.color = UIColor(red: 0.5, green: 0.5, blue: 0.5, alpha: 1).cgColor
            c.redRange = 1
            c.greenRange = 1
            c.blueRange = 1
        } else {
            c.color = color.cgColor
        }
        return c
    }

    private func startEmitter(at p: CGPoint, rainbow: Bool = false) {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        emitter.emitterCells = [makeCell(rainbow: rainbow)]
        emitter.emitterPosition = p
        emitter.birthRate = 1
        CATransaction.commit()
    }

    private func stopEmitter() {
        emitter.birthRate = 0
    }

    private func burst(at p: CGPoint, rainbow: Bool = false) {
        startEmitter(at: p, rainbow: rainbow)
        emitter.birthRate = 3
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.18) { [weak self] in
            guard let self, self.lastPoint == nil else { return }
            self.stopEmitter()
        }
    }

    // MARK: Undo and export

    func undo() {
        guard let action = undoStack.popLast() else { return }
        switch action {
        case .paint(let patch, let glitter, let removed):
            if let patch { surface.restore(patch) }
            glitterPoints = glitter
            // Put stickers back in reverse order of removal, so every index is right again.
            for (index, item) in removed.reversed() {
                stickers.insert(item, at: index)
                addStickerLayer(item, animated: true, at: index)
            }
            refreshPaint()
        case .sticker:
            _ = stickers.popLast()
            stickerLayer.sublayers?.last?.removeFromSuperlayer()
        case .clear(let patch, let glitter, let saved):
            if let patch { surface.restore(patch) }
            glitterPoints = glitter
            stickers = saved
            for item in saved { addStickerLayer(item, animated: true) }
            refreshPaint()
        }
        onChange?()
    }

    /// Empties the page: paint, glitter and stickers. Undo brings it all back.
    func clearAll() {
        guard lastPoint == nil else { return }
        surface.beginStroke()
        let patch = surface.patch(for: surface.bounds)
        undoStack.append(.clear(patch, glitter: glitterPoints, stickers: stickers))
        let ctx = surface.context
        ctx.saveGState()
        ctx.setBlendMode(.clear)
        ctx.fill(surface.bounds)
        ctx.restoreGState()
        glitterPoints = []
        for i in stickers.indices.reversed() { removeSticker(at: i) }
        trimUndo()
        refreshPaint()
        onChange?()
    }

    /// Keeps undo memory under about 150 MB on the 2 GB iPad.
    private func trimUndo() {
        var total = 0
        var keepFrom = 0
        for (i, action) in undoStack.enumerated().reversed() {
            switch action {
            case .paint(let patch, _, _), .clear(let patch, _, _): total += patch?.bytes.count ?? 0
            case .sticker: break
            }
            if total > 150_000_000 || undoStack.count - i > 50 {
                keepFrom = i + 1
                break
            }
        }
        if keepFrom > 0 { undoStack.removeFirst(keepFrom) }
    }

    var glitterFlat: [Float] { glitterPoints.flatMap { [Float($0.x), Float($0.y)] } }

    func paintCopy() -> CGImage? { surface.copyImage() }
}

private final class DisplayLinkProxy: NSObject {
    weak var view: CanvasView?
    init(_ view: CanvasView) { self.view = view }
    @objc func tick() { view?.tick() }
}
