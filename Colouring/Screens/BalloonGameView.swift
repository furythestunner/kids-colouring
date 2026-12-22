import SwiftUI

/// "Lufipukkasztó": nine chicks fly away on balloons, and the hen wants them home. She asks for one colour (or one
/// digit): "Pukkaszd ki a piros lufikat!". A tap on an asked balloon pops it, and its chick flutters down to the hen.
/// Three balloons, then she asks for the next colour; all nine home: a party, then new balloons. The balloons drift up
/// slowly and sway; one that leaves at the top comes up again from behind the hill, so nothing can be lost.
/// A wrong balloon only wobbles, without a sound. No score, no penalty, no timer.
struct BalloonGameView: View {
    @EnvironmentObject private var router: Router
    /// 0: colours, 1: digits.
    @AppStorage("balloon.level") private var level = 0

    /// What the hen can ask for: a colour, or a digit on purple balloons.
    struct Kind: Equatable {
        var word: String
        var light: UInt32
        var dark: UInt32
        var digit: String?
    }

    static let colours: [Kind] = [
        Kind(word: "piros", light: 0xFA9A97, dark: 0xE8636A),
        Kind(word: "kék", light: 0xB4DAF8, dark: 0x6FAEE6),
        Kind(word: "zöld", light: 0xBEE6B6, dark: 0x74BE7C),
        Kind(word: "sárga", light: 0xFFEC9E, dark: 0xF7CB45),
        Kind(word: "lila", light: 0xCDB8F0, dark: 0x9A79D3),
    ]

    static let digits: [Kind] = ["egyes", "kettes", "hármas", "négyes", "ötös", "hatos", "hetes", "nyolcas", "kilences"]
        .enumerated().map { Kind(word: $0.element, light: 0xCDB8F0, dark: 0x9A79D3, digit: "\($0.offset + 1)") }

    static let perKind = 3
    static let count = 9
    /// The way of a freed chick to the hen, in seconds.
    static let fall = 1.5

    /// The game is laid out on 1080 x 810 (standing: 810 x 1080), as big as fits.
    struct Board {
        let design: CGSize
        let lanes: [CGFloat]
        /// Where the lanes start, as a part of the whole way, so that the balloons are not in rows.
        let offsets: [Double]
        let perLane: Int
        /// The middle of a balloon starts here (hidden behind the hill) and ends here (its chick is above the screen).
        let bottom: CGFloat, top: CGFloat
        /// Seconds for the whole way.
        let loop: Double
        let hill: CGRect
        let hen: CGPoint
        let homes: [CGPoint]

        static let lying = Board(
            design: CGSize(width: 1080, height: 810), lanes: [130, 335, 540, 745, 950],
            offsets: [0.08, 0.36, 0.22, 0.46, 0.14], perLane: 2, bottom: 720, top: -240, loop: 29,
            hill: CGRect(x: -450, y: 590, width: 2300, height: 840), hen: CGPoint(x: 945, y: 672),
            homes: [CGPoint(x: 580, y: 695), CGPoint(x: 480, y: 695), CGPoint(x: 380, y: 695), CGPoint(x: 280, y: 695), CGPoint(x: 180, y: 695),
                    CGPoint(x: 530, y: 762), CGPoint(x: 430, y: 762), CGPoint(x: 330, y: 762), CGPoint(x: 230, y: 762)])

        static let standing = Board(
            design: CGSize(width: 810, height: 1080), lanes: [150, 405, 660],
            offsets: [0.08, 0.26, 0.16], perLane: 3, bottom: 970, top: -290, loop: 38,
            hill: CGRect(x: -400, y: 850, width: 1800, height: 880), hen: CGPoint(x: 680, y: 942),
            homes: [CGPoint(x: 300, y: 925), CGPoint(x: 200, y: 925), CGPoint(x: 100, y: 925),
                    CGPoint(x: 330, y: 985), CGPoint(x: 230, y: 985), CGPoint(x: 130, y: 985),
                    CGPoint(x: 360, y: 1040), CGPoint(x: 260, y: 1040), CGPoint(x: 160, y: 1040)])

        /// The middle of balloon `i`, `t` seconds after the start.
        func place(_ i: Int, _ t: Double) -> CGPoint {
            let lane = i % lanes.count, row = i / lanes.count
            let way = offsets[lane] + Double(row) / Double(perLane) + t / loop
            let part = CGFloat(way - way.rounded(.down))
            let sway = CGFloat(sin(t * 1.1 + Double(i) * 1.7)) * 12
            return CGPoint(x: lanes[lane] + sway, y: bottom + (top - bottom) * part)
        }
    }

    @State private var start = Date()
    /// The three things of this game, in the order the hen asks for them.
    @State private var asked: [Kind] = [BalloonGameView.colours[0]]
    /// Which of the three each balloon is.
    @State private var balloons: [Int] = []
    @State private var askNo = 0
    @State private var popped: [Int: Date] = [:]
    /// The popped balloons in order: the place of each chick beside the hen.
    @State private var order: [Int] = []
    @State private var landed: Set<Int> = []
    @State private var wobbles: [Int: Date] = [:]
    @State private var hintStart: Date?
    @State private var hintTick = 0
    @State private var party: Celebration?
    @State private var speakTask: Task<Void, Never>?
    @State private var flights: [Task<Void, Never>] = []

    private var target: Kind { asked[min(askNo, asked.count - 1)] }

    var body: some View {
        ZStack {
            scene
            VStack {
                HStack(alignment: .top, spacing: 16) {
                    levelButton(0, label: "Színek") {
                        ZStack {
                            BalloonBody(kind: Self.colours[1], line: 9).scaleEffect(0.22).offset(x: 13, y: -6)
                            BalloonBody(kind: Self.colours[0], line: 9).scaleEffect(0.27).offset(x: -10, y: 3)
                        }
                    }
                    levelButton(1, label: "Számok") {
                        Text("12").font(.fredoka(36, .bold)).foregroundStyle(Cartoon.ink)
                    }
                    Spacer()
                    RoundIconButton(symbol: "chevron.backward", fill: Cartoon.back, label: "Vissza") { Speech.stop(); router.back() }
                        .accessibilityIdentifier("back")
                }
                .padding(.horizontal, 28)
                .padding(.top, 20)
                Spacer()
            }
            if let party {
                CelebrationOverlay(party: party) {
                    guard self.party?.id == party.id else { return }
                    begin()
                }
                .id(party.id)
            }
        }
        .toolbar(.hidden, for: .navigationBar)
        .onAppear { begin() }
        .onDisappear {
            stopTasks()
            Speech.stop()
        }
        .task(id: hintTick) {
            // No right tap for 10 s: the asked balloons swell and shrink, without a word. Again every 10 s.
            while !Task.isCancelled {
                do { try await Task.sleep(nanoseconds: 10_000_000_000) } catch { return }
                guard party == nil else { return }
                hintStart = Date()
            }
        }
    }

    private func levelButton<Icon: View>(_ n: Int, label: String, @ViewBuilder icon: () -> Icon) -> some View {
        Button {
            Sound.tap.play()
            guard level != n else { return }
            level = n
            begin()
        } label: {
            icon().frame(width: 72, height: 72)
        }
        .buttonStyle(CartoonButtonStyle(fill: level == n ? Cartoon.selected : .white, radius: 24, selected: level == n))
        .accessibilityLabel(label)
        .accessibilityIdentifier("balloon-level-\(n)")
    }

    // MARK: Picture

    private var scene: some View {
        GeometryReader { geo in
            let layout = geo.size.width >= geo.size.height ? Board.lying : Board.standing
            let k = min(geo.size.width / layout.design.width, geo.size.height / layout.design.height)
            ZStack {
                TimelineView(.animation) { timeline in
                    sky(layout, timeline.date)
                }
                .zIndex(0)
                Ellipse()
                    .fill(Color(rgb: 0xBFE5B4))
                    .overlay(Ellipse().stroke(Cartoon.ink, lineWidth: 3))
                    .frame(width: layout.hill.width, height: layout.hill.height)
                    .contentShape(Ellipse())
                    .onTapGesture {} // a balloon behind the hill cannot be tapped
                    .position(x: layout.hill.midX, y: layout.hill.midY)
                    .accessibilityHidden(true)
                    .zIndex(1)
                Image("obj_hen")
                    .resizable()
                    .scaledToFit()
                    .frame(width: 225, height: 225)
                    .position(layout.hen)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
                    .zIndex(2)
                Button(action: askAgain) { bubble.contentShape(Rectangle()) }
                    .buttonStyle(PressableStyle())
                    .accessibilityElement()
                    .accessibilityAddTraits(.isButton)
                    .accessibilityIdentifier("balloon-target")
                    .accessibilityLabel(target.word)
                    .accessibilityValue("\(landed.count)")
                    .position(x: layout.hen.x - 215, y: layout.hen.y - 41)
                    .zIndex(3)
                TimelineView(.animation(paused: popped.isEmpty)) { timeline in
                    chicks(layout, timeline.date)
                }
                .allowsHitTesting(false)
                .accessibilityHidden(true)
                .zIndex(4)
            }
            .frame(width: layout.design.width, height: layout.design.height)
            .scaleEffect(k)
            .position(x: geo.size.width / 2, y: geo.size.height / 2)
        }
        .background(Color(rgb: 0xE3F1FC))
        .ignoresSafeArea()
    }

    /// The balloons that still fly.
    private func sky(_ layout: Board, _ now: Date) -> some View {
        let t = now.timeIntervalSince(start)
        return ZStack {
            ForEach(balloons.indices, id: \.self) { i in
                if popped[i] == nil {
                    let p = layout.place(i, t)
                    flying(i)
                        .rotationEffect(.degrees(sin(t * 1.1 + Double(i) * 1.7 + 0.6) * 4), anchor: .top)
                        .scaleEffect(swell(i, now))
                        .position(x: p.x + wobble(i, now), y: p.y + 76)
                }
            }
        }
        .frame(width: layout.design.width, height: layout.design.height)
    }

    /// A balloon with its string and chick. The whole of it can be tapped, and the first touch counts: a small finger
    /// that rests on a moving balloon would miss a normal button.
    private func flying(_ i: Int) -> some View {
        let kind = asked[balloons[i]]
        return ZStack(alignment: .top) {
            BalloonString()
                .stroke(Cartoon.ink, style: StrokeStyle(lineWidth: 3.5, lineCap: .round))
                .frame(width: 20, height: 74)
                .offset(y: 146)
            Image("obj_chick").resizable().scaledToFit().frame(width: 86, height: 86).offset(y: 205)
            BalloonBody(kind: kind, line: 4.5)
        }
        .frame(width: 160, height: 292, alignment: .top)
        .contentShape(Rectangle())
        .gesture(DragGesture(minimumDistance: 0).onChanged { _ in touch(i) })
        .accessibilityElement()
        .accessibilityAddTraits(.isButton)
        .accessibilityIdentifier("balloon-\(i)")
        .accessibilityLabel(kind.word)
        .accessibilityValue(balloons[i] == askNo ? "target" : "other")
        .accessibilityAction { touch(i) }
    }

    /// The burst of a popped balloon, and the freed chicks: on their way down, or beside the hen.
    private func chicks(_ layout: Board, _ now: Date) -> some View {
        ZStack {
            ForEach(Array(order.enumerated()), id: \.element) { n, i in
                if let pop = popped[i] {
                    let from = layout.place(i, pop.timeIntervalSince(start))
                    let home = layout.homes[n % layout.homes.count]
                    let d = max(0, now.timeIntervalSince(pop))
                    let u = min(1, d / Self.fall)
                    let e = CGFloat(u * u * (3 - 2 * u))
                    if d < 0.35 {
                        Burst(spread: CGFloat(d) * 90)
                            .stroke(Color(rgb: asked[balloons[i]].dark), style: StrokeStyle(lineWidth: 8, lineCap: .round))
                            .frame(width: 240, height: 240)
                            .opacity(1 - d / 0.45)
                            .position(from)
                    }
                    Image("obj_chick")
                        .resizable()
                        .scaledToFit()
                        .frame(width: 86, height: 86)
                        .rotationEffect(.degrees(sin(d * 14) * 12 * (1 - u)))
                        .position(x: from.x + (home.x - from.x) * e, y: from.y + 178 + (home.y - from.y - 178) * e)
                        .zIndex(Double(home.y))
                }
            }
        }
        .frame(width: layout.design.width, height: layout.design.height)
    }

    private func swell(_ i: Int, _ now: Date) -> CGFloat {
        guard let hintStart, balloons[i] == askNo else { return 1 }
        let d = now.timeIntervalSince(hintStart)
        guard d >= 0, d < 2.4 else { return 1 }
        return 1 + 0.12 * CGFloat(abs(sin(d * .pi / 0.8)))
    }

    private func wobble(_ i: Int, _ now: Date) -> CGFloat {
        guard let since = wobbles[i] else { return 0 }
        let d = now.timeIntervalSince(since)
        guard d >= 0, d < 0.5 else { return 0 }
        return CGFloat(sin(d * .pi * 8) * 10 * (1 - d / 0.5))
    }

    /// What the hen asks for, and a dot for each of the three chicks that are home.
    private var bubble: some View {
        let home = landed.filter { balloons.indices.contains($0) && balloons[$0] == askNo }.count
        return VStack(spacing: 6) {
            Group {
                if let digit = target.digit {
                    Text(digit).font(.fredoka(80, .bold)).foregroundStyle(Color(rgb: target.dark))
                } else {
                    BalloonBody(kind: target, line: 6).scaleEffect(0.52)
                }
            }
            .frame(width: 100, height: 84)
            HStack(spacing: 10) {
                ForEach(0..<Self.perKind, id: \.self) { n in
                    Circle()
                        .fill(n < home ? Color(rgb: 0xFBD25F) : Color(rgb: 0xEDE6DF))
                        .overlay(Circle().strokeBorder(n < home ? Cartoon.ink : Color(rgb: 0xCFC4BC), lineWidth: 2))
                        .frame(width: 20, height: 20)
                }
            }
        }
        .padding(.trailing, 30)
        .frame(width: 192, height: 142)
        .background(
            HenBubble()
                .fill(Color(rgb: 0xFFFDF8))
                .overlay(HenBubble().stroke(Cartoon.ink, style: StrokeStyle(lineWidth: 3, lineJoin: .round)))
        )
    }

    // MARK: Game

    private func stopTasks() {
        speakTask?.cancel()
        flights.forEach { $0.cancel() }
        flights = []
    }

    /// New balloons: three kinds, three balloons each.
    private func begin() {
        stopTasks()
        Speech.stop()
        var kinds = Array((level == 1 ? Self.digits : Self.colours).shuffled())
        // Hard to tell apart for a small child: blue and purple, 6 and 9.
        let twins = level == 1 ? ["hatos", "kilences"] : ["kék", "lila"]
        if let drop = twins.randomElement() { kinds.removeAll { $0.word == drop } }
        asked = Array(kinds.prefix(Self.count / Self.perKind))
        balloons = (0..<Self.count).map { $0 / Self.perKind }.shuffled()
        askNo = 0
        popped = [:]
        order = []
        landed = []
        wobbles = [:]
        party = nil
        start = Date()
        ask(after: 0.4)
    }

    private func ask(after delay: Double) {
        hintStart = nil
        hintTick += 1
        speakTask?.cancel()
        speakTask = Task {
            do { try await Task.sleep(nanoseconds: UInt64(delay * 1_000_000_000)) } catch { return }
            guard !Task.isCancelled else { return }
            say()
        }
    }

    private func say() {
        let word = target.word
        let article = "aeiouáéíóöőúüű".contains(word.first ?? "x") ? "az" : "a"
        Speech.say("Pukkaszd ki \(article) \(word) lufikat!")
    }

    /// The bubble beside the hen.
    private func askAgain() {
        guard party == nil else { return }
        Sound.tap.play()
        say()
    }

    /// Called again and again while the finger is down.
    private func touch(_ i: Int) {
        guard party == nil, popped[i] == nil, balloons.indices.contains(i) else { return }
        let now = Date()
        guard balloons[i] == askNo else {
            if let last = wobbles[i], now.timeIntervalSince(last) < 0.8 { return }
            wobbles[i] = now
            return
        }
        Sound.pop.play()
        popped[i] = now
        order.append(i)
        hintStart = nil
        hintTick += 1
        flights.append(Task { await land(i) })
    }

    /// The chick reaches the hen. The third one: the next question, or the party when all nine are home.
    @MainActor private func land(_ i: Int) async {
        do {
            try await Task.sleep(nanoseconds: UInt64(Self.fall * 1_000_000_000))
            landed.insert(i)
            Sound.twinkle.play()
            guard landed.count % Self.perKind == 0 else { return }
            try await Task.sleep(nanoseconds: 800_000_000)
        } catch { return }
        guard party == nil else { return }
        if askNo + 1 < asked.count {
            askNo += 1
            ask(after: 0.1)
        } else {
            Sound.fanfare.play()
            Speech.praise()
            party = Celebration.random()
        }
    }
}

// MARK: - Shapes

/// The balloon itself, 120 x 152, with its knot, and a digit when it has one.
private struct BalloonBody: View {
    let kind: BalloonGameView.Kind
    let line: CGFloat

    var body: some View {
        let paint = LinearGradient(colors: [Color(rgb: kind.light), Color(rgb: kind.dark)], startPoint: .top, endPoint: .bottom)
        let stroke = StrokeStyle(lineWidth: line, lineJoin: .round)
        ZStack {
            Knot().fill(paint).overlay(Knot().stroke(Cartoon.ink, style: stroke))
            Skin().fill(paint).overlay(Skin().stroke(Cartoon.ink, style: stroke))
            Shine().stroke(Color.white.opacity(0.8), style: StrokeStyle(lineWidth: 8, lineCap: .round))
            if let digit = kind.digit {
                Text(digit).font(.fredoka(74, .bold)).foregroundStyle(.white).position(x: 60, y: 70)
            }
        }
        .frame(width: 120, height: 152)
    }

    private struct Skin: Shape {
        func path(in r: CGRect) -> Path {
            var p = Path()
            p.move(to: CGPoint(x: 60, y: 2))
            p.addCurve(to: CGPoint(x: 118, y: 64), control1: CGPoint(x: 96, y: 2), control2: CGPoint(x: 120, y: 30))
            p.addCurve(to: CGPoint(x: 60, y: 138), control1: CGPoint(x: 115, y: 98), control2: CGPoint(x: 86, y: 138))
            p.addCurve(to: CGPoint(x: 2, y: 64), control1: CGPoint(x: 34, y: 138), control2: CGPoint(x: 5, y: 98))
            p.addCurve(to: CGPoint(x: 60, y: 2), control1: CGPoint(x: 0, y: 30), control2: CGPoint(x: 24, y: 2))
            p.closeSubpath()
            return p
        }
    }

    private struct Knot: Shape {
        func path(in r: CGRect) -> Path {
            var p = Path()
            p.move(to: CGPoint(x: 60, y: 135))
            p.addLine(to: CGPoint(x: 49, y: 150))
            p.addLine(to: CGPoint(x: 71, y: 150))
            p.closeSubpath()
            return p
        }
    }

    private struct Shine: Shape {
        func path(in r: CGRect) -> Path {
            var p = Path()
            p.move(to: CGPoint(x: 22, y: 60))
            p.addQuadCurve(to: CGPoint(x: 42, y: 22), control: CGPoint(x: 22, y: 34))
            return p
        }
    }
}

private struct BalloonString: Shape {
    func path(in r: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: r.midX, y: r.minY + 4))
        p.addQuadCurve(to: CGPoint(x: r.midX + 2, y: r.midY), control: CGPoint(x: r.minX, y: r.height * 0.3))
        p.addQuadCurve(to: CGPoint(x: r.midX, y: r.maxY), control: CGPoint(x: r.maxX, y: r.height * 0.75))
        return p
    }
}

/// Ten short lines around the place of a popped balloon.
private struct Burst: Shape {
    var spread: CGFloat
    func path(in r: CGRect) -> Path {
        var p = Path()
        for n in 0..<10 {
            let a = CGFloat(n) * .pi / 5
            let near = 58 + spread, far = 80 + spread
            p.move(to: CGPoint(x: r.midX + cos(a) * near, y: r.midY + sin(a) * near))
            p.addLine(to: CGPoint(x: r.midX + cos(a) * far, y: r.midY + sin(a) * far))
        }
        return p
    }
}

/// A rounded box with a small tail on its right side, towards the hen.
private struct HenBubble: Shape {
    func path(in r: CGRect) -> Path {
        let x = r.maxX - 30, c: CGFloat = 26, m = r.midY + 3
        var p = Path()
        p.move(to: CGPoint(x: r.minX + c, y: r.minY))
        p.addArc(tangent1End: CGPoint(x: x, y: r.minY), tangent2End: CGPoint(x: x, y: r.maxY), radius: c)
        p.addLine(to: CGPoint(x: x, y: m - 18))
        p.addLine(to: CGPoint(x: r.maxX, y: m))
        p.addLine(to: CGPoint(x: x, y: m + 18))
        p.addArc(tangent1End: CGPoint(x: x, y: r.maxY), tangent2End: CGPoint(x: r.minX, y: r.maxY), radius: c)
        p.addArc(tangent1End: CGPoint(x: r.minX, y: r.maxY), tangent2End: CGPoint(x: r.minX, y: r.minY), radius: c)
        p.addArc(tangent1End: CGPoint(x: r.minX, y: r.minY), tangent2End: CGPoint(x: r.maxX, y: r.minY), radius: c)
        p.closeSubpath()
        return p
    }
}
