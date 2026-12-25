import SwiftUI

/// "Színkeverő": a painting lost its colours. The cat shows the colour it needs next; the child taps two of the five
/// paints, they pour into the bowl, swirl, and become a new colour. A colour the painting still needs flows to its place;
/// any other one shows itself and the bowl empties. Five colours: the painting is done, the mascots celebrate, and the next
/// painting comes. No score, no penalty, no timer.
struct ColourMixView: View {
    @EnvironmentObject private var router: Router

    enum Paint: String, CaseIterable {
        case red, yellow, blue, white, black

        var colour: UInt32 {
            switch self {
            case .red: return 0xEF7C78
            case .yellow: return 0xFBD562
            case .blue: return 0x79B4EC
            case .white: return 0xFFFFFF
            case .black: return 0x5A4E57
            }
        }

        var name: String {
            switch self {
            case .red: return "piros"
            case .yellow: return "sárga"
            case .blue: return "kék"
            case .white: return "fehér"
            case .black: return "fekete"
            }
        }
    }

    /// What two different paints give, as real paint does. The same paint twice stays itself (nil here).
    enum Mix: CaseIterable {
        case orange, green, purple, pink, lightYellow, lightBlue, darkRed, olive, darkBlue, grey

        var paints: Set<Paint> {
            switch self {
            case .orange: return [.red, .yellow]
            case .green: return [.yellow, .blue]
            case .purple: return [.red, .blue]
            case .pink: return [.red, .white]
            case .lightYellow: return [.yellow, .white]
            case .lightBlue: return [.blue, .white]
            case .darkRed: return [.red, .black]
            case .olive: return [.yellow, .black]
            case .darkBlue: return [.blue, .black]
            case .grey: return [.white, .black]
            }
        }

        var colour: UInt32 {
            switch self {
            case .orange: return 0xF9AE62
            case .green: return 0x9AD493
            case .purple: return 0xB99AE6
            case .pink: return 0xF9B9CB
            case .lightYellow: return 0xFDEFB0
            case .lightBlue: return 0xC3E2FA
            case .darkRed: return 0xB5545F
            case .olive: return 0xB3AB5E
            case .darkBlue: return 0x5479B5
            case .grey: return 0xBDB8BE
            }
        }

        var name: String {
            switch self {
            case .orange: return "narancssárga"
            case .green: return "zöld"
            case .purple: return "lila"
            case .pink: return "rózsaszín"
            case .lightYellow: return "világossárga"
            case .lightBlue: return "világoskék"
            case .darkRed: return "bordó"
            case .olive: return "olajzöld"
            case .darkBlue: return "sötétkék"
            case .grey: return "szürke"
            }
        }

        static func of(_ a: Paint, _ b: Paint) -> Mix? { allCases.first { $0.paints == [a, b] } }
    }

    /// One uncoloured part of a painting: its picture (`mix_<scene>_<id>`), its colour and its middle on the 600 x 420 painting.
    struct Part {
        let id: String
        let mix: Mix
        let middle: CGPoint
    }

    struct Painting {
        let id: String
        let parts: [Part]
    }

    /// Drawn by tools/draw_colour_mix.py. Each of the ten mixes is in at least one painting.
    static let scenes: [Painting] = [
        Painting(id: "farm", parts: [
            Part(id: "roof", mix: .orange, middle: CGPoint(x: 210, y: 175)),
            Part(id: "hill", mix: .green, middle: CGPoint(x: 300, y: 385)),
            Part(id: "balloon", mix: .purple, middle: CGPoint(x: 450, y: 95)),
            Part(id: "pig", mix: .pink, middle: CGPoint(x: 420, y: 325)),
            Part(id: "sky", mix: .lightBlue, middle: CGPoint(x: 290, y: 60)),
        ]),
        Painting(id: "sea", parts: [
            Part(id: "sail", mix: .orange, middle: CGPoint(x: 230, y: 150)),
            Part(id: "hull", mix: .darkRed, middle: CGPoint(x: 205, y: 245)),
            Part(id: "whale", mix: .grey, middle: CGPoint(x: 450, y: 235)),
            Part(id: "sea", mix: .darkBlue, middle: CGPoint(x: 300, y: 350)),
            Part(id: "sky", mix: .lightYellow, middle: CGPoint(x: 370, y: 100)),
        ]),
        Painting(id: "garden", parts: [
            Part(id: "cap", mix: .darkRed, middle: CGPoint(x: 466, y: 200)),
            Part(id: "shell", mix: .olive, middle: CGPoint(x: 158, y: 305)),
            Part(id: "flower", mix: .purple, middle: CGPoint(x: 330, y: 222)),
            Part(id: "hill", mix: .green, middle: CGPoint(x: 340, y: 385)),
            Part(id: "sky", mix: .lightBlue, middle: CGPoint(x: 350, y: 70)),
        ]),
    ]

    @State private var sceneNo = Int.random(in: 0..<ColourMixView.scenes.count)
    /// The asked parts, first the one the cat asks for now.
    @State private var wanted: [Int] = []
    /// Parts whose paint spreads or is done.
    @State private var filled: Set<Int> = []
    /// The paints tapped for this bowl (two at most), and how many of them are already in it.
    @State private var picks: [Paint] = []
    @State private var inBowl = 0
    /// The place in `picks` whose pot is up over the bowl.
    @State private var pouring: Int?
    @State private var stream = false
    @State private var swirl = false
    @State private var blended = false
    /// The drop on its way from the bowl to a part.
    @State private var drop: Int?
    @State private var dropArrived = false
    @State private var hint: Paint?
    @State private var hintTick = 0
    @State private var party: Celebration?
    @State private var game: Task<Void, Never>?
    @State private var askTask: Task<Void, Never>?

    private var scene: Painting { Self.scenes[sceneNo] }
    private var asked: Part? { wanted.first.map { scene.parts[$0] } }
    /// The colour of the bowl when both paints are in.
    private var result: UInt32 {
        guard picks.count == 2 else { return picks.first?.colour ?? 0xFFFFFF }
        return Mix.of(picks[0], picks[1])?.colour ?? picks[0].colour
    }

    /// Where things stand on a lying (1080 x 810) and on a standing iPad (810 x 1080).
    private struct Layout {
        let lying: Bool
        var design: CGSize { lying ? CGSize(width: 1080, height: 810) : CGSize(width: 810, height: 1080) }
        /// Top left corner of the 600 x 420 painting.
        var painting: CGPoint { lying ? CGPoint(x: 310, y: 50) : CGPoint(x: 105, y: 130) }
        var cat: CGPoint { lying ? CGPoint(x: 153, y: 398) : CGPoint(x: 160, y: 806) }
        var bubble: CGPoint { lying ? CGPoint(x: 150, y: 202) : CGPoint(x: 160, y: 637) }
        /// Standing, the room between the painting and the cat's crown is lower.
        var bubbleScale: CGFloat { lying ? 1 : 0.76 }
        /// Middle of the paint in the bowl.
        var bowl: CGPoint { lying ? CGPoint(x: 190, y: 646) : CGPoint(x: 460, y: 770) }
        var table: CGFloat { lying ? 590 : 740 }
        func pot(_ i: Int) -> CGPoint {
            lying ? CGPoint(x: 424 + CGFloat(i) * 142, y: 680) : CGPoint(x: 111 + CGFloat(i) * 147, y: 992)
        }
        /// Where a pot pours from: its lip is over the right half of the bowl.
        var pour: CGPoint { CGPoint(x: bowl.x + 145, y: bowl.y - 108) }
    }

    var body: some View {
        ZStack {
            table
            VStack {
                HStack(alignment: .top) {
                    Button(action: askAgain) {
                        IconGlyph(symbol: "speaker.wave.2.fill", size: 52)
                            .frame(width: 72, height: 72)
                    }
                    .buttonStyle(CartoonButtonStyle(fill: Cartoon.sound, radius: 24))
                    .accessibilityLabel("Hallgasd újra")
                    .accessibilityIdentifier("mix-say")
                    Spacer()
                    RoundIconButton(symbol: "chevron.backward", fill: Cartoon.back, label: "Vissza") { Speech.stop(); router.tapBack() }
                        .accessibilityIdentifier("back")
                }
                .padding(.horizontal, 28)
                .padding(.top, 20)
                Spacer()
            }
            if let party {
                CelebrationOverlay(party: party) {
                    guard self.party != nil else { return }
                    withAnimation(.easeInOut(duration: 0.3)) {
                        sceneNo = (sceneNo + 1) % Self.scenes.count
                        begin()
                    }
                }
                .id(party.id)
            }
        }
        .toolbar(.hidden, for: .navigationBar)
        .onAppear { if wanted.isEmpty { begin() } }
        .onDisappear {
            game?.cancel()
            askTask?.cancel()
            Speech.stop()
        }
        .task(id: hintTick) {
            // Stuck for 10 s: a paint that belongs to the asked colour hops, without a word. Again every 10 s until the next tap.
            while !Task.isCancelled {
                do { try await Task.sleep(nanoseconds: 10_000_000_000) } catch { return }
                guard party == nil, let asked, picks.count < 2 else { continue }
                let paint: Paint?
                if let first = picks.first {
                    paint = asked.mix.paints.contains(first) ? asked.mix.paints.first { $0 != first } : nil
                } else {
                    paint = asked.mix.paints.randomElement()
                }
                withAnimation(.easeInOut(duration: 0.3).repeatCount(5, autoreverses: true)) { hint = paint }
                do { try await Task.sleep(nanoseconds: 1_500_000_000) } catch { return }
                withAnimation(.easeInOut(duration: 0.2)) { hint = nil }
            }
        }
    }

    // MARK: Picture

    private var table: some View {
        GeometryReader { geo in
            let at = Layout(lying: geo.size.width >= geo.size.height)
            // Everything is laid out on 1080 x 810 (standing: 810 x 1080), as big as fits, in the middle of the screen.
            let k = min(geo.size.width / at.design.width, geo.size.height / at.design.height)
            ZStack {
                // The table goes on past the layout, so no iPad shows an empty edge.
                Rectangle()
                    .fill(Color(rgb: 0xF4DDB8))
                    .overlay(alignment: .top) { Rectangle().fill(Cartoon.ink).frame(height: 3) }
                    .frame(width: 3000, height: 1500)
                    .position(x: at.design.width / 2, y: at.table + 750)
                    .accessibilityHidden(true)
                painting
                    .position(x: at.painting.x + 300, y: at.painting.y + 210)
                Image("mascot_cat")
                    .resizable()
                    .scaledToFit()
                    .frame(width: 250, height: 250)
                    .position(at.cat)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
                Button(action: askAgain) { bubble }
                    .buttonStyle(PressableStyle())
                    .accessibilityElement()
                    .accessibilityAddTraits(.isButton)
                    .accessibilityIdentifier("mix-target")
                    .accessibilityLabel(asked?.mix.name ?? "")
                    .accessibilityValue("\(filled.count)")
                    .opacity(asked == nil ? 0 : 1)
                    .scaleEffect(at.bubbleScale)
                    .position(at.bubble)
                bowl
                    .position(at.bowl)
                if stream, let i = pouring {
                    Capsule()
                        .fill(Color(rgb: picks[i].colour))
                        .overlay(Capsule().strokeBorder(Cartoon.ink, lineWidth: 3))
                        .frame(width: 24, height: 94)
                        .position(x: at.pour.x - 70, y: at.pour.y + 68)
                        .transition(.opacity)
                        .allowsHitTesting(false)
                }
                ForEach(Array(Paint.allCases.enumerated()), id: \.element) { n, paint in
                    pot(paint, home: at.pot(n), pour: at.pour)
                }
                if let i = drop {
                    let part = scene.parts[i]
                    BlobShape()
                        .fill(Color(rgb: part.mix.colour))
                        .overlay(BlobShape().stroke(Cartoon.ink, lineWidth: 3))
                        .frame(width: 84, height: 76)
                        .scaleEffect(dropArrived ? 0.6 : 1)
                        .position(dropArrived ? CGPoint(x: at.painting.x + part.middle.x, y: at.painting.y + part.middle.y) : at.bowl)
                        .allowsHitTesting(false)
                        .zIndex(10)
                }
            }
            .frame(width: at.design.width, height: at.design.height)
            .scaleEffect(k)
            .position(x: geo.size.width / 2, y: geo.size.height / 2)
        }
        .clipped()
        .background(Cartoon.background)
        .ignoresSafeArea()
    }

    /// The painting in its wooden frame: the lines, and on them each part in its colour. The asked part glows faintly.
    private var painting: some View {
        let frame = RoundedRectangle(cornerRadius: 22, style: .continuous)
        return ZStack {
            Image("mix_\(scene.id)").resizable()
            ForEach(scene.parts.indices, id: \.self) { i in
                let part = scene.parts[i]
                let on = filled.contains(i)
                let picture = Image("mix_\(scene.id)_\(part.id)").resizable().renderingMode(.template)
                    .foregroundStyle(Color(rgb: part.mix.colour))
                if wanted.first == i, !on {
                    Glow { picture }
                }
                // The paint spreads from the middle of the part.
                picture.mask {
                    Circle()
                        .frame(width: 1300, height: 1300)
                        .scaleEffect(on ? 1 : 0.0001)
                        .position(part.middle)
                }
            }
        }
        .frame(width: 600, height: 420)
        .clipped()
        .overlay(Rectangle().strokeBorder(Cartoon.ink, lineWidth: 4))
        .padding(18)
        .background(
            ZStack {
                frame.fill(Cartoon.ink).offset(x: 5, y: 9)
                frame.fill(Color(rgb: 0xD9A877))
                frame.strokeBorder(Cartoon.ink, lineWidth: 4)
            }
        )
        .id(sceneNo)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    /// The colour the cat asks for.
    private var bubble: some View {
        let shape = MixBubble()
        return BlobShape()
            .fill(Color(rgb: asked?.mix.colour ?? 0xFFFFFF))
            .overlay(BlobShape().stroke(Cartoon.ink, lineWidth: 3))
            .frame(width: 84, height: 76)
            .padding(.bottom, 24)
            .frame(width: 160, height: 140)
            .background(shape.fill(Color.white).overlay(shape.stroke(Cartoon.ink, style: StrokeStyle(lineWidth: 3.5, lineJoin: .round))))
            .contentShape(shape)
    }

    /// The bowl; its middle is the middle of the paint in it.
    private var bowl: some View {
        ZStack {
            Image("mix_bowl")
                .resizable()
                .frame(width: 280, height: 160)
                .offset(y: 34)
            surface
                .frame(width: 232, height: 232)
                .scaleEffect(y: 0.25)
                .offset(y: 4)
            if inBowl > 0 {
                Ellipse().stroke(Cartoon.ink, lineWidth: 3).frame(width: 232, height: 58).offset(y: 4)
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    /// The paint seen from above (the bowl flattens it): the first paint, then both turning into each other, then the new colour.
    private var surface: some View {
        ZStack {
            if inBowl > 0, let first = picks.first {
                Circle().fill(Color(rgb: first.colour)).transition(.scale(scale: 0.1).combined(with: .opacity))
            }
            if inBowl > 1 {
                SwirlShape()
                    .fill(Color(rgb: picks[1].colour))
                    .rotationEffect(.degrees(swirl ? 620 : 0))
                    .transition(.scale(scale: 0.1).combined(with: .opacity))
                Circle().fill(Color(rgb: result)).opacity(blended ? 1 : 0)
            }
        }
        .clipShape(Circle())
    }

    private func pot(_ paint: Paint, home: CGPoint, pour: CGPoint) -> some View {
        let up = pouring.map { picks[$0] == paint } ?? false
        return Button { tap(paint) } label: {
            Image("mix_pot_\(paint.rawValue)")
                .resizable()
                .frame(width: 130, height: 144)
                .contentShape(Rectangle())
        }
        .buttonStyle(PressableStyle())
        .accessibilityLabel(paint.name)
        .accessibilityIdentifier("mix-pot-\(paint.rawValue)")
        .rotationEffect(.degrees(up ? -62 : 0))
        .offset(y: hint == paint ? -18 : 0)
        .position(up ? pour : home)
        .zIndex(up ? 5 : 1)
    }

    // MARK: Game

    private func begin() {
        game?.cancel()
        game = nil
        askTask?.cancel()
        wanted = Array(scene.parts.indices).shuffled()
        filled = []
        party = nil
        drop = nil
        emptyBowl()
        hintTick += 1
        askTask = Task {
            do { try await Task.sleep(nanoseconds: 500_000_000) } catch { return }
            ask()
        }
    }

    private func emptyBowl() {
        picks = []
        inBowl = 0
        pouring = nil
        stream = false
        swirl = false
        blended = false
    }

    private func ask() {
        guard let asked else { return }
        Speech.say("Keverj \(asked.mix.name) festéket!")
    }

    /// The speaker button and the bubble above the cat.
    private func askAgain() {
        guard party == nil, asked != nil else { return }
        Sound.tap.play()
        ask()
    }

    /// A tap pours that paint. The second tap may come while the first paint still pours: it waits for its turn.
    private func tap(_ paint: Paint) {
        guard party == nil, !wanted.isEmpty, picks.count < 2 else { return }
        hintTick += 1
        hint = nil
        Sound.tap.play()
        picks.append(paint)
        if game == nil {
            game = Task { await run() }
        }
    }

    private func wait(_ seconds: Double) async throws {
        try await Task.sleep(nanoseconds: UInt64(seconds * 1_000_000_000))
    }

    /// Pours every tapped paint, and mixes when two are in. Ends when there is nothing to pour.
    @MainActor private func run() async {
        do {
            while inBowl < picks.count {
                try await pourNext()
                if inBowl == 2 { try await mix() }
            }
        } catch { return } // cancelled: `begin` or leaving the screen
        game = nil
    }

    @MainActor private func pourNext() async throws {
        let i = inBowl
        withAnimation(.easeInOut(duration: 0.4)) { pouring = i }
        try await wait(0.4)
        withAnimation(.easeIn(duration: 0.12)) { stream = true }
        PackSound.pour.play(else: .pop)
        withAnimation(.easeOut(duration: 0.45)) { inBowl = i + 1 }
        try await wait(0.5)
        withAnimation(.easeOut(duration: 0.12)) { stream = false }
        withAnimation(.easeInOut(duration: 0.35)) { pouring = nil }
        try await wait(0.35)
    }

    @MainActor private func mix() async throws {
        PackSound.swirl.play()
        withAnimation(.easeInOut(duration: 1.5)) { swirl = true }
        withAnimation(.easeIn(duration: 0.9).delay(0.6)) { blended = true }
        try await wait(1.5)
        let made = Mix.of(picks[0], picks[1])
        // The name of the new colour, once (Balázs, 2026-12-22: no voice on every tap).
        Speech.say(made?.name ?? picks[0].name)
        guard let made, let i = wanted.first(where: { scene.parts[$0].mix == made }) else {
            // Not in this painting: look at it, then the bowl empties.
            try await wait(1.6)
            withAnimation(.easeOut(duration: 0.4)) { emptyBowl() }
            try await wait(0.4)
            return
        }
        try await wait(0.5)
        dropArrived = false
        drop = i
        try await wait(0.05)
        withAnimation(.easeOut(duration: 0.4)) { emptyBowlPaint() }
        withAnimation(.easeInOut(duration: 0.7)) { dropArrived = true }
        try await wait(0.7)
        drop = nil
        Sound.twinkle.play()
        withAnimation(.easeOut(duration: 0.9)) { _ = filled.insert(i) }
        try await wait(0.9)
        withAnimation(.easeInOut(duration: 0.3)) { wanted.removeAll { $0 == i } }
        // The bowl takes new paint only now, so a quick tap never mixes for a colour that is just being painted.
        picks = []
        guard wanted.isEmpty else { return }
        try await wait(1.0) // a look at the finished painting
        Sound.fanfare.play()
        Speech.praise()
        party = Celebration.random()
    }

    /// The paint leaves the bowl, but `picks` stays full until the part is painted.
    private func emptyBowlPaint() {
        inBowl = 0
        swirl = false
        blended = false
    }
}

/// Its content fades softly in and out, on and on.
private struct Glow<Content: View>: View {
    @ViewBuilder let content: Content
    @State private var strong = false

    var body: some View {
        content
            .opacity(strong ? 0.55 : 0.25)
            .animation(.easeInOut(duration: 1.3).repeatForever(autoreverses: true), value: strong)
            .onAppear { strong = true }
    }
}

/// A round splash of paint.
private struct BlobShape: Shape {
    func path(in r: CGRect) -> Path {
        func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
            CGPoint(x: r.minX + (x + 42) / 84 * r.width, y: r.minY + (y + 38) / 76 * r.height)
        }
        var path = Path()
        path.move(to: p(-34, -8))
        path.addCurve(to: p(2, -30), control1: p(-36, -32), control2: p(-12, -38))
        path.addCurve(to: p(34, -6), control1: p(18, -42), control2: p(40, -26))
        path.addCurve(to: p(16, 26), control1: p(46, 8), control2: p(34, 30))
        path.addCurve(to: p(-24, 22), control1: p(4, 40), control2: p(-20, 36))
        path.addCurve(to: p(-34, -8), control1: p(-42, 20), control2: p(-44, 0))
        path.closeSubpath()
        return path
    }
}

/// Half of a circle with an S-shaped edge, so two paints seem to run into each other when it turns.
private struct SwirlShape: Shape {
    func path(in r: CGRect) -> Path {
        let c = CGPoint(x: r.midX, y: r.midY), rad = r.width / 2
        var path = Path()
        path.addArc(center: c, radius: rad, startAngle: .degrees(-90), endAngle: .degrees(90), clockwise: false)
        path.addArc(center: CGPoint(x: c.x, y: c.y + rad / 2), radius: rad / 2, startAngle: .degrees(90), endAngle: .degrees(-90), clockwise: false)
        path.addArc(center: CGPoint(x: c.x, y: c.y - rad / 2), radius: rad / 2, startAngle: .degrees(90), endAngle: .degrees(-90), clockwise: true)
        path.closeSubpath()
        return path
    }
}

/// A rounded box with a small tail at the bottom.
private struct MixBubble: Shape {
    func path(in r: CGRect) -> Path {
        let b = r.maxY - 22, c: CGFloat = 24, m = r.midX
        var p = Path()
        p.move(to: CGPoint(x: r.minX + c, y: r.minY))
        p.addArc(tangent1End: CGPoint(x: r.maxX, y: r.minY), tangent2End: CGPoint(x: r.maxX, y: b), radius: c)
        p.addArc(tangent1End: CGPoint(x: r.maxX, y: b), tangent2End: CGPoint(x: r.minX, y: b), radius: c)
        p.addLine(to: CGPoint(x: m + 13, y: b))
        p.addLine(to: CGPoint(x: m, y: r.maxY))
        p.addLine(to: CGPoint(x: m - 13, y: b))
        p.addArc(tangent1End: CGPoint(x: r.minX, y: b), tangent2End: CGPoint(x: r.minX, y: r.minY), radius: c)
        p.addArc(tangent1End: CGPoint(x: r.minX, y: r.minY), tangent2End: CGPoint(x: r.maxX, y: r.minY), radius: c)
        p.closeSubpath()
        return p
    }
}
