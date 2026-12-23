import SwiftUI
import UIKit

/// The part of "Rajzvasút" that moves and that fingers touch: the drawn tracks, the trains and the things beside them.
/// UIKit layers, because a track is drawn once and then only the trains move, which an old iPad does without a stutter.
struct RailwayBoard: UIViewRepresentable {
    let model: RailwayModel
    // Read here, so a change of any of them updates the board.
    let lines: [RailLine]
    let things: [RailThing]

    func makeUIView(context: Context) -> RailwayBoardView { RailwayBoardView(model: model) }
    func updateUIView(_ view: RailwayBoardView, context: Context) { view.update() }
    static func dismantleUIView(_ view: RailwayBoardView, coordinator: ()) { view.stop() }
}

/// Where everything is on the screen. All sizes are for a short side of 768 points; `scale` fits them to the iPad.
struct RailwayLayout {
    let scale: CGFloat
    let size: CGSize

    init(_ screen: CGSize) {
        scale = max(0.1, min(screen.width, screen.height) / 768)
        size = CGSize(width: screen.width / scale, height: screen.height / scale)
    }

    private var lying: Bool { size.width > size.height }
    /// The tracks stay in here.
    var area: CGRect { CGRect(x: 122, y: 46, width: size.width - 246, height: size.height - 220) }
    /// A thing may stand here.
    var garden: CGRect { CGRect(x: 150, y: 56, width: size.width - 284, height: size.height - 249) }
    var paints: CGRect { CGRect(x: 12, y: 24, width: 84, height: 614) }
    var tray: CGRect { CGRect(x: 18, y: size.height - 124, width: size.width - (lying ? 108 : 36), height: 110) }
    /// The Back, undo and bin buttons.
    var buttons: CGRect { CGRect(x: size.width - 112, y: 0, width: 112, height: 300) }

    func paint(_ i: Int) -> CGPoint { CGPoint(x: paints.midX, y: 66 + 74 * CGFloat(i)) }

    func slot(_ i: Int) -> CGPoint {
        let cell = (tray.width - 16) / CGFloat(RailwayModel.kinds.count)
        return CGPoint(x: tray.minX + 8 + cell * (CGFloat(i) + 0.5), y: tray.midY)
    }
}

final class RailwayBoardView: UIView {
    private let model: RailwayModel
    private var layout = RailwayLayout(CGSize(width: 1024, height: 768))

    /// Holds everything, in the sizes of `RailwayLayout`.
    private let stage = UIView()
    /// One picture of the land and the finished tracks: only the trains cost work in every frame.
    private let ground = CALayer()
    private let land = CALayer()
    private let trackLayer = CALayer()
    private let strokeEdge = CAShapeLayer()
    private let strokeFill = CAShapeLayer()
    private let hint = CAShapeLayer()
    private let trainLayer = CALayer()
    private let garden = UIView()
    private let puffs = CALayer()
    private let hand = UIImageView()
    /// The bunny that walks out of the tray by itself.
    private var guide: UIImageView?

    /// A track on the screen.
    @MainActor private struct Track {
        let way: RailWay
        let layer: CALayer
        let train: TrainLayers
        var stops: [RailTrain.Stop] = []
        /// The track is still being laid: the train comes after this.
        var readyAt: CFTimeInterval
        /// It is a part of the ground picture now.
        var painted = false
        var nextSmoke = 0.0

        func remove() {
            layer.removeFromSuperlayer()
            train.layer.removeFromSuperlayer()
        }
    }
    private var tracks: [UUID: Track] = [:]
    /// The place of every train, also of the ones that an undo may bring back.
    private var trains: [UUID: RailTrain] = [:]
    private var thingViews: [UUID: RailThingView] = [:]
    /// The things as they stand on this screen. On a turned iPad they keep their distance from the track.
    private var shown: [RailThing] = []
    private struct Turned: Equatable {
        let lines: [RailLine]
        let things: [RailThing]
        let from: CGSize
        let to: CGSize
    }
    /// What `shown` was worked out for.
    private var turned: Turned?

    private struct Stroke {
        var points: [CGPoint]
        let paint: Int
        /// The track that this line goes on from.
        let from: UUID?
    }
    private struct Pull {
        let kind: String
        /// Nil: a new thing out of the tray.
        let thing: UUID?
    }
    private var finger: UITouch?
    private var stroke: Stroke?
    private var pull: Pull?
    private var touched = false

    private var link: CADisplayLink?
    private var lastTick: CFTimeInterval = 0
    private let calm = UIAccessibility.isReduceMotionEnabled

    init(model: RailwayModel) {
        self.model = model
        super.init(frame: .zero)
        isMultipleTouchEnabled = true
        backgroundColor = UIColor(hex: Self.grass)
        clipsToBounds = true
        hand.isHidden = true
        hand.contentMode = .scaleAspectFit
        addSubview(stage)
        ground.isOpaque = true
        for layer in [ground, trackLayer, strokeEdge, strokeFill, hint, trainLayer] { stage.layer.addSublayer(layer) }
        stage.addSubview(garden)
        stage.layer.addSublayer(puffs)
        stage.addSubview(hand)
        for (layer, width) in [(strokeEdge, CGFloat(25)), (strokeFill, 18), (hint, 11)] {
            layer.fillColor = nil
            layer.lineCap = .round
            layer.lineJoin = .round
            layer.lineWidth = width
        }
        strokeEdge.strokeColor = Self.ink
        hint.strokeColor = UIColor.white.cgColor
        hint.lineDashPattern = [2, 26]
        if !calm {
            let run = CABasicAnimation(keyPath: "lineDashPhase")
            run.fromValue = 0
            run.toValue = -28
            run.duration = 0.7
            run.repeatCount = .infinity
            run.isRemovedOnCompletion = false
            hint.add(run, forKey: "run")
        }
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    private static let grass: UInt32 = 0xBFE4B2
    static let ink = UIColor(hex: Cartoon.inkHex).cgColor

    // MARK: Layout

    override func layoutSubviews() {
        super.layoutSubviews()
        guard bounds.width > 0, bounds.height > 0 else { return }
        let new = RailwayLayout(bounds.size)
        guard new.size != layout.size || new.scale != layout.scale || stage.bounds.isEmpty else { return }
        layout = new
        dropFinger()
        guide?.removeFromSuperview()
        guide = nil
        quietly {
            stage.bounds = CGRect(origin: .zero, size: new.size)
            stage.center = CGPoint(x: bounds.midX, y: bounds.midY)
            stage.transform = CGAffineTransform(scaleX: new.scale, y: new.scale)
            garden.frame = stage.bounds
            ground.frame = stage.bounds
            drawLand()
            for layer in [strokeEdge, strokeFill, hint] { layer.contentsScale = sharp }
            hint.path = hintPath()
            for track in tracks.values { track.remove() }
            tracks = [:]
            ground.contents = nil
        }
        update()
    }

    /// Pixels for one point of the stage.
    private var sharp: CGFloat { max(2, traitCollection.displayScale) * layout.scale }

    private func quietly(_ change: () -> Void) {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        change()
        CATransaction.commit()
    }

    private func shape(_ path: CGPath, fill: UInt32?, line: CGFloat = 0) -> CAShapeLayer {
        let layer = CAShapeLayer()
        layer.contentsScale = sharp
        layer.path = path
        layer.fillColor = fill.map { UIColor(hex: $0).cgColor }
        layer.strokeColor = line > 0 ? Self.ink : nil
        layer.lineWidth = line
        layer.lineCap = .round
        layer.lineJoin = .round
        return layer
    }

    private func drawLand() {
        land.sublayers?.forEach { $0.removeFromSuperlayer() }
        let w = layout.size.width, h = layout.size.height
        let light: [(CGFloat, CGFloat, CGFloat, CGFloat)] = [(0.24, 0.2, 230, 95), (0.62, 0.68, 250, 90), (0.81, 0.25, 150, 80)]
        for (x, y, rx, ry) in light {
            let box = CGRect(x: w * x - rx, y: h * y - ry, width: 2 * rx, height: 2 * ry)
            land.addSublayer(shape(CGPath(ellipseIn: box, transform: nil), fill: 0xCDEBC1))
        }
        // The pond, with two waves.
        let at = CGPoint(x: w * 0.76 - 780, y: h * 0.47 - 360)
        func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: at.x + x, y: at.y + y) }
        let pond = UIBezierPath()
        pond.move(to: p(700, 330))
        pond.addCurve(to: p(880, 360), controlPoint1: p(760, 270), controlPoint2: p(880, 300))
        pond.addCurve(to: p(730, 405), controlPoint1: p(880, 430), controlPoint2: p(770, 420))
        pond.addCurve(to: p(700, 330), controlPoint1: p(670, 390), controlPoint2: p(670, 360))
        pond.close()
        land.addSublayer(shape(pond.cgPath, fill: 0xA9D8F2, line: 3.5))
        let waves = UIBezierPath()
        for (x, y) in [(CGFloat(750), CGFloat(345)), (810, 372)] {
            waves.move(to: p(x - 18, y))
            waves.addQuadCurve(to: p(x, y), controlPoint: p(x - 9, y - 8))
            waves.addQuadCurve(to: p(x + 18, y), controlPoint: p(x + 9, y + 8))
        }
        let white = shape(waves.cgPath, fill: nil, line: 4)
        white.strokeColor = UIColor.white.cgColor
        land.addSublayer(white)
    }

    /// Before the first line: running white dots show what to do.
    private func hintPath() -> CGPath {
        let a = layout.area
        func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: a.minX + a.width * x, y: a.minY + a.height * y) }
        let path = UIBezierPath()
        path.move(to: p(0.09, 0.7))
        path.addCurve(to: p(0.51, 0.52), controlPoint1: p(0.23, 0.14), controlPoint2: p(0.46, 0.25))
        path.addCurve(to: p(0.94, 0.35), controlPoint1: p(0.56, 0.83), controlPoint2: p(0.82, 0.94))
        return path.cgPath
    }

    // MARK: Tracks and things

    /// Brings the board to what the model holds.
    func update() {
        guard !stage.bounds.isEmpty else { return }
        let old = Set(tracks.keys)
        quietly {
            for (id, track) in tracks where !model.lines.contains(where: { $0.id == id }) {
                track.remove()
                tracks[id] = nil
            }
            for line in model.lines where tracks[line.id] == nil { lay(line) }
            if old != Set(tracks.keys) || ground.contents == nil { paintGround() }
            arrange()
            showThings()
            hint.isHidden = touched || !model.lines.isEmpty
        }
        findStops()
        tick(0)
        showHow()
    }

    /// What are the animals in the tray for? Beside the first track the bunny comes out of the tray by itself and stands
    /// there, and the train stops at it. This goes on until the child has moved a thing herself.
    private func showHow() {
        guard guide == nil, let to = guidePlace() else { return }
        let bunny = UIImageView(image: UIImage(named: RailwayModel.kinds[0].picture))
        bunny.contentMode = .scaleAspectFit
        bunny.bounds = CGRect(x: 0, y: 0, width: 104, height: 104)
        bunny.center = layout.slot(0)
        stage.addSubview(bunny)
        guide = bunny
        UIView.animate(withDuration: calm ? 0.01 : 1.4, delay: 1.1, options: .curveEaseInOut) {
            bunny.center = to
        } completion: { [weak self] _ in
            bunny.removeFromSuperview()
            guard let self, self.guide === bunny else { return }
            self.guide = nil
            // The track may have grown in the meantime.
            guard let to = self.guidePlace() else { return }
            self.settle()
            let id = self.model.bring(RailwayModel.kinds[0].picture, at: Self.part(to, of: self.layout.garden))
            Sound.sticker.play()
            self.update()
            self.thingViews[id]?.hop(times: 2)
        }
    }

    /// Nil when there is nothing to show.
    private func guidePlace() -> CGPoint? {
        guard window != nil, pull == nil, !model.knowsThings, model.things.isEmpty, let line = model.lines.first else { return nil }
        return tracks[line.id]?.way.freePlace(in: layout.garden)
    }

    private func lay(_ line: RailLine) {
        let way = RailWay(drawn: line.points.map { Self.place($0, in: layout.area) }, in: layout.area)
        var train = trains[line.id] ?? RailTrain(on: way)
        // Kept as a part of the way, so a turned iPad does not move the train to another place.
        if let part = model.places[line.id] { train.move(to: part * way.length, on: way) }
        trains[line.id] = train
        let layer = trackPicture(way, paint: line.paint)
        trackLayer.addSublayer(layer)
        let cars = TrainLayers(paint: line.paint, sharp: sharp)
        trainLayer.addSublayer(cars.layer)
        var ready = CACurrentMediaTime()
        if model.fresh.remove(line.id) != nil, !calm {
            let time = 0.65
            ready += time
            for case let part as CAShapeLayer in layer.sublayers ?? [] {
                let grow = CABasicAnimation(keyPath: part.name == "buffers" ? "opacity" : "strokeEnd")
                grow.fromValue = 0
                grow.toValue = 1
                grow.duration = part.name == "buffers" ? 0.2 : time
                grow.beginTime = part.name == "buffers" ? layer.convertTime(ready, from: nil) : 0
                grow.fillMode = .backwards
                grow.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
                part.add(grow, forKey: "grow")
            }
        }
        tracks[line.id] = Track(way: way, layer: layer, train: cars, readyAt: ready)
    }

    /// The bed in the colour of the line, the sleepers, the two rails and, on a track with ends, the red buffers.
    private func trackPicture(_ way: RailWay, paint: Int) -> CALayer {
        let all = CALayer(), points = way.points, n = points.count
        func point(_ i: Int) -> CGPoint { points[way.ring ? (i + n) % n : min(max(i, 0), n - 1)] }
        func aside(_ i: Int, _ d: CGFloat) -> CGPoint {
            let a = point(i - 1), b = point(i + 1), angle = atan2(b.y - a.y, b.x - a.x)
            return CGPoint(x: points[i].x - sin(angle) * d, y: points[i].y + cos(angle) * d)
        }
        func path(_ line: [CGPoint]) -> CGPath {
            let path = CGMutablePath()
            path.addLines(between: line)
            if way.ring { path.closeSubpath() }
            return path
        }
        let bed = path(points)
        all.addSublayer(shape(bed, fill: nil, line: 51))
        let top = shape(bed, fill: nil, line: 44)
        top.strokeColor = RailwayModel.colour(paint, white: 0.55).cgColor
        all.addSublayer(top)
        let wood = CGMutablePath()
        for i in stride(from: 2, to: n - 1, by: 4) {
            wood.move(to: aside(i, 17))
            wood.addLine(to: aside(i, -17))
        }
        let sleepers = shape(wood, fill: nil, line: 7)
        sleepers.strokeColor = UIColor(hex: 0xB98660).cgColor
        all.addSublayer(sleepers)
        for side in [CGFloat(-11), 11] { all.addSublayer(shape(path(points.indices.map { aside($0, side) }), fill: nil, line: 4.5)) }
        if !way.ring {
            let ends = CGMutablePath()
            for (end, inner) in [(points[0], points[3]), (points[n - 1], points[n - 4])] {
                let angle = atan2(end.y - inner.y, end.x - inner.x)
                let turn = CGAffineTransform(translationX: end.x + cos(angle) * 8, y: end.y + sin(angle) * 8).rotated(by: angle)
                ends.addRoundedRect(in: CGRect(x: -6, y: -22, width: 12, height: 44), cornerWidth: 5, cornerHeight: 5, transform: turn)
            }
            let buffers = shape(ends, fill: 0xEF7C78, line: 4)
            buffers.name = "buffers"
            all.addSublayer(buffers)
        }
        return all
    }

    /// Paints the land and every track that is laid, the oldest first. A track that still grows stays a layer above it.
    private func paintGround() {
        let now = CACurrentMediaTime()
        let format = UIGraphicsImageRendererFormat()
        format.scale = sharp
        format.opaque = true
        let image = UIGraphicsImageRenderer(size: stage.bounds.size, format: format).image { context in
            UIColor(hex: Self.grass).setFill()
            context.fill(stage.bounds)
            land.render(in: context.cgContext)
            for line in model.lines {
                guard let track = tracks[line.id], now >= track.readyAt else { continue }
                track.layer.isHidden = false
                track.layer.render(in: context.cgContext)
                track.layer.isHidden = true
                tracks[line.id]?.painted = true
            }
        }
        ground.contents = image.cgImage
    }

    /// Finds the places of the things. The tracks change their shape when the iPad is turned: a thing beside a track goes
    /// with it, or the train would no longer stop there.
    private func arrange() {
        guard model.screen != .zero, model.screen != layout.size, !model.lines.isEmpty else {
            shown = model.things
            turned = nil
            return
        }
        let new = Turned(lines: model.lines, things: model.things, from: model.screen, to: layout.size)
        guard new != turned else { return }
        turned = new
        let before = RailwayLayout(model.screen), g = layout.garden
        let ways = model.lines.compactMap { line -> (old: RailWay, new: RailWay)? in
            guard let way = tracks[line.id]?.way else { return nil }
            return (RailWay(drawn: line.points.map { Self.place($0, in: before.area) }, in: before.area), way)
        }
        shown = model.things.map { thing in
            let at = Self.place(thing.at, in: before.garden)
            guard let way = ways.min(by: { $0.old.nearest(at).distance < $1.old.nearest(at).distance }),
                  way.old.nearest(at).distance < RailTrain.sight else { return thing }
            let to = way.new.beside(at, of: way.old) { Self.place(Self.part($0, of: before.area), in: layout.area) }
            var moved = thing
            moved.at = Self.part(CGPoint(x: min(max(to.x, g.minX), g.maxX), y: min(max(to.y, g.minY), g.maxY)), of: g)
            return moved
        }
    }

    /// Before a change: from now on the things stand as this screen shows them.
    private func settle() {
        guard model.screen != layout.size else { return }
        model.stand(shown, on: layout.size)
    }

    private func showThings() {
        for (id, view) in thingViews where !shown.contains(where: { $0.id == id }) {
            view.removeFromSuperview()
            thingViews[id] = nil
        }
        for thing in shown {
            let view = thingViews[thing.id] ?? {
                let new = RailThingView(kind: thing.kind)
                garden.addSubview(new)
                thingViews[thing.id] = new
                return new
            }()
            view.center = Self.place(thing.at, in: layout.garden)
            view.layer.zPosition = view.center.y // the lower one stands in front
            view.isHidden = thing.id == pull?.thing
        }
    }

    private func findStops() {
        let standing = shown.filter { $0.id != pull?.thing }.map { (id: $0.id, at: Self.place($0.at, in: layout.garden)) }
        for id in tracks.keys {
            guard let way = tracks[id]?.way else { continue }
            tracks[id]?.stops = RailTrain.stops(standing, on: way)
        }
    }

    /// The model keeps every place as a part of the free area (0 to 1), so it fits a turned iPad too.
    private static func place(_ part: CGPoint, in area: CGRect) -> CGPoint {
        CGPoint(x: area.minX + part.x * area.width, y: area.minY + part.y * area.height)
    }

    private static func part(_ place: CGPoint, of area: CGRect) -> CGPoint {
        CGPoint(x: (place.x - area.minX) / area.width, y: (place.y - area.minY) / area.height)
    }

    // MARK: The trains go

    override func didMoveToWindow() {
        super.didMoveToWindow()
        stop()
        guard window != nil else { return }
        let link = CADisplayLink(target: RailwayTick(self), selector: #selector(RailwayTick.tick))
        link.add(to: .main, forMode: .common)
        self.link = link
        lastTick = 0
    }

    func stop() {
        link?.invalidate()
        link = nil
    }

    fileprivate func tick(_ link: CADisplayLink) {
        let dt = lastTick == 0 ? 0 : min(0.05, link.timestamp - lastTick)
        lastTick = link.timestamp
        tick(dt)
    }

    private func tick(_ dt: Double) {
        let now = CACurrentMediaTime()
        quietly {
            if tracks.values.contains(where: { !$0.painted && now >= $0.readyAt }) { paintGround() }
            for id in tracks.keys {
                guard var track = tracks[id], var train = trains[id] else { continue }
                let ready = now >= track.readyAt
                track.train.layer.isHidden = !ready
                if ready {
                    let reached = dt > 0 ? train.go(dt, on: track.way, stops: track.stops) : []
                    trains[id] = train
                    model.places[id] = train.s / track.way.length
                    track.train.place(train, on: track.way)
                    if !reached.isEmpty {
                        Self.toot()
                        reached.forEach(greet)
                    }
                    track.nextSmoke -= dt
                    if track.nextSmoke < 0, train.wait <= 0, !calm {
                        track.nextSmoke = 0.38
                        let engine = track.way.pose(train.s - RailTrain.cars[0])
                        smoke(CGPoint(x: engine.point.x + cos(engine.angle) * 20, y: engine.point.y + sin(engine.angle) * 20))
                    }
                }
                tracks[id] = track
            }
        }
    }

    /// The train stands beside a thing: the thing jumps and two hearts fly up.
    private func greet(_ id: UUID) {
        guard let view = thingViews[id] else { return }
        model.stops += 1
        view.hop(times: 3)
        for (x, y) in [(CGFloat(0), CGFloat(-50)), (20, -40)] {
            let heart = CALayer()
            heart.contents = UIImage(named: "obj_heart")?.cgImage
            heart.bounds = CGRect(x: 0, y: 0, width: 34, height: 34)
            fly(heart, from: CGPoint(x: view.center.x + x, y: view.center.y + y), grow: 1)
        }
    }

    private func smoke(_ from: CGPoint) {
        let cloud = shape(CGPath(ellipseIn: CGRect(x: -8, y: -8, width: 16, height: 16), transform: nil), fill: 0xFFFFFF, line: 2.5)
        fly(cloud, from: from, grow: 3.2)
    }

    /// Floats up, fades and is gone.
    private func fly(_ layer: CALayer, from: CGPoint, grow: CGFloat) {
        layer.position = from
        layer.opacity = 0
        puffs.addSublayer(layer)
        let up = CABasicAnimation(keyPath: "position")
        up.fromValue = from
        up.toValue = CGPoint(x: from.x + .random(in: -20...20), y: from.y - .random(in: 52...104))
        let fade = CABasicAnimation(keyPath: "opacity")
        fade.fromValue = 1
        fade.toValue = 0
        let size = CABasicAnimation(keyPath: "transform.scale")
        size.fromValue = 1
        size.toValue = grow
        let all = CAAnimationGroup()
        all.animations = [up, fade, size]
        all.duration = 1.3
        CATransaction.begin()
        CATransaction.setCompletionBlock { layer.removeFromSuperlayer() }
        layer.add(all, forKey: "fly")
        CATransaction.commit()
    }

    static func toot() { Sound.toot.play() }

    // MARK: Touches

    /// The board takes every touch itself. Its parts stay enabled, or the screen test could not read them.
    override func hitTest(_ point: CGPoint, with event: UIEvent?) -> UIView? { bounds.contains(point) ? self : nil }

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        for touch in touches {
            if finger != nil {
                // A palm that rests on the iPad came first: the finger that really draws takes over.
                guard let stroke, Self.reach(stroke.points) < 12 else { continue }
                dropFinger()
            }
            begin(touch)
        }
    }

    private func begin(_ touch: UITouch) {
        let p = touch.location(in: stage)
        if let i = RailwayModel.kinds.indices.first(where: { layout.slot($0).distance(to: p) < 56 }), p.y > layout.tray.minY {
            finger = touch
            take(Pull(kind: RailwayModel.kinds[i].picture, thing: nil), at: p)
            return
        }
        guard p.y < layout.tray.minY - 8, !layout.paints.insetBy(dx: -8, dy: -8).contains(p), !layout.buttons.contains(p) else { return }
        let near = shown.last { Self.place($0.at, in: layout.garden).distance(to: p) < 46 }
        if let near {
            finger = touch
            take(Pull(kind: near.kind, thing: near.id), at: p)
            return
        }
        for (id, track) in tracks {
            guard let train = trains[id], !track.train.layer.isHidden else { continue }
            if RailTrain.cars.contains(where: { track.way.pose(train.s - $0).point.distance(to: p) < 44 }) {
                Self.toot()
                track.train.hop()
                return
            }
        }
        finger = touch
        // At the end of a track the line goes on in the colour of the track.
        let from = model.lines.last { line in
            guard let way = tracks[line.id]?.way, !way.ring, let a = way.points.first, let b = way.points.last else { return false }
            return min(a.distance(to: p), b.distance(to: p)) < 62
        }
        stroke = Stroke(points: [inside(p)], paint: from?.paint ?? model.paint, from: from?.id)
        touched = true
        quietly {
            hint.isHidden = true
            strokeFill.strokeColor = RailwayModel.colour(stroke?.paint ?? 0).cgColor
            showStroke()
        }
    }

    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard let finger, touches.contains(finger) else { return }
        if pull != nil {
            let p = finger.location(in: stage)
            quietly { hand.center = CGPoint(x: p.x, y: p.y - 10) }
        } else if stroke != nil {
            for touch in event?.coalescedTouches(for: finger) ?? [finger] {
                let p = inside(touch.location(in: stage))
                if let last = stroke?.points.last, last.distance(to: p) > 5 { stroke?.points.append(p) }
            }
            quietly { showStroke() }
        }
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard let finger, touches.contains(finger) else { return }
        if pull != nil { putDown(at: finger.location(in: stage)) } else { finishStroke() }
    }

    /// The system took the touch away (a call, a palm): a real line stays, a dot goes.
    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard let finger, touches.contains(finger) else { return }
        if let stroke, Self.reach(stroke.points) >= 60 { finishStroke() } else { dropFinger() }
    }

    private func inside(_ p: CGPoint) -> CGPoint {
        let a = layout.area
        return CGPoint(x: min(max(p.x, a.minX), a.maxX), y: min(max(p.y, a.minY), a.maxY))
    }

    /// How far a line got from where it began.
    private static func reach(_ line: [CGPoint]) -> CGFloat {
        guard let first = line.first else { return 0 }
        return line.map { $0.distance(to: first) }.max() ?? 0
    }

    private func showStroke() {
        guard let points = stroke?.points, let first = points.first else {
            strokeEdge.path = nil
            strokeFill.path = nil
            return
        }
        let path = CGMutablePath()
        path.move(to: first)
        path.addLine(to: first) // a dot
        for i in points.indices.dropFirst().dropLast() {
            path.addQuadCurve(to: CGPoint(x: (points[i].x + points[i + 1].x) / 2, y: (points[i].y + points[i + 1].y) / 2), control: points[i])
        }
        if let last = points.last, points.count > 1 { path.addLine(to: last) }
        strokeEdge.path = path
        strokeFill.path = path
    }

    /// Lets go of whatever the finger did, without a change.
    private func dropFinger() {
        finger = nil
        stroke = nil
        pull = nil
        hand.isHidden = true
        quietly { showStroke(); showThings() }
        findStops()
    }

    private func finishStroke() {
        guard let done = stroke else { return dropFinger() }
        dropFinger()
        var points = done.points, start: (id: UUID, at: CGPoint)?
        if let from = done.from, let way = tracks[from]?.way {
            // A tap on the end of a track is no new piece.
            guard Self.reach(points) > 20, let first = points.first, let a = way.points.first, let b = way.points.last else { return }
            if a.distance(to: first) < b.distance(to: first) { points = points.reversed() + way.points } else { points = way.points + points }
            if let train = trains[from] { start = (from, way.point(train.s)) }
        }
        let line = RailLine(paint: done.paint, points: points.map { Self.part($0, of: layout.area) })
        if let start {
            // The train goes on from where it is.
            let way = RailWay(drawn: points, in: layout.area)
            trains[line.id] = trains[start.id]
            model.places[line.id] = way.nearest(start.at).s / way.length
        } else {
            model.fresh.insert(line.id)
        }
        Sound.twinkle.play()
        settle()
        model.add(line, insteadOf: done.from)
    }

    private func take(_ new: Pull, at p: CGPoint) {
        pull = new
        model.knowsThings = true
        Sound.pop.play()
        hand.image = UIImage(named: new.kind)
        hand.bounds = CGRect(x: 0, y: 0, width: 104, height: 104)
        hand.center = CGPoint(x: p.x, y: p.y - 10)
        hand.isHidden = false
        quietly { showThings() }
        findStops()
    }

    /// Over the tray a thing goes back into it, elsewhere it stands where the finger let it go.
    private func putDown(at p: CGPoint) {
        guard let done = pull else { return dropFinger() }
        dropFinger()
        settle()
        guard p.y < layout.tray.minY - 8 else {
            if let id = done.thing { model.remove(id) }
            return
        }
        let g = layout.garden
        let at = Self.part(CGPoint(x: min(max(p.x, g.minX), g.maxX), y: min(max(p.y, g.minY), g.maxY)), of: g)
        let id = model.put(done.kind, at: at, id: done.thing)
        Sound.sticker.play()
        update()
        thingViews[id]?.hop(times: 1)
    }
}

/// The display link keeps its target alive; this one does not keep the board.
@MainActor private final class RailwayTick: NSObject {
    private weak var board: RailwayBoardView?
    init(_ board: RailwayBoardView) { self.board = board }
    @objc func tick(_ link: CADisplayLink) {
        if let board { board.tick(link) } else { link.invalidate() }
    }
}

// MARK: - Pictures

/// An animal, a tree or a house beside the track, with its shadow.
private final class RailThingView: UIView {
    private let picture = UIImageView()

    init(kind: String) {
        super.init(frame: CGRect(x: 0, y: 0, width: 88, height: 88))
        let shadow = CAShapeLayer()
        shadow.path = CGPath(ellipseIn: CGRect(x: 14, y: 78, width: 60, height: 16), transform: nil)
        shadow.fillColor = UIColor(hex: Cartoon.inkHex).withAlphaComponent(0.13).cgColor
        layer.addSublayer(shadow)
        picture.image = UIImage(named: kind)
        picture.contentMode = .scaleAspectFit
        picture.frame = bounds
        addSubview(picture)
        isAccessibilityElement = true
        accessibilityTraits = .image
        accessibilityIdentifier = "rail-thing"
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    func hop(times: Int) {
        let hop = CAKeyframeAnimation(keyPath: "transform.translation.y")
        hop.values = [0, -20, 0]
        hop.timingFunctions = [CAMediaTimingFunction(name: .easeOut), CAMediaTimingFunction(name: .easeIn)]
        hop.duration = 0.42
        hop.repeatCount = Float(times)
        picture.layer.add(hop, forKey: "hop")
    }
}

/// The engine, a carriage with balls and one with logs, seen from above, with the bars between them.
@MainActor private final class TrainLayers {
    let layer = CALayer()
    private let cars: [CALayer]
    private let bars: [CALayer]

    init(paint: Int, sharp: CGFloat) {
        cars = (0..<3).map { i in
            let car = CALayer(), picture = Self.picture(i, paint, sharp)
            car.contents = picture.cgImage
            car.bounds = CGRect(origin: .zero, size: Self.box)
            return car
        }
        bars = (0..<2).map { _ in
            let bar = CALayer()
            bar.backgroundColor = RailwayBoardView.ink
            bar.bounds = CGRect(x: 0, y: 0, width: 30, height: 6)
            return bar
        }
        for part in bars + cars.reversed() { layer.addSublayer(part) }
    }

    func place(_ train: RailTrain, on way: RailWay) {
        var before: CGPoint?
        for (i, car) in cars.enumerated() {
            let pose = way.pose(train.s - RailTrain.cars[i])
            car.position = pose.point
            car.setAffineTransform(CGAffineTransform(rotationAngle: pose.angle))
            if let before {
                let bar = bars[i - 1]
                bar.position = CGPoint(x: (before.x + pose.point.x) / 2, y: (before.y + pose.point.y) / 2)
                bar.setAffineTransform(CGAffineTransform(rotationAngle: atan2(before.y - pose.point.y, before.x - pose.point.x)))
            }
            before = pose.point
        }
    }

    func hop() {
        let hop = CAKeyframeAnimation(keyPath: "transform.translation.y")
        hop.values = [0, -10, 0]
        hop.duration = 0.4
        layer.add(hop, forKey: "hop")
    }

    private static let box = CGSize(width: 92, height: 60)
    private static var kept: [String: UIImage] = [:]

    private static func picture(_ i: Int, _ paint: Int, _ sharp: CGFloat) -> UIImage {
        let key = "\(i)-\(paint)-\(sharp)"
        if let image = kept[key] { return image }
        let format = UIGraphicsImageRendererFormat()
        format.scale = sharp
        format.opaque = false
        let image = UIGraphicsImageRenderer(size: box, format: format).image { context in
            context.cgContext.translateBy(x: box.width / 2, y: box.height / 2)
            draw(i, paint)
        }
        kept[key] = image
        return image
    }

    private static func draw(_ i: Int, _ paint: Int) {
        func fill(_ path: UIBezierPath, _ colour: UIColor, _ line: CGFloat) {
            colour.setFill()
            path.fill()
            guard line > 0 else { return }
            UIColor(hex: Cartoon.inkHex).setStroke()
            path.lineWidth = line
            path.stroke()
        }
        func box(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ r: CGFloat) -> UIBezierPath {
            UIBezierPath(roundedRect: CGRect(x: x, y: y, width: w, height: h), cornerRadius: r)
        }
        func ball(_ x: CGFloat, _ y: CGFloat, _ r: CGFloat) -> UIBezierPath {
            UIBezierPath(ovalIn: CGRect(x: x - r, y: y - r, width: 2 * r, height: 2 * r))
        }
        let ink = UIColor(hex: Cartoon.inkHex), width: CGFloat = i == 0 ? 72 : 56
        fill(box(-width / 2 + 3, -19, width, 46, 12), ink.withAlphaComponent(0.2), 0)
        if i == 0 {
            // A round nose, a cab, the boiler with its chimney, two lamps.
            let body = UIBezierPath()
            body.move(to: CGPoint(x: -26, y: -22))
            body.addLine(to: CGPoint(x: 14, y: -22))
            body.addArc(withCenter: CGPoint(x: 14, y: 0), radius: 22, startAngle: -.pi / 2, endAngle: .pi / 2, clockwise: true)
            body.addLine(to: CGPoint(x: -26, y: 22))
            body.addArc(withCenter: CGPoint(x: -26, y: 12), radius: 10, startAngle: .pi / 2, endAngle: .pi, clockwise: true)
            body.addArc(withCenter: CGPoint(x: -26, y: -12), radius: 10, startAngle: .pi, endAngle: 3 * .pi / 2, clockwise: true)
            body.close()
            fill(body, RailwayModel.colour(paint), 4)
            fill(box(-30, -17, 26, 34, 7), RailwayModel.colour(paint, ink: 0.25), 3.5)
            fill(box(-2, -12, 26, 24, 10), RailwayModel.colour(paint, white: 0.35), 3)
            fill(ball(20, 0, 8), ink, 0)
            fill(ball(20, 0, 3.5), UIColor(hex: 0x8A7078), 0)
            for y in [CGFloat(-10), 10] { fill(ball(37, y, 4.5), UIColor(hex: 0xFBD562), 3) }
        } else {
            fill(box(-28, -21, 56, 42, 9), RailwayModel.colour(paint, white: i == 1 ? 0.3 : 0.55), 4)
            fill(box(-19, -13, 38, 26, 6), UIColor(hex: i == 1 ? 0xFFF1C9 : 0xC99A73), 3)
            if i == 1 {
                fill(ball(-9, -4, 7), UIColor(hex: 0xEF7C78), 2.5)
                fill(ball(7, -5, 7), UIColor(hex: 0xFBD562), 2.5)
                fill(ball(-1, 6, 7), UIColor(hex: 0x79B4EC), 2.5)
            } else {
                for y in [CGFloat(-10), -3, 4] { fill(box(-15, y, 30, 7, 3), UIColor(hex: 0xE0B48C), 2) }
            }
        }
    }
}
