import SwiftUI

/// Numbers 0 to 100 or the 44 letters, as big tiles. A traced one has a green check.
struct LearnListView: View {
    let kind: LearnKind
    @EnvironmentObject private var router: Router
    @State private var done: Set<String> = []

    private let columns = [GridItem(.adaptive(minimum: 128), spacing: 22)]

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 20) {
                Spacer()
                RoundIconButton(symbol: "chevron.backward", fill: Cartoon.back, label: "Vissza") { router.back() }
                    .accessibilityIdentifier("back")
            }
            .padding(.horizontal, 28)
            .padding(.top, 20)
            .padding(.bottom, 14) // the list starts below the buttons, not under them
            .zIndex(1) // tiles scroll under the buttons, no hard clip edge

            ScrollView {
                LazyVGrid(columns: columns, spacing: 20) {
                    ForEach(Array(kind.items.enumerated()), id: \.element) { index, text in
                        Button {
                            Sound.tap.play()
                            router.go(.trace(text))
                        } label: {
                            Text(text)
                                .font(.fredoka(text.count > 2 ? 38 : 50, .bold))
                                .foregroundStyle(LearnKind.tileFill(text) == .white ? LearnKind.tint(index) : Cartoon.ink)
                                .frame(maxWidth: .infinity)
                                .frame(height: 116)
                                .overlay(alignment: .topTrailing) {
                                    if done.contains(text) {
                                        Image(systemName: "checkmark.circle.fill")
                                            .font(.system(size: 34, weight: .bold))
                                            .foregroundStyle(Color.white, Color(red: 0.25, green: 0.72, blue: 0.35))
                                            .overlay(Circle().strokeBorder(Cartoon.ink, lineWidth: 3))
                                            .offset(x: 8, y: -8)
                                    }
                                }
                        }
                        .buttonStyle(CartoonButtonStyle(fill: LearnKind.tileFill(text), radius: 22, edge: 6))
                        .accessibilityIdentifier("learn-\(index)")
                    }
                }
                .padding(28)
            }
            .scrollClipDisabled()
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
        case .numbers: return (0...100).map(String.init)
        case .letters: return Alphabet.all.map(\.text)
        }
    }

    static func tint(_ i: Int) -> Color {
        let hex: [UInt32] = [0xE53935, 0xFB8C00, 0x43A047, 0x1E88E5, 0x8E24AA, 0xEC407A]
        return Color(uiColor: UIColor(hex: hex[i % hex.count]))
    }

    /// White tile; the round numbers (10, 20 ... 100) get a pastel so the child finds them in the long list.
    static func tileFill(_ text: String) -> Color {
        guard let n = Int(text), n >= 10, n % 10 == 0 else { return .white }
        return [Cartoon.back, Cartoon.done, Cartoon.sound, Cartoon.mirror, Cartoon.selected][(n / 10 - 1) % 5]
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

    @State private var currentText: String
    @State private var glyph: Glyph?
    @State private var strokeIndex = 0
    @State private var progress = 0
    @State private var traced = false
    @State private var counted = 0
    @State private var things: [String] = []
    @State private var hops: [Int: Int] = [:]
    @State private var party: Celebration?
    @State private var rewardDone = false
    @State private var pendingTask: Task<Void, Never>?
    @State private var speechTask: Task<Void, Never>?

    init(text: String) {
        self.text = text
        _currentText = State(initialValue: text)
        _glyph = State(initialValue: Glyphs.glyph(text))
    }

    private static let rainbow: [Color] = ([0xE53935, 0x1E88E5, 0x43A047, 0xFB8C00, 0x8E24AA] as [UInt32])
        .map { Color(uiColor: UIColor(hex: $0)) }

    var body: some View {
        ZStack {
            AppBackground()
            VStack(spacing: 16) {
                // Buttons above the board, so the board uses the full width.
                HStack(spacing: 20) {
                    Spacer()
                    if rewardDone {
                        RoundIconButton(symbol: "arrow.counterclockwise", size: 72, fill: Cartoon.mirror, label: "Újra") { restart() }
                            .accessibilityIdentifier("trace-again")
                        if let next = nextItem {
                            RoundIconButton(symbol: "arrow.right", size: 90, fill: Cartoon.done, label: "Következő") {
                                goNext(next)
                            }
                            .accessibilityIdentifier("trace-next")
                        }
                    }
                    RoundIconButton(symbol: "speaker.wave.2.fill", size: 72, fill: Cartoon.sound, label: "Hallgasd újra") { sayIt() }
                        .accessibilityIdentifier("say-again")
                    RoundIconButton(symbol: "house.fill", fill: .white, label: "Főoldal") { Speech.stop(); router.home() }
                        .accessibilityIdentifier("home")
                    RoundIconButton(symbol: "chevron.backward", fill: Cartoon.back, label: "Vissza") { router.back() }
                        .accessibilityIdentifier("back")
                }
                .frame(height: 90)

                HStack(spacing: 20) {
                    if traced {
                        reward
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                            .transition(.scale(scale: 0.8).combined(with: .opacity))
                    } else {
                        GeometryReader { geo in board(in: geo.size) }
                            .cartoonPanel(radius: 36)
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
            if glyph == nil { glyph = Glyphs.glyph(currentText) }
            // Recover Again/Next if the child left via letter-colour during the 2.6 s delay before party.
            if traced && party == nil && !rewardDone { rewardDone = true }
            scheduleSpeak()
        }
        .onDisappear {
            cancelTimers()
            Speech.stop()
        }
    }

    private var letter: Letter? { Alphabet.letter(currentText) }
    private var number: Int? { Int(currentText) }

    private var nextItem: String? {
        let items = LearnKind.of(currentText).items
        guard let i = items.firstIndex(of: currentText), i + 1 < items.count else { return nil }
        return items[i + 1]
    }

    private func cancelTimers() {
        pendingTask?.cancel()
        pendingTask = nil
        speechTask?.cancel()
        speechTask = nil
    }

    private func scheduleSpeak() {
        speechTask?.cancel()
        speechTask = Task {
            do { try await Task.sleep(nanoseconds: 400_000_000) } catch { return }
            guard !Task.isCancelled else { return }
            sayIt()
        }
    }

    private func goNext(_ next: String) {
        cancelTimers()
        Speech.stop()
        party = nil
        currentText = next
        glyph = Glyphs.glyph(next)
        strokeIndex = 0
        progress = 0
        traced = false
        counted = 0
        things = []
        hops = [:]
        rewardDone = false
        scheduleSpeak()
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
            TimelineView(.animation) { timeline in Canvas { ctx, _ in
                // The road: every stroke, wide and pale.
                for stroke in g.strokes where !stroke.isEmpty {
                    let path = polyline(stroke.map(v))
                    ctx.stroke(path, with: .color(Color(white: 0.86)),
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
                if strokeIndex < g.strokes.count {
                    let stroke = g.strokes[strokeIndex]
                    if !stroke.isEmpty {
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
                }
            } }
        }
        .contentShape(Rectangle())
        .gesture(
            DragGesture(minimumDistance: 0)
                .onChanged { value in
                    guard scale > 0 else { return }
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
        StickerBook.add("trace:\(currentText)")
        Sound.fanfare.play()
        cancelTimers()
        pendingTask = Task {
            do { try await Task.sleep(nanoseconds: 500_000_000) } catch { return }
            guard !Task.isCancelled else { return }
            things = Self.makeThings(number ?? 0)
            traced = true
            sayIt()
            if number == nil || number == 0 || (number ?? 0) > 10 {
                // Letters, zero and numbers over ten (nothing to count): the party comes after a look at the word.
                do { try await Task.sleep(nanoseconds: 2_600_000_000) } catch { return }
                guard !Task.isCancelled else { return }
                party = Celebration.random()
            }
        }
    }

    private func restart() {
        cancelTimers()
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
        if let number, number > 10 {
            bigNumber(number)
        } else if let number, number > 0 {
            counting(number)
        } else if let letter {
            letterCard(letter)
        } else {
            Text(currentText).font(.fredoka(220, .bold)).foregroundStyle(Self.rainbow[0])
        }
    }

    private static func makeThings(_ n: Int) -> [String] {
        let pick = ["🍎", "🍓", "⭐️", "🐞", "🎈", "🐟", "🌸", "🍪"].randomElement() ?? "🍎"
        return Array(repeating: pick, count: n)
    }

    /// Numbers over ten: no counting. A cartoon card with the big number; a tap says it again. Below it
    /// the tens and ones as ten-bars and dots, so the child sees what 37 is made of.
    private func bigNumber(_ n: Int) -> some View {
        VStack(spacing: 28) {
            Button { Sound.tap.play(); Speech.say(Speech.word(for: n)) } label: {
                Text(currentText)
                    .font(.fredoka(n == 100 ? 150 : 190, .bold))
                    .foregroundStyle(Cartoon.ink)
                    .padding(.horizontal, 44)
                    .padding(.vertical, 12)
            }
            .buttonStyle(CartoonButtonStyle(fill: LearnKind.tileFill(currentText) == .white ? Cartoon.selected : LearnKind.tileFill(currentText),
                                            radius: 44, edge: 8))
            .accessibilityIdentifier("big-number")
            HStack(spacing: 14) {
                ForEach(0..<(n / 10), id: \.self) { _ in
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(Cartoon.back)
                        .frame(width: n == 100 ? 22 : 30, height: 90)
                        .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).strokeBorder(Cartoon.ink, lineWidth: 3))
                }
                if n % 10 > 0 {
                    LazyVGrid(columns: Array(repeating: GridItem(.fixed(26), spacing: 6), count: 2), spacing: 6) {
                        ForEach(0..<(n % 10), id: \.self) { _ in
                            Circle().fill(Cartoon.sound).frame(width: 26, height: 26)
                                .overlay(Circle().strokeBorder(Cartoon.ink, lineWidth: 3))
                        }
                    }
                    .frame(width: 58)
                }
            }
        }
    }

    /// Count the things: each tap says the next number, the thing hops and shows it.
    private func counting(_ n: Int) -> some View {
        GeometryReader { geo in
            let cols = min(n, 5)
            let gap: CGFloat = 18
            // The things shrink to fit the width: five in a row must not push the buttons off a portrait iPad.
            let cell = max(40, min(120, (geo.size.width - gap * CGFloat(cols - 1)) / CGFloat(cols)))
            VStack(spacing: 24) {
                Text(currentText)
                    .font(.fredoka(110, .bold))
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
                                    .overlay(Circle().strokeBorder(Cartoon.ink, lineWidth: 3))
                                    .scaleEffect((hops[i] ?? 0) > 0 ? 1.0 : 0.92)
                                if let order = hops[i] {
                                    Text("\(order)")
                                        .font(.fredoka(30, .bold))
                                        .foregroundStyle(Cartoon.ink)
                                        .frame(width: 46, height: 46)
                                        .background(Circle().fill(Cartoon.done))
                                        .overlay(Circle().strokeBorder(Cartoon.ink, lineWidth: 3))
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
            pendingTask?.cancel()
            pendingTask = Task {
                do { try await Task.sleep(nanoseconds: 900_000_000) } catch { return }
                guard !Task.isCancelled else { return }
                party = Celebration.random()
            }
        }
    }

    /// The letter's word: big picture, the word with the letter in colour, tap to hear it.
    private func letterCard(_ letter: Letter) -> some View {
        VStack(spacing: 26) {
            Text(letter.text)
                .font(.fredoka(120, .bold))
                .foregroundStyle(Self.rainbow[0])
            if let word = letter.word {
                Button { Sound.tap.play(); Speech.say(Words.spoken(word)) } label: {
                    VStack(spacing: 10) {
                        if let emoji = letter.emoji { Text(emoji).font(.system(size: 130)) }
                        HStack(spacing: 4) {
                            ForEach(Array(Alphabet.split(word).enumerated()), id: \.offset) { _, part in
                                Text(part)
                                    .font(.fredoka(64, .bold))
                                    .foregroundStyle(part == letter.text ? Self.rainbow[0] : Cartoon.ink)
                            }
                        }
                    }
                    .padding(28)
                    .cartoonPanel(radius: 36)
                }
                .buttonStyle(PressableStyle())
                .accessibilityIdentifier("letter-word")
                if let sheet = sheetFor(letter) {
                    RoundIconButton(symbol: "paintbrush.pointed.fill", size: 84, fill: Cartoon.mirror, label: "Színezés") {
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
