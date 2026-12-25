import SwiftUI

/// "Betűvadászat": the cat asks for a letter ("Keresd meg az A betűt!"). Letters hide in one calm garden, each in the
/// colour of its place (leaves, roof, cloud, pond ...), some half behind a curtain, a door or a bush. The child taps the
/// asked ones: each turns into a cookie, flies to the cat and is eaten. A wrong letter only wiggles, with a soft sound.
/// No score, no penalty, no timer. All eaten: the mascots celebrate and the cat asks for the next letter.
struct LetterHuntView: View {
    @EnvironmentObject private var router: Router

    /// Every single-sign letter of the alphabet, accents included (no digraphs: they would not fit a hiding place).
    static let pool: [String] = Alphabet.all.map(\.text).filter { $0.count == 1 }

    /// The letters the cat asks for: the parent's choice, or all of them.
    private static var askable: [String] {
        let chosen = LearnSettings.letters.filter { pool.contains($0) }
        return chosen.isEmpty ? pool : chosen
    }

    /// One hiding place on the picture: its middle on a lying (1080 x 810) and on a standing iPad (810 x 1080),
    /// the letter's size, tilt and colours. `covered`: the front picture hides a part of it.
    struct Spot {
        let land: CGPoint, port: CGPoint
        let size: CGFloat
        let tilt: Double
        let fill: UInt32, edge: UInt32
        var covered = false
    }

    /// Printed by tools/draw_letter_hunt.py, which draws the picture. Change them there.
    static let spots: [Spot] = [
        Spot(land: CGPoint(x: 735, y: 182), port: CGPoint(x: 565, y: 242), size: 82, tilt: -6, fill: 0xDDEAF5, edge: 0xC6DAEB),
        Spot(land: CGPoint(x: 842, y: 185), port: CGPoint(x: 672, y: 245), size: 76, tilt: 7, fill: 0xDDEAF5, edge: 0xC6DAEB),
        Spot(land: CGPoint(x: 225, y: 132), port: CGPoint(x: 225, y: 262), size: 82, tilt: -5, fill: 0x86C482, edge: 0xC4EBBF),
        Spot(land: CGPoint(x: 118, y: 252), port: CGPoint(x: 118, y: 382), size: 84, tilt: -10, fill: 0x86C482, edge: 0xC4EBBF),
        Spot(land: CGPoint(x: 262, y: 242), port: CGPoint(x: 262, y: 372), size: 88, tilt: 8, fill: 0x86C482, edge: 0xC4EBBF),
        Spot(land: CGPoint(x: 180, y: 368), port: CGPoint(x: 180, y: 498), size: 82, tilt: 6, fill: 0x86C482, edge: 0xC4EBBF),
        Spot(land: CGPoint(x: 214, y: 585), port: CGPoint(x: 214, y: 715), size: 70, tilt: -4, fill: 0xA87048, edge: 0xDDAE86),
        Spot(land: CGPoint(x: 588, y: 350), port: CGPoint(x: 578, y: 490), size: 80, tilt: 5, fill: 0xD9726D, edge: 0xF9BDB8),
        Spot(land: CGPoint(x: 692, y: 348), port: CGPoint(x: 682, y: 488), size: 80, tilt: -5, fill: 0xD9726D, edge: 0xF9BDB8),
        Spot(land: CGPoint(x: 588, y: 498), port: CGPoint(x: 578, y: 638), size: 74, tilt: 0, fill: 0xE9BD55, edge: 0xFFF0BD, covered: true),
        Spot(land: CGPoint(x: 716, y: 545), port: CGPoint(x: 706, y: 685), size: 60, tilt: 0, fill: 0xB98A70, edge: 0x7A5344, covered: true),
        Spot(land: CGPoint(x: 535, y: 740), port: CGPoint(x: 215, y: 1017), size: 76, tilt: -5, fill: 0x82BAE8, edge: 0xC9E5FA),
        Spot(land: CGPoint(x: 655, y: 738), port: CGPoint(x: 335, y: 1015), size: 70, tilt: 6, fill: 0x82BAE8, edge: 0xC9E5FA),
        Spot(land: CGPoint(x: 345, y: 676), port: CGPoint(x: 345, y: 791), size: 88, tilt: 6, fill: 0xD3EDB4, edge: 0x8CC487, covered: true),
        Spot(land: CGPoint(x: 128, y: 735), port: CGPoint(x: 128, y: 850), size: 80, tilt: -6, fill: 0x62A870, edge: 0xA2D7AA),
        Spot(land: CGPoint(x: 236, y: 742), port: CGPoint(x: 236, y: 857), size: 78, tilt: 5, fill: 0x62A870, edge: 0xA2D7AA),
        Spot(land: CGPoint(x: 828, y: 525), port: CGPoint(x: 385, y: 712), size: 74, tilt: 8, fill: 0xB5DDA6, edge: 0xDDF3D3),
        Spot(land: CGPoint(x: 435, y: 645), port: CGPoint(x: 485, y: 832), size: 72, tilt: -8, fill: 0x93CB8E, edge: 0xC6EBC1),
    ]

    /// How many spots hold the asked letter.
    static let targets = 5
    /// How many spots hold a letter in one round (the rest stay empty).
    static let filled = 14

    struct Round {
        /// Letter in each spot index (nil: no letter there).
        var letters: [Int: String]
        let target: String
    }

    /// The way of an asked letter: tapped it pops up as a cookie, then it flies to the cat, then it is eaten.
    enum Found { case popped, flying, eaten }

    @State private var order: [String] = LetterHuntView.askable.shuffled()
    @State private var roundNo = 0
    @State private var round = LetterHuntView.makeRound(target: "A")
    @State private var found: [Int: Found] = [:]
    @State private var wiggles: [Int: Int] = [:]
    @State private var hint: Int?
    @State private var hintTick = 0
    @State private var hintPulse = false
    @State private var munch = false
    @State private var party: Celebration?
    @State private var speakTask: Task<Void, Never>?
    @State private var flights: [Task<Void, Never>] = []

    private var eaten: Int { found.values.filter { $0 == .eaten }.count }
    /// All asked letters are tapped: no more taps until the next round.
    private var advancing: Bool { found.count >= Self.targets }

    /// The letter without its accent: "Ö" and "Ő" are hard to tell apart in the leaves, so they never hide beside "O".
    private static func base(_ letter: String) -> String { letter.folding(options: .diacriticInsensitive, locale: nil) }

    static func makeRound(target: String) -> Round {
        let idx = Array(spots.indices).shuffled().prefix(filled)
        // With a small letter set the same few letters hide more than once, so the child meets only letters it learns.
        var others = askable.filter { base($0) != base(target) }.shuffled()
        if others.count < 2 {
            let known = others
            let spare = pool.filter { base($0) != base(target) && !known.contains($0) }.shuffled()
            others += spare.prefix(2 - known.count)
        }
        var letters: [Int: String] = [:]
        for (n, i) in idx.enumerated() {
            letters[i] = n < targets ? target : others[(n - targets) % others.count]
        }
        return Round(letters: letters, target: target)
    }

    var body: some View {
        ZStack {
            scene
            VStack {
                HStack(alignment: .top) {
                    Button(action: askAgain) {
                        IconGlyph(symbol: "speaker.wave.2.fill", size: 52)
                            .frame(width: 72, height: 72)
                    }
                    .buttonStyle(CartoonButtonStyle(fill: Cartoon.sound, radius: 24))
                    .accessibilityLabel("Hallgasd újra")
                    .accessibilityIdentifier("hunt-say")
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
                    self.party = nil
                    next()
                }
                .id(party.id)
            }
        }
        .toolbar(.hidden, for: .navigationBar)
        .onAppear {
            SoundBank.shared.background(.garden, on: true)
            begin(target: order[roundNo])
        }
        .onDisappear {
            SoundBank.shared.background(.garden, on: false)
            speakTask?.cancel()
            flights.forEach { $0.cancel() }
            Speech.stop()
        }
        .task(id: hintTick) {
            // Stuck for 10 s: one asked letter hops, without a word. It comes again every 10 s until the next tap.
            while !Task.isCancelled {
                do { try await Task.sleep(nanoseconds: 10_000_000_000) } catch { return }
                guard !Task.isCancelled, !advancing else { return }
                hint = round.letters.filter { $0.value == round.target && found[$0.key] == nil }.keys.randomElement()
                hintPulse = false
                withAnimation(.easeInOut(duration: 0.4).repeatCount(6, autoreverses: true)) { hintPulse = true }
                do { try await Task.sleep(nanoseconds: 2_400_000_000) } catch { return }
                guard !Task.isCancelled else { return }
                hintPulse = false
            }
        }
    }

    // MARK: Picture

    private var scene: some View {
        GeometryReader { geo in
            let lying = geo.size.width >= geo.size.height
            // Everything is laid out on 1080 x 810 (standing: 810 x 1080), as big as fits, in the middle of the screen.
            let design = lying ? CGSize(width: 1080, height: 810) : CGSize(width: 810, height: 1080)
            let art = lying ? CGSize(width: 1280, height: 910) : CGSize(width: 930, height: 1280)
            let k = min(geo.size.width / design.width, geo.size.height / design.height)
            let cat = lying ? CGPoint(x: 957, y: 677) : CGPoint(x: 687, y: 962)
            ZStack {
                picture(lying ? "hunt_land_back" : "hunt_port_back", art, design).zIndex(0)
                picture(lying ? "hunt_land_front" : "hunt_port_front", art, design).zIndex(2)
                ForEach(Self.spots.indices, id: \.self) { i in
                    if let letter = round.letters[i], found[i] != .eaten {
                        letterView(i, letter)
                            .position(found[i] == .flying ? CGPoint(x: cat.x - 2, y: cat.y - 28)
                                                          : (lying ? Self.spots[i].land : Self.spots[i].port))
                            .zIndex(found[i] != nil ? 5 : (Self.spots[i].covered ? 1 : 3))
                    }
                }
                Image("mascot_cat")
                    .resizable()
                    .scaledToFit()
                    .scaleEffect(x: -1) // the cat looks at the garden
                    .frame(width: 235, height: 235)
                    .scaleEffect(munch ? 1.12 : 1, anchor: .bottom)
                    .animation(.spring(response: 0.25, dampingFraction: 0.45), value: munch)
                    .position(cat)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
                    .zIndex(4)
                // A tap on the asked letter says it again, like the speaker button.
                Button(action: askAgain) { bubble.contentShape(BubbleShape()) }
                    .buttonStyle(PressableStyle())
                    .accessibilityElement()
                    .accessibilityAddTraits(.isButton)
                    .accessibilityIdentifier("hunt-target")
                    .accessibilityLabel(round.target)
                    .position(x: cat.x - 7, y: cat.y - 155)
                    .zIndex(4)
            }
            .frame(width: design.width, height: design.height)
            .scaleEffect(k)
            .position(x: geo.size.width / 2, y: geo.size.height / 2)
        }
        .background(Color(rgb: 0xCBE6FA))
        .ignoresSafeArea()
    }

    private func picture(_ name: String, _ art: CGSize, _ design: CGSize) -> some View {
        Image(name)
            .resizable()
            .frame(width: art.width, height: art.height)
            .position(x: design.width / 2, y: design.height / 2)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }

    /// What the cat asks for, and one small cookie for each letter it has eaten.
    private var bubble: some View {
        VStack(spacing: 2) {
            Text(round.target)
                .font(.fredoka(58, .bold))
                .foregroundStyle(Cartoon.letters[roundNo % Cartoon.letters.count])
                .frame(height: 62)
            HStack(spacing: 7) {
                ForEach(0..<Self.targets, id: \.self) { i in
                    Circle()
                        .fill(i < eaten ? Color(rgb: 0xE2AE6C) : Color(rgb: 0xEDE6DF))
                        .overlay(Circle().strokeBorder(i < eaten ? Cartoon.ink : Color(rgb: 0xCFC4BC), lineWidth: 2))
                        .frame(width: 17, height: 17)
                }
            }
        }
        .padding(.top, 2)
        .padding(.bottom, 24)
        .frame(width: 140, height: 112)
        .background(
            BubbleShape()
                .fill(Color.white)
                .overlay(BubbleShape().stroke(Cartoon.ink, style: StrokeStyle(lineWidth: 3, lineJoin: .round)))
        )
    }

    /// A rounded box with a small tail at the bottom.
    private struct BubbleShape: Shape {
        func path(in r: CGRect) -> Path {
            let b = r.maxY - 20, c: CGFloat = 24, m = r.midX + 14
            var p = Path()
            p.move(to: CGPoint(x: r.minX + c, y: r.minY))
            p.addArc(tangent1End: CGPoint(x: r.maxX, y: r.minY), tangent2End: CGPoint(x: r.maxX, y: b), radius: c)
            p.addArc(tangent1End: CGPoint(x: r.maxX, y: b), tangent2End: CGPoint(x: r.minX, y: b), radius: c)
            p.addLine(to: CGPoint(x: m + 12, y: b))
            p.addLine(to: CGPoint(x: m, y: r.maxY))
            p.addLine(to: CGPoint(x: m - 12, y: b))
            p.addArc(tangent1End: CGPoint(x: r.minX, y: b), tangent2End: CGPoint(x: r.minX, y: r.minY), radius: c)
            p.addArc(tangent1End: CGPoint(x: r.minX, y: r.minY), tangent2End: CGPoint(x: r.maxX, y: r.minY), radius: c)
            p.closeSubpath()
            return p
        }
    }

    private func letterView(_ i: Int, _ letter: String) -> some View {
        let spot = Self.spots[i]
        let state = found[i]
        return Button { tap(i) } label: {
            Group {
                if state == nil {
                    Text(letter)
                        .foregroundStyle(Color(rgb: spot.fill))
                        .background(Text(letter).foregroundStyle(Color(rgb: spot.edge)).offset(y: 3))
                } else {
                    cookie(letter)
                }
            }
            .font(.fredoka(spot.size * 1.05, .bold))
            .fixedSize()
            .frame(width: 92, height: 92)
            .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .rotationEffect(.degrees(state == nil ? spot.tilt : 0))
        .scaleEffect(state == .popped ? 1.4 : (state == .flying ? 0.5 : (hint == i && hintPulse ? 1.18 : 1)))
        .modifier(WiggleEffect(amount: CGFloat(wiggles[i] ?? 0)))
        // A found letter lies over the others: let taps through to the letter below.
        .allowsHitTesting(state == nil)
        .accessibilityElement()
        .accessibilityIdentifier("hunt-spot-\(i)")
        .accessibilityLabel(letter)
        .accessibilityValue(state != nil ? "found" : (letter == round.target ? "target" : "other"))
    }

    /// The letter as a biscuit: golden, with the dark outline of everything the child can hold.
    private func cookie(_ letter: String) -> some View {
        ZStack {
            ForEach(0..<12, id: \.self) { n in
                let a = Double(n) * .pi / 6
                Text(letter).foregroundStyle(Cartoon.ink).offset(x: 4 * cos(a), y: 4 * sin(a))
            }
            Text(letter).foregroundStyle(LinearGradient(colors: [Color(rgb: 0xF8DDB0), Color(rgb: 0xE2AE6C)],
                                                        startPoint: .top, endPoint: .bottom))
        }
    }

    // MARK: Game

    private func article(_ name: String) -> String {
        "aeiouáéíóöőúüű".contains(name.lowercased().first ?? "x") ? "az" : "a"
    }

    private func nameOf(_ letter: String) -> String { Alphabet.letter(letter)?.name ?? letter.lowercased() }

    private func ask() {
        let name = nameOf(round.target)
        Speech.say("Keresd meg \(article(name)) \(name) betűt!")
    }

    /// The speaker button and the bubble above the cat.
    private func askAgain() {
        guard !advancing else { return }
        Sound.tap.play()
        ask()
    }

    private func begin(target: String) {
        flights.forEach { $0.cancel() }
        flights = []
        round = Self.makeRound(target: target)
        found = [:]
        wiggles = [:]
        hint = nil
        hintPulse = false
        munch = false
        party = nil
        hintTick += 1
        speakTask?.cancel()
        speakTask = Task {
            do { try await Task.sleep(nanoseconds: 400_000_000) } catch { return }
            guard !Task.isCancelled else { return }
            ask()
        }
    }

    private func tap(_ i: Int) {
        guard !advancing, let letter = round.letters[i], found[i] == nil else { return }
        hint = nil
        hintPulse = false
        hintTick += 1
        // Only sounds here: the voice names the letter at the start, on the speaker button and on the bubble (Balázs, 2026-12-22).
        if letter == round.target {
            PackSound.leaves.play(else: .pop)
            withAnimation(.spring(response: 0.35, dampingFraction: 0.55)) { found[i] = .popped }
            flights.append(Task { await feed(i) })
        } else {
            Sound.tap.play()
            withAnimation(.linear(duration: 0.4)) { wiggles[i, default: 0] += 1 }
        }
    }

    /// The cookie flies to the cat, and the cat eats it. After the last one the party starts.
    @MainActor private func feed(_ i: Int) async {
        do {
            try await Task.sleep(nanoseconds: 650_000_000)
            withAnimation(.easeInOut(duration: 0.6)) { found[i] = .flying }
            try await Task.sleep(nanoseconds: 620_000_000)
            found[i] = .eaten
            munch = true
            PackSound.cookie.play(else: .twinkle)
            try await Task.sleep(nanoseconds: 220_000_000)
            munch = false
            guard eaten >= Self.targets, party == nil else { return }
            // The cat is full and happy. It finishes before the fanfare.
            try await Task.sleep(nanoseconds: 300_000_000)
            if PackSound.happyCat.play() { try await Task.sleep(nanoseconds: 1_200_000_000) }
        } catch { return }
        guard party == nil else { return }
        Sound.fanfare.play()
        Speech.praise()
        party = Celebration.random()
    }

    private func next() {
        roundNo += 1
        if roundNo >= order.count {
            let last = order.last
            order.shuffle()
            if order.first == last { order.reverse() } // not the same letter twice in a row
            roundNo = 0
        }
        withAnimation(.easeInOut(duration: 0.3)) { begin(target: order[roundNo]) }
    }
}
