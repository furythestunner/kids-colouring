import SwiftUI
import UIKit

// MARK: Word card (after the green check)

/// The picture's word in big letters. The letters light up one by one, the voice reads the word,
/// then the first letter hops until the child taps it. A wrong letter wiggles and says its name.
struct WordCard: View {
    let word: Word
    let onDone: () -> Void

    @State private var lit = 0
    @State private var ready = false
    @State private var hop = false
    @State private var wiggles: [Int: Int] = [:]
    @State private var finished = false
    @State private var tasks: [Task<Void, Never>] = []

    private static let colours = Cartoon.letters

    var body: some View {
        ZStack {
            Cartoon.ink.opacity(0.42).ignoresSafeArea()
            VStack(spacing: 30) {
                HStack(spacing: 10) {
                    ForEach(Array(word.letters.enumerated()), id: \.offset) { i, part in
                        Button { tap(i, part) } label: {
                            Text(part)
                                .font(.fredoka(word.letters.count > 7 ? 64 : 92, .bold))
                                .lineLimit(1)
                                .minimumScaleFactor(0.45)
                                .foregroundStyle(i < lit ? Self.colours[i % Self.colours.count] : Color(white: 0.82))
                                .padding(.horizontal, 6)
                                .background(
                                    RoundedRectangle(cornerRadius: 18)
                                        .stroke(Cartoon.sound, lineWidth: i == 0 && ready && !finished ? 6 : 0)
                                )
                                .scaleEffect(i == 0 && ready && hop && !finished ? 1.18 : 1)
                                .modifier(WiggleEffect(amount: CGFloat(wiggles[i] ?? 0)))
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("word-letter-\(i)")
                    }
                }
                .padding(.horizontal, 28)
                .padding(.vertical, 26)
                .cartoonPanel(radius: 36)
                .padding(.horizontal, 16)

                HStack(spacing: 30) {
                    RoundIconButton(symbol: "speaker.wave.2.fill", size: 72, fill: Cartoon.sound, label: "Hallgasd újra") {
                        guard !finished else { return }
                        Speech.say(Words.spoken(word.text)) {
                            guard !finished else { return }
                            if !ready && lit >= word.letters.count {
                                ready = true
                                withAnimation(.easeInOut(duration: 0.5).repeatForever()) { hop = true }
                            }
                        }
                    }
                    .accessibilityIdentifier("word-say")
                    RoundIconButton(symbol: "xmark", size: 60, fill: .gray, label: "Bezár") { close() }
                        .accessibilityIdentifier("word-close")
                }
            }
            .transition(.scale(scale: 0.7).combined(with: .opacity))
        }
        .onAppear(perform: start)
        .onDisappear { cancelTasks() }
    }

    private func cancelTasks() {
        for t in tasks { t.cancel() }
        tasks.removeAll()
    }

    private func start() {
        cancelTasks()
        let count = word.letters.count
        for i in 0..<count {
            let t = Task {
                let delay = UInt64((0.3 + 0.38 * Double(i)) * 1_000_000_000)
                do { try await Task.sleep(nanoseconds: delay) } catch { return }
                guard !Task.isCancelled, !finished else { return }
                withAnimation(.spring(response: 0.3)) { lit = i + 1 }
                Sound.dot(i)
            }
            tasks.append(t)
        }
        let speakTask = Task {
            let delay = UInt64((0.5 + 0.38 * Double(count)) * 1_000_000_000)
            do { try await Task.sleep(nanoseconds: delay) } catch { return }
            guard !Task.isCancelled, !finished else { return }
            Speech.say(Words.spoken(word.text)) {
                guard !finished else { return }
                ready = true
                withAnimation(.easeInOut(duration: 0.5).repeatForever()) { hop = true }
            }
        }
        tasks.append(speakTask)
    }

    private func tap(_ i: Int, _ part: String) {
        guard lit >= word.letters.count, !finished else { return }
        let name = Alphabet.letter(part)?.name ?? part.lowercased()
        if i == 0 {
            finished = true
            cancelTasks()
            Sound.twinkle.play()
            var left = false
            let leave = {
                guard !left else { return }
                left = true
                onDone()
            }
            Speech.say("\(name), mint \(Words.spoken(word.text))") { leave() }
            // Safety: if the voice never reports back, the card still goes away.
            let safety = Task {
                do { try await Task.sleep(nanoseconds: 3_500_000_000) } catch { return }
                guard !Task.isCancelled else { return }
                leave()
            }
            tasks.append(safety)
        } else {
            withAnimation(.linear(duration: 0.4)) { wiggles[i, default: 0] += 1 }
            Speech.say(name) {
                guard !finished else { return }
                if !ready && lit >= word.letters.count {
                    ready = true
                    withAnimation(.easeInOut(duration: 0.5).repeatForever()) { hop = true }
                }
            }
        }
    }

    private func close() {
        guard !finished else { return }
        finished = true
        cancelTasks()
        Speech.stop()
        onDone()
    }
}

/// A short side-to-side wiggle; each +1 plays it once.
struct WiggleEffect: GeometryEffect {
    var amount: CGFloat
    var animatableData: CGFloat {
        get { amount }
        set { amount = newValue }
    }

    func effectValue(size: CGSize) -> ProjectionTransform {
        ProjectionTransform(CGAffineTransform(translationX: 9 * sin(amount * .pi * 4), y: 0))
    }
}

// MARK: Blank paper picker

/// Five paper colours for free drawing on an empty sheet.
struct PaperPicker: View {
    let onPick: (String) -> Void
    let onClose: () -> Void

    private static let labels: [String: String] = [
        "white": "Fehér", "black": "Fekete", "blue": "Kék", "pink": "Rózsaszín", "yellow": "Sárga"
    ]

    var body: some View {
        ZStack {
            Cartoon.ink.opacity(0.42).ignoresSafeArea().onTapGesture(perform: onClose)
            HStack(spacing: 14) {
                ForEach(BlankPaper.papers) { paper in
                    Button { Sound.tap.play(); onPick(paper.id) } label: {
                        Color.clear.frame(width: 108, height: 148)
                    }
                    .buttonStyle(CartoonButtonStyle(fill: Color(uiColor: UIColor(hex: paper.hex)), radius: 18, edge: 6))
                    .accessibilityLabel(Self.labels[paper.id] ?? paper.id)
                    .accessibilityIdentifier("paper-\(paper.id)")
                }
            }
            .padding(20)
            .cartoonPanel(radius: 28)
            .transition(.scale(scale: 0.7).combined(with: .opacity))
        }
    }
}

// MARK: Scratch picture

/// A sheet covered in night sky; rubbing it off shows the picture in the character's real colours (rainbow bands when the sheet has no colour map).
struct ScratchView: View {
    @EnvironmentObject private var router: Router
    @EnvironmentObject private var library: ThemeLibrary
    @State private var pick: (theme: Theme, sheet: SheetInfo)?
    @State private var round = 0
    @State private var party: Celebration?
    @State private var revealed = false
    @State private var lineArt: CGImage?
    /// The sheet's real colours, ready to show under the cover (nil: rainbow bands instead).
    @State private var coloured: CGImage?
    @State private var ready = false

    var body: some View {
        ZStack {
            AppBackground()
            VStack(spacing: 16) {
                // Header row above the board so scrubbing the top-right corner never taps Back.
                HStack(spacing: 20) {
                    Spacer()
                    if revealed {
                        RoundIconButton(symbol: "arrow.right", size: 90, fill: Cartoon.done, label: "Következő") {
                            next()
                        }
                        .accessibilityIdentifier("scratch-next")
                        .transition(.scale.combined(with: .opacity))
                    }
                    RoundIconButton(symbol: "chevron.backward", fill: Cartoon.back, label: "Vissza") { router.tapBack() }
                        .accessibilityIdentifier("back")
                }
                .frame(height: 90)

                Group {
                    if let pick, ready, let line = lineArt {
                        ScratchHost(lineArt: line, picture: coloured) {
                            revealed = true
                            StickerBook.add("scratch:\(pick.sheet.id)")
                            Sound.fanfare.play()
                            party = Celebration.random()
                            Speech.praise(.drawing, interrupt: false)
                        }
                        .id(round)
                        // The board has exactly the sheet's shape, centred, in the same cartoon frame as the other screens.
                        .aspectRatio(ScratchSurface.aspect(of: line), contentMode: .fit)
                        // A new sheet replaces the old one at once: no fade, so no picture shows before its cover.
                        .transition(.identity)
                        .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
                        .accessibilityIdentifier("scratch-board")
                        .overlay(RoundedRectangle(cornerRadius: 28, style: .continuous).strokeBorder(Cartoon.ink, lineWidth: 3).allowsHitTesting(false))
                        .background(RoundedRectangle(cornerRadius: 28, style: .continuous).fill(Cartoon.ink).offset(x: 8, y: 8).allowsHitTesting(false))
                    } else {
                        ProgressView()
                            .scaleEffect(1.6)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .padding(.bottom, 8)
            }
            .padding(.horizontal, 28)
            .padding(.top, 20)
            .padding(.bottom, 16)

            if let party {
                CelebrationOverlay(party: party) { if self.party?.id == party.id { self.party = nil } }
                    .id(party.id)
            }
        }
        .toolbar(.hidden, for: .navigationBar)
        .animation(.spring(response: 0.35), value: revealed)
        .onAppear { if pick == nil { next() } }
        .task(id: round) { await prepare() }
    }

    /// Paints the picture in the character's real colours (off the main thread). Sheets without a colour map
    /// keep the rainbow bands.
    private func prepare() async {
        guard let pick else { return }
        let url = pick.theme.url(for: pick.sheet.image)
        let map = pick.sheet.colours
        let barrierURL = pick.sheet.barrier.map { pick.theme.url(for: $0) }
        let (line, image): (CGImage?, CGImage?) = await Task.detached(priority: .userInitiated) {
            guard let line = UIImage(contentsOfFile: url.path)?.cgImage else { return (nil, nil) }
            guard let map, !map.isEmpty else { return (line, nil) }
            let barrier = barrierURL.flatMap { UIImage(contentsOfFile: $0.path)?.cgImage }
            let painted = RegionMap.build(lineArt: line, barrier: barrier, sameColour: map, forPicture: true)?
                .colouredPicture(lineArt: line, colours: map)
            return (line, painted)
        }.value
        guard !Task.isCancelled else { return }
        lineArt = line
        coloured = image
        ready = true
    }

    /// A random character sheet (Disney, Bluey and the other downloaded themes), not the same as the last one.
    /// The simple built-in pictures come only when no character theme is on the iPad yet.
    private func next() {
        let characters = sheets(in: library.themes.filter { $0.group == .characters })
        let all = characters.isEmpty ? sheets(in: library.themes) : characters
        let choices = all.filter { $0.1.id != pick?.sheet.id }
        var t = Transaction(animation: nil)
        t.disablesAnimations = true
        withTransaction(t) {
            if let c = choices.randomElement() ?? all.randomElement() {
                pick = (c.0, c.1)
            }
            revealed = false
            ready = false
            coloured = nil
            round += 1
        }
    }

    private func sheets(in themes: [Theme]) -> [(Theme, SheetInfo)] {
        themes.flatMap { theme in theme.sheets.map { (theme, $0) } }
    }
}

private struct ScratchHost: UIViewRepresentable {
    let lineArt: CGImage
    let picture: CGImage?
    let onReveal: () -> Void

    func makeUIView(context: Context) -> ScratchSurface { ScratchSurface(lineArt: lineArt, colouredPicture: picture, onReveal: onReveal) }
    func updateUIView(_ uiView: ScratchSurface, context: Context) {}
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
    private static let doneShare = 0.75

    /// Height of the board bitmap for a sheet, 1024 wide.
    private static func boardHeight(of lineArt: CGImage) -> CGFloat {
        let ratio = CGFloat(lineArt.height) / CGFloat(max(lineArt.width, 1))
        return min(max((1024 * ratio).rounded(), 512), 1536)
    }

    /// Width over height of the board, for laying it out.
    static func aspect(of lineArt: CGImage) -> CGFloat { 1024 / boardHeight(of: lineArt) }

    init(lineArt: CGImage, colouredPicture: CGImage?, onReveal: @escaping () -> Void) {
        self.onReveal = onReveal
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
        layer.addSublayer(cover)
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        if let ctx {
            // Top-left based, like the touches.
            ctx.translateBy(x: 0, y: size.height)
            ctx.scaleBy(x: 1, y: -1)
            drawNightSky(ctx)
            cover.contents = ctx.makeImage()
        }
        // The picture stays hidden until the cover sits on top of it (first layout).
        picture.isHidden = true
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
        picture.isHidden = board.isEmpty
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
        if !Sound.scratch() { Sound.erase.play() }
    }

    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard let t = touches.first, let a = last, !done else { return }
        let p = sheetPoint(t)
        scratch(from: a, to: p)
        last = p
        _ = Sound.scratch()
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
        last = nil
        Sound.scrubEnd()
        flushCoverIfNeeded(force: true)
        checkDone()
    }

    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) {
        last = nil
        Sound.scrubEnd()
        flushCoverIfNeeded(force: true)
        checkDone()
    }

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
        let radius: CGFloat = 24 // a thin scratch: the picture takes a while to find
        ctx.saveGState()
        ctx.setBlendMode(.clear)
        ctx.setLineWidth(radius * 2)
        ctx.setLineCap(.round)
        ctx.move(to: a)
        ctx.addLine(to: b)
        ctx.strokePath()
        ctx.restoreGState()
        coverDirty = true
        flushCoverIfNeeded(force: false)
        movesSinceCheck += 1
        if movesSinceCheck >= 15 { checkDone() }
    }

    /// Counts the cover pixels that are really gone (every 8th pixel each way) and shows the picture
    /// when almost all of the night sky is scratched off.
    private func checkDone() {
        movesSinceCheck = 0
        guard !done, let ctx, let data = ctx.data else { return }
        let bytes = data.assumingMemoryBound(to: UInt8.self)
        let row = ctx.bytesPerRow
        let step = 8
        var total = 0, clear = 0
        for y in stride(from: step / 2, to: ctx.height, by: step) {
            for x in stride(from: step / 2, to: ctx.width, by: step) {
                total += 1
                if bytes[y * row + x * 4 + 3] < 128 { clear += 1 }
            }
        }
        if total > 0, Double(clear) / Double(total) >= Self.doneShare { reveal() }
    }

    private func reveal() {
        guard !done else { return }
        done = true
        CATransaction.begin()
        CATransaction.setAnimationDuration(0.8)
        cover.opacity = 0
        CATransaction.commit()
        onReveal()
    }

    /// Dark blue night with little stars and dots, so rubbing it feels like scratch art.
    private func drawNightSky(_ ctx: CGContext) {
        let colours = [UIColor(red: 0.10, green: 0.10, blue: 0.22, alpha: 1).cgColor,
                       UIColor(red: 0.20, green: 0.08, blue: 0.30, alpha: 1).cgColor]
        if let g = CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB), colors: colours as CFArray, locations: nil) {
            ctx.drawLinearGradient(g, start: .zero, end: CGPoint(x: size.width, y: size.height), options: [])
        }
        var rng = SystemRandomNumberGenerator()
        for _ in 0..<160 {
            let x = CGFloat.random(in: 0..<size.width, using: &rng), y = CGFloat.random(in: 0..<size.height, using: &rng)
            let r = CGFloat.random(in: 1.5...4.5, using: &rng)
            ctx.setFillColor(UIColor(white: 1, alpha: CGFloat.random(in: 0.3...0.9, using: &rng)).cgColor)
            ctx.fillEllipse(in: CGRect(x: x - r, y: y - r, width: 2 * r, height: 2 * r))
        }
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
