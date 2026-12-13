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

    private static let colours: [Color] = ([0xE53935, 0xFB8C00, 0x43A047, 0x1E88E5, 0x8E24AA, 0xEC407A] as [UInt32])
        .map { Color(uiColor: UIColor(hex: $0)) }

    var body: some View {
        ZStack {
            Color.black.opacity(0.3).ignoresSafeArea()
            VStack(spacing: 30) {
                HStack(spacing: 10) {
                    ForEach(Array(word.letters.enumerated()), id: \.offset) { i, part in
                        Button { tap(i, part) } label: {
                            Text(part)
                                .font(.system(size: word.letters.count > 7 ? 64 : 92, weight: .heavy, design: .rounded))
                                .foregroundStyle(i < lit ? Self.colours[i % Self.colours.count] : Color(white: 0.82))
                                .padding(.horizontal, 6)
                                .background(
                                    RoundedRectangle(cornerRadius: 18)
                                        .stroke(Color.orange, lineWidth: i == 0 && ready && !finished ? 6 : 0)
                                )
                                .scaleEffect(i == 0 && ready && hop && !finished ? 1.18 : 1)
                                .modifier(WiggleEffect(amount: CGFloat(wiggles[i] ?? 0)))
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("word-letter-\(i)")
                    }
                }
                .padding(.horizontal, 36)
                .padding(.vertical, 30)
                .background(RoundedRectangle(cornerRadius: 40, style: .continuous).fill(Color.white))
                .shadow(color: .black.opacity(0.2), radius: 12, y: 6)

                HStack(spacing: 30) {
                    RoundIconButton(symbol: "speaker.wave.2.fill", size: 72, fill: .blue) {
                        Speech.say(Words.spoken(word.text))
                    }
                    .accessibilityIdentifier("word-say")
                    RoundIconButton(symbol: "xmark", size: 60, fill: .gray) { close() }
                        .accessibilityIdentifier("word-close")
                }
            }
            .transition(.scale(scale: 0.7).combined(with: .opacity))
        }
        .onAppear(perform: start)
    }

    private func start() {
        let count = word.letters.count
        for i in 0..<count {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.3 + 0.38 * Double(i)) {
                withAnimation(.spring(response: 0.3)) { lit = i + 1 }
                Sound.dot(i)
            }
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5 + 0.38 * Double(count)) {
            Speech.say(Words.spoken(word.text)) {
                ready = true
                withAnimation(.easeInOut(duration: 0.5).repeatForever()) { hop = true }
            }
        }
    }

    private func tap(_ i: Int, _ part: String) {
        guard lit >= word.letters.count, !finished else { return }
        let name = Alphabet.letter(part)?.name ?? part.lowercased()
        if i == 0 {
            finished = true
            Sound.twinkle.play()
            var left = false
            let leave = {
                guard !left else { return }
                left = true
                onDone()
            }
            Speech.say("\(name), mint \(Words.spoken(word.text))") { leave() }
            // Safety: if the voice never reports back, the card still goes away.
            DispatchQueue.main.asyncAfter(deadline: .now() + 3.5) { leave() }
        } else {
            withAnimation(.linear(duration: 0.4)) { wiggles[i, default: 0] += 1 }
            Speech.say(name)
        }
    }

    private func close() {
        guard !finished else { return }
        finished = true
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

    var body: some View {
        ZStack {
            Color.black.opacity(0.3).ignoresSafeArea().onTapGesture(perform: onClose)
            HStack(spacing: 26) {
                ForEach(BlankPaper.papers) { paper in
                    Button { Sound.tap.play(); onPick(paper.id) } label: {
                        RoundedRectangle(cornerRadius: 18, style: .continuous)
                            .fill(Color(uiColor: UIColor(hex: paper.hex)))
                            .frame(width: 120, height: 90)
                            .overlay(RoundedRectangle(cornerRadius: 18).stroke(Color.black.opacity(0.15), lineWidth: 3))
                            .shadow(color: .black.opacity(0.15), radius: 4, y: 3)
                    }
                    .buttonStyle(PressableStyle())
                    .accessibilityIdentifier("paper-\(paper.id)")
                }
            }
            .padding(36)
            .background(RoundedRectangle(cornerRadius: 40).fill(Color.white))
            .transition(.scale(scale: 0.7).combined(with: .opacity))
        }
    }
}

// MARK: Sticker book

/// One sticker for each finished thing, in numbered slots of 20. Tapping a slot says its number.
struct StickerBookView: View {
    @EnvironmentObject private var router: Router
    @State private var count = StickerBook.count
    @State private var hops: [Int: Int] = [:]

    private let columns = Array(repeating: GridItem(.flexible(), spacing: 16), count: 5)

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 20) {
                RoundIconButton(symbol: "chevron.backward") { router.back() }
                    .accessibilityIdentifier("back")
                Spacer()
                Button { Speech.number(count) } label: {
                    HStack(spacing: 10) {
                        Image(systemName: "star.fill").foregroundStyle(.yellow)
                        Text("\(count)").foregroundStyle(Color(white: 0.25))
                    }
                    .font(.system(size: 44, weight: .heavy, design: .rounded))
                    .padding(.horizontal, 24)
                    .padding(.vertical, 8)
                    .background(Capsule().fill(Color.white))
                }
                .buttonStyle(PressableStyle())
                .accessibilityIdentifier("book-total")
            }
            .padding(.horizontal, 28)
            .padding(.top, 20)

            ScrollView {
                LazyVGrid(columns: columns, spacing: 16) {
                    ForEach(0..<slots, id: \.self) { i in
                        Button { tap(i) } label: { slot(i) }
                            .buttonStyle(PressableStyle())
                            .accessibilityIdentifier("book-\(i)")
                    }
                }
                .padding(28)
            }
        }
        .background(AppBackground())
        .toolbar(.hidden, for: .navigationBar)
        .onAppear { count = StickerBook.count }
    }

    /// Whole pages of 20, always with room for the next sticker.
    private var slots: Int { (count / 20 + 1) * 20 }

    private func slot(_ i: Int) -> some View {
        let filled = i < count
        return ZStack(alignment: .bottomTrailing) {
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .fill(filled ? Color.white : Color.white.opacity(0.45))
                .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .stroke(Color.white, style: StrokeStyle(lineWidth: 3, dash: filled ? [] : [8, 6])))
            if filled {
                Text(StickerBook.emoji(i))
                    .font(.system(size: 64))
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .modifier(WiggleEffect(amount: CGFloat(hops[i] ?? 0)))
            }
            Text("\(i + 1)")
                .font(.system(size: filled ? 22 : 36, weight: .heavy, design: .rounded))
                .foregroundStyle(filled ? Color.white : Color(white: 0.55))
                .frame(width: filled ? 38 : nil, height: filled ? 38 : nil)
                .background(Circle().fill(filled ? Color.orange : Color.clear))
                .frame(maxWidth: filled ? nil : .infinity, maxHeight: filled ? nil : .infinity)
                .padding(6)
        }
        .aspectRatio(1, contentMode: .fit)
    }

    private func tap(_ i: Int) {
        Speech.number(i + 1)
        if i < count {
            Sound.pop.play()
            withAnimation(.linear(duration: 0.4)) { hops[i, default: 0] += 1 }
        }
    }
}

// MARK: Scratch picture

/// A sheet covered in night sky; rubbing it off shows the picture in rainbow colours.
struct ScratchView: View {
    @EnvironmentObject private var router: Router
    @EnvironmentObject private var library: ThemeLibrary
    @State private var pick: (theme: Theme, sheet: SheetInfo)?
    @State private var round = 0
    @State private var party: Celebration?
    @State private var revealed = false

    var body: some View {
        ZStack {
            AppBackground()
            HStack(spacing: 20) {
                VStack {
                    RoundIconButton(symbol: "chevron.backward") { router.back() }
                        .accessibilityIdentifier("back")
                    Spacer()
                }
                .frame(width: 84)

                if let pick, let line = UIImage(contentsOfFile: pick.theme.url(for: pick.sheet.image).path)?.cgImage {
                    ScratchHost(lineArt: line) {
                        revealed = true
                        StickerBook.add("scratch:\(pick.sheet.id)")
                        Sound.fanfare.play()
                        party = Celebration.random()
                    }
                    .id(round)
                    .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
                    .accessibilityIdentifier("scratch-board")
                } else {
                    Spacer()
                }

                VStack {
                    Spacer()
                    if revealed {
                        RoundIconButton(symbol: "arrow.right", size: 90, fill: Color(red: 0.25, green: 0.72, blue: 0.35)) {
                            next()
                        }
                        .accessibilityIdentifier("scratch-next")
                        .transition(.scale.combined(with: .opacity))
                    }
                }
                .frame(width: 100)
            }
            .padding(20)

            if let party {
                CelebrationOverlay(party: party) { if self.party?.id == party.id { self.party = nil } }
                    .id(party.id)
            }
        }
        .toolbar(.hidden, for: .navigationBar)
        .animation(.spring(response: 0.35), value: revealed)
        .onAppear { if pick == nil { next() } }
    }

    /// A random simple sheet, not the same as the last one.
    private func next() {
        let all = library.themes.filter { $0.group == .basic }.flatMap { theme in theme.sheets.map { (theme, $0) } }
        let choices = all.filter { $0.1.id != pick?.sheet.id }
        if let c = choices.randomElement() ?? all.randomElement() {
            pick = (c.0, c.1)
        }
        revealed = false
        round += 1
    }
}

private struct ScratchHost: UIViewRepresentable {
    let lineArt: CGImage
    let onReveal: () -> Void

    func makeUIView(context: Context) -> ScratchSurface { ScratchSurface(lineArt: lineArt, onReveal: onReveal) }
    func updateUIView(_ uiView: ScratchSurface, context: Context) {}
}

/// The picture underneath and a cover bitmap on top; the finger clears the cover.
final class ScratchSurface: UIView {
    private let onReveal: () -> Void
    private let picture = CALayer()
    private let cover = CALayer()
    private let ctx: CGContext?
    private let size = CGSize(width: 1024, height: 768)
    private var last: CGPoint?
    private var cleared = Set<Int>()
    private var done = false
    private let grid = (cols: 32, rows: 24)

    init(lineArt: CGImage, onReveal: @escaping () -> Void) {
        self.onReveal = onReveal
        ctx = CGContext(data: nil, width: 1024, height: 768, bitsPerComponent: 8, bytesPerRow: 1024 * 4,
                        space: CGColorSpace(name: CGColorSpace.sRGB)!,
                        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
        super.init(frame: .zero)
        backgroundColor = .white
        isMultipleTouchEnabled = false
        picture.contents = Self.rainbowPicture(lineArt: lineArt, size: size)
        picture.contentsGravity = .resizeAspect
        cover.contentsGravity = .resizeAspect
        layer.addSublayer(picture)
        layer.addSublayer(cover)
        if let ctx {
            // Top-left based, like the touches.
            ctx.translateBy(x: 0, y: size.height)
            ctx.scaleBy(x: 1, y: -1)
            drawNightSky(ctx)
            cover.contents = ctx.makeImage()
        }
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
        CATransaction.commit()
    }

    /// The 4:3 sheet, fitted into the view.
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
        Sound.erase.play()
    }

    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard let t = touches.first, let a = last, !done else { return }
        let p = sheetPoint(t)
        scratch(from: a, to: p)
        last = p
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) { last = nil }
    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) { last = nil }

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
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        cover.contents = ctx.makeImage()
        CATransaction.commit()
        // Mark the grid cells the finger went over; most of them cleared shows the whole picture.
        let cw = size.width / CGFloat(grid.cols), ch = size.height / CGFloat(grid.rows)
        let steps = max(1, Int(hypot(b.x - a.x, b.y - a.y) / 10))
        for k in 0...steps {
            let t = CGFloat(k) / CGFloat(steps)
            let x = a.x + (b.x - a.x) * t, y = a.y + (b.y - a.y) * t
            let c0 = max(0, Int((x - radius) / cw)), c1 = min(grid.cols - 1, Int((x + radius) / cw))
            let r0 = max(0, Int((y - radius) / ch)), r1 = min(grid.rows - 1, Int((y + radius) / ch))
            guard c0 <= c1, r0 <= r1 else { continue }
            for r in r0...r1 { for c in c0...c1 { cleared.insert(r * grid.cols + c) } }
        }
        if cleared.count > grid.cols * grid.rows * 62 / 100 { reveal() }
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
