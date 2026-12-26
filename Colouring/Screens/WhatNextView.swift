import SwiftUI

/// "Mi jön ezután?": the mascots hang a string of lanterns for their party. The lanterns follow a pattern and the last
/// three places are empty. The child taps the lantern in the crate that comes next; it flies to its place. A wrong one
/// only wiggles, with a soft sound. String full: it gets dark, the lanterns light up, a party, then a new pattern.
/// Three levels (buttons that show the pattern, remembered): red-blue, red-red-blue, three different shapes.
/// No score, no penalty, no timer. The voice speaks at the start and at the end only, never on a tap.
struct WhatNextView: View {
    @EnvironmentObject private var router: Router
    @AppStorage("next.level") private var level = 0

    /// The patterns of the level buttons: the numbers are the colours of the dots.
    static let levels: [(dots: [LanternColour], label: String)] = [
        ([.red, .blue], "Két szín váltakozik"),
        ([.red, .red, .blue], "Két egyforma, egy másik"),
        ([.red, .yellow, .blue], "Három különböző"),
    ]
    /// Places on the string, and how many of them are filled at the start: two whole patterns can always be seen.
    static let places = 9
    static let given = 6

    struct Round {
        let pattern: [Lantern]
        /// The three lanterns in the crate.
        let choices: [Lantern]

        func lantern(_ place: Int) -> Lantern { pattern[place % pattern.count] }
        var mixedShapes: Bool { Set(pattern.map(\.shape)).count > 1 }
    }

    private struct Job: Hashable {
        var level: Int
        var round: Int
    }

    /// The tapped lantern on its way from the crate to the string.
    private struct Flight {
        let choice: Int
        var arrived = false
    }

    @State private var roundNo = 0
    @State private var round = WhatNextView.makeRound(level: 0)
    @State private var hung = WhatNextView.given
    @State private var flight: Flight?
    @State private var wiggles: [Int: Int] = [:]
    @State private var lit = false
    @State private var party: Celebration?
    @State private var work: Task<Void, Never>?
    @State private var hintTick = 0
    @State private var hintPulse = false

    static func makeRound(level: Int) -> Round {
        // Blue and purple are hard to tell apart, so they never come together.
        var colours = Array(LanternColour.allCases.shuffled().prefix(3))
        while colours.contains(.blue) && colours.contains(.purple) {
            colours = Array(LanternColour.allCases.shuffled().prefix(3))
        }
        let shapes = LanternShape.allCases.shuffled()
        // Easy levels: one shape, the colour decides. Hardest level: three shapes in three colours.
        let set = (0..<3).map { Lantern(shape: level == 2 ? shapes[$0] : shapes[0], colour: colours[$0]) }
        let pattern: [Lantern]
        switch level {
        case 0: pattern = [set[0], set[1]]
        case 1: pattern = Bool.random() ? [set[0], set[0], set[1]] : [set[0], set[1], set[1]]
        default: pattern = set
        }
        return Round(pattern: pattern, choices: set.shuffled())
    }

    var body: some View {
        ZStack {
            scene
            VStack {
                HStack(alignment: .top, spacing: 12) {
                    ForEach(Self.levels.indices, id: \.self) { i in
                        levelButton(i)
                    }
                    Spacer()
                    RoundIconButton(symbol: "chevron.backward", fill: Cartoon.back, label: "Vissza") { router.tapBack() }
                        .accessibilityIdentifier("back")
                }
                .padding(.horizontal, 28)
                .padding(.top, 20)
                Spacer()
            }
            if let party {
                CelebrationOverlay(party: party) {
                    guard self.party?.id == party.id else { return }
                    self.party = nil
                    roundNo += 1
                }
                .id(party.id)
            }
        }
        .toolbar(.hidden, for: .navigationBar)
        .task(id: Job(level: level, round: roundNo)) {
            deal()
            do { try await Task.sleep(nanoseconds: 400_000_000) } catch { return }
            Speech.say("Mi jön ezután?")
        }
        .task(id: hintTick) {
            // Stuck for 10 s: the right lantern hops, without a word. It comes again every 10 s until the next tap.
            while !Task.isCancelled {
                do { try await Task.sleep(nanoseconds: 10_000_000_000) } catch { return }
                guard hung < Self.places, flight == nil else { return }
                withAnimation(.easeInOut(duration: 0.4).repeatCount(5, autoreverses: true)) { hintPulse = true }
                do { try await Task.sleep(nanoseconds: 2_000_000_000) } catch { return }
                withAnimation(.easeInOut(duration: 0.3)) { hintPulse = false }
            }
        }
        .onDisappear {
            work?.cancel()
            Speech.stop()
        }
    }

    // MARK: Level buttons

    /// A level choice for a child who cannot read: the pattern itself in dots.
    private func levelButton(_ i: Int) -> some View {
        let on = level == i
        return Button {
            Sound.tap.play()
            level = i
        } label: {
            HStack(spacing: 3) {
                ForEach(Self.levels[i].dots.indices, id: \.self) { d in
                    Circle()
                        .fill(Self.levels[i].dots[d].fill)
                        .overlay(Circle().strokeBorder(Cartoon.ink, lineWidth: 2.5))
                        .frame(width: 19, height: 19)
                }
            }
            .frame(width: 78, height: 60)
        }
        .buttonStyle(CartoonButtonStyle(fill: on ? Cartoon.selected : .white, radius: 20, selected: on))
        .accessibilityLabel(Self.levels[i].label)
        .accessibilityIdentifier("next-level-\(i)")
    }

    // MARK: Picture

    /// Where things are on a lying (1080 x 810) and on a standing iPad (810 x 1080).
    private struct Layout {
        let size: CGSize
        let postX: CGFloat, postTop: CGFloat, postBottom: CGFloat
        /// The middle of the first place, the step to the next one and the size of the hanging lanterns (1 = 84 wide).
        let first: CGFloat, step: CGFloat, scale: CGFloat
        /// The rope's lowest point, and how much higher its ends are.
        let ropeLow: CGFloat, sag: CGFloat
        let backHill: CGRect, frontHill: CGRect
        let crateTop: CGFloat
        let princess: CGPoint, princessSize: CGFloat
        let cat: CGPoint, catSize: CGFloat

        static let lying = Layout(
            size: CGSize(width: 1080, height: 810), postX: 58, postTop: 178, postBottom: 650,
            first: 120, step: 105, scale: 1, ropeLow: 262, sag: 76,
            backHill: CGRect(x: -60, y: 530, width: 1640, height: 700),
            frontHill: CGRect(x: -720, y: 610, width: 2200, height: 900), crateTop: 655,
            princess: CGPoint(x: 195, y: 615), princessSize: 290, cat: CGPoint(x: 892, y: 622), catSize: 265)
        static let standing = Layout(
            size: CGSize(width: 810, height: 1080), postX: 30, postTop: 318, postBottom: 830,
            first: 82, step: 80.75, scale: 0.8, ropeLow: 400, sag: 76,
            backHill: CGRect(x: -200, y: 680, width: 1600, height: 900),
            frontHill: CGRect(x: -750, y: 780, width: 2000, height: 1100), crateTop: 905,
            princess: CGPoint(x: 100, y: 880), princessSize: 235, cat: CGPoint(x: 710, y: 885), catSize: 212)

        func ropeY(_ x: CGFloat) -> CGFloat {
            let u = (x - size.width / 2) / (size.width / 2 - postX)
            return ropeLow - sag * u * u
        }
        /// Where the lantern of a place hangs on the rope, and the middle of the lantern itself.
        func hook(_ place: Int) -> CGPoint {
            let x = first + CGFloat(place) * step
            return CGPoint(x: x, y: ropeY(x))
        }
        func middle(_ place: Int) -> CGPoint {
            let h = hook(place)
            return CGPoint(x: h.x, y: h.y + 54 * scale)
        }
        func choice(_ i: Int) -> CGPoint {
            CGPoint(x: size.width / 2 + CGFloat(i - 1) * 112, y: crateTop - 57)
        }
    }

    private static let choiceScale: CGFloat = 1.17

    private var scene: some View {
        GeometryReader { geo in
            let l = geo.size.width >= geo.size.height ? Layout.lying : Layout.standing
            let k = min(geo.size.width / l.size.width, geo.size.height / l.size.height)
            ZStack {
                garden(l)
                rope(l)
                mascot("mascot_princess", .princess, l.princess, l.princessSize)
                mascot("mascot_cat", .cat, l.cat, l.catSize, flipped: true)
                crate(l)
                    .opacity(lit ? 0 : 1)
                if let flight {
                    LanternView(lantern: round.choices[flight.choice])
                        .scaleEffect(flight.arrived ? l.scale : Self.choiceScale)
                        .position(flight.arrived ? l.middle(hung) : l.choice(flight.choice))
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                }
            }
            .frame(width: l.size.width, height: l.size.height)
            .scaleEffect(k)
            .position(x: geo.size.width / 2, y: geo.size.height / 2)
        }
        .background(Color(rgb: lit ? 0xA9B4E0 : 0xCFE0F7))
        .ignoresSafeArea()
    }

    private func garden(_ l: Layout) -> some View {
        ZStack {
            hill(l.backHill, lit ? 0xA9D0A8 : 0xCDEBC0)
            hill(l.frontHill, lit ? 0x8FC093 : 0xAEDDA9)
            ForEach(0..<5, id: \.self) { i in
                LanternShape.star.path
                    .fill(Color(rgb: 0xFFF3C4))
                    .frame(width: 100, height: 100)
                    .scaleEffect(i.isMultiple(of: 2) ? 0.22 : 0.3)
                    .position(x: l.size.width * (0.34 + 0.12 * CGFloat(i)), y: l.postTop * (i.isMultiple(of: 2) ? 0.45 : 0.72))
                    .opacity(lit ? 1 : 0)
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private func hill(_ r: CGRect, _ colour: UInt32) -> some View {
        Ellipse()
            .fill(Color(rgb: colour))
            .overlay(Ellipse().stroke(Cartoon.ink, lineWidth: 3))
            .frame(width: r.width, height: r.height)
            .position(x: r.midX, y: r.midY)
    }

    private func rope(_ l: Layout) -> some View {
        ZStack {
            ForEach(0..<2, id: \.self) { side in
                let x = side == 0 ? l.postX : l.size.width - l.postX
                RoundedRectangle(cornerRadius: 9)
                    .fill(Color(rgb: 0xD39A6A))
                    .overlay(RoundedRectangle(cornerRadius: 9).stroke(Cartoon.ink, lineWidth: 4))
                    .frame(width: 22, height: l.postBottom - l.postTop)
                    .position(x: x, y: (l.postBottom + l.postTop) / 2)
                Circle()
                    .fill(Color(rgb: 0xFBD56B))
                    .overlay(Circle().stroke(Cartoon.ink, lineWidth: 4))
                    .frame(width: 32, height: 32)
                    .position(x: x, y: l.postTop)
            }
            Path { p in
                // A parabola is exactly one quadratic curve.
                let end = l.ropeY(l.postX)
                p.move(to: CGPoint(x: l.postX, y: end))
                p.addQuadCurve(to: CGPoint(x: l.size.width - l.postX, y: end),
                               control: CGPoint(x: l.size.width / 2, y: l.ropeLow + l.sag))
            }
            .stroke(Cartoon.ink, style: StrokeStyle(lineWidth: 4, lineCap: .round))
            ForEach(0..<Self.places, id: \.self) { i in
                place(i, l)
            }
        }
        .allowsHitTesting(false)
        .accessibilityElement(children: .ignore)
        .accessibilityIdentifier("next-string")
        .accessibilityLabel("Lampionfüzér \(roundNo)")
        .accessibilityValue("\(hung)")
    }

    /// One place on the string: a lantern, or a dashed outline. The place that is asked has the dark outline.
    @ViewBuilder
    private func place(_ i: Int, _ l: Layout) -> some View {
        let lantern = round.lantern(i)
        let full = i < hung
        let hook = l.hook(i)
        // The heart hangs by its notch, the others by their top.
        let cord: CGFloat = full && lantern.shape == .heart ? 34 : 18
        Path { p in
            p.move(to: hook)
            p.addLine(to: CGPoint(x: hook.x, y: hook.y + cord * l.scale))
        }
        .stroke(Cartoon.ink.opacity(full ? 1 : 0.5), lineWidth: 3)
        Group {
            if full {
                LanternView(lantern: lantern, lit: lit)
                    // They light up one after the other.
                    .animation(.easeInOut(duration: 0.5).delay(Double(i) * 0.12), value: lit)
            } else {
                // With mixed shapes the outline must not give the shape away.
                let outline = round.mixedShapes ? LanternShape.plainPath : lantern.shape.path
                let asked = i == hung
                outline
                    .fill(Color(rgb: 0xB5CBEC).opacity(asked ? 0.75 : 0.45))
                    .overlay(outline.stroke(asked ? Cartoon.ink : Color(rgb: 0x8FA5CB),
                                            style: StrokeStyle(lineWidth: asked ? 3.5 : 3, lineCap: .round, lineJoin: .round, dash: [9, 8])))
                    .frame(width: 100, height: 100)
                    .scaleEffect(asked ? 1.1 : 1)
            }
        }
        .scaleEffect(l.scale)
        .position(l.middle(i))
    }

    private func crate(_ l: Layout) -> some View {
        let mid = l.size.width / 2, top = l.crateTop
        return ZStack {
            crateEdge(mid, top).fill(Color(rgb: 0xD39A6A))
            crateEdge(mid, top).stroke(Cartoon.ink, style: StrokeStyle(lineWidth: 4, lineJoin: .round))
            Path { p in
                p.move(to: CGPoint(x: mid - 185, y: top + 38))
                p.addLine(to: CGPoint(x: mid + 185, y: top + 38))
                p.move(to: CGPoint(x: mid - 177, y: top + 76))
                p.addLine(to: CGPoint(x: mid + 177, y: top + 76))
            }
            .stroke(Color(rgb: 0xB0774D), lineWidth: 4)
            ForEach(round.choices.indices, id: \.self) { i in
                choice(i)
                    .position(l.choice(i))
            }
            RoundedRectangle(cornerRadius: 10)
                .fill(Color(rgb: 0xE3B083))
                .overlay(RoundedRectangle(cornerRadius: 10).stroke(Cartoon.ink, lineWidth: 4))
                .frame(width: 410, height: 26)
                .position(x: mid, y: top)
                .allowsHitTesting(false)
        }
    }

    private func crateEdge(_ mid: CGFloat, _ top: CGFloat) -> Path {
        Path { p in
            p.move(to: CGPoint(x: mid - 195, y: top))
            p.addLine(to: CGPoint(x: mid + 195, y: top))
            p.addLine(to: CGPoint(x: mid + 172, y: top + 113))
            p.addLine(to: CGPoint(x: mid - 172, y: top + 113))
            p.closeSubpath()
        }
    }

    private func choice(_ i: Int) -> some View {
        let right = hung < Self.places && round.choices[i] == round.lantern(hung)
        return Button { tap(i) } label: {
            LanternView(lantern: round.choices[i])
                .scaleEffect(Self.choiceScale)
                .frame(width: 110, height: 124)
                .contentShape(Rectangle())
        }
        .buttonStyle(PressableStyle())
        .scaleEffect(right && hintPulse ? 1.16 : 1, anchor: .bottom)
        .modifier(WiggleEffect(amount: CGFloat(wiggles[i] ?? 0)))
        .accessibilityElement()
        .accessibilityAddTraits(.isButton)
        .accessibilityIdentifier("next-choice-\(i)")
        .accessibilityLabel("Lampion \(i + 1)")
        .accessibilityValue(right ? "right" : "wrong")
    }

    /// The mascots watch from the garden. The one that comes in for the party leaves its place meanwhile.
    private func mascot(_ name: String, _ who: Mascot, _ at: CGPoint, _ size: CGFloat, flipped: Bool = false) -> some View {
        let away = party?.mascots.contains(who) ?? false
        return Image(name)
            .resizable()
            .scaledToFit()
            .scaleEffect(x: flipped ? -1 : 1)
            .frame(width: size, height: size)
            .position(at)
            .opacity(away ? 0 : 1)
            .animation(.easeInOut(duration: 0.2), value: away)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }

    // MARK: Game

    private func deal() {
        work?.cancel()
        flight = nil
        wiggles = [:]
        party = nil
        hintPulse = false
        hintTick += 1
        round = Self.makeRound(level: min(max(level, 0), Self.levels.count - 1))
        hung = Self.given
        withAnimation(.easeInOut(duration: 0.5)) { lit = false }
    }

    private func tap(_ i: Int) {
        guard hung < Self.places, flight == nil else { return }
        hintTick += 1
        withAnimation(.easeInOut(duration: 0.2)) { hintPulse = false }
        guard round.choices[i] == round.lantern(hung) else {
            Sound.tap.play()
            withAnimation(.linear(duration: 0.4)) { wiggles[i, default: 0] += 1 }
            return
        }
        Sound.pop.play()
        flight = Flight(choice: i)
        work = Task { await hang() }
    }

    /// The lantern flies to its place. After the last one it gets dark, the lanterns light up and the party starts.
    @MainActor private func hang() async {
        do {
            try await Task.sleep(nanoseconds: 30_000_000) // first drawn at the crate, then it moves
            withAnimation(.easeInOut(duration: 0.55)) { flight?.arrived = true }
            try await Task.sleep(nanoseconds: 570_000_000)
            hung += 1
            flight = nil
            PackSound.lantern.play(else: .twinkle)
            guard hung == Self.places else { return }
            try await Task.sleep(nanoseconds: 350_000_000)
            PackSound.lanternsLit.play()
            withAnimation(.easeInOut(duration: 0.8)) { lit = true }
            try await Task.sleep(nanoseconds: 2_200_000_000)
        } catch { return }
        Sound.fanfare.play()
        party = Celebration.random()
        Speech.praise()
    }
}

// MARK: - Lanterns

struct Lantern: Hashable {
    let shape: LanternShape
    let colour: LanternColour
}

enum LanternColour: CaseIterable {
    case red, blue, yellow, green, purple

    var fill: Color {
        switch self {
        case .red: return Color(rgb: 0xF08A86)
        case .blue: return Color(rgb: 0x8FC1F0)
        case .yellow: return Color(rgb: 0xFBD56B)
        case .green: return Color(rgb: 0x9BDDB2)
        case .purple: return Color(rgb: 0xC9AEF0)
        }
    }

    /// The ribs of the round lantern.
    var rib: Color {
        switch self {
        case .red: return Color(rgb: 0xD96A68)
        case .blue: return Color(rgb: 0x6A9FD6)
        case .yellow: return Color(rgb: 0xE3B445)
        case .green: return Color(rgb: 0x74BE8E)
        case .purple: return Color(rgb: 0xA889D8)
        }
    }
}

/// The outlines are drawn in a 100 x 100 box, with the middle of the lantern at (50, 50).
enum LanternShape: CaseIterable {
    case round, star, heart

    var path: Path {
        switch self {
        case .round: return Self.roundPath
        case .star: return Self.starPath
        case .heart: return Self.heartPath
        }
    }

    private static func at(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: 50 + x, y: 50 + y) }

    /// An empty place that does not say which shape comes.
    static let plainPath = Path(roundedRect: CGRect(x: 14, y: 14, width: 72, height: 72), cornerRadius: 14)

    private static let roundPath = Path { p in
        p.move(to: at(0, -36))
        p.addCurve(to: at(42, 0), control1: at(28, -36), control2: at(42, -20))
        p.addCurve(to: at(0, 36), control1: at(42, 20), control2: at(28, 36))
        p.addCurve(to: at(-42, 0), control1: at(-28, 36), control2: at(-42, 20))
        p.addCurve(to: at(0, -36), control1: at(-42, -20), control2: at(-28, -36))
        p.closeSubpath()
    }

    private static let starPath = Path { p in
        for i in 0..<10 {
            let a = CGFloat(i) * .pi / 5 - .pi / 2
            let r: CGFloat = i.isMultiple(of: 2) ? 42 : 24.4
            let q = at(r * cos(a), r * sin(a))
            if i == 0 { p.move(to: q) } else { p.addLine(to: q) }
        }
        p.closeSubpath()
    }

    private static let heartPath = Path { p in
        p.move(to: at(0, 37))
        p.addCurve(to: at(-20, -36), control1: at(-60, -2), control2: at(-42, -38))
        p.addQuadCurve(to: at(0, -20), control: at(-5, -35))
        p.addQuadCurve(to: at(20, -36), control: at(5, -35))
        p.addCurve(to: at(0, 37), control1: at(42, -38), control2: at(60, -2))
        p.closeSubpath()
    }
}

/// One paper lantern, 100 x 100. `lit`: a warm glow around it and a light inside.
struct LanternView: View {
    let lantern: Lantern
    var lit = false

    var body: some View {
        let shape = lantern.shape.path
        ZStack {
            shape
                .fill(lantern.colour.fill)
                .overlay(shape.stroke(Cartoon.ink, style: StrokeStyle(lineWidth: 4, lineJoin: .round)))
            if lantern.shape == .round {
                Path { p in
                    p.move(to: CGPoint(x: 33, y: 16))
                    p.addQuadCurve(to: CGPoint(x: 33, y: 84), control: CGPoint(x: 16, y: 50))
                    p.move(to: CGPoint(x: 67, y: 16))
                    p.addQuadCurve(to: CGPoint(x: 67, y: 84), control: CGPoint(x: 84, y: 50))
                }
                .stroke(lantern.colour.rib, lineWidth: 3)
                Path { p in
                    p.move(to: CGPoint(x: 26, y: 38))
                    p.addQuadCurve(to: CGPoint(x: 40, y: 25), control: CGPoint(x: 30, y: 28))
                }
                .stroke(Color.white.opacity(lit ? 0 : 0.75), style: StrokeStyle(lineWidth: 5, lineCap: .round))
                cap(width: 30, y: 13)
                cap(width: 26, y: 86.5)
            }
            Ellipse()
                .fill(Color(rgb: 0xFFF7CF).opacity(0.85))
                .frame(width: 30, height: 36)
                .opacity(lit ? 1 : 0)
        }
        .frame(width: 100, height: 100)
        .background(
            Circle()
                .fill(RadialGradient(colors: [Color(rgb: 0xFFF1A8), Color(rgb: 0xFFF1A8).opacity(0)],
                                     center: .center, startRadius: 34, endRadius: 86))
                .frame(width: 172, height: 172)
                .opacity(lit ? 0.95 : 0)
        )
    }

    private func cap(width: CGFloat, y: CGFloat) -> some View {
        RoundedRectangle(cornerRadius: 4)
            .fill(Color(rgb: 0xFFF0D2))
            .overlay(RoundedRectangle(cornerRadius: 4).stroke(Cartoon.ink, lineWidth: 3))
            .frame(width: width, height: 10)
            .position(x: 50, y: y)
    }
}
