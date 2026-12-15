import SwiftUI

/// Numbers 0 to 9 or the 44 letters, as big tiles. A traced one has a green check.
struct LearnListView: View {
    let kind: LearnKind
    @EnvironmentObject private var router: Router
    @State private var done: Set<String> = []

    private let columns = [GridItem(.adaptive(minimum: 130), spacing: 20)]

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Spacer()
                RoundIconButton(symbol: "chevron.backward") { router.back() }
                    .accessibilityIdentifier("back")
            }
            .padding(.horizontal, 28)
            .padding(.top, 20)

            ScrollView {
                LazyVGrid(columns: columns, spacing: 20) {
                    ForEach(Array(kind.items.enumerated()), id: \.element) { index, text in
                        Button {
                            Sound.tap.play()
                            router.go(.trace(text))
                        } label: {
                            Text(text)
                                .font(.system(size: text.count > 2 ? 46 : 64, weight: .heavy, design: .rounded))
                                .foregroundStyle(LearnKind.tint(index))
                                .frame(maxWidth: .infinity)
                                .frame(height: 130)
                                .background(Color.white)
                                .card()
                                .overlay(alignment: .topTrailing) {
                                    if done.contains(text) {
                                        Image(systemName: "checkmark.circle.fill")
                                            .font(.system(size: 34, weight: .bold))
                                            .foregroundStyle(Color.white, Color(red: 0.25, green: 0.72, blue: 0.35))
                                            .offset(x: 8, y: -8)
                                    }
                                }
                        }
                        .buttonStyle(PressableStyle())
                        .accessibilityIdentifier("learn-\(index)")
                    }
                }
                .padding(28)
            }
        }
        .background(AppBackground())
        .toolbar(.hidden, for: .navigationBar)
        .onAppear { done = Set(StickerBook.items.filter { $0.hasPrefix("trace:") }.map { String($0.dropFirst(6)) }) }
    }
}

enum LearnKind: String, Hashable {
    case numbers, letters

    var items: [String] {
        switch self {
        case .numbers: return (0...9).map(String.init)
        case .letters: return Alphabet.all.map(\.text)
        }
    }

    static func tint(_ i: Int) -> Color {
        let hex: [UInt32] = [0xE53935, 0xFB8C00, 0x43A047, 0x1E88E5, 0x8E24AA, 0xEC407A]
        return Color(uiColor: UIColor(hex: hex[i % hex.count]))
    }

    /// Which list a digit or letter belongs to.
    static func of(_ text: String) -> LearnKind { Int(text) != nil ? .numbers : .letters }
}

/// Trace one digit or letter with a finger, stroke by stroke. Then: count things (digits),
/// or see and hear a word with that letter (letters). Then a party, then next or again.
struct TraceView: View {
    let text: String
    @EnvironmentObject private var router: Router
    @EnvironmentObject private var library: ThemeLibrary

    @State private var glyph: Glyph?
    @State private var strokeIndex = 0
    @State private var progress = 0
    @State private var traced = false
    @State private var counted = 0
    @State private var things: [String] = []
    @State private var hops: [Int: Int] = [:]
    @State private var party: Celebration?
    @State private var rewardDone = false

    private static let rainbow: [Color] = ([0xE53935, 0x1E88E5, 0x43A047, 0xFB8C00, 0x8E24AA] as [UInt32])
        .map { Color(uiColor: UIColor(hex: $0)) }

    var body: some View {
        ZStack {
            AppBackground()
            VStack(spacing: 16) {
                // Buttons above the board, so the board uses the full width.
                HStack(spacing: 20) {
                    RoundIconButton(symbol: "chevron.backward") { router.back() }
                        .accessibilityIdentifier("back")
                    Spacer()
                    if rewardDone {
                        RoundIconButton(symbol: "arrow.counterclockwise", size: 72, fill: .orange) { restart() }
                            .accessibilityIdentifier("trace-again")
                        if let next = nextItem {
                            RoundIconButton(symbol: "arrow.right", size: 90, fill: Color(red: 0.25, green: 0.72, blue: 0.35)) {
                                router.replaceTop(.trace(next))
                            }
                            .accessibilityIdentifier("trace-next")
                        }
                    }
                }
                .frame(height: 90)

                HStack(spacing: 20) {
                    VStack(spacing: 20) {
                        RoundIconButton(symbol: "speaker.wave.2.fill", size: 64, fill: .blue) { sayIt() }
                            .accessibilityIdentifier("say-again")
                        Spacer()
                    }
                    .frame(width: 84)

                    if traced {
                        reward
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                            .transition(.scale(scale: 0.8).combined(with: .opacity))
                    } else {
                        GeometryReader { geo in board(in: geo.size) }
                    }
                }
            }
            .padding(20)

            if let party {
                CelebrationOverlay(party: party) {
                    if self.party?.id == party.id {
                        self.party = nil
                        withAnimation(.spring(response: 0.4)) { rewardDone = true }
                    }
                }
                .id(party.id)
            }
        }
        .toolbar(.hidden, for: .navigationBar)
        .animation(.spring(response: 0.45, dampingFraction: 0.75), value: traced)
        .onAppear {
            if glyph == nil { glyph = Glyphs.glyph(text) }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { sayIt() }
        }
    }

    private var letter: Letter? { Alphabet.letter(text) }
    private var number: Int? { Int(text) }

    private var nextItem: String? {
        let items = LearnKind.of(text).items
        guard let i = items.firstIndex(of: text), i + 1 < items.count else { return nil }
        return items[i + 1]
    }

    private func sayIt() {
        if let number {
            Speech.say(Speech.word(for: number))
        } else if let letter {
            Speech.say(traced ? letter.spoken : letter.name)
        }
    }

    // MARK: Tracing

    private func board(in size: CGSize) -> some View {
        let g = glyph ?? Glyph(width: 100, strokes: [])
        let scale = min(size.width / g.width, size.height / Glyph.height) * 0.86
        let origin = CGPoint(x: (size.width - g.width * scale) / 2, y: (size.height - Glyph.height * scale) / 2)
        func v(_ p: CGPoint) -> CGPoint { CGPoint(x: origin.x + p.x * scale, y: origin.y + p.y * scale) }

        return ZStack {
            RoundedRectangle(cornerRadius: 36, style: .continuous).fill(Color.white)
            TimelineView(.animation) { timeline in Canvas { ctx, _ in
                // The road: every stroke, wide and pale.
                for stroke in g.strokes where !stroke.isEmpty {
                    let path = polyline(stroke.map(v))
                    ctx.stroke(path, with: .color(Color(white: 0.90)),
                               style: StrokeStyle(lineWidth: 30 * scale, lineCap: .round, lineJoin: .round))
                    ctx.stroke(path, with: .color(Color(white: 0.72)),
                               style: StrokeStyle(lineWidth: 2.5 * scale, lineCap: .round, dash: [6 * scale, 7 * scale]))
                }
                // Done strokes and the done part of this one, in colour.
                for (i, stroke) in g.strokes.enumerated() where i <= strokeIndex {
                    let upTo = i < strokeIndex ? stroke.count : min(progress + 1, stroke.count)
                    guard upTo > 1 || (i < strokeIndex && stroke.count == 1) else { continue }
                    let path = polyline(stroke.prefix(upTo).map(v))
                    ctx.stroke(path, with: .color(Self.rainbow[i % Self.rainbow.count]),
                               style: StrokeStyle(lineWidth: 20 * scale, lineCap: .round, lineJoin: .round))
                }
                // Where to start: a green dot with an arrow the way to go.
                if strokeIndex < g.strokes.count, let stroke = Optional(g.strokes[strokeIndex]), !stroke.isEmpty {
                    let here = v(stroke[min(progress, stroke.count - 1)])
                    let r = (15 + 3 * sin(timeline.date.timeIntervalSinceReferenceDate * 6)) * scale
                    ctx.fill(Path(ellipseIn: CGRect(x: here.x - r, y: here.y - r, width: 2 * r, height: 2 * r)),
                             with: .color(Color(red: 0.25, green: 0.72, blue: 0.35)))
                    let ahead = min(progress + 8, stroke.count - 1)
                    if ahead > progress {
                        let a = v(stroke[ahead])
                        let angle = atan2(a.y - here.y, a.x - here.x)
                        var arrow = Path()
                        let tip = CGPoint(x: here.x + cos(angle) * r * 0.7, y: here.y + sin(angle) * r * 0.7)
                        arrow.move(to: tip)
                        arrow.addLine(to: CGPoint(x: here.x + cos(angle + 2.5) * r * 0.6, y: here.y + sin(angle + 2.5) * r * 0.6))
                        arrow.addLine(to: CGPoint(x: here.x + cos(angle - 2.5) * r * 0.6, y: here.y + sin(angle - 2.5) * r * 0.6))
                        arrow.closeSubpath()
                        ctx.fill(arrow, with: .color(.white))
                    }
                }
            } }
        }
        .contentShape(Rectangle())
        .gesture(
            DragGesture(minimumDistance: 0)
                .onChanged { value in
                    let p = CGPoint(x: (value.location.x - origin.x) / scale, y: (value.location.y - origin.y) / scale)
                    follow(p, in: g)
                }
        )
        .accessibilityElement(children: .ignore)
        .accessibilityIdentifier("trace-board")
        .accessibilityValue(traceValue(g, origin: origin, scale: scale, size: size))
    }

    private func polyline(_ points: [CGPoint]) -> Path {
        var path = Path()
        guard let first = points.first else { return path }
        path.move(to: first)
        for p in points.dropFirst() { path.addLine(to: p) }
        if points.count == 1 { path.addLine(to: CGPoint(x: first.x + 0.1, y: first.y)) }
        return path
    }

    /// For UI tests: the points of the current stroke as fractions of the board, "x,y;x,y".
    private func traceValue(_ g: Glyph, origin: CGPoint, scale: CGFloat, size: CGSize) -> String {
        guard strokeIndex < g.strokes.count, size.width > 0, size.height > 0 else { return "" }
        let stroke = g.strokes[strokeIndex]
        var picks = Array(stride(from: 0, to: stroke.count, by: 4))
        if let last = picks.last, last != stroke.count - 1 { picks.append(stroke.count - 1) }
        return picks.map { i -> String in
            let p = stroke[i]
            return String(format: "%.4f,%.4f", (origin.x + p.x * scale) / size.width, (origin.y + p.y * scale) / size.height)
        }.joined(separator: ";")
    }

    /// The finger moves the coloured line on along the stroke when it is close to the next bit.
    private func follow(_ p: CGPoint, in g: Glyph) {
        guard !traced, strokeIndex < g.strokes.count else { return }
        let stroke = g.strokes[strokeIndex]
        // Dots and accent marks are small: a tight reach and a short look-ahead, so a touch
        // near one mark never completes its neighbour (the two accents of Ő and Ű sit close together).
        let tiny = stroke.count <= 4
        let short = stroke.count <= 14
        let reach: CGFloat = tiny ? 16 : (short ? 15 : 26)
        if tiny {
            // A dot (two dots on Ö and Ü): touching it is enough.
            if stroke.contains(where: { hypot($0.x - p.x, $0.y - p.y) <= reach }) { strokeDone(g) }
            return
        }
        // The point of the stroke nearest to the finger, a little ahead of the coloured part.
        // Nearest, not farthest: where a stroke doubles back beside itself (the 9: loop, then stem)
        // the finger must not skip ahead onto the stem before the loop is done.
        var best = -1
        var bestDistance = CGFloat.infinity
        let end = min(progress + (short ? 5 : 14), stroke.count - 1)
        if progress <= end {
            for i in progress...end {
                let d = hypot(stroke[i].x - p.x, stroke[i].y - p.y)
                if d <= reach, d <= bestDistance { best = i; bestDistance = d }
            }
        }
        guard best > progress else { return }
        progress = best
        if progress >= stroke.count - 3 { strokeDone(g) }
    }

    private func strokeDone(_ g: Glyph) {
        Sound.twinkle.play()
        if strokeIndex + 1 < g.strokes.count {
            strokeIndex += 1
            progress = 0
        } else {
            strokeIndex = g.strokes.count
            allTraced()
        }
    }

    private func allTraced() {
        StickerBook.add("trace:\(text)")
        Sound.fanfare.play()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
            things = Self.makeThings(number ?? 0)
            traced = true
            sayIt()
            if number == nil || number == 0 {
                // Letters (and zero, with nothing to count): the party comes after a look at the word.
                DispatchQueue.main.asyncAfter(deadline: .now() + 2.6) { party = Celebration.random() }
            }
        }
    }

    private func restart() {
        Sound.tap.play()
        withAnimation {
            strokeIndex = 0
            progress = 0
            traced = false
            counted = 0
            hops = [:]
            rewardDone = false
        }
        sayIt()
    }

    // MARK: Reward

    @ViewBuilder
    private var reward: some View {
        if let number, number > 0 {
            counting(number)
        } else if let letter {
            letterCard(letter)
        } else {
            Text(text).font(.system(size: 220, weight: .heavy, design: .rounded)).foregroundStyle(Self.rainbow[0])
        }
    }

    private static func makeThings(_ n: Int) -> [String] {
        let pick = ["🍎", "🍓", "⭐️", "🐞", "🎈", "🐟", "🌸", "🍪"].randomElement() ?? "🍎"
        return Array(repeating: pick, count: n)
    }

    /// Count the things: each tap says the next number, the thing hops and shows it.
    private func counting(_ n: Int) -> some View {
        GeometryReader { geo in
            let cols = min(n, 5)
            let gap: CGFloat = 18
            // The things shrink to fit the width: five in a row must not push the buttons off a portrait iPad.
            let cell = max(40, min(120, (geo.size.width - gap * CGFloat(cols - 1)) / CGFloat(cols)))
            VStack(spacing: 24) {
                Text(text)
                    .font(.system(size: 110, weight: .heavy, design: .rounded))
                    .foregroundStyle(Self.rainbow[n % Self.rainbow.count])
                let columns = Array(repeating: GridItem(.fixed(cell), spacing: gap), count: cols)
                LazyVGrid(columns: columns, spacing: gap) {
                    ForEach(0..<things.count, id: \.self) { i in
                        Button { countTap(i, of: n) } label: {
                            ZStack(alignment: .topTrailing) {
                                Text(things[i])
                                    .font(.system(size: cell * 0.67))
                                    .frame(width: cell, height: cell)
                                    .background(Circle().fill(Color.white))
                                    .scaleEffect((hops[i] ?? 0) > 0 ? 1.0 : 0.92)
                                if let order = hops[i] {
                                    Text("\(order)")
                                        .font(.system(size: 30, weight: .heavy, design: .rounded))
                                        .foregroundStyle(.white)
                                        .frame(width: 46, height: 46)
                                        .background(Circle().fill(Color(red: 0.25, green: 0.72, blue: 0.35)))
                                        .transition(.scale)
                                }
                            }
                        }
                        .buttonStyle(PressableStyle())
                        .accessibilityIdentifier("count-\(i)")
                    }
                }
            }
            .frame(width: geo.size.width, height: geo.size.height)
        }
    }

    private func countTap(_ i: Int, of n: Int) {
        guard hops[i] == nil, party == nil else { return }
        counted += 1
        withAnimation(.spring(response: 0.3, dampingFraction: 0.5)) { hops[i] = counted }
        Sound.pop.play()
        Speech.number(counted)
        if counted == n {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.9) { party = Celebration.random() }
        }
    }

    /// The letter's word: big picture, the word with the letter in colour, tap to hear it.
    private func letterCard(_ letter: Letter) -> some View {
        VStack(spacing: 26) {
            Text(letter.text)
                .font(.system(size: 120, weight: .heavy, design: .rounded))
                .foregroundStyle(Self.rainbow[0])
            if let word = letter.word {
                Button { Speech.say(Words.spoken(word)) } label: {
                    VStack(spacing: 10) {
                        if let emoji = letter.emoji { Text(emoji).font(.system(size: 130)) }
                        HStack(spacing: 4) {
                            ForEach(Array(Alphabet.split(word).enumerated()), id: \.offset) { _, part in
                                Text(part)
                                    .font(.system(size: 64, weight: .heavy, design: .rounded))
                                    .foregroundStyle(part == letter.text ? Self.rainbow[0] : Color(white: 0.3))
                            }
                        }
                    }
                    .padding(28)
                    .background(RoundedRectangle(cornerRadius: 36, style: .continuous).fill(Color.white))
                }
                .buttonStyle(PressableStyle())
                .accessibilityIdentifier("letter-word")
                if let sheet = sheetFor(letter) {
                    RoundIconButton(symbol: "paintbrush.pointed.fill", size: 84, fill: .purple) {
                        router.go(.colouring(.new(themeID: sheet.0, sheetID: sheet.1, mode: .tapFill)))
                    }
                    .accessibilityIdentifier("letter-colour")
                }
            }
        }
    }

    /// A colouring sheet whose word starts with this letter, if there is one.
    private func sheetFor(_ letter: Letter) -> (String, String)? {
        for theme in library.themes where theme.group == .basic {
            for sheet in theme.sheets {
                if let word = Words.forSheet(sheet.id), word.letters.first == letter.text { return (theme.id, sheet.id) }
            }
        }
        return nil
    }
}
