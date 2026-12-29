import SwiftUI

/// "Színkeverő": a painting lost its colours. The cat shows the colour it needs next; the child taps two of the five
/// paints (three on the harder levels), they pour into the bowl, swirl, and become a new colour. A colour the painting still needs flows to its place;
/// any other one shows itself and the bowl empties. Five colours: the painting is done, the mascots celebrate, and the next
/// painting comes. No score, no penalty, no timer.
/// Three levels (buttons that show the doses, remembered; Balázs, 2026-12-29): two paints; three different paints; two doses
/// of one paint and one of another, which gives the shades between the easy colours.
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

        /// Its letter in the recipes of `Mix`.
        var letter: Character {
            switch self {
            case .red: return "r"
            case .yellow: return "y"
            case .blue: return "b"
            case .white: return "w"
            case .black: return "k"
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

    /// What the paints give, as real paint does. The raw value is the recipe: one letter per dose, in the order of `Paint`.
    /// Any two or three doses give a colour here, except one paint alone: that stays itself (nil).
    enum Mix: String {
        // two paints
        case orange = "ry"
        case green = "yb"
        case purple = "rb"
        case pink = "rw"
        case lightYellow = "yw"
        case lightBlue = "bw"
        case darkRed = "rk"
        case olive = "yk"
        case darkBlue = "bk"
        case grey = "wk"
        // three different paints
        case brown = "ryb"
        case peach = "ryw"
        case rust = "ryk"
        case lilac = "rbw"
        case darkPurple = "rbk"
        case dustyPink = "rwk"
        case mint = "ybw"
        case darkGreen = "ybk"
        case sand = "ywk"
        case greyBlue = "bwk"
        // two doses of one paint and one of another
        case redOrange = "rry"
        case gold = "ryy"
        case raspberry = "rrb"
        case violet = "rbb"
        case deepPink = "rrw"
        case palePink = "rww"
        case cherry = "rrk"
        case deepRed = "rkk"
        case apple = "yyb"
        case blueGreen = "ybb"
        case lemon = "yyw"
        case cream = "yww"
        case mustard = "yyk"
        case deepOlive = "ykk"
        case skyBlue = "bbw"
        case paleBlue = "bww"
        case seaBlue = "bbk"
        case nightBlue = "bkk"
        case lightGrey = "wwk"
        case darkGrey = "wkk"

        private var look: (colour: UInt32, name: String) {
            switch self {
            case .orange: return (0xF9AE62, "narancssárga")
            case .green: return (0x9AD493, "zöld")
            case .purple: return (0xB99AE6, "lila")
            case .pink: return (0xF9B9CB, "rózsaszín")
            case .lightYellow: return (0xFDEFB0, "világossárga")
            case .lightBlue: return (0xC3E2FA, "világoskék")
            case .darkRed: return (0xB5545F, "bordó")
            case .olive: return (0xB3AB5E, "olajzöld")
            case .darkBlue: return (0x5479B5, "sötétkék")
            case .grey: return (0xBDB8BE, "szürke")
            case .brown: return (0x8F6A55, "barna")
            case .peach: return (0xFCCBA3, "barackszínű")
            case .rust: return (0xB8683F, "rozsdabarna")
            case .lilac: return (0xDCC9F3, "halványlila")
            case .darkPurple: return (0x6E5594, "sötétlila")
            case .dustyPink: return (0xCB939F, "mályvaszínű")
            case .mint: return (0xC5EBCC, "mentazöld")
            case .darkGreen: return (0x5D9164, "sötétzöld")
            case .sand: return (0xCDC48C, "homokszínű")
            case .greyBlue: return (0x93A9C3, "szürkéskék")
            case .redOrange: return (0xF48E62, "narancspiros")
            case .gold: return (0xFABF58, "aranysárga")
            case .raspberry: return (0xD080B4, "málnaszínű")
            case .violet: return (0x9893EA, "ibolyakék")
            case .deepPink: return (0xF598A4, "sötét rózsaszín")
            case .palePink: return (0xFCD6E0, "halvány rózsaszín")
            case .cherry: return (0xC65A63, "meggypiros")
            case .deepRed: return (0x854B57, "sötétbordó")
            case .apple: return (0xC6DE7C, "almazöld")
            case .blueGreen: return (0x76C4B2, "kékeszöld")
            case .lemon: return (0xFCE48A, "citromsárga")
            case .cream: return (0xFEF6D6, "krémszínű")
            case .mustard: return (0xD2BE58, "mustársárga")
            case .deepOlive: return (0x87804F, "sötét olajzöld")
            case .skyBlue: return (0x9FCBF4, "égszínkék")
            case .paleBlue: return (0xDDEEFC, "halványkék")
            case .seaBlue: return (0x6592CF, "tengerkék")
            case .nightBlue: return (0x4C608C, "éjkék")
            case .lightGrey: return (0xDAD6DA, "világosszürke")
            case .darkGrey: return (0x8B8189, "sötétszürke")
            }
        }

        var colour: UInt32 { look.colour }
        var name: String { look.name }

        /// The paints of the recipe; a paint with two doses is in it twice.
        var paints: [Paint] { rawValue.compactMap { letter in Paint.allCases.first { $0.letter == letter } } }

        static func of(_ doses: [Paint]) -> Mix? {
            var recipe = ""
            for paint in Paint.allCases {
                for dose in doses where dose == paint { recipe.append(dose.letter) }
            }
            return Mix(rawValue: recipe)
        }
    }

    /// One uncoloured part of a painting: its picture (`mix_<scene>_<id>`), its colour on each level and its middle on the 600 x 420 painting.
    struct Part {
        let id: String
        let mixes: [Mix]
        let middle: CGPoint
    }

    struct Painting {
        let id: String
        let parts: [Part]
    }

    /// Drawn by tools/draw_colour_mix.py. Each mix of the first two levels is in at least one painting.
    static let scenes: [Painting] = [
        Painting(id: "farm", parts: [
            Part(id: "roof", mixes: [.orange, .brown, .redOrange], middle: CGPoint(x: 210, y: 175)),
            Part(id: "hill", mixes: [.green, .sand, .apple], middle: CGPoint(x: 300, y: 385)),
            Part(id: "balloon", mixes: [.purple, .lilac, .deepPink], middle: CGPoint(x: 450, y: 95)),
            Part(id: "pig", mixes: [.pink, .dustyPink, .palePink], middle: CGPoint(x: 420, y: 325)),
            Part(id: "sky", mixes: [.lightBlue, .peach, .paleBlue], middle: CGPoint(x: 290, y: 60)),
        ]),
        Painting(id: "sea", parts: [
            Part(id: "sail", mixes: [.orange, .peach, .cherry], middle: CGPoint(x: 230, y: 150)),
            Part(id: "hull", mixes: [.darkRed, .rust, .deepRed], middle: CGPoint(x: 205, y: 245)),
            Part(id: "whale", mixes: [.grey, .greyBlue, .darkGrey], middle: CGPoint(x: 450, y: 235)),
            Part(id: "sea", mixes: [.darkBlue, .darkGreen, .seaBlue], middle: CGPoint(x: 300, y: 350)),
            Part(id: "sky", mixes: [.lightYellow, .mint, .cream], middle: CGPoint(x: 370, y: 100)),
        ]),
        Painting(id: "garden", parts: [
            Part(id: "cap", mixes: [.darkRed, .darkPurple, .raspberry], middle: CGPoint(x: 466, y: 200)),
            Part(id: "shell", mixes: [.olive, .rust, .mustard], middle: CGPoint(x: 158, y: 305)),
            Part(id: "flower", mixes: [.purple, .peach, .violet], middle: CGPoint(x: 330, y: 222)),
            Part(id: "hill", mixes: [.green, .darkGreen, .blueGreen], middle: CGPoint(x: 340, y: 385)),
            Part(id: "sky", mixes: [.lightBlue, .mint, .skyBlue], middle: CGPoint(x: 350, y: 70)),
        ]),
    ]

    @AppStorage("mix.level") private var storedLevel = 0
    @State private var sceneNo = Int.random(in: 0..<ColourMixView.scenes.count)
    /// The asked parts, first the one the cat asks for now.
    @State private var wanted: [Int] = []
    /// Parts whose paint spreads or is done.
    @State private var filled: Set<Int> = []
    /// The paints tapped for this bowl (`doses` at most), and how many of them are already in it.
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
    private var level: Int { min(max(storedLevel, 0), Self.levels.count - 1) }
    /// How many taps fill the bowl.
    private var doses: Int { Self.levels[level].dots.count }
    private var asked: Mix? { wanted.first.map { mix(of: $0) } }
    private func mix(of part: Int) -> Mix { scene.parts[part].mixes[level] }
    /// The colour of the bowl when every dose is in.
    private var result: UInt32 { Mix.of(picks)?.colour ?? picks.first?.colour ?? 0xFFFFFF }

    /// The level buttons show how many doses go into the bowl, and which are the same.
    static let levels: [(dots: [Paint], label: String)] = [
        ([.red, .yellow], "Két festék"),
        ([.red, .yellow, .blue], "Három festék"),
        ([.red, .red, .yellow], "Egy festékből két adag"),
    ]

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
            controls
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
                guard party == nil, let asked, picks.count < doses else { continue }
                // What is still missing; nothing helps when a wrong paint is in already.
                var missing = asked.paints
                let fits = picks.allSatisfy { pick in
                    guard let i = missing.firstIndex(of: pick) else { return false }
                    missing.remove(at: i)
                    return true
                }
                let paint = fits ? missing.randomElement() : nil
                withAnimation(.easeInOut(duration: 0.3).repeatCount(5, autoreverses: true)) { hint = paint }
                do { try await Task.sleep(nanoseconds: 1_500_000_000) } catch { return }
                withAnimation(.easeInOut(duration: 0.2)) { hint = nil }
            }
        }
    }

    // MARK: Buttons

    /// Speaker, levels and Back. Lying, the levels stand under Back, beside the painting; standing, they are in the top row.
    private var controls: some View {
        GeometryReader { geo in
            let lying = geo.size.width >= geo.size.height
            HStack(alignment: .top, spacing: 12) {
                Button(action: askAgain) {
                    IconGlyph(symbol: "speaker.wave.2.fill", size: 52)
                        .frame(width: 72, height: 72)
                }
                .buttonStyle(CartoonButtonStyle(fill: Cartoon.sound, radius: 24))
                .accessibilityLabel("Hallgasd újra")
                .accessibilityIdentifier("mix-say")
                Spacer()
                if !lying {
                    ForEach(Self.levels.indices, id: \.self) { levelButton($0) }
                    Spacer()
                }
                VStack(alignment: .trailing, spacing: 14) {
                    RoundIconButton(symbol: "chevron.backward", fill: Cartoon.back, label: "Vissza") { Speech.stop(); router.tapBack() }
                        .accessibilityIdentifier("back")
                    if lying {
                        ForEach(Self.levels.indices, id: \.self) { levelButton($0) }
                    }
                }
            }
            .padding(.horizontal, 28)
            .padding(.top, 20)
        }
    }

    /// A level choice for a child who cannot read: the doses in dots.
    private func levelButton(_ i: Int) -> some View {
        let on = level == i
        return Button {
            guard level != i else { return }
            Sound.tap.play()
            storedLevel = i
            begin()
        } label: {
            HStack(spacing: 3) {
                ForEach(Self.levels[i].dots.indices, id: \.self) { d in
                    Circle()
                        .fill(Color(rgb: Self.levels[i].dots[d].colour))
                        .overlay(Circle().strokeBorder(Cartoon.ink, lineWidth: 2.5))
                        .frame(width: 19, height: 19)
                }
            }
            .frame(width: 78, height: 60)
        }
        .buttonStyle(CartoonButtonStyle(fill: on ? Cartoon.selected : .white, radius: 20, selected: on))
        .accessibilityLabel(Self.levels[i].label)
        .accessibilityIdentifier("mix-level-\(i)")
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
                    .accessibilityLabel(asked?.name ?? "")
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
                        .fill(Color(rgb: mix(of: i).colour))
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
                    .foregroundStyle(Color(rgb: mix(of: i).colour))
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
            .fill(Color(rgb: asked?.colour ?? 0xFFFFFF))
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
            // One drop per dose on the side of the bowl: the empty ones show how many are still to come.
            HStack(spacing: 8) {
                ForEach(0..<doses, id: \.self) { i in
                    Circle()
                        .fill(i < picks.count ? Color(rgb: picks[i].colour) : Cartoon.ink.opacity(0.08))
                        .overlay(Circle().strokeBorder(Cartoon.ink.opacity(i < picks.count ? 1 : 0.4), lineWidth: 2.5))
                        .frame(width: 26, height: 26)
                }
            }
            .offset(y: 68)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    /// The paint seen from above (the bowl flattens it): the first paint, then all of them turning into each other, then the new colour.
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
            }
            if inBowl > 2 {
                SwirlShape()
                    .fill(Color(rgb: picks[2].colour))
                    .padding(38)
                    .rotationEffect(.degrees(swirl ? 710 : 90))
                    .transition(.scale(scale: 0.1).combined(with: .opacity))
            }
            if inBowl == doses {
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
                .rotationEffect(.degrees(up ? -62 : 0))
                .offset(x: up ? pour.x - home.x : 0, y: up ? pour.y - home.y : 0)
                // The place of the pot takes taps while the pot is up, so a second dose of the same paint can be tapped at once.
                .contentShape(Rectangle())
        }
        .buttonStyle(PressableStyle())
        .accessibilityLabel(paint.name)
        .accessibilityIdentifier("mix-pot-\(paint.rawValue)")
        .offset(y: hint == paint ? -18 : 0)
        .position(home)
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
        hint = nil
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
        Speech.say("Keverj \(asked.name) festéket!")
    }

    /// The speaker button and the bubble above the cat.
    private func askAgain() {
        guard party == nil, asked != nil else { return }
        Sound.tap.play()
        ask()
    }

    /// A tap pours that paint. The next tap may come while a paint still pours: it waits for its turn.
    private func tap(_ paint: Paint) {
        guard party == nil, !wanted.isEmpty, picks.count < doses else { return }
        hintTick += 1
        hint = nil
        Sound.tap.play()
        picks.append(paint)
        if game == nil {
            game = Task { await run() }
        }
    }

    /// Checks again on the main actor: a level button may have emptied the bowl just as the sleep ended.
    @MainActor private func wait(_ seconds: Double) async throws {
        try await Task.sleep(nanoseconds: UInt64(seconds * 1_000_000_000))
        try Task.checkCancellation()
    }

    /// Pours every tapped paint, and mixes when every dose is in. Ends when there is nothing to pour.
    @MainActor private func run() async {
        do {
            while inBowl < picks.count {
                try await pourNext()
                if inBowl == doses { try await mix() }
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
        let made = Mix.of(picks)
        // The name of the new colour, once (Balázs, 2026-12-22: no voice on every tap).
        Speech.say(made?.name ?? picks[0].name)
        guard let made, let i = wanted.first(where: { mix(of: $0) == made }) else {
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
