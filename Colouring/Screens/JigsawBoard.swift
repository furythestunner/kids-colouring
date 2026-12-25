import SwiftUI
import UIKit

/// The board and the tray of the grown-up puzzle. UIKit, because up to 192 pieces must move without a stutter.
struct JigsawBoard: UIViewRepresentable {
    let game: JigsawGame
    let art: JigsawArt
    let edgesOnly: Bool
    let trayOpen: Bool
    /// A new value zooms out.
    let zoomOut: Int
    @Binding var zoomed: Bool

    func makeUIView(context: Context) -> JigsawBoardView {
        let view = JigsawBoardView(game: game, art: art)
        view.onZoom = { now in if zoomed != now { zoomed = now } }
        view.zoomOutTick = zoomOut
        return view
    }

    func updateUIView(_ view: JigsawBoardView, context: Context) {
        view.edgesOnly = edgesOnly
        view.trayOpen = trayOpen
        view.zoomOutTick = zoomOut
    }
}

/// A piece leaves the tray when it is pulled towards the board, or after a short hold in any direction; along the
/// tray the finger scrolls. Near its place (checked first, also when the finger is already over the tray) an edge or corner piece snaps in and stays; an inner piece only when a
/// neighbour is already in its place (Balázs, 2026-12-23). Else it lies where it was put down, without a sign. A piece whose middle is over the tray goes back there.
/// The open tray covers the board and shows up to 100 pieces; it steps aside while a piece is dragged, then comes back. Two fingers zoom the board; one finger on an empty part moves it.
final class JigsawBoardView: UIView, UIScrollViewDelegate, UICollectionViewDataSource, UIGestureRecognizerDelegate {
    private let game: JigsawGame
    private let art: JigsawArt
    var onZoom: ((Bool) -> Void)?

    private let scroll = UIScrollView()
    /// Everything that zooms: the board, the placed pieces, then the loose ones on top.
    private let content = UIView()
    private let board = UIView()
    /// The whole picture; shows only when the puzzle is done.
    private let full = UIImageView()
    private let placedLayer = UIView()
    private let looseLayer = UIView()
    /// The place of the narrow tray. It stays under the open tray, so a piece can always go back there.
    private let strip = UIView()
    private let trayLayout = UICollectionViewFlowLayout()
    private lazy var tray = UICollectionView(frame: .zero, collectionViewLayout: trayLayout)
    private var pieceViews: [Int: UIImageView] = [:]
    /// The pieces the tray shows now.
    private var shown: [Int] = []
    private var laidOut = CGSize.zero

    private struct Lift {
        let piece: Int
        let fromTray: Bool
        let view: UIImageView
        /// From the finger to the middle of the piece.
        let grip: CGSize
    }
    private var lift: Lift?
    /// The open tray that is about to come back.
    private var trayReturn: DispatchWorkItem?
    private lazy var trayPan = UIPanGestureRecognizer(target: self, action: #selector(moveFromTray))
    private lazy var trayHold = UILongPressGestureRecognizer(target: self, action: #selector(moveFromTray))
    private lazy var loosePan = UIPanGestureRecognizer(target: self, action: #selector(moveLoose))
    /// A finger hides a small piece, so the piece floats above it. A pencil does not.
    private var raise: CGFloat = 40

    var edgesOnly = false {
        didSet { if edgesOnly != oldValue { fillTray(); tray.setContentOffset(.zero, animated: false) } }
    }
    var trayOpen = false {
        didSet {
            guard trayOpen != oldValue, laidOut != .zero else { return }
            endLift(giveUp: true)
            layoutTray()
            tray.setContentOffset(.zero, animated: false)
        }
    }
    var zoomOutTick = 0 {
        didSet { if zoomOutTick != oldValue { scroll.setZoomScale(1, animated: true) } }
    }

    init(game: JigsawGame, art: JigsawArt) {
        self.game = game
        self.art = art
        super.init(frame: .zero)
        let ink = UIColor(Cartoon.ink)

        scroll.delegate = self
        scroll.minimumZoomScale = 1
        scroll.maximumZoomScale = 4
        scroll.bounces = false
        scroll.bouncesZoom = false
        scroll.showsHorizontalScrollIndicator = false
        scroll.showsVerticalScrollIndicator = false
        scroll.contentInsetAdjustmentBehavior = .never
        addSubview(scroll)
        scroll.addSubview(content)
        board.backgroundColor = .white
        board.layer.borderColor = ink.cgColor
        board.layer.borderWidth = 3
        board.isAccessibilityElement = true
        board.accessibilityIdentifier = "jigsaw-board"
        board.accessibilityLabel = game.source.sheetID
        board.accessibilityValue = "\(art.cols)x\(art.rows)"
        content.addSubview(board)
        full.image = art.full
        full.alpha = 0
        full.isUserInteractionEnabled = false
        content.addSubview(full)
        content.addSubview(placedLayer)
        content.addSubview(looseLayer)

        strip.backgroundColor = UIColor(hex: 0xFFE7B8)
        strip.layer.cornerRadius = 22
        strip.layer.borderWidth = 3
        strip.layer.borderColor = ink.cgColor
        addSubview(strip)
        tray.dataSource = self
        tray.register(TrayCell.self, forCellWithReuseIdentifier: "piece")
        tray.backgroundColor = UIColor(hex: 0xFFE7B8)
        tray.layer.cornerRadius = 22
        tray.layer.borderWidth = 3
        tray.layer.borderColor = ink.cgColor
        tray.contentInsetAdjustmentBehavior = .never
        tray.accessibilityIdentifier = "jigsaw-tray"
        addSubview(tray)

        trayHold.minimumPressDuration = 0.25
        for recognizer in [trayPan, loosePan] { recognizer.maximumNumberOfTouches = 1 }
        for recognizer in [trayPan, trayHold, loosePan] as [UIGestureRecognizer] { recognizer.delegate = self }
        tray.addGestureRecognizer(trayPan)
        tray.addGestureRecognizer(trayHold)
        tray.panGestureRecognizer.require(toFail: trayPan)
        content.addGestureRecognizer(loosePan)
        scroll.panGestureRecognizer.require(toFail: loosePan)

        for piece in game.placed.sorted() { placedLayer.addSubview(pieceView(piece)) }
        for item in game.loose { looseLayer.addSubview(pieceView(item.piece)) }
        shown = game.tray
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    // MARK: Layout

    private var wide: Bool { bounds.width > bounds.height }
    private var cell: CGSize { CGSize(width: board.frame.width / CGFloat(art.cols), height: board.frame.height / CGFloat(art.rows)) }
    private var pieceSize: CGSize {
        let margin = 2 * art.margin * board.frame.width
        return CGSize(width: cell.width + margin, height: cell.height + margin)
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        guard bounds.size != laidOut, bounds.width > 260, bounds.height > 260 else { return }
        laidOut = bounds.size
        endLift(giveUp: true)
        let thick: CGFloat = 210, gap: CGFloat = 16
        scroll.setZoomScale(1, animated: false)
        if wide {
            scroll.frame = CGRect(x: 0, y: 0, width: bounds.width - thick - gap, height: bounds.height)
            strip.frame = CGRect(x: bounds.width - thick, y: 0, width: thick, height: bounds.height)
        } else {
            scroll.frame = CGRect(x: 0, y: 0, width: bounds.width, height: bounds.height - thick - gap)
            strip.frame = CGRect(x: 0, y: bounds.height - thick, width: bounds.width, height: thick)
        }
        layoutTray()

        content.frame = CGRect(origin: .zero, size: scroll.bounds.size)
        scroll.contentSize = content.frame.size
        scroll.contentOffset = .zero
        let space = content.bounds
        let w = min(space.width, space.height * art.aspect), h = w / art.aspect
        board.frame = CGRect(x: (space.width - w) / 2, y: (space.height - h) / 2, width: w, height: h)
        full.frame = board.frame
        placedLayer.frame = space
        looseLayer.frame = space
        for piece in game.placed { settle(piece, at: home(piece)) }
        for item in game.loose { settle(item.piece, at: point(item)) }
    }

    /// Narrow: 2 pieces side by side, or 3 smaller ones when there are many (about 27 show at once). Open: a grid over
    /// the board, nearly all 48 pieces or about half of 192.
    private func layoutTray() {
        trayReturn?.cancel()
        tray.frame = trayOpen ? bounds : strip.frame
        tray.alpha = 1
        trayLayout.scrollDirection = wide || trayOpen ? .vertical : .horizontal
        let count = art.pieces.count
        let side: CGFloat = trayOpen ? (count > 150 ? 72 : count > 60 ? 84 : 104) : (count > 60 ? 62 : 94)
        trayLayout.itemSize = CGSize(width: side, height: side)
        trayLayout.minimumLineSpacing = 4
        trayLayout.minimumInteritemSpacing = 4
        trayLayout.sectionInset = UIEdgeInsets(top: 8, left: 8, bottom: 8, right: 8)
        trayLayout.invalidateLayout()
    }

    /// Until then the tray takes no touch (its alpha is 0), so the piece just put down can be moved again.
    private func showTray(after delay: Double) {
        let work = DispatchWorkItem { [weak self] in
            UIView.animate(withDuration: 0.2, delay: 0, options: .allowUserInteraction) { self?.tray.alpha = 1 }
        }
        trayReturn = work
        DispatchQueue.main.asyncAfter(deadline: .now() + delay, execute: work)
    }

    private func home(_ piece: Int) -> CGPoint {
        CGPoint(x: board.frame.minX + cell.width * (CGFloat(piece % art.cols) + 0.5),
                y: board.frame.minY + cell.height * (CGFloat(piece / art.cols) + 0.5))
    }

    /// A loose piece may lie beside the board; after a turn of the iPad it stays inside the screen.
    private func point(_ item: JigsawSave.Loose) -> CGPoint {
        inside(CGPoint(x: board.frame.minX + board.frame.width * item.x, y: board.frame.minY + board.frame.height * item.y))
    }

    private func inside(_ p: CGPoint) -> CGPoint {
        let area = content.bounds.insetBy(dx: cell.width / 2, dy: cell.height / 2)
        return CGPoint(x: min(max(p.x, area.minX), area.maxX), y: min(max(p.y, area.minY), area.maxY))
    }

    private func settle(_ piece: Int, at p: CGPoint) {
        let view = pieceView(piece)
        view.bounds = CGRect(origin: .zero, size: pieceSize)
        view.center = p
    }

    private func pieceView(_ piece: Int) -> UIImageView {
        if let view = pieceViews[piece] { return view }
        let view = UIImageView(image: art.pieces[piece])
        view.layer.minificationFilter = .trilinear
        pieceViews[piece] = view
        return view
    }

    // MARK: Tray

    private func fillTray() {
        shown = edgesOnly ? game.tray.filter(art.isEdge) : game.tray
        tray.reloadData()
    }

    func collectionView(_ collectionView: UICollectionView, numberOfItemsInSection section: Int) -> Int { shown.count }

    func collectionView(_ collectionView: UICollectionView, cellForItemAt indexPath: IndexPath) -> UICollectionViewCell {
        let cell = collectionView.dequeueReusableCell(withReuseIdentifier: "piece", for: indexPath)
        let piece = shown[indexPath.item]
        if let cell = cell as? TrayCell {
            cell.picture.image = art.pieces[piece]
            cell.picture.alpha = lift?.piece == piece ? 0 : 1
        }
        cell.isAccessibilityElement = true
        cell.accessibilityIdentifier = "jigsaw-tray-\(piece)"
        return cell
    }

    private final class TrayCell: UICollectionViewCell {
        let picture = UIImageView()
        override init(frame: CGRect) {
            super.init(frame: frame)
            picture.contentMode = .scaleAspectFit
            picture.frame = contentView.bounds
            picture.autoresizingMask = [.flexibleWidth, .flexibleHeight]
            contentView.addSubview(picture)
        }
        required init?(coder: NSCoder) { fatalError("not used") }
    }

    // MARK: Touch

    func gestureRecognizer(_ recognizer: UIGestureRecognizer, shouldReceive touch: UITouch) -> Bool {
        if lift == nil { raise = touch.type == .pencil ? 0 : 40 }
        return true
    }

    override func gestureRecognizerShouldBegin(_ recognizer: UIGestureRecognizer) -> Bool {
        guard lift == nil, !game.finished else { return false }
        switch recognizer {
        case trayPan:
            // Towards the board, more than along the tray. The open tray scrolls up and down: sideways takes a piece.
            let move = trayPan.translation(in: self)
            let towards = trayOpen ? abs(move.x) : wide ? -move.x : -move.y
            let along = abs(wide || trayOpen ? move.y : move.x)
            return towards > along && trayPiece(at: start(of: trayPan, in: tray)) != nil
        case trayHold:
            return trayPiece(at: trayHold.location(in: tray)) != nil
        case loosePan:
            return loosePiece(at: start(of: loosePan, in: content)) != nil
        default:
            return true
        }
    }

    /// Where the finger went down: a pan begins only after a small move.
    private func start(of pan: UIPanGestureRecognizer, in view: UIView) -> CGPoint {
        let p = pan.location(in: view), move = pan.translation(in: view)
        return CGPoint(x: p.x - move.x, y: p.y - move.y)
    }

    private func trayPiece(at p: CGPoint) -> Int? {
        tray.indexPathForItem(at: p).map { shown[$0.item] }
    }

    /// The nearest loose piece under the finger; when zoomed out, a little around it too.
    private func loosePiece(at p: CGPoint) -> Int? {
        let reach = max(max(cell.width, cell.height) * 0.6, 22 / scroll.zoomScale)
        return game.loose.map { (piece: $0.piece, far: hypot(point($0).x - p.x, point($0).y - p.y)) }
            .filter { $0.far <= reach }
            .min { $0.far < $1.far }?.piece
    }

    @objc private func moveFromTray(_ recognizer: UIGestureRecognizer) {
        if recognizer.state == .began {
            let p = (recognizer as? UIPanGestureRecognizer).map { start(of: $0, in: tray) } ?? recognizer.location(in: tray)
            guard let piece = trayPiece(at: p) else { return }
            beginLift(piece, fromTray: true, at: recognizer.location(in: self), grip: .zero)
        } else {
            follow(recognizer)
        }
    }

    @objc private func moveLoose(_ recognizer: UIPanGestureRecognizer) {
        if recognizer.state == .began {
            let p = start(of: recognizer, in: content)
            guard let piece = loosePiece(at: p) else { return }
            let middle = pieceView(piece).center, zoom = scroll.zoomScale
            beginLift(piece, fromTray: false, at: recognizer.location(in: self),
                      grip: CGSize(width: (middle.x - p.x) * zoom, height: (middle.y - p.y) * zoom))
        } else {
            follow(recognizer)
        }
    }

    private func beginLift(_ piece: Int, fromTray: Bool, at finger: CGPoint, grip: CGSize) {
        guard lift == nil else { return }
        let view = UIImageView(image: art.pieces[piece])
        let zoom = scroll.zoomScale
        view.bounds = CGRect(x: 0, y: 0, width: pieceSize.width * zoom, height: pieceSize.height * zoom)
        view.layer.shadowColor = UIColor.black.cgColor
        view.layer.shadowOpacity = 0.35
        view.layer.shadowRadius = 5
        view.layer.shadowOffset = CGSize(width: 0, height: 4)
        view.center = CGPoint(x: finger.x + grip.width, y: finger.y + grip.height)
        addSubview(view)
        lift = Lift(piece: piece, fromTray: fromTray, view: view, grip: CGSize(width: grip.width, height: grip.height - raise))
        if fromTray { trayCell(piece)?.picture.alpha = 0 } else { pieceView(piece).isHidden = true }
        trayReturn?.cancel()
        if trayOpen { UIView.animate(withDuration: 0.15) { self.tray.alpha = 0 } }
        PackSound.pieceUp.play(else: .tap)
        UIView.animate(withDuration: 0.12, delay: 0, options: .beginFromCurrentState) { self.move(to: finger) }
    }

    private func trayCell(_ piece: Int) -> TrayCell? {
        shown.firstIndex(of: piece).flatMap { tray.cellForItem(at: IndexPath(item: $0, section: 0)) as? TrayCell }
    }

    private func move(to finger: CGPoint) {
        guard let lift else { return }
        lift.view.center = CGPoint(x: finger.x + lift.grip.width, y: finger.y + lift.grip.height)
    }

    private func follow(_ recognizer: UIGestureRecognizer) {
        switch recognizer.state {
        case .changed:
            move(to: recognizer.location(in: self))
        case .ended:
            move(to: recognizer.location(in: self))
            endLift(giveUp: false)
        case .cancelled, .failed:
            // iPadOS took the touch away (a palm, the edge of the screen): the piece stays where it was seen last.
            endLift(giveUp: false)
        default:
            break
        }
    }

    /// giveUp: the screen changes under the finger, so the piece goes back to where it came from.
    private func endLift(giveUp: Bool) {
        guard let lift else { return }
        self.lift = nil
        lift.view.removeFromSuperview()
        let piece = lift.piece
        // The open tray comes back after a moment, so the piece on the board is seen first.
        defer {
            if trayOpen, !game.finished { showTray(after: giveUp ? 0 : 0.7) }
        }
        // The piece counts, not the finger: at the right or the bottom edge the finger is often over the tray already.
        let middle = lift.view.center
        let dropped = content.convert(middle, from: self), p = inside(dropped)
        let onStrip = strip.frame.contains(middle)
        // Over the tray only a piece whose place shows right beside it snaps (not one hidden under the tray when zoomed).
        let near = onStrip ? isNear(dropped, piece) && scroll.frame.contains(content.convert(home(piece), to: self)) : isNear(p, piece)
        let fits = near && game.canSnap(piece)
        let overTray = onStrip && !fits
        if giveUp || (lift.fromTray && overTray) {
            if lift.fromTray { trayCell(piece)?.picture.alpha = 1 } else { pieceView(piece).isHidden = false }
            return
        }
        if overTray {
            let next = trayPiece(at: tray.convert(middle, from: self))
            pieceViews.removeValue(forKey: piece)?.removeFromSuperview()
            game.putBack(piece, before: next)
            fillTray()
            return
        }
        let view = pieceView(piece)
        view.isHidden = false
        settle(piece, at: p)
        if fits {
            snap(piece)
            if game.finished { finish() }
        } else {
            looseLayer.addSubview(view)
            game.lay(piece, x: (p.x - board.frame.minX) / board.frame.width, y: (p.y - board.frame.minY) / board.frame.height)
        }
        if lift.fromTray, let index = shown.firstIndex(of: piece) {
            shown.remove(at: index)
            tray.performBatchUpdates { tray.deleteItems(at: [IndexPath(item: index, section: 0)]) }
        }
    }

    /// Near enough: a third of a piece, or 16 points on the screen when the pieces are tiny. The place of a corner or
    /// an edge piece is no secret, so those may be further off: 0.7 and half of a piece.
    private func isNear(_ p: CGPoint, _ piece: Int) -> Bool {
        let target = home(piece), small = min(cell.width, cell.height)
        let reach = art.isCorner(piece) ? small * 0.7 : art.isEdge(piece) ? small * 0.5
            : max(small * 0.33, min(small * 0.5, 16 / scroll.zoomScale))
        return hypot(p.x - target.x, p.y - target.y) <= reach
    }

    /// Locks the piece in its place. A loose neighbour that already lies right beside it snaps to it, and so on.
    private func snap(_ first: Int) {
        var waiting = [first]
        while let piece = waiting.popLast() {
            guard !game.placed.contains(piece) else { continue }
            let view = pieceView(piece), target = home(piece)
            placedLayer.addSubview(view)
            UIView.animate(withDuration: 0.15) { view.center = target }
            game.place(piece)
            let loose = Set(game.loose.map(\.piece))
            waiting += art.neighbours(piece).filter { loose.contains($0) && isNear(pieceView($0).center, $0) }
        }
        PackSound.pieceIn.play(else: .pop)
    }

    /// The whole picture, without its cut lines.
    private func finish() {
        scroll.setZoomScale(1, animated: true)
        content.bringSubviewToFront(full)
        UIView.animate(withDuration: 0.8, delay: 0.3) { self.full.alpha = 1 }
    }

    // MARK: Zoom

    func viewForZooming(in scrollView: UIScrollView) -> UIView? { scrollView === scroll ? content : nil }

    func scrollViewDidZoom(_ scrollView: UIScrollView) {
        guard scrollView === scroll else { return }
        let now = scroll.zoomScale > 1.02
        // Not in the middle of a SwiftUI update (a turn of the iPad zooms out during the layout).
        DispatchQueue.main.async { [weak self] in self?.onZoom?(now) }
    }
}
