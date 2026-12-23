import SwiftUI
import UIKit

/// Which squares of one pixel picture are coloured in. A plain class on purpose: colouring a square must not make
/// SwiftUI build the screen again (a big picture has over 600 squares, and an old iPad falls behind the finger).
@MainActor final class PixelFill {
    let picture: PixelPicture
    let cells: [Int?]
    let width: Int
    let height: Int
    private(set) var filled: [Bool]
    /// How many squares of each colour are still open.
    private var left: [Int]
    private var saving: DispatchWorkItem?
    fileprivate weak var view: PixelGridView?

    /// The square under the finger, and the finger's last point on the grid.
    var lastCell: Int?
    var lastPoint: CGPoint?
    private var lastPop: TimeInterval = 0

    init(picture: PixelPicture) {
        self.picture = picture
        cells = picture.cells
        width = picture.width
        height = picture.height
        filled = PixelProgress.load(picture)
        left = []
        count()
    }

    private func count() {
        left = Array(repeating: 0, count: picture.colours.count)
        for (i, cell) in cells.enumerated() {
            if let slot = cell, !filled[i] { left[slot] += 1 }
        }
    }

    func isDone(_ slot: Int) -> Bool { left[slot] == 0 }
    /// The first colour that still has open squares; nil: the picture is finished.
    var firstOpen: Int? { left.firstIndex { $0 > 0 } }

    func liftFinger() {
        lastCell = nil
        lastPoint = nil
    }

    func fill(_ i: Int) {
        guard let slot = cells[i], !filled[i] else { return }
        filled[i] = true
        left[slot] -= 1
        view?.pop(i)
        // A quick swipe colours many squares at once: a few pops a second sound the same and cost much less.
        let now = CACurrentMediaTime()
        if now - lastPop > 0.07 {
            lastPop = now
            Sound.pop.play()
        }
        saving?.cancel()
        let work = DispatchWorkItem { [weak self] in self?.save() }
        saving = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.4, execute: work)
    }

    func wiggle(_ i: Int) { view?.wiggle(i) }

    func clear() {
        filled = Array(repeating: false, count: cells.count)
        count()
        liftFinger()
        save()
        view?.showAll()
    }

    /// Written once the finger rests or lifts, not for every square.
    func saveIfNeeded() { if saving != nil { save() } }

    private func save() {
        saving?.cancel()
        saving = nil
        PixelProgress.save(picture, filled: filled)
    }

    /// The squares on the straight way from the finger's last point to `point`, so a quick swipe leaves no holes.
    func squares(to point: CGPoint, pitch: CGFloat) -> [Int] {
        let from = lastPoint ?? point
        lastPoint = point
        let steps = max(1, Int((hypot(point.x - from.x, point.y - from.y) / (pitch / 4)).rounded(.up)))
        var way: [Int] = []
        for step in 1...steps {
            let t = CGFloat(step) / CGFloat(steps)
            let x = from.x + (point.x - from.x) * t, y = from.y + (point.y - from.y) * t
            guard x >= 0, y >= 0 else { continue }
            let c = Int(x / pitch), r = Int(y / pitch)
            guard c < width, r < height else { continue }
            let i = r * width + c
            if way.last != i { way.append(i) }
        }
        return way
    }
}

/// The squares of the pixel game as UIKit layers: a coloured square changes one layer and nothing else.
/// It draws around the middle of its frame and takes no touches; `PixelGameView` does the fingers.
struct PixelGrid: UIViewRepresentable {
    struct Setup: Equatable {
        var side: CGFloat
        var gap: CGFloat
        var selected: Int
        var finished: Bool
    }
    let fill: PixelFill
    let setup: Setup

    func makeUIView(context: Context) -> PixelGridView { PixelGridView(fill: fill, setup: setup) }
    func updateUIView(_ view: PixelGridView, context: Context) { view.setup = setup }
}

final class PixelGridView: UIView {
    private static let lineColour = UIColor(hex: 0xDDD3E6)

    private let fill: PixelFill
    private let sheet = CALayer()
    private var squares: [CALayer] = []
    /// Pictures of the open squares, one per colour, for the picked colour and for the others.
    private var pictures: [Int: CGImage] = [:]

    var setup: PixelGrid.Setup {
        didSet {
            guard setup != oldValue else { return }
            if setup.side != oldValue.side { pictures = [:] }
            if setup.finished && !oldValue.finished {
                // The lines between the squares close.
                CATransaction.begin()
                CATransaction.setAnimationDuration(0.4)
                place()
                CATransaction.commit()
            } else if setup.side != oldValue.side || setup.gap != oldValue.gap || setup.finished != oldValue.finished {
                still { place() }
            }
            showAll()
        }
    }

    init(fill: PixelFill, setup: PixelGrid.Setup) {
        self.fill = fill
        self.setup = setup
        super.init(frame: .zero)
        isUserInteractionEnabled = false
        backgroundColor = .clear
        layer.addSublayer(sheet)
        squares = fill.cells.map { _ in
            let square = CALayer()
            square.isOpaque = true
            sheet.addSublayer(square)
            return square
        }
        fill.view = self
        still { place() }
        showAll()
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    override func layoutSubviews() {
        super.layoutSubviews()
        still { centre() }
    }

    private func still(_ change: () -> Void) {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        change()
        CATransaction.commit()
    }

    private func centre() {
        let scale = max(1, traitCollection.displayScale)
        let size = sheet.bounds.size
        // On whole pixels, so the edges of the squares stay sharp.
        let x = ((bounds.width - size.width) / 2 * scale).rounded() / scale
        let y = ((bounds.height - size.height) / 2 * scale).rounded() / scale
        sheet.position = CGPoint(x: x + size.width / 2, y: y + size.height / 2)
    }

    private func place() {
        let side = setup.side, pitch = side + setup.gap
        sheet.bounds = CGRect(x: 0, y: 0, width: pitch * CGFloat(fill.width) - setup.gap,
                              height: pitch * CGFloat(fill.height) - setup.gap)
        centre()
        let white = setup.finished || fill.picture.shaped
        sheet.backgroundColor = white ? UIColor.white.cgColor : Self.lineColour.cgColor
        for (i, square) in squares.enumerated() {
            square.bounds = CGRect(x: 0, y: 0, width: side, height: side)
            square.position = CGPoint(x: (CGFloat(i % fill.width) + 0.5) * side + CGFloat(i % fill.width) * setup.gap,
                                      y: (CGFloat(i / fill.width) + 0.5) * side + CGFloat(i / fill.width) * setup.gap)
            // A shaped grid draws its lines only around the picture's own squares.
            square.borderWidth = fill.picture.shaped && !setup.finished ? 1.5 : 0
            square.borderColor = Self.lineColour.cgColor
            square.isHidden = white && fill.cells[i] == nil
        }
    }

    func showAll() {
        still { for i in squares.indices { show(i) } }
    }

    private func show(_ i: Int) {
        let square = squares[i]
        guard let slot = fill.cells[i] else {
            square.backgroundColor = UIColor.white.cgColor
            return
        }
        if fill.filled[i] {
            square.contents = nil
            square.backgroundColor = UIColor(hex: fill.picture.colours[slot]).cgColor
        } else {
            square.backgroundColor = UIColor.white.cgColor
            square.contents = picture(slot, picked: slot == setup.selected)
        }
    }

    /// The square has its full colour at once; the little bounce comes on top of that.
    func pop(_ i: Int) {
        still { show(i) }
        let bounce = CASpringAnimation(keyPath: "transform.scale")
        bounce.fromValue = 1.3
        bounce.toValue = 1
        bounce.damping = 14
        bounce.stiffness = 420
        bounce.duration = 0.3
        above(squares[i], bounce, key: "pop")
    }

    /// A short side-to-side wiggle.
    func wiggle(_ i: Int) {
        let shake = CAKeyframeAnimation(keyPath: "transform.translation.x")
        shake.values = [0, 7, 0, -7, 0, 7, 0, -7, 0]
        shake.duration = 0.35
        above(squares[i], shake, key: "wiggle")
    }

    /// Runs the animation with the square on top of its neighbours.
    private func above(_ square: CALayer, _ move: CAAnimation, key: String) {
        let lift = CABasicAnimation(keyPath: "zPosition")
        lift.fromValue = 1
        lift.toValue = 1
        let both = CAAnimationGroup()
        both.animations = [move, lift]
        both.duration = move.duration
        lift.duration = move.duration
        square.add(both, forKey: key)
    }

    private func picture(_ slot: Int, picked: Bool) -> CGImage? {
        let key = slot * 2 + (picked ? 1 : 0)
        if let ready = pictures[key] { return ready }
        let hex = fill.picture.colours[slot]
        let colour = UIColor(hex: hex)
        let light = PixelPicture.isLight(hex)
        let side = setup.side
        let format = UIGraphicsImageRendererFormat()
        format.opaque = true
        format.scale = max(1, traitCollection.displayScale) * 2 // sharp when zoomed in
        let rect = CGRect(x: 0, y: 0, width: side, height: side)
        let image = UIGraphicsImageRenderer(size: rect.size, format: format).image { ctx in
            UIColor.white.setFill()
            ctx.fill(rect)
            if picked {
                colour.withAlphaComponent(light ? 0.45 : 0.18).setFill()
                ctx.cgContext.fill(rect)
            }
            let font = UIImage.SymbolConfiguration(pointSize: side * 0.42, weight: .bold)
            let tint = light ? UIColor(hex: Cartoon.inkHex).withAlphaComponent(0.65) : colour
            if let mark = UIImage(systemName: PixelShape.symbol(slot, filled: picked), withConfiguration: font)?
                .withTintColor(tint, renderingMode: .alwaysOriginal) {
                mark.draw(at: CGPoint(x: (side - mark.size.width) / 2, y: (side - mark.size.height) / 2))
            }
        }
        pictures[key] = image.cgImage
        return image.cgImage
    }
}
