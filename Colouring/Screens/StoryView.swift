import SwiftUI

/// One book of "Mese": a picture story with the two mascots. The voice reads the page, the child turns it. On three pages
/// the child colours something by tapping, and it stays in those colours on every later page.
/// A part left white is fine: the next page is always open. No score, no timer, no text on the screen.
struct StoryView: View {
    let story: Story
    @EnvironmentObject private var router: Router

    init(story: Story) {
        self.story = story
        _at = State(initialValue: StoryProgress.load(story))
    }

    private static let paints: [UInt32] = [0xEF7C78, 0xF9AE62, 0xFBD562, 0x9AD493, 0x79C9C0, 0x79B4EC, 0xB99AE6, 0xF9B9CB, 0xB98660, 0xFFFFFF]
    private static let paintNames = ["piros", "narancssárga", "sárga", "zöld", "türkiz", "kék", "lila", "rózsaszín", "barna", "fehér"]

    @State private var at: StoryProgress
    @State private var paint = 0
    /// The page that is coming while a page turns.
    @State private var coming: Int?
    /// How far the turning page is open: 0 lies flat, -90 stands on its edge.
    @State private var angle = 0.0
    @State private var turning: Task<Void, Never>?
    @State private var reading: Task<Void, Never>?

    private var pages: [Story.Page] { story.pages }

    private func page(_ n: Int) -> Story.Page { story.page(n, colours: at.colours) }

    private func isDone(_ n: Int) -> Bool { (page(n).areas ?? []).allSatisfy { at.colours[$0] != nil } }

    var body: some View {
        ZStack {
            Cartoon.background.ignoresSafeArea()
            book
            controls
        }
        .toolbar(.hidden, for: .navigationBar)
        .onAppear { read(after: 0.6) }
        .onDisappear {
            turning?.cancel()
            reading?.cancel()
            Speech.stop()
        }
    }

    // MARK: Book

    /// Lying iPad: the page fills the screen. Standing: the page lies across the middle.
    private var book: some View {
        GeometryReader { geo in
            let lying = geo.size.width >= geo.size.height
            let width = lying ? geo.size.width : geo.size.width - 40
            let height = lying ? geo.size.height : width * Story.size.height / Story.size.width
            let shape = RoundedRectangle(cornerRadius: lying ? 0 : 28, style: .continuous)
            // The lower page number lies on top and turns away (forward) or comes back (backward).
            let shown = [at.page, coming].compactMap { $0 }
            ZStack {
                ForEach(shown, id: \.self) { n in
                    StoryPageView(page: page(n), colours: at.colours, done: isDone(n)) { fill($0) }
                        .clipShape(shape)
                        .overlay { if !lying { shape.strokeBorder(Cartoon.ink, lineWidth: 4) } }
                        .rotation3DEffect(.degrees(coming != nil && n == shown.min() ? angle : 0), axis: (x: 0, y: 1, z: 0),
                                          anchor: .leading, perspective: 0.4)
                        .zIndex(Double(-n))
                }
            }
            .frame(width: width, height: height)
            .allowsHitTesting(coming == nil)
            .accessibilityElement(children: .ignore)
            .accessibilityIdentifier("story-page")
            .accessibilityLabel(page(at.page).say)
            .accessibilityValue("\(at.page + 1)/\(at.colours.count)")
            .position(x: geo.size.width / 2, y: geo.size.height * (lying ? 0.5 : 0.45))
        }
        .ignoresSafeArea()
    }

    // MARK: Buttons

    private var controls: some View {
        VStack {
            HStack(alignment: .center) {
                Button { Sound.tap.play(); read() } label: {
                    IconGlyph(symbol: "speaker.wave.2.fill", size: 52)
                        .frame(width: 72, height: 72)
                }
                .buttonStyle(CartoonButtonStyle(fill: Cartoon.sound, radius: 24))
                .accessibilityLabel("Hallgasd újra")
                .accessibilityIdentifier("story-say")
                HStack(spacing: 10) {
                    ForEach(pages.indices, id: \.self) { n in
                        Circle()
                            .fill(n == at.page ? Cartoon.selected : Color.white.opacity(n < at.page ? 1 : 0.5))
                            .overlay(Circle().strokeBorder(Cartoon.ink, lineWidth: 2.5))
                            .frame(width: n == at.page ? 21 : 16, height: n == at.page ? 21 : 16)
                    }
                }
                .padding(.leading, 14)
                .accessibilityHidden(true)
                Spacer()
                RoundIconButton(symbol: "chevron.backward", fill: Cartoon.back, label: "Vissza") { Speech.stop(); router.tapBack() }
                    .accessibilityIdentifier("back")
            }
            .padding(.top, 20)
            Spacer()
            HStack(alignment: .bottom, spacing: 16) {
                turnButton(symbol: "play.fill", flipped: true, fill: .white, label: "Előző lap", id: "story-prev") { turn(to: at.page - 1) }
                    .opacity(at.page > 0 ? 1 : 0)
                    .disabled(at.page == 0)
                // One child takes all the width between the buttons, so the paints know how much room they have.
                Group { if page(at.page).areas != nil { palette } else { Color.clear.frame(height: 1) } }
                    .frame(maxWidth: .infinity)
                if at.page < pages.count - 1 {
                    Pulse(on: isDone(at.page)) {
                        turnButton(symbol: "play.fill", fill: Cartoon.done, label: "Következő lap", id: "story-next") { turn(to: at.page + 1) }
                    }
                } else {
                    turnButton(symbol: "arrow.counterclockwise", fill: Cartoon.done, label: "Újra", id: "story-again") { turn(to: 0) }
                }
            }
            .padding(.bottom, 20)
        }
        .padding(.horizontal, 28)
    }

    private func turnButton(symbol: String, flipped: Bool = false, fill: Color, label: String, id: String,
                            action: @escaping () -> Void) -> some View {
        Button { PackSound.page.play(else: .tap); action() } label: {
            IconGlyph(symbol: symbol, size: 50)
                .scaleEffect(x: flipped ? -1 : 1)
                .frame(width: 72, height: 72)
        }
        .buttonStyle(CartoonButtonStyle(fill: fill, radius: 24))
        .accessibilityLabel(label)
        .accessibilityIdentifier(id)
    }

    /// One row of paints on a lying iPad, two rows on a standing one.
    private var palette: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 12) { ForEach(Self.paints.indices, id: \.self, content: pot) }
                .padding(.horizontal, 16)
                .padding(.vertical, 8)
                .modifier(Tray())
            VStack(spacing: 6) {
                HStack(spacing: 14) { ForEach(0..<5, id: \.self, content: pot) }
                HStack(spacing: 14) { ForEach(5..<10, id: \.self, content: pot) }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
            .modifier(Tray())
        }
    }

    private func pot(_ i: Int) -> some View {
        let on = i == paint
        return Button { Sound.colour.play(); paint = i } label: {
            Circle()
                .fill(Color(rgb: Self.paints[i]))
                .overlay(Circle().strokeBorder(Cartoon.ink, lineWidth: 3))
                .padding(on ? 4 : 0)
                .background(Circle().fill(on ? Cartoon.ink : .clear))
                .frame(width: 58, height: 58)
                .scaleEffect(on ? 1.12 : 0.92)
                .offset(y: on ? -8 : 0)
                .contentShape(Circle())
                .animation(.spring(response: 0.25, dampingFraction: 0.6), value: on)
        }
        .buttonStyle(PressableStyle())
        .accessibilityLabel(Self.paintNames[i])
        .accessibilityIdentifier("story-paint-\(i)")
        .accessibilityAddTraits(on ? .isSelected : [])
    }

    // MARK: Story

    private func fill(_ area: String) {
        guard coming == nil else { return }
        let before = isDone(at.page)
        at.colours[area] = Self.paints[paint]
        at.save(story)
        if !before, isDone(at.page) { Sound.twinkle.play() } else { Sound.fill.play() }
    }

    private func read(after seconds: Double = 0) {
        reading?.cancel()
        reading = Task { @MainActor in
            if seconds > 0 { do { try await Task.sleep(nanoseconds: UInt64(seconds * 1_000_000_000)) } catch { return } }
            guard pages.indices.contains(at.page) else { return }
            // The first page starts with the title of the book.
            Speech.say((at.page == 0 ? story.title + ". " : "") + page(at.page).say)
        }
    }

    /// Turns to page `n`. From the last page to the first one the book is new again: nothing is coloured.
    private func turn(to n: Int) {
        guard coming == nil, n != at.page, pages.indices.contains(n) else { return }
        let back = n < at.page
        let restart = n == 0 && at.page == pages.count - 1
        reading?.cancel()
        Speech.stop()
        angle = back ? -90 : 0
        coming = n
        turning = Task { @MainActor in
            do {
                try await Task.sleep(nanoseconds: 50_000_000) // the new page is on the screen before anything moves
                withAnimation(back ? .easeOut(duration: 0.6) : .easeIn(duration: 0.6)) { angle = back ? 0 : -90 }
                try await Task.sleep(nanoseconds: 620_000_000)
            } catch { return }
            at.page = n
            coming = nil
            angle = 0
            if restart { at.colours = [:] }
            at.save(story)
            if n == pages.count - 1 { Sound.twinkle.play() }
            read(after: 0.2)
        }
    }
}

/// One page of the story: its layers on top of each other, as big as fits, in the middle.
struct StoryPageView: View {
    let page: Story.Page
    let colours: [String: UInt32]
    /// Everything on this page is coloured (the star smiles).
    let done: Bool
    /// A book cover: nothing moves on it and a tap goes to the book.
    var cover = false
    var onArea: (String) -> Void = { _ in }

    @Environment(\.accessibilityReduceMotion) private var still
    @State private var hopping: Int?

    var body: some View {
        GeometryReader { geo in
            let k = min(geo.size.width / Story.size.width, geo.size.height / Story.size.height)
            let corner = CGPoint(x: (geo.size.width - Story.size.width * k) / 2, y: (geo.size.height - Story.size.height * k) / 2)
            ZStack {
                page.sky.color
                ForEach(page.layers.indices, id: \.self) { i in
                    let layer = page.layers[i]
                    Canvas { context, _ in
                        context.translateBy(x: corner.x, y: corner.y)
                        context.scaleBy(x: k, y: k)
                        for item in layer.items { draw(item, in: context) }
                    }
                    .modifier(Floating(on: layer.move != nil && !still && !cover, seconds: layer.move == .slow ? 3.2 : 2.4))
                    .offset(y: hopping == i ? -26 * k : 0)
                }
            }
            .contentShape(Rectangle())
            .onTapGesture { p in tap(CGPoint(x: (p.x - corner.x) / k, y: (p.y - corner.y) / k)) }
            .allowsHitTesting(!cover)
        }
        .clipped()
    }

    private func draw(_ item: Story.Item, in base: GraphicsContext) {
        if let face = item.when, face != (done ? .happy : .sad) { return }
        var context = base
        if let path = item.d?.path {
            context.opacity = item.alpha ?? 1
            if let within = item.within { context.clip(to: within.path) }
            if item.area != nil {
                context.fill(path, with: .color(Color(rgb: item.paint(colours))))
            } else if let fill = item.fill {
                context.fill(path, with: .color(fill.color))
            }
            if let line = item.line, line > 0 {
                let style = StrokeStyle(lineWidth: line, lineCap: .round, lineJoin: .round, dash: item.dash ?? [])
                context.stroke(path, with: .color(item.ink?.color ?? Cartoon.ink), style: style)
            }
        } else if let name = item.image, let rect = item.rect.flatMap(CGRect.init(numbers:)) {
            if let clip = item.clip.flatMap(CGRect.init(numbers:)) { context.clip(to: Path(clip)) }
            if item.flip == true {
                context.translateBy(x: 2 * rect.midX, y: 0)
                context.scaleBy(x: -1, y: 1)
            }
            context.draw(Image(name), in: rect)
        } else if let g = item.glow, g.count == 3 {
            let middle = CGPoint(x: g[0], y: g[1])
            let light = Color(rgb: 0xFFF1A8)
            let gradient = Gradient(stops: [.init(color: light.opacity(0.95), location: 0.25), .init(color: light.opacity(0), location: 1)])
            context.fill(Path(ellipseIn: CGRect(x: g[0] - g[2], y: g[1] - g[2], width: 2 * g[2], height: 2 * g[2])),
                         with: .radialGradient(gradient, center: middle, startRadius: 0, endRadius: g[2]))
        }
    }

    /// Colours the one part under the finger, or makes the figure under it hop.
    private func tap(_ p: CGPoint) {
        if let areas = page.areas {
            let parts = page.layers.flatMap(\.items).filter { $0.area.map(areas.contains) ?? false }
            if let area = parts.last(where: { $0.covers(p) })?.area {
                onArea(area)
                return
            }
        }
        guard hopping == nil, let i = page.layers.indices.last(where: { page.layers[$0].tap == true && page.layers[$0].contains(p) }) else { return }
        PackSound.hop.play(else: .pop)
        withAnimation(.easeOut(duration: 0.18)) { hopping = i }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.18) {
            withAnimation(.spring(response: 0.3, dampingFraction: 0.5)) { hopping = nil }
        }
    }
}

/// Floats slowly up and down.
private struct Floating: ViewModifier {
    let on: Bool
    let seconds: Double
    @State private var up = false

    func body(content: Content) -> some View {
        content
            .offset(y: on ? (up ? -7 : 7) : 0)
            .animation(on ? .easeInOut(duration: seconds).repeatForever(autoreverses: true) : nil, value: up)
            .onAppear { up = on }
    }
}

/// Grows and shrinks a little while `on`, to show where to go next.
private struct Pulse<Content: View>: View {
    let on: Bool
    @ViewBuilder let content: Content
    @Environment(\.accessibilityReduceMotion) private var still
    @State private var big = false

    var body: some View {
        content
            .scaleEffect(big ? 1.1 : 1)
            .animation(big ? .easeInOut(duration: 0.9).repeatForever(autoreverses: true) : .easeOut(duration: 0.2), value: big)
            .onAppear { big = on && !still }
            .onChange(of: on) { _, now in big = now && !still }
    }
}

/// The white tray under the paints.
private struct Tray: ViewModifier {
    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: 26, style: .continuous)
        content.background(ZStack {
            shape.fill(Color(rgb: 0xFFFDF8))
            shape.strokeBorder(Cartoon.ink, lineWidth: 3)
        })
    }
}
