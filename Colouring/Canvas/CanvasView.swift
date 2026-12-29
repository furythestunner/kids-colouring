import UIKit

/// The drawing board: paint bitmap under the sheet's line art, stickers and sparkles on top.
/// All layers live in `container`, which uses canvas pixels and is scaled to fit the view.
final class CanvasView: UIView, UIGestureRecognizerDelegate {
    /// The other hand may pick a new tool, size or colour while a finger draws: the stroke ends there, as it was.
    var tool: Tool = .crayon {
        willSet {
            guard newValue != tool else { return }
            endStroke()
            pendingTap = nil
        }
    }
    /// Brush size chosen by the child (1 = the tool's normal width).
    var widthScale: CGFloat = 1 { willSet { if newValue != widthScale { endStroke() } } }
    /// The whole current stroke. Pencil and marker are see-through: each new segment redraws the
    /// stroke in one go over the pre-stroke pixels, so the stroke does not darken where it joins itself.
    /// It is kept in short pieces, so a redraw only takes the pieces it needs: a long scribble stays as quick as a
    /// short one.
    private var pieces: [StrokePiece] = []
    /// The parts of the sheet that the new segments of the current stroke touch, not redrawn yet.
    private var waiting: [CGRect] = []
    var color: UIColor = Palette.uiColors[0] { willSet { if newValue != color { endStroke() } } }
    var stickerEmoji: String = Stickers.all[0]
    var onChange: (() -> Void)?
    let mode: GameMode
    /// Mirror drawing: 1 = off, 2 = the other half copies every stroke, 4 = also top and bottom,
    /// 6 = kaleidoscope (three lines through the middle, six copies). 4 and 6 are for blank paper.
    var mirrorFold = 1 {
        didSet {
            CATransaction.begin()
            CATransaction.setDisableActions(true)
            updateMirrorLines()
            CATransaction.commit()
        }
    }
    /// The pattern of the pattern tool (tap fill): stripes, dots, checks, zigzag.
    var patternIndex = 0
    /// Colour by number: the number (1 to 5) the child has picked.
    var numberPick = 1 {
        didSet { updateNumberFocus() }
    }
    private let paperColor: UIColor
    private let mirrorLine = CAShapeLayer()
    /// The sheet's areas, built in the background for tap fill and assisted colouring.
    private var regions: RegionMap?
    /// The search for the areas has ended (also when it found none).
    private var regionsSearched = false
    /// Areas that take no paint and no stickers: the background of an animal opened from the aquarium.
    private var closed: Set<Int32> = []

    let canvasSize: CGSize
    private let surface: PaintSurface
    private let grain: CGImage?

    private let container = CALayer()
    /// The cartoon look (Rajzfilm A): a solid dark edge under the sheet and a dark outline on top of it.
    private let edgeLayer = CALayer()
    private let borderLayer = CALayer()
    private let sheetWindow = CALayer()
    private let sheetInset: CGFloat = 9 // room at the right and bottom for the solid edge
    private let paperLayer = CALayer()
    private let paintLayer = CALayer()
    /// The picture, or `VectorLineLayer` when the sheet has a vector copy.
    private let lineArtLayer: CALayer
    /// Trace the picture: a second copy of the line art, cut into dots, over the faint lines.
    private let traceDotsLayer = CALayer()
    private let stickerLayer = CALayer()
    private let twinkles = TwinkleField()
    private let emitter = CAEmitterLayer()

    private(set) var glitterPoints: [CGPoint] = []
    private(set) var stickers: [StickerItem] = []

    /// Some 24 points of the current stroke: the middle line, the bristle lines, and the box around the middle line.
    private struct StrokePiece {
        let path = CGMutablePath()
        let bristles: [CGMutablePath]
        var box: CGRect
        var points = 1

        init(at p: CGPoint, bristles starts: [CGPoint]) {
            path.move(to: p)
            bristles = starts.map { start in
                let line = CGMutablePath()
                line.move(to: start)
                return line
            }
            box = CGRect(origin: p, size: .zero)
        }
    }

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
    private var strokeStart: CFTimeInterval = 0
    private var nextGlitterAt: CGFloat = 0
    private var dirtyRect: CGRect = .null
    private var glitterAtStart: [CGPoint] = []
    private var paintNeedsRefresh = false
    private var strokeClip: (rect: CGRect, image: CGImage)?
    private var strokeArea: Int32 = 0
    private var removedInStroke: [(Int, StickerItem)] = []
    /// Mirror drawing: where the copies of the current stroke go (each a flip or turn round the middle).
    /// Only the first copy has its own area in assisted colouring (assisted colouring has mirror X2 only).
    private var copies: [CGAffineTransform] = []
    private var mirrorClip: (rect: CGRect, image: CGImage)?
    private var mirrorArea: Int32 = 0
    private var nextStampAt: CGFloat = 0
    private var stampIndex = 0
    /// Brush: the bristle lines of the current stroke, each a thin line beside the middle one (paths in `pieces`).
    private var bristles: [(offset: CGFloat, shade: CGFloat, width: CGFloat, end: CGPoint)] = []
    private var bristleNormal = CGPoint(x: 0, y: 1)
    /// When the finger last touched the sheet, for the "stuck?" hint.
    private var lastTouch = CACurrentMediaTime() { didSet { hintShown = false } }
    private var hintShown = false

    // Touch and zoom state
    private var strokeTouch: UITouch?
    private var pendingTap: CGPoint?
    private(set) var zoom: CGFloat = 1
    private var pan: CGPoint = .zero
    private var pinchStart: (zoom: CGFloat, canvas: CGPoint)?
    /// Called with true when the picture is zoomed in, false when it fits again.
    var onZoomChange: ((Bool) -> Void)?
    private var displayLink: CADisplayLink?
    private var laidOut = CGSize.zero
    private var twinkling = false
    private let veilQueue = DispatchQueue(label: "hu.family.colouring.veil", qos: .userInitiated)
    private var burstGeneration = 0

    init?(lineArt: CGImage, paint: CGImage?, glitter: [Float], stickers: [StickerItem], mode: GameMode,
          dotCount: Int = 0, partsGame: Bool = false, numbersGame: Bool = false, easyNumbers: Bool = false,
          paper: UIColor = .white,
          colourMap: [MapColour]? = nil, barrier: CGImage? = nil, vector: URL? = nil, reveal: URL? = nil, figureOnly: Bool = false) {
        guard let surface = PaintSurface(width: lineArt.width, height: lineArt.height) else { return nil }
        self.surface = surface
        self.reveal = reveal
        let vectorLayer = vector.flatMap { VectorLineLayer.make(url: $0) }
        self.lineArtLayer = vectorLayer ?? CALayer()
        self.mode = mode
        self.paperColor = paper
        self.canvasSize = CGSize(width: lineArt.width, height: lineArt.height)
        self.grain = SparkleArt.makeGrain(width: lineArt.width, height: lineArt.height)
        super.init(frame: .zero)
        NotificationCenter.default.addObserver(self, selector: #selector(handleMemoryWarning),
                                               name: UIApplication.didReceiveMemoryWarningNotification, object: nil)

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

        if dotCount > 0 || partsGame {
            // The picture stays hidden until the last dot: that is the surprise.
            dotsActive = true
            lineArtLayer.opacity = 0
        }
        if numbersGame { numbersActive = true }
        do { // every mode: the paint bucket fills areas in free colouring too
            DispatchQueue.global(qos: .userInitiated).async { [weak self] in
                let map = RegionMap.build(lineArt: lineArt, barrier: barrier, sameColour: reveal == nil ? colourMap : nil)
                let gap = min(130, Self.dotRadius(for: dotCount) * 2.4)
                let dots = dotCount > 0 ? map?.outlineDots(count: dotCount, minGap: gap) ?? [] : []
                let outlines = partsGame ? map?.bodyParts().outlines ?? [] : []
                let plan = numbersGame ? Self.numberPlan(map: map, colourMap: colourMap, easy: easyNumbers,
                                                              hidden: reveal != nil) : nil
                var closed: Set<Int32> = []
                if figureOnly, let map, let cut = FigureCut.figureOnly(line: lineArt, barrier: barrier) {
                    closed = map.areas(outside: cut.figure, cut.w, cut.h)
                }
                DispatchQueue.main.async { [closed] in
                    self?.regions = map
                    self?.closed = closed
                    self?.regionsSearched = true
                    if dotCount > 0 { self?.startDots(dots) }
                    if partsGame { self?.startParts(outlines) }
                    if let plan { self?.startNumbers(plan) }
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
        // The rounded window the sheet is seen through; zoomed in, the sheet runs on behind it.
        sheetWindow.masksToBounds = true
        sheetWindow.cornerRadius = 30
        let ink = UIColor(hex: Cartoon.inkHex).cgColor
        edgeLayer.backgroundColor = ink
        borderLayer.borderColor = ink
        borderLayer.borderWidth = 3
        layer.addSublayer(edgeLayer)
        for sub in [paperLayer, paintLayer, lineArtLayer, stickerLayer, twinkles.layer, emitter] {
            sub.frame = bounds
            container.addSublayer(sub)
        }
        paperLayer.backgroundColor = paperColor.cgColor
        paintLayer.contentsGravity = .resize
        lineArtLayer.contentsGravity = .resize
        if let vectorLayer = lineArtLayer as? VectorLineLayer {
            vectorLayer.setNeedsDisplay()
        } else {
            lineArtLayer.contents = lineArt
        }
        if mode == .trace { setupTraceDots(lineArt: lineArt, bounds: bounds) }
        // Mirror drawing: dashed lines through the middle show where the copies meet.
        mirrorLine.frame = bounds
        mirrorLine.strokeColor = UIColor.systemPurple.withAlphaComponent(0.35).cgColor
        mirrorLine.lineWidth = 6
        mirrorLine.lineDashPattern = [30, 24]
        mirrorLine.isHidden = true
        container.insertSublayer(mirrorLine, above: lineArtLayer)
        emitter.emitterShape = .point
        emitter.renderMode = .unordered
        emitter.birthRate = 0
        sheetWindow.addSublayer(container)
        layer.addSublayer(sheetWindow)
        layer.addSublayer(borderLayer)
    }

    /// Trace the picture: the lines show faint grey, and darker dots sit along them, for the child to go over.
    /// The dots come from a grid of round holes; the faint line under them keeps every line visible.
    private func setupTraceDots(lineArt: CGImage, bounds: CGRect) {
        lineArtLayer.opacity = 0.22
        traceDotsLayer.frame = bounds
        traceDotsLayer.contentsGravity = .resize
        traceDotsLayer.opacity = 0.55
        // Drawn once: the line art seen only through a grid of round holes (a live layer mask would
        // make every paint refresh render the whole sheet again).
        let spacing: CGFloat = 26, radius: CGFloat = 9
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        traceDotsLayer.contents = UIGraphicsImageRenderer(size: bounds.size, format: format).image { ctx in
            let cg = ctx.cgContext
            var y = spacing / 2
            while y < bounds.height + spacing {
                var x = spacing / 2
                while x < bounds.width + spacing {
                    cg.addEllipse(in: CGRect(x: x - radius, y: y - radius, width: radius * 2, height: radius * 2))
                    x += spacing
                }
                y += spacing
            }
            cg.clip()
            UIImage(cgImage: lineArt).draw(in: bounds)
        }.cgImage
        container.insertSublayer(traceDotsLayer, above: lineArtLayer)
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        let turned = bounds.size != laidOut && laidOut != .zero
        laidOut = bounds.size
        if turned, dotsActive, parts.indices.contains(partIndex), !dotLayers.isEmpty {
            // The iPad was turned in the part game: the part comes back into view (the child cannot move it there).
            zoomTo(parts[partIndex].box, animated: false)
            updatePartsValue()
        } else {
            applyTransform(animated: false)
        }
    }

    // MARK: Zoom (two fingers)

    private var fitScale: CGFloat {
        let w = max(1, bounds.width - sheetInset)
        let h = max(1, bounds.height - sheetInset)
        return min(w / max(1, canvasSize.width), h / max(1, canvasSize.height))
    }

    /// Scales the sheet to fit, times the zoom, and keeps it from sliding off the screen.
    private func applyTransform(animated: Bool, duration: CFTimeInterval = 0.25) {
        guard bounds.width > sheetInset, bounds.height > sheetInset else { return }
        let s = fitScale * zoom
        let limitX = max(0, (canvasSize.width * s - (bounds.width - sheetInset)) / 2)
        let limitY = max(0, (canvasSize.height * s - (bounds.height - sheetInset)) / 2)
        pan.x = min(max(pan.x, -limitX), limitX)
        pan.y = min(max(pan.y, -limitY), limitY)
        CATransaction.begin()
        if animated {
            CATransaction.setAnimationDuration(duration)
            CATransaction.setAnimationTimingFunction(CAMediaTimingFunction(name: .easeInEaseOut))
        } else {
            CATransaction.setDisableActions(true)
        }
        let centre = CGPoint(x: (bounds.width - sheetInset) / 2 + pan.x, y: (bounds.height - sheetInset) / 2 + pan.y)
        container.position = centre
        container.setAffineTransform(CGAffineTransform(scaleX: s, y: s))
        let size = CGSize(width: canvasSize.width * s, height: canvasSize.height * s)
        let frame = CGRect(x: centre.x - size.width / 2, y: centre.y - size.height / 2, width: size.width, height: size.height)
        // The frame goes around the part of the sheet that is on the screen.
        let seen = frame.intersection(CGRect(x: 0, y: 0, width: bounds.width - sheetInset, height: bounds.height - sheetInset))
        sheetWindow.frame = seen
        sheetWindow.bounds = seen // same coordinates inside as in this view
        borderLayer.frame = seen
        borderLayer.cornerRadius = 30
        edgeLayer.frame = seen.offsetBy(dx: sheetInset, dy: sheetInset)
        edgeLayer.cornerRadius = 30
        CATransaction.commit()
    }

    @objc private func pinched(_ g: UIPinchGestureRecognizer) {
        guard parts.isEmpty || !dotsActive else { return } // the part game zooms by itself
        let v = g.location(in: self)
        switch g.state {
        case .began:
            dropStroke()
            pinchStart = (zoom, container.convert(v, from: layer))
        case .changed:
            guard let start = pinchStart else { return }
            zoom = min(max(start.zoom * g.scale, 0.8), 4)
            // The spot of the picture that was under the fingers stays under them.
            let s = fitScale * zoom
            let x = v.x - (start.canvas.x - canvasSize.width / 2) * s
            let y = v.y - (start.canvas.y - canvasSize.height / 2) * s
            pan = CGPoint(x: x - (bounds.width - sheetInset) / 2, y: y - (bounds.height - sheetInset) / 2)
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
        guard pinchStart == nil, zoom > 1, parts.isEmpty || !dotsActive else { return }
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

    deinit {
        NotificationCenter.default.removeObserver(self)
    }

    @objc private func handleMemoryWarning() {
        trimUndo(limitBytes: 30_000_000)
        ThumbView.clearCache()
        SparkleArt.clearGrainCache()
    }

    fileprivate func tick() {
        sprayStill()
        if paintNeedsRefresh { refreshPaint() }
        let now = CACurrentMediaTime()
        // Once more after the last glitter is gone, so no star stays on the empty sheet.
        if twinkling || !glitterPoints.isEmpty { twinkles.update(points: glitterPoints, now: now) }
        twinkling = !glitterPoints.isEmpty
        // One silent hop after 12 s of no touch; it does not repeat until the child touches again.
        if (dotsActive || numbersActive), strokeTouch == nil, !hintShown, now - lastTouch > 12 {
            hintShown = true
            giveHint()
        }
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
        // A second finger means zoom (or a resting hand): the stroke of the first finger stops.
        // Only fingers on the sheet count: a hand resting on a button or the edge must not stop the drawing.
        if strokeTouch != nil || touches.count > 1 || (event?.touches(for: self)?.count ?? 1) > 1 {
            dropStroke()
            pendingTap = nil
            strokeTouch = nil
            rubberBand.path = nil
            return
        }
        guard let touch = touches.first else { return }
        strokeTouch = touch
        lastTouch = CACurrentMediaTime()
        let p = canvasPoint(touch)
        if dotsActive {
            dotTouch(p)
        } else if tool.actsOnTap || mode.fillsByTap {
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
        redrawWaiting()
        paintNeedsRefresh = true
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard let touch = strokeTouch, touches.contains(touch) else { return }
        strokeTouch = nil
        lastTouch = CACurrentMediaTime()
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
        dropStroke()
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

    /// The stroke was interrupted (a second finger, a resting hand, a system gesture). Only the short start of a pinch
    /// is taken back; a real stroke stays on the sheet, or the child's drawing would vanish under the finger.
    private func dropStroke() {
        guard lastPoint != nil else { return }
        if strokeDistance > 250 || (strokeDistance > 60 && CACurrentMediaTime() - strokeStart > 0.4) {
            endStroke()
        } else {
            cancelStroke()
        }
    }

    /// Takes back a stroke that turned into a pinch: pixels, glitter and erased stickers.
    private func cancelStroke() {
        guard lastPoint != nil else { return }
        Sound.scrubEnd()
        lastPoint = nil
        waiting = []
        pieces = []
        stopEmitter()
        surface.restoreSnapshot(dirtyRect)
        glitterPoints = glitterAtStart
        for (index, item) in removedInStroke.reversed() {
            stickers.insert(item, at: index)
            addStickerLayer(item, animated: false, at: index)
        }
        removedInStroke = []
        glitterAtStart = []
        strokeClip = nil
        strokeArea = 0
        mirrorClip = nil
        copies = []
        paintNeedsRefresh = true
    }

    // MARK: Strokes

    /// The flips and turns round the middle of the sheet for a mirror fold (the stroke itself not counted).
    private func mirrorCopies(_ fold: Int) -> [CGAffineTransform] {
        Self.mirrorCopies(fold, center: CGPoint(x: canvasSize.width / 2, y: canvasSize.height / 2))
    }

    /// The flips and turns round `center` for a mirror fold (the stroke itself not counted).
    /// Also used by the example pictures of the mirror drawing menu.
    nonisolated static func mirrorCopies(_ fold: Int, center c: CGPoint) -> [CGAffineTransform] {
        // Mirror across a line through the middle at angle `phi` (y goes down, like the canvas).
        func flip(_ phi: CGFloat) -> CGAffineTransform {
            CGAffineTransform(a: cos(2 * phi), b: sin(2 * phi), c: sin(2 * phi), d: -cos(2 * phi), tx: 0, ty: 0)
        }
        let linear: [CGAffineTransform]
        switch fold {
        case 2: linear = [flip(.pi / 2)]
        case 4: linear = [flip(.pi / 2), flip(0), CGAffineTransform(rotationAngle: .pi)]
        case 6: linear = [flip(.pi / 2), flip(.pi / 6), flip(5 * .pi / 6),
                          CGAffineTransform(rotationAngle: 2 * .pi / 3), CGAffineTransform(rotationAngle: 4 * .pi / 3)]
        default: linear = []
        }
        return linear.map {
            CGAffineTransform(translationX: -c.x, y: -c.y).concatenating($0)
                .concatenating(CGAffineTransform(translationX: c.x, y: c.y))
        }
    }

    /// The angles of the dashed mirror lines: one line for X2, two for X4, three for X6.
    nonisolated static func mirrorLineAngles(_ fold: Int) -> [CGFloat] {
        switch fold {
        case 4: return [.pi / 2, 0]
        case 6: return [.pi / 2, .pi / 6, 5 * .pi / 6]
        default: return [.pi / 2]
        }
    }

    /// The dashed lines of the mirror fold: one line for X2, two for X4, three for X6.
    private func updateMirrorLines() {
        mirrorLine.isHidden = mirrorFold < 2
        let c = CGPoint(x: canvasSize.width / 2, y: canvasSize.height / 2)
        let reach = hypot(canvasSize.width, canvasSize.height)
        let angles = Self.mirrorLineAngles(mirrorFold)
        let path = UIBezierPath()
        for a in angles {
            path.move(to: CGPoint(x: c.x - cos(a) * reach, y: c.y - sin(a) * reach))
            path.addLine(to: CGPoint(x: c.x + cos(a) * reach, y: c.y + sin(a) * reach))
        }
        mirrorLine.path = path.cgPath
    }

    /// How a stamp turns in a copy: a flip turns it the other way, a turn adds its angle.
    private static func stampTurn(_ turn: CGFloat, in t: CGAffineTransform) -> CGFloat {
        let flips = t.a * t.d - t.b * t.c < 0
        return (flips ? -turn : turn) + atan2(t.b, t.a) - (flips ? .pi : 0)
    }

    private func beginStroke(at p: CGPoint) {
        strokeClip = nil
        strokeArea = 0
        mirrorClip = nil
        mirrorArea = 0
        copies = mirrorCopies(mirrorFold)
        // The areas are not known yet (the first moment after opening): no paint outside the lines.
        if mode == .assisted, !regionsSearched { return }
        if mode == .assisted, let map = regions {
            // Paint stays inside the area the finger started in. No area (a thick black part): no paint.
            let area = map.area(at: p, closed: closed)
            guard area != 0, let clip = map.mask(for: area) else { return }
            strokeArea = area
            strokeClip = clip
            if let t = copies.first {
                // The mirrored half stays inside its own area. No area there: this stroke is not mirrored.
                copies = [t] // assisted colouring has mirror X2 only
                let other = map.area(at: p.applying(t), closed: closed)
                if other != 0, let otherClip = map.mask(for: other) {
                    mirrorArea = other
                    mirrorClip = otherClip
                } else {
                    copies = []
                }
            }
        }
        surface.beginStroke()
        removedInStroke = []
        lastPoint = p
        strokeDistance = 0
        strokeStart = CACurrentMediaTime()
        nextGlitterAt = 0
        nextStampAt = 0
        stampIndex = 0
        dirtyRect = .null
        glitterAtStart = glitterPoints
        waiting = []
        bristles = []
        bristleNormal = CGPoint(x: 0, y: 1)
        if tool == .brush {
            // 9 bristles across the brush, each a little lighter or darker than the paint.
            for k in 0..<9 {
                let offset = (CGFloat(k) / 8 - 0.5) * 0.86 + CGFloat.random(in: -0.04...0.04)
                bristles.append((offset, CGFloat.random(in: -1...1), CGFloat.random(in: 0.05...0.11), p))
            }
        }
        pieces = [StrokePiece(at: p, bristles: bristles.map { $0.end })]
        drawSegment(from: p, to: p)
        redrawWaiting()
        paintNeedsRefresh = true
        if tool == .glitter || tool == .rainbow {
            startEmitter(at: p)
            if !Sound.stroke(tool) { Sound.twinkle.play() }
        } else if tool == .stamp {
            PackSound.stamp.play(else: .sticker)
        } else {
            Sound.stroke(tool)
        }
    }

    private func continueStroke(to p: CGPoint) {
        guard let last = lastPoint, hypot(p.x - last.x, p.y - last.y) >= 0.5 else { return }
        drawSegment(from: last, to: p)
        lastPoint = p
        Sound.stroke(tool)
        if emitter.birthRate > 0 {
            CATransaction.begin()
            CATransaction.setDisableActions(true)
            emitter.emitterPosition = p
            CATransaction.commit()
        }
    }

    private func endStroke() {
        guard lastPoint != nil else { return }
        redrawWaiting()
        pieces = []
        Sound.scrubEnd()
        lastPoint = nil
        strokeClip = nil
        strokeArea = 0
        mirrorClip = nil
        copies = []
        stopEmitter()
        undoStack.append(.paint(surface.patch(for: dirtyRect), glitter: glitterAtStart, removed: removedInStroke))
        glitterAtStart = []
        removedInStroke = []
        trimUndo()
        paintNeedsRefresh = true
        onChange?()
    }

    private static func segmentBox(_ a: CGPoint, _ b: CGPoint, _ w: CGFloat) -> CGRect {
        CGRect(x: min(a.x, b.x), y: min(a.y, b.y), width: abs(b.x - a.x), height: abs(b.y - a.y))
            .insetBy(dx: -w, dy: -w)
    }

    /// One piece of the stroke, and its mirror image when mirror drawing is on.
    private func drawSegment(from a: CGPoint, to b: CGPoint) {
        let w = tool.width * widthScale
        let len = hypot(b.x - a.x, b.y - a.y)
        switch tool {
        case .pencil, .marker, .brush:
            // Pencil: smooth and a little lighter; a second pass over it is nearly full colour.
            // Marker: bright but see-through, so crossing strokes get darker, like a felt-tip pen.
            // Brush: covering paint with bristle lines in it.
            // The whole stroke is redrawn over the pixels from before the stroke, in one go.
            grow(from: a, to: b, width: w)
            waiting.append(Self.segmentBox(a, b, w))
            for t in copies { waiting.append(Self.segmentBox(a.applying(t), b.applying(t), w)) }
        case .stamp:
            stampAlong(a, b, len)
        default:
            paintSegment(a, b, len: len, width: w, clip: strokeClip, area: strokeArea, main: true)
            for (k, t) in copies.enumerated() {
                paintSegment(a.applying(t), b.applying(t), len: len, width: w,
                             clip: k == 0 ? mirrorClip : nil, area: k == 0 ? mirrorArea : 0, main: false)
            }
        }
        strokeDistance += len
    }

    /// Pencil, marker and brush: adds a segment to the stroke.
    private func grow(from a: CGPoint, to b: CGPoint, width w: CGFloat) {
        if let last = pieces.last, last.points >= 24 { pieces.append(StrokePiece(at: a, bristles: bristles.map { $0.end })) }
        guard let last = pieces.indices.last else { return }
        pieces[last].path.addLine(to: b)
        pieces[last].box = pieces[last].box.union(CGRect(origin: b, size: .zero))
        pieces[last].points += 1
        if tool == .brush { growBristles(from: a, to: b, width: w) }
    }

    /// Pencil, marker and brush: redraws the parts of the sheet that the new segments touch. Called once for all the
    /// touches of one screen frame.
    private func redrawWaiting() {
        guard !waiting.isEmpty else { return }
        let w = tool.width * widthScale
        // Merge overlapping boxes first so mirror X6 near the center redraws each region once, not 6 times.
        var merged: [CGRect] = []
        for box in waiting {
            var r = box.insetBy(dx: -2, dy: -2).integral.intersection(CGRect(origin: .zero, size: canvasSize))
            guard !r.isNull else { continue }
            var idx = 0
            while idx < merged.count {
                if merged[idx].intersects(r) {
                    r = r.union(merged.remove(at: idx))
                    idx = 0
                } else {
                    idx += 1
                }
            }
            merged.append(r)
        }
        waiting = []
        // Each box on its own (far-apart halves stay separate): restore it, then redraw copies that touch it.
        for r in merged {
            dirtyRect = dirtyRect.union(r)
            surface.restoreSnapshot(r)
            strokeWhole(clip: strokeClip, in: r, width: w, transform: nil)
            for (k, t) in copies.enumerated() {
                strokeWhole(clip: k == 0 ? mirrorClip : nil, in: r, width: w, transform: t)
            }
        }
    }

    /// Pencil, marker and brush: the pieces of the stroke in `r` as one path, so it does not darken where it joins itself.
    /// `transform` draws a mirror copy of the stroke (nil: the stroke itself).
    private func strokeWhole(clip: (rect: CGRect, image: CGImage)?, in r: CGRect,
                             width w: CGFloat, transform: CGAffineTransform?) {
        let near = pieces.filter { piece in
            let box = piece.box.insetBy(dx: -w, dy: -w)
            return (transform.map { box.applying($0) } ?? box).intersects(r)
        }
        guard !near.isEmpty else { return }
        let ctx = surface.context
        ctx.saveGState()
        if let clip { ctx.clip(to: clip.rect, mask: clip.image) }
        ctx.clip(to: r)
        if let transform { ctx.concatenate(transform) }
        ctx.setLineWidth(w)
        ctx.setLineCap(.round)
        ctx.setLineJoin(.round)
        let alpha: CGFloat = tool == .brush ? 1 : tool == .pencil ? 0.65 : 0.72
        ctx.setStrokeColor(color.withAlphaComponent(alpha).cgColor)
        for piece in near { ctx.addPath(piece.path) }
        ctx.strokePath()
        if tool == .brush {
            for (i, bristle) in bristles.enumerated() {
                ctx.setLineWidth(max(1.5, w * bristle.width))
                let shade = bristle.shade
                ctx.setStrokeColor(shade < 0 ? UIColor(white: 0, alpha: -shade * 0.22).cgColor
                                             : UIColor(white: 1, alpha: shade * 0.28).cgColor)
                for piece in near where piece.bristles.indices.contains(i) { ctx.addPath(piece.bristles[i]) }
                ctx.strokePath()
            }
        }
        ctx.restoreGState()
    }

    /// Brush: each bristle line follows the stroke at its own distance from the middle.
    /// The direction is smoothed, so the bristles do not jump on short, shaky moves.
    private func growBristles(from a: CGPoint, to b: CGPoint, width w: CGFloat) {
        let dx = b.x - a.x, dy = b.y - a.y
        let len = hypot(dx, dy)
        guard len > 0.5, let piece = pieces.last, piece.bristles.count == bristles.count else { return }
        let n = CGPoint(x: -dy / len, y: dx / len)
        // Keep the side the same as before, then blend a little towards the new direction.
        let sameSide: CGFloat = n.x * bristleNormal.x + n.y * bristleNormal.y >= 0 ? 1 : -1
        var mx = bristleNormal.x * 0.7 + n.x * sameSide * 0.3
        var my = bristleNormal.y * 0.7 + n.y * sameSide * 0.3
        let m = max(hypot(mx, my), 0.001)
        mx /= m; my /= m
        bristleNormal = CGPoint(x: mx, y: my)
        for i in bristles.indices {
            let d = bristles[i].offset * w
            bristles[i].end = CGPoint(x: b.x + mx * d, y: b.y + my * d)
            piece.bristles[i].addLine(to: bristles[i].end)
        }
    }

    /// Stamp brush: a garland. A soft ribbon follows the finger; the chosen sticker and its family
    /// (stars, hearts, flowers...) take turns along it in a big, small, medium, small rhythm, on alternate
    /// sides of the ribbon, like leaves on a vine.
    private func stampAlong(_ a: CGPoint, _ b: CGPoint, _ len: CGFloat) {
        let family = StampFamilies.family(for: stickerEmoji)
        let base = 96 * widthScale
        // The ribbon under the stickers.
        if len > 0 {
            ribbon(a, b, width: 7 * widthScale, colour: family.ribbon, clip: strokeClip)
            for (c, t) in copies.enumerated() {
                ribbon(a.applying(t), b.applying(t), width: 7 * widthScale, colour: family.ribbon, clip: c == 0 ? mirrorClip : nil)
            }
        }
        let dx = b.x - a.x, dy = b.y - a.y
        let dir = len > 0 ? CGPoint(x: dx / len, y: dy / len) : CGPoint(x: 1, y: 0)
        let side = CGPoint(x: -dir.y, y: dir.x)
        let rhythm: [CGFloat] = [1.0, 0.55, 0.8, 0.55]
        while nextStampAt <= strokeDistance + len {
            let t = len > 0 ? min(max((nextStampAt - strokeDistance) / len, 0), 1) : 0
            let k = stampIndex
            let size = base * rhythm[k % rhythm.count]
            let emoji = k % 4 == 0 ? stickerEmoji : family.items[(k / 2) % family.items.count]
            let lean: CGFloat = k % 4 == 0 ? 0 : (k % 2 == 0 ? 1 : -1) * base * 0.32
            let p = CGPoint(x: a.x + dx * t + side.x * lean, y: a.y + dy * t + side.y * lean)
            let turn = CGFloat.random(in: -0.25...0.25)
            let image = SparkleArt.emojiImage(emoji).cgImage
            stamp(image, at: p, size: size, turn: turn, clip: strokeClip)
            for (c, t) in copies.enumerated() {
                stamp(image, at: p.applying(t), size: size, turn: Self.stampTurn(turn, in: t), clip: c == 0 ? mirrorClip : nil)
            }
            stampIndex += 1
            let next = base * rhythm[stampIndex % rhythm.count]
            nextStampAt += (size + next) * 0.42
        }
    }

    private func ribbon(_ a: CGPoint, _ b: CGPoint, width: CGFloat, colour: UIColor,
                        clip: (rect: CGRect, image: CGImage)?) {
        let ctx = surface.context
        let box = Self.segmentBox(a, b, width)
        dirtyRect = dirtyRect.union(box)
        ctx.saveGState()
        // The small box first: without it, Quartz works over the whole area under the mask (lag in big areas).
        ctx.clip(to: box)
        if let clip { ctx.clip(to: clip.rect, mask: clip.image) }
        ctx.setBlendMode(.destinationOver) // under what is already painted: the ribbon never covers a sticker
        ctx.setLineWidth(width)
        ctx.setLineCap(.round)
        ctx.setStrokeColor(colour.cgColor)
        ctx.move(to: a)
        ctx.addLine(to: b)
        ctx.strokePath()
        ctx.restoreGState()
    }

    private func stamp(_ image: CGImage?, at p: CGPoint, size: CGFloat, turn: CGFloat,
                       clip: (rect: CGRect, image: CGImage)?) {
        guard let image else { return }
        let ctx = surface.context
        let box = CGRect(x: p.x - size, y: p.y - size, width: size * 2, height: size * 2)
        dirtyRect = dirtyRect.union(box)
        ctx.saveGState()
        ctx.clip(to: box)
        if let clip { ctx.clip(to: clip.rect, mask: clip.image) }
        // The paint context is upside down (canvas y goes down): turn the picture back up.
        ctx.translateBy(x: p.x, y: p.y)
        ctx.rotate(by: turn)
        ctx.scaleBy(x: 1, y: -1)
        ctx.draw(image, in: CGRect(x: -size / 2, y: -size / 2, width: size, height: size))
        ctx.restoreGState()
    }

    /// Every other tool. `main` is false for the mirrored half: no sparkle emitter, no double glitter.
    private func paintSegment(_ a: CGPoint, _ b: CGPoint, len: CGFloat, width w: CGFloat,
                              clip: (rect: CGRect, image: CGImage)?, area: Int32, main: Bool) {
        let ctx = surface.context
        let box = Self.segmentBox(a, b, w)
        dirtyRect = dirtyRect.union(box)

        ctx.saveGState()
        // The small box first: without it, Quartz works over the whole area under the mask (lag in big areas).
        ctx.clip(to: box)
        // Crayon and roller make their own mask (area and paper grain in one): two image masks on top of
        // each other made the crayon lag on sheets with big areas.
        let grainy = tool == .crayon || tool == .roller
        if let clip, !grainy { ctx.clip(to: clip.rect, mask: clip.image) }
        ctx.setLineWidth(w)
        ctx.setLineCap(.round)
        ctx.setLineJoin(.round)
        switch tool {
        case .crayon:
            if let mask = grainMask(for: box, inside: clip) {
                ctx.clip(to: mask.rect, mask: mask.image)
            } else if let clip {
                ctx.clip(to: clip.rect, mask: clip.image)
            }
            ctx.setStrokeColor(color.withAlphaComponent(0.85).cgColor)
            strokeLine(ctx, a, b)
        case .roller:
            // Covering paint in a wide, flat band, with the roller's light spongy speckle on top.
            ctx.saveGState()
            if let clip { ctx.clip(to: clip.rect, mask: clip.image) }
            ctx.setStrokeColor(color.cgColor)
            strokeLine(ctx, a, b)
            ctx.restoreGState()
            // Covering paint also covers the glitter underneath.
            eraseGlitter(near: a, b, radius: w / 2, area: area)
            if let mask = grainMask(for: box, inside: clip) {
                ctx.clip(to: mask.rect, mask: mask.image)
                ctx.setStrokeColor(UIColor(white: 1, alpha: 0.16).cgColor)
                strokeLine(ctx, a, b)
            }
        case .spray:
            ctx.restoreGState()
            sprayAlong(a, b, len: len, width: w, clip: clip)
            return
        case .rainbow:
            let hue = (strokeDistance / 520).truncatingRemainder(dividingBy: 1)
            ctx.setStrokeColor(UIColor(hue: hue, saturation: 0.85, brightness: 0.97, alpha: 1).cgColor)
            strokeLine(ctx, a, b)
        case .glitter:
            ctx.setStrokeColor(color.cgColor)
            strokeLine(ctx, a, b)
            speckles(ctx, a, b, len, w)
            if main { addGlitterPoints(a, b, len, w) }
        case .eraser:
            ctx.setBlendMode(.clear)
            strokeLine(ctx, a, b)
            eraseGlitter(near: a, b, radius: w / 2, area: area)
            eraseStickers(near: a, b, radius: w / 2)
        case .pencil, .marker, .brush, .stamp, .sticker, .pattern, .bucket:
            break
        }
        ctx.restoreGState()
    }

    /// Spray can: fine dots along the move, thicker in the middle, like paint from a can.
    private func sprayAlong(_ a: CGPoint, _ b: CGPoint, len: CGFloat, width w: CGFloat,
                            clip: (rect: CGRect, image: CGImage)?) {
        let steps = max(1, Int(len / 6))
        for k in 0..<steps {
            let t = CGFloat(k + 1) / CGFloat(steps)
            spray(at: CGPoint(x: a.x + (b.x - a.x) * t, y: a.y + (b.y - a.y) * t), width: w, dots: 26, clip: clip)
        }
    }

    private func spray(at p: CGPoint, width w: CGFloat, dots: Int, clip: (rect: CGRect, image: CGImage)?) {
        let ctx = surface.context
        let r = w / 2
        let box = CGRect(x: p.x - r - 4, y: p.y - r - 4, width: 2 * r + 8, height: 2 * r + 8)
        dirtyRect = dirtyRect.union(box)
        ctx.saveGState()
        ctx.clip(to: box) // first the small box, as in `ribbon`
        if let clip { ctx.clip(to: clip.rect, mask: clip.image) }
        ctx.setFillColor(color.withAlphaComponent(0.55).cgColor)
        for _ in 0..<dots {
            // Two random numbers multiplied: more dots near the middle, few at the edge.
            let d = r * CGFloat.random(in: 0...1) * CGFloat.random(in: 0.3...1)
            let angle = CGFloat.random(in: 0..<(2 * .pi))
            let s = CGFloat.random(in: 1.2...3.2) * max(0.7, widthScale)
            ctx.fillEllipse(in: CGRect(x: p.x + cos(angle) * d - s, y: p.y + sin(angle) * d - s,
                                       width: 2 * s, height: 2 * s))
        }
        ctx.restoreGState()
    }

    /// Spray can: a finger that stays still keeps spraying, so the paint builds up there.
    private func sprayStill() {
        guard tool == .spray, let p = lastPoint, strokeTouch != nil else { return }
        let w = tool.width * widthScale
        spray(at: p, width: w, dots: 14, clip: strokeClip)
        for (k, t) in copies.enumerated() {
            spray(at: p.applying(t), width: w, dots: 14, clip: k == 0 ? mirrorClip : nil)
        }
        paintNeedsRefresh = true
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

    /// The grain crop for a box, kept to one area: a single small mask, so a stroke never clips with
    /// two image masks at once. No area: the plain grain crop.
    private func grainMask(for box: CGRect, inside area: (rect: CGRect, image: CGImage)?) -> (rect: CGRect, image: CGImage)? {
        guard let area else { return grainMask(for: box) }
        guard let grain = grainMask(for: box.integral.intersection(area.rect)) else { return nil }
        let r = grain.rect
        let w = Int(r.width), h = Int(r.height)
        guard let small = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0,
                                    space: CGColorSpaceCreateDeviceGray(),
                                    bitmapInfo: CGImageAlphaInfo.none.rawValue) else { return nil }
        // Black (no paint) outside the area.
        small.setFillColor(gray: 0, alpha: 1)
        small.fill(CGRect(x: 0, y: 0, width: w, height: h))
        // This context is canvas space moved by r's corner. Both masks keep canvas row (maxY - 1) in
        // their first row, so they line up here as they do in the paint context.
        small.clip(to: area.rect.offsetBy(dx: -r.minX, dy: -r.minY), mask: area.image)
        small.interpolationQuality = .none
        small.draw(grain.image, in: CGRect(x: 0, y: 0, width: w, height: h))
        guard let image = small.makeImage() else { return nil }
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
            for (k, t) in copies.enumerated() {
                let m = p.applying(t)
                guard bounds(contain: m) else { continue }
                if k > 0 || mirrorArea == 0 || regions?.label(at: m) == mirrorArea { glitterPoints.append(m) }
            }
            nextGlitterAt += 22
        }
    }

    private func bounds(contain p: CGPoint) -> Bool {
        p.x >= 0 && p.y >= 0 && p.x < canvasSize.width && p.y < canvasSize.height
    }

    private func eraseGlitter(near a: CGPoint, _ b: CGPoint, radius: CGFloat, area: Int32) {
        guard !glitterPoints.isEmpty else { return }
        let dx = b.x - a.x, dy = b.y - a.y
        let len2 = dx * dx + dy * dy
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
    private var dotRadius: CGFloat = 54
    private var dotHitRadius: CGFloat = 110

    /// Dots get smaller when there are many, so they do not overlap.
    static func dotRadius(for count: Int) -> CGFloat {
        count <= 20 ? 54 : max(34, 54 * (20 / CGFloat(count)).squareRoot())
    }
    /// The lines between the dots: the purple of the drawn icons.
    private static let dotPurple = UIColor(hex: 0x9A79D3)
    private static let ink = UIColor(hex: Cartoon.inkHex)

    /// The app's own digits (Fredoka, bundled), as on the buttons.
    private static func digitFont(_ size: CGFloat) -> UIFont {
        UIFont(name: "Fredoka-Bold", size: size) ?? .systemFont(ofSize: size, weight: .heavy)
    }

    private func startDots(_ points: [CGPoint]) {
        guard points.count >= 3 else {
            finishDots(animated: false) // no usable outline: straight to colouring
            return
        }
        dotRadius = Self.dotRadius(for: points.count)
        dotHitRadius = dotRadius * 2.05
        setupDotLayers()
        placeDots(points)
    }

    private func setupDotLayers() {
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
        dotLines.lineWidth = 20
        rubberBand.strokeColor = Self.dotPurple.withAlphaComponent(0.45).cgColor
        rubberBand.lineWidth = 12
        rubberBand.lineDashPattern = [26, 20]
    }

    /// Puts numbered dots on the sheet (the old ones go). Dot 1 is already joined.
    private func placeDots(_ points: [CGPoint]) {
        for d in dotLayers { d.removeFromSuperlayer() }
        dotLayers = []
        dots = points
        let fontSize = (dotRadius * 1.1).rounded()
        let font = Self.digitFont(fontSize)
        for (i, p) in points.enumerated() {
            let d = CALayer()
            d.bounds = CGRect(x: 0, y: 0, width: dotRadius * 2, height: dotRadius * 2)
            d.position = p
            d.cornerRadius = dotRadius
            d.borderWidth = 7 * dotRadius / 54
            d.borderColor = Self.ink.cgColor
            d.backgroundColor = UIColor.white.cgColor
            let t = CATextLayer()
            t.string = "\(i + 1)"
            t.font = font
            t.fontSize = fontSize
            t.alignmentMode = .center
            t.foregroundColor = Self.ink.cgColor
            t.contentsScale = max(2, (window?.screen.scale ?? traitCollection.displayScale) * fitScale * zoom * 1.2)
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

    /// Joined dots turn green, the next one is yellow and pulses, the rest stay white.
    private func updateDotStyles() {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        for (i, d) in dotLayers.enumerated() {
            let text = d.sublayers?.first as? CATextLayer
            d.removeAnimation(forKey: "pulse")
            if i < reached {
                d.backgroundColor = UIColor(hex: 0x9BDDB2).cgColor
                text?.foregroundColor = Self.ink.cgColor
            } else if i == reached {
                d.backgroundColor = UIColor(hex: 0xFFD23F).cgColor
                text?.foregroundColor = Self.ink.cgColor
                let pulse = CABasicAnimation(keyPath: "transform.scale")
                pulse.fromValue = 1
                pulse.toValue = 1.25
                pulse.duration = 0.55
                pulse.autoreverses = true
                pulse.repeatCount = .infinity
                d.add(pulse, forKey: "pulse")
            } else {
                d.backgroundColor = UIColor.white.cgColor
                text?.foregroundColor = Self.ink.cgColor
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
        let lines = parts.isEmpty ? dotLines : partLines
        let path = lines.path.map { UIBezierPath(cgPath: $0) } ?? UIBezierPath()
        if i > 0 { addJoin(to: path, from: i - 1, to: i) }
        reached += 1
        if reached == dots.count {
            // The last dot closes the shape back to dot 1.
            addJoin(to: path, from: i, to: 0)
        }
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        lines.path = path.cgPath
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
        if reached == dots.count {
            if parts.isEmpty { countThenFinish() } else { partDone() }
        }
    }

    /// All dots joined: the picture comes.
    private func countThenFinish() {
        finishDots(animated: true) // the numbers are not spoken (Balázs, 2026-12-15)
    }

    private func hop(_ layer: CALayer, by scale: CGFloat) {
        let pop = CASpringAnimation(keyPath: "transform.scale")
        pop.fromValue = scale
        pop.toValue = 1
        pop.damping = 7
        pop.duration = pop.settlingDuration
        layer.add(pop, forKey: "hop")
    }

    /// Nothing touched for a while: the next dot (or a number to colour) hops once, without the voice.
    private func giveHint() {
        if dotsActive, reached > 0, reached < dots.count, reached < dotLayers.count {
            hop(dotLayers[reached], by: 2.0)
        } else if numbersActive, let spot = numberTargets.first(where: { $0.number == numberPick }) ?? numberTargets.first {
            hop(spot.layer, by: 1.8)
        }
    }

    /// The line from one dot to the next: straight in the dot game, along the outline in the part game.
    private func addJoin(to path: UIBezierPath, from a: Int, to b: Int) {
        guard !parts.isEmpty, partIndex < parts.count else {
            path.move(to: dots[a])
            path.addLine(to: dots[b])
            return
        }
        let part = parts[partIndex]
        let count = part.edge.count
        let start = part.dotIndex[a]
        var end = part.dotIndex[b]
        if end <= start { end += count }
        path.move(to: part.edge[start % count])
        var j = start + 4
        while j < end {
            path.addLine(to: part.edge[j % count])
            j += 4
        }
        path.addLine(to: part.edge[end % count])
    }

    // MARK: Body-part dot game

    /// One part of the picture: its outline (smoothed) and where its dots sit on it.
    private struct Part {
        let edge: [CGPoint]
        let dotIndex: [Int]
        let box: CGRect
    }
    private var parts: [Part] = []
    private var partIndex = 0
    private var partLines = CAShapeLayer()

    private func startParts(_ outlines: [[CGPoint]]) {
        parts = outlines.compactMap(Self.makePart)
        guard !parts.isEmpty else {
            finishDots(animated: false) // nothing to join: straight to colouring
            return
        }
        setupDotLayers()
        showPart(0)
    }

    /// Smooths the pixel-step outline and spreads 3 to 8 dots evenly along it, dot 1 at the top.
    private static func makePart(_ raw: [CGPoint]) -> Part? {
        let n = raw.count
        guard n >= 24 else { return nil }
        let r = 5
        var edge: [CGPoint] = []
        edge.reserveCapacity(n)
        for i in 0..<n {
            var x: CGFloat = 0, y: CGFloat = 0
            for k in -r...r {
                let p = raw[(i + k + n) % n]
                x += p.x
                y += p.y
            }
            edge.append(CGPoint(x: x / CGFloat(2 * r + 1), y: y / CGFloat(2 * r + 1)))
        }
        var length: CGFloat = 0
        for i in 0..<n { length += hypot(edge[(i + 1) % n].x - edge[i].x, edge[(i + 1) % n].y - edge[i].y) }
        let dotCount = min(8, max(3, Int(length / 320)))
        let dotIndex = (0..<dotCount).map { $0 * n / dotCount }
        var box = CGRect.null
        for p in edge { box = box.union(CGRect(origin: p, size: .zero)) }
        return Part(edge: edge, dotIndex: dotIndex, box: box)
    }

    /// Zooms to one part and puts its dots out. Earlier parts keep their purple lines.
    private func showPart(_ i: Int) {
        guard bounds.width > 0, bounds.height > 0 else {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) { [weak self] in self?.showPart(i) }
            return
        }
        partIndex = i
        let part = parts[i]
        zoomTo(part.box)
        // Dots, lines and the dashed line keep the same size on screen at every zoom.
        dotRadius = 54 / zoom
        dotHitRadius = dotRadius * 2.05
        let lines = CAShapeLayer()
        lines.frame = dotsLayer.bounds
        lines.fillColor = Self.dotPurple.withAlphaComponent(0).cgColor
        lines.strokeColor = Self.dotPurple.cgColor
        lines.lineWidth = 20 / zoom
        lines.lineCap = .round
        lines.lineJoin = .round
        dotsLayer.insertSublayer(lines, below: rubberBand)
        partLines = lines
        rubberBand.lineWidth = 12 / zoom
        rubberBand.lineDashPattern = [NSNumber(value: Double(26 / zoom)), NSNumber(value: Double(20 / zoom))]
        placeDots(part.dotIndex.map { part.edge[$0] })
        updatePartsValue()
    }

    /// The part is closed: it fills softly, sparkles, then the next part comes (or the whole picture).
    private func partDone() {
        let part = parts[partIndex]
        let closed = UIBezierPath()
        closed.move(to: part.edge[0])
        for j in stride(from: 4, to: part.edge.count, by: 4) { closed.addLine(to: part.edge[j]) }
        closed.close()
        let fill = CABasicAnimation(keyPath: "fillColor")
        fill.fromValue = Self.dotPurple.withAlphaComponent(0).cgColor
        fill.toValue = Self.dotPurple.withAlphaComponent(0.18).cgColor
        fill.duration = 0.4
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        partLines.path = closed.cgPath
        partLines.fillColor = Self.dotPurple.withAlphaComponent(0.18).cgColor
        CATransaction.commit()
        partLines.add(fill, forKey: "fill")
        burst(at: CGPoint(x: part.box.midX, y: part.box.midY), rainbow: true)
        Sound.twinkle.play()
        for d in dotLayers { d.removeAnimation(forKey: "pulse") }
        accessibilityValue = ""
        let next = partIndex + 1
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) { [weak self] in
            guard let self, self.dotsActive else { return }
            if next < self.parts.count {
                self.showPart(next)
            } else {
                self.finishDots(animated: true)
            }
        }
    }

    /// Fills the view with one part, with room around it. Never smaller than the whole sheet, at most 3x.
    private func zoomTo(_ box: CGRect, animated: Bool = true) {
        let fit = fitScale
        let target = min(bounds.width * 0.6 / max(box.width * fit, 1), bounds.height * 0.6 / max(box.height * fit, 1))
        zoom = min(max(target, 1), 3)
        let s = fit * zoom
        pan = CGPoint(x: (canvasSize.width / 2 - box.midX) * s, y: (canvasSize.height / 2 - box.midY) * s)
        applyTransform(animated: animated, duration: 0.8)
    }

    /// For UI tests: this part's dots as fractions of the visible sheet, "x,y;x,y;...".
    private func updatePartsValue() {
        let frame = container.frame.intersection(bounds)
        guard frame.width > 0, frame.height > 0 else { return }
        accessibilityValue = dots.map { p -> String in
            let v = container.convert(p, to: layer)
            return String(format: "%.4f,%.4f", (v.x - frame.minX) / frame.width, (v.y - frame.minY) / frame.height)
        }.joined(separator: ";")
    }

    /// All dots joined: the picture fades in with sparkles, and the tools come out for colouring.
    private func finishDots(animated: Bool) {
        dotsActive = false
        if !parts.isEmpty {
            // The part game ends zoomed out on the whole picture.
            zoom = 1
            pan = .zero
            applyTransform(animated: animated, duration: 1.0)
        }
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
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { [weak self] in
                if self?.window != nil { Sound.fanfare.play() }
            }
            onChange?() // the finished picture goes to the gallery
        }
        onDotsFinished?()
    }

    // MARK: Colour by number

    /// One numbered area still to colour.
    private struct NumberTarget {
        let label: Int32
        let number: Int
        let layer: CALayer
    }
    /// The numbers of one game: the colour of each number, the badges, and the tiny areas that fill by themselves.
    private struct NumberPlan {
        var colors: [UIColor]
        var badges: [(spot: RegionMap.NumberSpot, number: Int)]
        var autoFill: [(label: Int32, color: UIColor)]
        /// True when the numbers come from a sheet's colour map (smaller badges, real colours).
        var mapped: Bool
    }
    private var numberTargets: [NumberTarget] = []
    /// Hidden picture: the coloured drawing that shows when every number is done; nil on ordinary sheets.
    /// Until then nothing may give the picture away: no veil, and no colour or fading on the digits.
    private let reveal: URL?
    /// So few areas left of the picked number: then the other digits of a hidden picture fade, to help her find them.
    private static let lastAreas = 5
    private var autoFillAreas: [(label: Int32, color: UIColor)] = []
    private let numbersLayer = CALayer()
    /// Grey veil over everything except the open areas of the picked number (Balázs, 2026-12-14).
    private let veilLayer = CALayer()
    private var veilGeneration = 0
    /// Every numbered area of the game; the ones no longer in `numberTargets` are done.
    private var numberedLabels = Set<Int32>()

    /// Brightens the areas of the picked number and greys out the rest; other numbers' digits fade.
    private func updateNumberFocus() {
        guard numbersActive, let map = regions, !numberTargets.isEmpty else { return }
        let open = Set(numberTargets.filter { $0.number == numberPick }.map(\.label))
        // Done areas show their colour: only open areas of other numbers, the paper and tiny parts are veiled.
        let done = numberedLabels.subtracting(numberTargets.map(\.label))
        let clear = open.union(done)
        guard reveal == nil else {
            accessibilityLabel = "hidden pick=\(numberPick) open=\(open.count) done=\(done.count)"
            let help = open.count <= Self.lastAreas
            CATransaction.begin()
            CATransaction.setAnimationDuration(0.25)
            for t in numberTargets { t.layer.opacity = !help || t.number == numberPick ? 1 : 0.3 }
            CATransaction.commit()
            return
        }
        veilGeneration += 1
        let generation = veilGeneration
        // Off the main thread: the finger must never wait for the veil.
        veilQueue.async { [weak self] in
            let image = map.veilImage(open: clear)
            DispatchQueue.main.async {
                guard let self, self.veilGeneration == generation, self.numbersActive else { return }
                CATransaction.begin()
                CATransaction.setAnimationDuration(0.2)
                self.veilLayer.contents = image
                self.accessibilityLabel = "veil pick=\(self.numberPick) open=\(open.count) done=\(done.count)"
                CATransaction.commit()
            }
        }
        CATransaction.begin()
        CATransaction.setAnimationDuration(0.25)
        for t in numberTargets { t.layer.opacity = t.number == numberPick ? 1 : 0.3 }
        CATransaction.commit()
    }
    /// True while numbered areas are left. The child picks numbers, not colours, until then.
    private(set) var numbersActive = false
    var onNumbersFinished: (() -> Void)?
    /// The colour of number n is index n - 1.
    private(set) var numberColors: [UIColor] = NumberPalette.uiColors
    /// Fires when the badges are placed and when a number has no area left.
    var onNumbersChanged: (() -> Void)?
    /// The numbers that still have an area to colour, in order.
    var numbersLeft: [Int] { Array(Set(numberTargets.map(\.number))).sorted() }

    /// Works out the numbers. With a colour map: one number per real colour (at most 8), a badge in every
    /// area the map names. Without one, or when it gives fewer than 2 badges: the old round-robin.
    /// `easy`: only big areas get a number, in at most 4 colours; every other area fills by itself at the end.
    /// `hidden`: a hidden picture, where every area has a colour, also along the border.
    private static func numberPlan(map: RegionMap?, colourMap: [MapColour]?, easy: Bool,
                                   hidden: Bool = false) -> NumberPlan {
        func plain(without white: Set<Int32> = []) -> NumberPlan {
            // Every area a finger can tap gets a number, thin ones too (ear rings, slivers between shapes).
            let spots = (map?.numberSpots(minRoom: 5, limit: 40, minPixels: 0) ?? []).filter { !white.contains($0.label) }
            let kinds = spots.count <= 6 ? 3 : spots.count <= 12 ? 4 : 5
            let badges = spots.enumerated().map { (spot: $0.element, number: $0.offset % kinds + 1) }
            return NumberPlan(colors: NumberPalette.uiColors, badges: badges, autoFill: [], mapped: false)
        }
        guard let map, let wholeMap = colourMap, !wholeMap.isEmpty else { return plain() }
        let background = hidden ? nil : map.backgroundLabel()
        // The eyes get no number: the white stays white paper, an iris fills by itself.
        let colourMap = wholeMap.filter { $0.eye != true }
        let eyes = Set(wholeMap.filter { $0.eye == true }.compactMap { entry in
            RegionMap.mapPixel(for: entry, width: map.width, height: map.height).map { map.label(at: CGPoint(x: $0.x, y: $0.y)) }
        })
        // The colour of each area: the first entry that lands in it wins.
        var hexOfLabel: [Int32: UInt32] = [:]
        for entry in colourMap {
            guard let hex = UInt32(entry.hex, radix: 16),
                  let (px, py) = RegionMap.mapPixel(for: entry, width: map.width, height: map.height) else { continue }
            let label = map.label(at: CGPoint(x: px, y: py))
            guard label != 0, label != background, !eyes.contains(label), hexOfLabel[label] == nil else { continue }
            hexOfLabel[label] = hex
        }
        // A big area the map does not name (a dress the old map took for paper, now closed by the sheet's
        // barrier) gets the colour of the nearest named point: neighbouring parts mostly share a colour.
        let named: [(p: CGPoint, hex: UInt32)] = colourMap.compactMap { entry in
            guard let hex = UInt32(entry.hex, radix: 16),
                  let (px, py) = RegionMap.mapPixel(for: entry, width: map.width, height: map.height) else { return nil }
            let p = CGPoint(x: px, y: py)
            let label = map.label(at: p)
            return label != 0 && label != background && !eyes.contains(label) ? (p, hex) : nil
        }
        if !named.isEmpty {
            let bigPixels = Int32(map.width * map.height / 100)
            var unnamed = Set<Int32>()
            for l in 1..<map.pixelCount.count where Int32(l) != background && hexOfLabel[Int32(l)] == nil
                && map.pixelCount[l] >= bigPixels && !eyes.contains(Int32(l)) { unnamed.insert(Int32(l)) }
            if !unnamed.isEmpty {
                for spot in map.numberSpots(minRoom: 12, limit: 20, labels: unnamed, minPixels: 0) {
                    let nearest = named.min {
                        hypot($0.p.x - spot.point.x, $0.p.y - spot.point.y) < hypot($1.p.x - spot.point.x, $1.p.y - spot.point.y)
                    }
                    if let nearest { hexOfLabel[spot.label] = nearest.hex }
                }
            }
        }
        // White is not a colour to fill in: a white area stays paper, without a number (Balázs, 2026-12-23).
        let white = Set(hexOfLabel.filter { NumberPalette.isWhite($0.value) }.keys)
        hexOfLabel = hexOfLabel.filter { !white.contains($0.key) }
        var big = Set(hexOfLabel.keys)
        if easy {
            big = Set(map.numberSpots(minRoom: EasyNumbers.minRoom * CGFloat(map.width), limit: 500,
                                      labels: big, minPixels: 0).map(\.label))
            // The sheet changed and has too few big areas now: the full game.
            guard big.count >= 2 else { return numberPlan(map: map, colourMap: wholeMap, easy: false) }
        }
        // Distinct colours, biggest total area first; the first 8 (easy: 4) get a number.
        var pixelsOfHex: [UInt32: Int] = [:]
        for (label, hex) in hexOfLabel where big.contains(label) {
            let i = Int(label)
            if i < map.pixelCount.count { pixelsOfHex[hex, default: 0] += Int(map.pixelCount[i]) }
        }
        let hexes = pixelsOfHex.keys.sorted {
            let lhs = pixelsOfHex[$0, default: 0], rhs = pixelsOfHex[$1, default: 0]
            return lhs != rhs ? lhs > rhs : $0 < $1
        }
        let numbered = Array(hexes.prefix(easy ? EasyNumbers.maxColours : 8))
        let colors = numbered.map { UIColor(hex: $0) }
        var numberOfHex: [UInt32: Int] = [:]
        for (i, hex) in numbered.enumerated() { numberOfHex[hex] = i + 1 }
        var autoFill: [(label: Int32, color: UIColor)] = []
        var filledEyes = Set<Int32>()
        for entry in wholeMap where entry.eye == true {
            guard let hex = UInt32(entry.hex, radix: 16),
                  let (px, py) = RegionMap.mapPixel(for: entry, width: map.width, height: map.height) else { continue }
            let label = map.label(at: CGPoint(x: px, y: py))
            guard label != 0, label != background, filledEyes.insert(label).inserted, hex != 0xFFFFFF else { continue }
            autoFill.append((label, UIColor(hex: hex)))
        }
        var numberOfLabel: [Int32: Int] = [:]
        for (label, hex) in hexOfLabel.sorted(by: { $0.key < $1.key }) {
            if big.contains(label), let n = numberOfHex[hex] {
                numberOfLabel[label] = n
            } else {
                autoFill.append((label, UIColor(hex: hex))) // a 9th (easy: 5th) or later colour, or a small area of the easy game
            }
        }
        let spots = map.numberSpots(minRoom: 12, limit: 500, labels: Set(numberOfLabel.keys), minPixels: 0,
                                    withPaper: hidden)
        var badges: [(spot: RegionMap.NumberSpot, number: Int)] = []
        var spotted = Set<Int32>()
        for spot in spots {
            guard let n = numberOfLabel[spot.label] else { continue }
            badges.append((spot, n))
            spotted.insert(spot.label)
        }
        for (label, n) in numberOfLabel.sorted(by: { $0.key < $1.key }) where !spotted.contains(label) {
            autoFill.append((label, colors[n - 1])) // too small for a badge
        }
        guard badges.count >= 2 else { return plain(without: white) }
        // A colour whose areas all fill by themselves has no badge: close the gap, so the column reads 1, 2, 3...
        let used = Array(Set(badges.map(\.number))).sorted()
        var renumber: [Int: Int] = [:]
        for (i, n) in used.enumerated() { renumber[n] = i + 1 }
        badges = badges.map { (spot: $0.spot, number: renumber[$0.number] ?? $0.number) }
        return NumberPlan(colors: used.map { colors[$0 - 1] }, badges: badges, autoFill: autoFill, mapped: true)
    }

    /// Puts a digit in each numbered area.
    /// A picture she left half way goes on: the areas that already have their colour get no digit.
    private func startNumbers(_ plan: NumberPlan) {
        let open = plan.badges.filter { !surface.isPainted(at: $0.spot.point) }
        if plan.badges.count >= 2, open.isEmpty {
            // Nothing is left to colour (an older picture that only missed its white areas): it finishes by itself.
            autoFillAreas = plan.autoFill
            onNumbersChanged?()
            onChange?() // saves the "finished" mark
            fillTinyAreas()
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { [weak self] in
                self?.finishNumbers(animated: true)
            }
            return
        }
        guard plan.badges.count >= 2, !open.isEmpty else {
            numbersActive = false
            numbersLayer.removeFromSuperlayer()
            veilLayer.removeFromSuperlayer()
            onNumbersChanged?()
            return
        }
        numberColors = plan.colors
        autoFillAreas = plan.autoFill
        numberedLabels = Set(plan.badges.map(\.spot.label))
        numbersLayer.frame = CGRect(origin: .zero, size: canvasSize)
        veilLayer.frame = CGRect(origin: .zero, size: canvasSize)
        veilLayer.contentsGravity = .resize
        container.insertSublayer(veilLayer, above: paintLayer)
        container.insertSublayer(numbersLayer, below: emitter)
        for (spot, number) in open {
            let size = plan.mapped || spot.room < 36
                ? min(max(spot.room * 1.7, 24), 120) : min(max(spot.room * 1.3, 64), 150)
            let badge = CALayer()
            badge.bounds = CGRect(x: 0, y: 0, width: size, height: size)
            badge.position = spot.point
            badge.cornerRadius = size / 2
            badge.backgroundColor = UIColor.white.withAlphaComponent(0.9).cgColor
            badge.borderWidth = plan.mapped || size < 64 ? max(2, size * 0.06) : max(4, size * 0.06)
            badge.borderColor = reveal == nil ? plan.colors[number - 1].cgColor : Self.ink.cgColor
            let t = CATextLayer()
            let fontSize = (size * 0.68).rounded()
            t.string = "\(number)"
            t.font = Self.digitFont(fontSize)
            t.fontSize = fontSize
            t.alignmentMode = .center
            t.foregroundColor = Self.ink.cgColor
            t.contentsScale = min(3, max(2, window?.screen.scale ?? traitCollection.displayScale))
            t.frame = CGRect(x: 0, y: size / 2 - fontSize * 0.64, width: size, height: fontSize * 1.28)
            badge.addSublayer(t)
            numbersLayer.addSublayer(badge)
            numberTargets.append(NumberTarget(label: spot.label, number: number, layer: badge))
        }
        // For UI tests: "number@x,y;..." as fractions of the sheet.
        accessibilityValue = numberTargets.map {
            String(format: "%d@%.4f,%.4f", $0.number,
                   $0.layer.position.x / canvasSize.width, $0.layer.position.y / canvasSize.height)
        }.joined(separator: ";")
        updateNumberFocus()
        onNumbersChanged?()
    }

    /// A tap on a numbered area with the wrong number: the digit wiggles and the voice says it.
    /// While numbers are left, only open numbered areas take paint: a done area or an area without a number
    /// (the paper, open hair lines) stays as it is (Balázs, 2026-12-14).
    /// Returns false when the fill may go on.
    private func numberCheck(area: Int32) -> Bool {
        guard numbersActive, tool != .eraser else { return false }
        guard let target = numberTargets.first(where: { $0.label == area }) else { return true }
        guard target.number != numberPick else { return false }
        let wiggle = CAKeyframeAnimation(keyPath: "transform.rotation.z")
        wiggle.values = [0, 0.25, -0.25, 0.18, -0.18, 0]
        wiggle.duration = 0.45
        target.layer.add(wiggle, forKey: "wiggle")
        Speech.cueNumber(target.number)
        return true
    }

    /// The right number filled its area: the digit pops away. The last one ends the game.
    private func numberFilled(area: Int32) {
        guard numbersActive, let i = numberTargets.firstIndex(where: { $0.label == area }) else { return }
        let target = numberTargets.remove(at: i)
        let l = target.layer
        CATransaction.begin()
        CATransaction.setCompletionBlock { l.removeFromSuperlayer() }
        CATransaction.setAnimationDuration(0.35)
        l.opacity = 0
        l.transform = CATransform3DMakeScale(1.6, 1.6, 1)
        CATransaction.commit()
        if !numberTargets.contains(where: { $0.number == target.number }) {
            onNumbersChanged?()
        } else {
            updateNumberFocus()
        }
        if numberTargets.isEmpty {
            // At once: she may leave, or the app may close, before the party.
            fillTinyAreas()
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { [weak self] in
                self?.finishNumbers(animated: true)
            }
        }
    }

    /// The last numbered area is done: the tiny areas fill by themselves with their real colour,
    /// as one undo step.
    private func fillTinyAreas() {
        if showHiddenPicture() { return }
        guard let map = regions, !autoFillAreas.isEmpty else { return }
        let areas = autoFillAreas
        autoFillAreas = []
        var union = CGRect.null
        var parts: [(rect: CGRect, image: CGImage, color: UIColor)] = []
        for a in areas {
            guard let clip = map.mask(for: a.label) else { continue }
            parts.append((clip.rect, clip.image, a.color))
            union = union.union(clip.rect)
        }
        guard !union.isNull else { return }
        surface.beginStroke()
        let glitterBefore = glitterPoints
        let ctx = surface.context
        for part in parts {
            ctx.saveGState()
            ctx.clip(to: part.rect, mask: part.image)
            ctx.setFillColor(part.color.cgColor)
            ctx.fill(part.rect)
            ctx.restoreGState()
        }
        undoStack.append(.paint(surface.patch(for: union), glitter: glitterBefore, removed: []))
        trimUndo()
        refreshPaint()
        onChange?()
    }

    /// Hidden picture: the coloured drawing, with its eyes and details, takes the place of the paint, as one undo step.
    /// The mosaic lines stay on top. False on an ordinary sheet.
    private func showHiddenPicture() -> Bool {
        guard let reveal, let picture = UIImage(contentsOfFile: reveal.path)?.cgImage else { return false }
        surface.beginStroke()
        surface.load(picture)
        undoStack.append(.paint(surface.patch(for: surface.bounds), glitter: glitterPoints, removed: []))
        trimUndo()
        refreshPaint()
        onChange?()
        return true
    }

    private func finishNumbers(animated: Bool) {
        guard numbersActive else { return }
        numbersActive = false
        accessibilityValue = nil
        let layer = numbersLayer, veil = veilLayer
        veil.removeFromSuperlayer() // the finished picture shows in full colour
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { layer.removeFromSuperlayer() }
        if animated {
            for (k, s) in [CGPoint(x: 0.5, y: 0.5), CGPoint(x: 0.25, y: 0.3), CGPoint(x: 0.75, y: 0.7)].enumerated() {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.25 * Double(k)) { [weak self] in
                    guard let self else { return }
                    self.burst(at: CGPoint(x: s.x * self.canvasSize.width, y: s.y * self.canvasSize.height), rainbow: true)
                }
            }
            Sound.fanfare.play()
        }
        onNumbersFinished?()
    }

    // MARK: Tap fill

    private func fill(at p: CGPoint) {
        guard let map = regions else { return }
        let area = map.area(at: p, closed: closed)
        guard area != 0, let clip = map.mask(for: area) else { return }
        if numberCheck(area: area) { return }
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
            let colors = (0...6).map {
                UIColor(hue: CGFloat($0) * (0.85 / 6.0), saturation: 0.85, brightness: 0.97, alpha: 1).cgColor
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
            let areaIndex = Int(area)
            let pixels = map.pixelCount.indices.contains(areaIndex) ? Int(map.pixelCount[areaIndex]) : 0
            for _ in 0..<min(pixels / 60, 8000) {
                let x = CGFloat.random(in: r.minX..<r.maxX), y = CGFloat.random(in: r.minY..<r.maxY)
                let s = CGFloat.random(in: 1.5...3.5)
                let light = CGFloat.random(in: 0...1) < 0.65
                ctx.setFillColor(light ? UIColor(white: 1, alpha: 0.85).cgColor : UIColor(white: 0, alpha: 0.22).cgColor)
                ctx.fillEllipse(in: CGRect(x: x - s, y: y - s, width: 2 * s, height: 2 * s))
            }
            let room = max(0, 4000 - glitterPoints.count)
            glitterPoints += map.randomPoints(in: area, count: min(pixels / 700, room, 600))
        case .pattern:
            // A pale wash of the colour, then the pattern in full colour on top.
            ctx.setFillColor(UIColor.white.cgColor)
            ctx.fill(r)
            ctx.setFillColor(color.withAlphaComponent(0.22).cgColor)
            ctx.fill(r)
            drawPattern(ctx, in: r)
        default:
            ctx.setFillColor(color.cgColor)
            ctx.fill(r)
        }
        ctx.restoreGState()
        undoStack.append(.paint(surface.patch(for: r), glitter: glitterBefore, removed: []))
        trimUndo()
        refreshPaint()
        if tool != .eraser { burst(at: p) }
        if tool == .eraser { Sound.erase.play() } else { (tool == .pattern ? PackSound.pattern : .bucket).play(else: .fill) }
        numberFilled(area: area)
        onChange?()
    }

    /// The pattern tool's patterns, fixed to the canvas, so neighbouring areas line up.
    private func drawPattern(_ ctx: CGContext, in r: CGRect) {
        ctx.setFillColor(color.cgColor)
        ctx.setStrokeColor(color.cgColor)
        ctx.setLineCap(.round)
        ctx.setLineJoin(.round)
        let gap: CGFloat = 56
        let x0 = floor(r.minX / gap) * gap - gap, y0 = floor(r.minY / gap) * gap - gap
        switch patternIndex % 4 {
        case 0: // diagonal stripes
            ctx.setLineWidth(20)
            var x = x0 - r.height
            while x < r.maxX + gap {
                ctx.move(to: CGPoint(x: x, y: r.maxY + gap))
                ctx.addLine(to: CGPoint(x: x + r.height + 2 * gap, y: r.minY - gap))
                x += gap
            }
            ctx.strokePath()
        case 1: // dots
            var y = y0, row = 0
            while y < r.maxY + gap {
                var x = x0 + (row % 2 == 0 ? 0 : gap / 2)
                while x < r.maxX + gap {
                    ctx.fillEllipse(in: CGRect(x: x - 13, y: y - 13, width: 26, height: 26))
                    x += gap
                }
                y += gap
                row += 1
            }
        case 2: // checks
            var y = y0
            while y < r.maxY + gap {
                var x = x0
                while x < r.maxX + gap {
                    if Int((x / gap).rounded() + (y / gap).rounded()) % 2 == 0 {
                        ctx.fill(CGRect(x: x, y: y, width: gap, height: gap))
                    }
                    x += gap
                }
                y += gap
            }
        default: // zigzag rows
            ctx.setLineWidth(14)
            var y = y0
            while y < r.maxY + gap {
                var x = x0
                ctx.move(to: CGPoint(x: x, y: y))
                var up = true
                while x < r.maxX + gap {
                    x += gap / 2
                    ctx.addLine(to: CGPoint(x: x, y: y + (up ? -gap / 4 : gap / 4)))
                    up.toggle()
                }
                y += gap
            }
            ctx.strokePath()
        }
    }

    // MARK: Stickers

    private func placeSticker(at p: CGPoint) {
        if let map = regions, !closed.isEmpty, map.area(at: p, closed: closed) == 0 { return }
        let item = StickerItem(emoji: stickerEmoji, x: Double(p.x), y: Double(p.y), size: 220)
        stickers.append(item)
        PackSound.sticker.play(else: .sticker)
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
        guard let subs = stickerLayer.sublayers, subs.indices.contains(index) else { return item }
        let l = subs[index]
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
        burstGeneration += 1
        let gen = burstGeneration
        startEmitter(at: p, rainbow: rainbow)
        emitter.birthRate = 3
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.18) { [weak self] in
            guard let self, self.burstGeneration == gen, self.lastPoint == nil else { return }
            self.stopEmitter()
        }
    }

    // MARK: Undo and export

    func undo() {
        // A finger still drawing: its stroke is not on the undo stack yet, and undoing under it would mix up the pixels.
        guard lastPoint == nil, let action = undoStack.popLast() else { return }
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

    /// Keeps undo memory under about 100 MB on the 2 GB iPad (or lower on memory warnings).
    private func trimUndo(limitBytes: Int = 100_000_000) {
        var total = 0
        var keepFrom = 0
        for (i, action) in undoStack.enumerated().reversed() {
            switch action {
            case .paint(let patch, _, _), .clear(let patch, _, _): total += patch?.bytes.count ?? 0
            case .sticker: break
            }
            if total > limitBytes || undoStack.count - i > 50 {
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
