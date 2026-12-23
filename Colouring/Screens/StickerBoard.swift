import SwiftUI
import UIKit

/// The part of the sticker scene that fingers touch: the figures and the tray. UIKit, because a figure must follow one
/// or two fingers, also when it is pulled out of the scrolling tray.
struct StickerBoard: UIViewRepresentable {
    let model: StickerSceneModel
    // Read here, so a change of any of them updates the board.
    let figures: [SceneFigure]
    let images: [String: UIImage]
    let tray: [String]
    let selected: UUID?
    let dancing: Bool
    @Binding var dragging: Bool

    func makeUIView(context: Context) -> StickerBoardView { StickerBoardView(model: model) }

    func updateUIView(_ view: StickerBoardView, context: Context) {
        view.onDragging = { dragging = $0 }
        view.update()
    }

    static func dismantleUIView(_ view: StickerBoardView, coordinator: ()) { view.endTouches() }
}

/// One figure: the outer view has the place and the movements, the inner one the picture and its mirror image.
private final class FigureView: UIView {
    let picture = UIImageView()

    override init(frame: CGRect) {
        super.init(frame: frame)
        isUserInteractionEnabled = false
        picture.contentMode = .scaleToFill
        addSubview(picture)
        isAccessibilityElement = true
        accessibilityTraits = .image
        layer.shadowColor = UIColor(hex: 0xFFD23F).cgColor
        layer.shadowOffset = .zero
        layer.shadowRadius = 9
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    /// `bounds` and `center` instead of `frame`: a hopping or dancing figure has a transform.
    func place(_ box: CGRect) {
        bounds = CGRect(origin: .zero, size: box.size)
        center = CGPoint(x: box.midX, y: box.midY)
        picture.bounds = bounds
        picture.center = CGPoint(x: box.width / 2, y: box.height / 2)
    }

    func hop() {
        guard layer.animation(forKey: "dance") == nil else { return }
        let hop = CAKeyframeAnimation(keyPath: "transform.translation.y")
        hop.values = [0, -18, 0, -5, 0]
        hop.keyTimes = [0, 0.3, 0.65, 0.82, 1]
        hop.duration = 0.5
        layer.add(hop, forKey: "hop")
    }

    func dance(_ on: Bool, delay: Double) {
        guard on else { return layer.removeAnimation(forKey: "dance") }
        guard layer.animation(forKey: "dance") == nil else { return }
        let turn = CABasicAnimation(keyPath: "transform.rotation.z")
        turn.fromValue = -0.1
        turn.toValue = 0.1
        let jump = CABasicAnimation(keyPath: "transform.translation.y")
        jump.fromValue = 0
        jump.toValue = -14
        let both = CAAnimationGroup()
        both.animations = [turn, jump]
        both.duration = 0.6
        both.autoreverses = true
        both.repeatCount = .infinity
        both.timeOffset = delay
        both.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
        layer.add(both, forKey: "dance")
    }
}

/// Lets every touch through to the board. Not `isUserInteractionEnabled = false`: that may hide the figures in it
/// from accessibility, which the screen test reads.
private final class PassThroughView: UIView {
    override func point(inside point: CGPoint, with event: UIEvent?) -> Bool { false }
}

private final class TrayCell: UICollectionViewCell {
    static let reuse = "figure"
    let picture = UIImageView()
    var art = ""
    private var task: Task<Void, Never>?

    override init(frame: CGRect) {
        super.init(frame: frame)
        picture.contentMode = .scaleAspectFit
        contentView.addSubview(picture)
        isAccessibilityElement = true
        accessibilityTraits = .button
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    override func layoutSubviews() {
        super.layoutSubviews()
        picture.frame = contentView.bounds.insetBy(dx: 3, dy: 3)
    }

    override func prepareForReuse() {
        super.prepareForReuse()
        task?.cancel()
        picture.image = nil
        accessibilityValue = nil
    }

    func show(_ art: String, model: StickerSceneModel) {
        self.art = art
        task?.cancel()
        if let kept = Self.small.object(forKey: art as NSString) {
            picture.image = kept
            accessibilityValue = "ready"
            return
        }
        task = Task { [weak self] in
            guard let whole = await model.picture(art), !Task.isCancelled else { return }
            let k = min(1, 220 / max(whole.size.width, whole.size.height, 1))
            let image = await whole.byPreparingThumbnail(ofSize: CGSize(width: whole.size.width * k, height: whole.size.height * k)) ?? whole
            guard let self, !Task.isCancelled, self.art == art else { return }
            Self.small.setObject(image, forKey: art as NSString)
            self.picture.image = image
            self.accessibilityValue = "ready"
        }
    }

    static let small: NSCache<NSString, UIImage> = {
        let cache = NSCache<NSString, UIImage>()
        cache.countLimit = 60
        return cache
    }()
}

final class StickerBoardView: UIView, UICollectionViewDataSource, UICollectionViewDelegate, UIGestureRecognizerDelegate {
    var onDragging: (Bool) -> Void = { _ in }

    private let model: StickerSceneModel
    private let field = PassThroughView()
    /// The figure under a finger is above the tray, the others are behind it.
    private let lift = PassThroughView()
    private let tray = UIView()
    private let row: UICollectionView
    private var views: [UUID: FigureView] = [:]
    private var shownTray: [String] = []
    private var background = -1

    private struct Drag {
        let id: UUID
        /// From the finger to the feet of the figure.
        var offset: CGPoint
        var start: CGPoint
        var moved = false
        /// Two fingers: their distance and the figure's height when the second one came.
        var pinch: (distance: CGFloat, height: Double)?
    }
    private var drag: Drag?
    /// Two fingers scaled the figure in this touch, so its end is not a tap.
    private var stretched = false
    /// The fingers on the drag, in the order they came.
    private var fingers: [UITouch] = []
    private var trail = ""
    private func note(_ k: String, _ t: Set<UITouch>) {
        trail += " " + k + t.map { let p = $0.location(in: self); return "(\(Int(p.x)),\(Int(p.y)))" }.joined() + "f\(fingers.count)p\(drag?.pinch == nil ? 0 : 1)"
        trail = String(trail.suffix(900))
        update()
    }
    /// A finger that came down beside the figures, and when.
    private var beside: (touch: UITouch, since: TimeInterval)?

    init(model: StickerSceneModel) {
        self.model = model
        let layout = UICollectionViewFlowLayout()
        layout.scrollDirection = .horizontal
        layout.itemSize = CGSize(width: 108, height: 100)
        layout.minimumLineSpacing = 4
        layout.sectionInset = UIEdgeInsets(top: 0, left: 14, bottom: 0, right: 14)
        row = UICollectionView(frame: .zero, collectionViewLayout: layout)
        super.init(frame: .zero)
        isMultipleTouchEnabled = true
        addSubview(field)
        tray.layer.cornerRadius = 28
        tray.layer.cornerCurve = .continuous
        tray.layer.borderWidth = 3
        tray.layer.borderColor = UIColor(hex: Cartoon.inkHex).cgColor
        tray.clipsToBounds = true
        row.backgroundColor = .clear
        row.showsHorizontalScrollIndicator = false
        row.dataSource = self
        row.delegate = self
        row.register(TrayCell.self, forCellWithReuseIdentifier: TrayCell.reuse)
        row.accessibilityIdentifier = "scene-tray"
        let pull = UIPanGestureRecognizer(target: self, action: #selector(pulled))
        pull.maximumNumberOfTouches = 1
        pull.delegate = self
        row.addGestureRecognizer(pull)
        row.panGestureRecognizer.require(toFail: pull)
        tray.addSubview(row)
        addSubview(tray)
        addSubview(lift)
        colourTray(home: false)
        TrayCell.small.removeAllObjects() // she may have painted on a drawing since
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    override func layoutSubviews() {
        super.layoutSubviews()
        field.frame = bounds
        lift.frame = bounds
        tray.frame = CGRect(x: 24, y: bounds.height - 138, width: max(0, bounds.width - 140), height: 116)
        row.frame = tray.bounds.insetBy(dx: 3, dy: 3)
        update()
    }

    /// Brings the views in line with the model.
    func update() {
        if background != model.background {
            endTouches()
            background = model.background
        }
        if shownTray != model.tray {
            shownTray = model.tray
            row.reloadData()
        }
        tray.isHidden = model.dancing
        guard bounds.width > 0 else { return }
        let figures = model.figures, ids = Set(figures.map(\.id))
        for (id, view) in views where !ids.contains(id) {
            view.removeFromSuperview()
            views[id] = nil
        }
        for (i, figure) in figures.enumerated() {
            guard let box = model.frame(figure, in: bounds.size) else { continue }
            let view = views[figure.id] ?? FigureView()
            views[figure.id] = view
            let home = drag?.id == figure.id ? lift : field
            if view.superview !== home { home.addSubview(view) } else { home.bringSubviewToFront(view) }
            view.picture.image = model.images[figure.art]
            view.place(box)
            view.picture.transform = CGAffineTransform(scaleX: figure.flipped ? -1 : 1, y: 1)
            view.layer.shadowOpacity = figure.id == model.selected ? 1 : 0
            view.dance(model.dancing, delay: Double(i) * 0.23)
            view.accessibilityIdentifier = "scene-figure-\(i)"
            view.accessibilityLabel = "Figura \(i + 1)" + trail
            view.accessibilityValue = "\(Int(figure.height.rounded())) \(figure.flipped ? "mirrored" : "plain")"
        }
    }

    // MARK: Moving a figure

    private func figure(at p: CGPoint) -> SceneFigure? {
        model.figures.last { figure in
            guard let box = model.frame(figure, in: bounds.size), box.contains(p) else { return false }
            let u = (p.x - box.minX) / box.width
            return model.isSolid(figure.art, figure.flipped ? 1 - u : u, (p.y - box.minY) / box.height)
        }
    }

    private func beginDrag(_ id: UUID, at p: CGPoint, moved: Bool) {
        model.bringToFront(id)
        model.selected = id
        guard let figure = model.figures.first(where: { $0.id == id }), let box = model.frame(figure, in: bounds.size) else { return }
        drag = Drag(id: id, offset: CGPoint(x: box.midX - p.x, y: box.maxY - p.y), start: p, moved: moved)
        if moved { onDragging(true) }
        update()
    }

    private func moveDrag(to p: CGPoint) {
        guard var now = drag else { return }
        if !now.moved {
            guard hypot(p.x - now.start.x, p.y - now.start.y) > 6 else { return }
            now.moved = true
            drag = now
            onDragging(true)
        }
        model.move(now.id, to: CGPoint(x: p.x + now.offset.x, y: p.y + now.offset.y), in: bounds.size)
        let home = p.y > tray.frame.minY
        colourTray(home: home)
        views[now.id]?.alpha = home ? 0.55 : 1
        update()
    }

    private func endDrag(at p: CGPoint, cancelled: Bool = false) {
        guard let last = drag else { return }
        drag = nil
        colourTray(home: false)
        views[last.id]?.alpha = 1
        if last.moved, !cancelled, p.y > tray.frame.minY {
            Sound.clear.play()
            model.remove(last.id)
        } else {
            model.settle(last.id, in: bounds.size)
            if !last.moved, !stretched {
                Sound.tap.play()
                views[last.id]?.hop()
            }
        }
        stretched = false
        onDragging(false)
        update()
    }

    /// The tray turns yellow while a figure is over it: let go, and the figure goes home.
    private func colourTray(home: Bool) {
        tray.backgroundColor = home ? UIColor(hex: 0xFFD23F) : UIColor(hex: 0xFFFDF8)
    }

    /// The screen closes or the background changes in the middle of a drag.
    func endTouches() {
        fingers = []
        beside = nil
        stretched = false
        guard let last = drag else { return }
        drag = nil
        colourTray(home: false)
        views[last.id]?.alpha = 1
        // Not during a view update.
        DispatchQueue.main.async { [model, onDragging] in
            model.save()
            onDragging(false)
        }
    }

    // MARK: Fingers on the scene

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        defer { note("B", touches) }
        guard !model.dancing else { return }
        for touch in touches {
            let p = touch.location(in: self)
            if drag == nil {
                // Two fingers at the same moment. A hand that rested on the glass before does not count.
                let other = beside.flatMap { touch.timestamp - $0.since < 0.4 ? $0.touch : nil }
                beside = nil
                if let hit = figure(at: p) {
                    fingers = [touch]
                    beginDrag(hit.id, at: p, moved: false)
                    if let other { beginPinch(with: other) }
                } else if let other, let between = figure(between: p, and: other.location(in: self)) {
                    fingers = [touch]
                    beginDrag(between.id, at: p, moved: false)
                    beginPinch(with: other)
                } else {
                    beside = (touch, touch.timestamp)
                    model.selected = nil
                }
            } else if fingers.count == 1 {
                beginPinch(with: touch)
            }
        }
    }

    private func beginPinch(with second: UITouch) {
        guard let first = fingers.first, let id = drag?.id, let figure = model.figures.first(where: { $0.id == id }) else { return }
        fingers.append(second)
        let p = first.location(in: self), q = second.location(in: self)
        drag?.pinch = (max(20, hypot(p.x - q.x, p.y - q.y)), figure.height)
    }

    /// Two fingers beside a small figure: the one in the middle between them.
    private func figure(between p: CGPoint, and q: CGPoint) -> SceneFigure? {
        let middle = CGPoint(x: (p.x + q.x) / 2, y: (p.y + q.y) / 2)
        return model.figures.last { model.frame($0, in: bounds.size)?.insetBy(dx: -30, dy: -30).contains(middle) == true }
    }

    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
        defer { note("M", touches) }
        guard let now = drag, let first = fingers.first, touches.contains(where: fingers.contains) else { return }
        let p = first.location(in: self)
        guard let pinch = now.pinch, fingers.count > 1 else { return moveDrag(to: p) }
        let q = fingers[1].location(in: self)
        if !now.moved {
            drag?.moved = true
            onDragging(true)
        }
        model.setHeight(now.id, pinch.height * Double(hypot(p.x - q.x, p.y - q.y) / pinch.distance), in: bounds.size)
        update()
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) { lifted(touches, cancelled: false); note("E", touches) }
    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) { lifted(touches, cancelled: true); note("C", touches) }

    private func lifted(_ touches: Set<UITouch>, cancelled: Bool) {
        if let resting = beside?.touch, touches.contains(resting) { beside = nil }
        let mine = fingers.filter(touches.contains)
        guard let last = mine.first else { return }
        fingers.removeAll(where: touches.contains)
        if let left = fingers.first {
            // One of two fingers is up: the other one goes on moving the figure.
            guard let id = drag?.id, let figure = model.figures.first(where: { $0.id == id }),
                  let box = model.frame(figure, in: bounds.size) else { return }
            let p = left.location(in: self)
            drag?.pinch = nil
            drag?.offset = CGPoint(x: box.midX - p.x, y: box.maxY - p.y)
            // It may be over the tray already: only a real move from here takes the figure home.
            drag?.start = p
            drag?.moved = false
            stretched = true
            return
        }
        endDrag(at: last.location(in: self), cancelled: cancelled || drag?.pinch != nil)
    }

    // MARK: Tray

    func collectionView(_ view: UICollectionView, numberOfItemsInSection section: Int) -> Int { shownTray.count }

    func collectionView(_ view: UICollectionView, cellForItemAt path: IndexPath) -> UICollectionViewCell {
        let cell = view.dequeueReusableCell(withReuseIdentifier: TrayCell.reuse, for: path)
        if let cell = cell as? TrayCell {
            cell.show(shownTray[path.item], model: model)
            cell.accessibilityIdentifier = "scene-tray-\(path.item)"
            cell.accessibilityLabel = "Rajz \(path.item + 1)"
        }
        return cell
    }

    /// A tap puts the figure on the scene.
    func collectionView(_ view: UICollectionView, didSelectItemAt path: IndexPath) {
        view.deselectItem(at: path, animated: false)
        guard drag == nil, !model.dancing, let cell = view.cellForItem(at: path) as? TrayCell, let image = cell.picture.image else { return }
        Sound.pop.play()
        let id = model.add(cell.art, image: image, at: model.nextPlace(in: bounds.size), in: bounds.size)
        model.save()
        update()
        views[id]?.hop()
    }

    /// Up pulls a figure out, also at a slant (towards the middle of the scene); sideways scrolls the tray.
    override func gestureRecognizerShouldBegin(_ gesture: UIGestureRecognizer) -> Bool {
        guard let pan = gesture as? UIPanGestureRecognizer, pan.view === row else { return super.gestureRecognizerShouldBegin(gesture) }
        let v = pan.velocity(in: self)
        return drag == nil && !model.dancing && v.y < 0 && -v.y > abs(v.x) * 0.5
    }

    @objc private func pulled(_ pan: UIPanGestureRecognizer) {
        let p = pan.location(in: self)
        switch pan.state {
        case .began:
            let moved = pan.translation(in: self)
            let start = CGPoint(x: p.x - moved.x, y: p.y - moved.y)
            guard drag == nil, let path = row.indexPathForItem(at: convert(start, to: row)),
                  let cell = row.cellForItem(at: path) as? TrayCell, let image = cell.picture.image else { return }
            Sound.pop.play()
            let id = model.add(cell.art, image: image, at: p, in: bounds.size)
            beginDrag(id, at: p, moved: true)
            moveDrag(to: p)
        case .changed:
            moveDrag(to: p)
        case .ended:
            endDrag(at: p)
        case .cancelled, .failed:
            endDrag(at: p, cancelled: true)
        default:
            break
        }
    }
}
