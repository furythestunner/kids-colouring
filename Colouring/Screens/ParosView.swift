import SwiftUI
import UIKit

/// "Párosító" (matching game): three things on the left, three on the right. The child drags a line from one to
/// its pair, or taps one and then the other. A number goes with that many dots; a letter goes with a picture
/// that starts with it (A, alma). A wrong pair only shakes (no score, no penalty, no timer). The line of a right
/// pair stays; when all three are joined, the next round comes by itself. Rounds alternate between the two kinds.
/// Needs no network.
struct ParosView: View {
    @EnvironmentObject private var router: Router

    enum Kind { case numberDots, letterPicture }

    /// One side of a pair. `pair` is the pair number (the same on both sides of a right match).
    struct Piece: Hashable {
        let pair: Int
        let number: Int?     // number card (left)
        let dots: Int?       // dot group (right)
        let letter: String?  // letter card (left)
        let emoji: String?   // picture card (right)
    }

    struct Round {
        let kind: Kind
        let left: [Piece]
        let right: [Piece]
        let dotColour: Color
    }

    private static let pairs = 3
    /// Plain letters with a clear picture (no accents, no digraphs): the game takes these when the parent chose no letters.
    private static let letterPool: [String] = "ABCDEFGHKLMNRSTVZ".map { String($0) }

    /// The parent's letters that have a picture starting with them (not X, "TAXI"). Fewer than three: plain letters fill up.
    private static func pickLetters() -> [String] {
        let all = LearnSettings.letters
        guard all.count < Alphabet.all.count else { return LearnSettings.pick(pairs, from: letterPool, spare: []) }
        let chosen = all.filter { text in
            guard let letter = Alphabet.letter(text), letter.emoji != nil, let word = letter.word else { return false }
            return Alphabet.split(word).first == text
        }
        return LearnSettings.pick(pairs, from: chosen, spare: letterPool)
    }

    @State private var kind: Kind
    @State private var round: Round
    @State private var roundNo = 0
    @State private var nextTask: Task<Void, Never>?

    init() {
        let initial: Kind = Bool.random() ? .numberDots : .letterPicture
        _kind = State(initialValue: initial)
        _round = State(initialValue: ParosView.makeRound(initial))
    }
    /// Matched pairs, in the order they were joined.
    @State private var done: [Int] = []
    /// The line that follows the finger: from this piece to this point.
    @State private var dragFrom: (side: Int, index: Int)?
    @State private var dragPoint: CGPoint = .zero
    /// Where the current drag began: a new start point means a new finger, also after a drag the system cut off.
    @State private var dragOrigin: CGPoint?
    /// A piece picked by a tap, waiting for its pair.
    @State private var selected: (side: Int, index: Int)?
    @State private var shakes: [String: Int] = [:]
    @State private var advancing = false
    @State private var hint: Int?
    @State private var hintPulse = false
    @State private var hintTick = 0

    static func makeRound(_ kind: Kind) -> Round {
        let colour = Cartoon.letters.randomElement() ?? Cartoon.sound
        switch kind {
        case .numberDots:
            let nums = Array(1...LearnSettings.highestPaired).shuffled().prefix(pairs)
            let left = nums.enumerated().map { Piece(pair: $0.offset, number: $0.element, dots: nil, letter: nil, emoji: nil) }
            let right = left.map { Piece(pair: $0.pair, number: nil, dots: $0.number, letter: nil, emoji: nil) }.shuffled()
            return Round(kind: kind, left: left, right: right, dotColour: colour)
        case .letterPicture:
            let letters = pickLetters()
            let left = letters.enumerated().map { Piece(pair: $0.offset, number: nil, dots: nil, letter: $0.element, emoji: nil) }
            let right = left.map {
                Piece(pair: $0.pair, number: nil, dots: nil, letter: nil, emoji: Alphabet.letter($0.letter ?? "")?.emoji)
            }.shuffled()
            return Round(kind: kind, left: left, right: right, dotColour: colour)
        }
    }

    var body: some View {
        ZStack {
            AppBackground()
            GeometryReader { geo in
                board(geo.size)
            }
            .padding(.top, 110)
            .padding(.bottom, 24)
            VStack {
                HStack {
                    Spacer()
                    RoundIconButton(symbol: "chevron.backward", fill: Cartoon.back, label: "Vissza") { Speech.stop(); router.tapBack() }
                        .accessibilityIdentifier("back")
                }
                .padding(.horizontal, 28)
                .padding(.top, 20)
                Spacer()
            }
        }
        .toolbar(.hidden, for: .navigationBar)
        .onAppear { hintTick += 1 }
        .onDisappear {
            nextTask?.cancel()
            Speech.stop()
        }
        .task(id: hintTick) {
            // Stuck for 10 s: one open piece on the left hops, without a word.
            do { try await Task.sleep(nanoseconds: 10_000_000_000) } catch { return }
            guard !Task.isCancelled, !advancing else { return }
            hint = round.left.firstIndex { !done.contains($0.pair) }
            hintPulse = false
            withAnimation(.easeInOut(duration: 0.4).repeatCount(6, autoreverses: true)) { hintPulse = true }
            do { try await Task.sleep(nanoseconds: 2_400_000_000) } catch { return }
            guard !Task.isCancelled else { return }
            hintPulse = false
        }
    }

    // MARK: Layout

    private func cardSize(_ size: CGSize) -> CGSize {
        let w = min(size.width * 0.34, 340)
        let h = min(size.height / CGFloat(Self.pairs) - 24, 230)
        return CGSize(width: w, height: max(h, 80))
    }

    /// Centre of a card. side 0: left column, side 1: right column.
    private func centre(_ side: Int, _ index: Int, _ size: CGSize) -> CGPoint {
        let rowH = size.height / CGFloat(Self.pairs)
        let x = size.width * (side == 0 ? 0.24 : 0.76)
        return CGPoint(x: x, y: rowH * (CGFloat(index) + 0.5))
    }

    private func hit(_ p: CGPoint, _ size: CGSize) -> (side: Int, index: Int)? {
        let card = cardSize(size)
        for side in 0...1 {
            for index in 0..<Self.pairs {
                let c = centre(side, index, size)
                let r = CGRect(x: c.x - card.width / 2, y: c.y - card.height / 2, width: card.width, height: card.height)
                    .insetBy(dx: -12, dy: -12)
                if r.contains(p) { return (side, index) }
            }
        }
        return nil
    }

    private func pieces(_ side: Int) -> [Piece] { side == 0 ? round.left : round.right }

    private func isDone(_ side: Int, _ index: Int) -> Bool { done.contains(pieces(side)[index].pair) }

    private func lineColour(_ pair: Int) -> Color {
        Cartoon.letters[(pair + roundNo) % Cartoon.letters.count]
    }

    // MARK: Views

    private func board(_ size: CGSize) -> some View {
        let card = cardSize(size)
        return ZStack {
            // Joined lines first, so the cards sit on top of them.
            ForEach(done, id: \.self) { pair in
                if let l = round.left.firstIndex(where: { $0.pair == pair }),
                   let r = round.right.firstIndex(where: { $0.pair == pair }) {
                    let line = Path { p in
                        p.move(to: centre(0, l, size))
                        p.addLine(to: centre(1, r, size))
                    }
                    ZStack {
                        line.stroke(Cartoon.ink, lineWidth: 20)
                        line.stroke(lineColour(pair), lineWidth: 14)
                    }
                    .compositingGroup() // fades as one line
                }
            }
            if let from = dragFrom {
                Path { p in
                    p.move(to: centre(from.side, from.index, size))
                    p.addLine(to: dragPoint)
                }
                .stroke(Cartoon.ink.opacity(0.55), style: StrokeStyle(lineWidth: 14, lineCap: .round))
            }
            ForEach(0..<2, id: \.self) { side in
                ForEach(0..<Self.pairs, id: \.self) { i in
                    cardView(side, i, card)
                        .position(centre(side, i, size))
                }
            }
        }
        .frame(width: size.width, height: size.height)
        .contentShape(Rectangle())
        .gesture(
            DragGesture(minimumDistance: 0)
                .onChanged { value in
                    guard !advancing else { return }
                    if dragOrigin != value.startLocation {
                        dragOrigin = value.startLocation
                        dragFrom = hit(value.startLocation, size).flatMap { isDone($0.side, $0.index) ? nil : $0 }
                    }
                    dragPoint = value.location
                }
                .onEnded { value in
                    let start = dragFrom
                    dragFrom = nil
                    dragOrigin = nil
                    guard !advancing, let start else { return }
                    let moved = hypot(value.translation.width, value.translation.height)
                    let end = hit(value.location, size)
                    // A small finger slides while it taps: lifting on the same card is a tap too.
                    if moved < 14 || (end?.side == start.side && end?.index == start.index) {
                        tapPiece(start)
                    } else if let end, end.side != start.side, !isDone(end.side, end.index) {
                        try_(start, end)
                    }
                }
        )
        .accessibilityElement(children: .contain)
    }

    private func cardView(_ side: Int, _ index: Int, _ card: CGSize) -> some View {
        let piece = pieces(side)[index]
        let finished = done.contains(piece.pair)
        let picked = selected.map { $0.side == side && $0.index == index } ?? false
        let hopping = side == 0 && hint == index && hintPulse && !finished
        let id = "pairs-\(side == 0 ? "L" : "R")-\(index)"
        return ZStack {
            RoundedRectangle(cornerRadius: 30, style: .continuous)
                .fill(Cartoon.ink)
                .offset(y: 7)
            RoundedRectangle(cornerRadius: 30, style: .continuous)
                .fill(Color.white)
                .overlay(
                    RoundedRectangle(cornerRadius: 30, style: .continuous)
                        .fill(finished ? lineColour(piece.pair).opacity(0.32) : (picked ? Cartoon.selected : Color.white))
                )
                .overlay(RoundedRectangle(cornerRadius: 30, style: .continuous).strokeBorder(Cartoon.ink, lineWidth: 3))
            content(piece, card)
        }
        .frame(width: card.width, height: card.height)
        .scaleEffect(hopping ? 1.1 : (picked ? 1.04 : 1))
        .modifier(WiggleEffect(amount: CGFloat(shakes[id] ?? 0)))
        .accessibilityElement()
        .accessibilityIdentifier(id)
        .accessibilityLabel(piece.letter ?? piece.emoji ?? "\(piece.number ?? piece.dots ?? 0)")
        .accessibilityValue(finished ? "done" : "open")
    }

    @ViewBuilder
    private func content(_ piece: Piece, _ card: CGSize) -> some View {
        if let letter = piece.letter {
            Text(letter)
                .font(.fredoka(card.height * 0.72, .bold))
                .lineLimit(1)
                .minimumScaleFactor(0.4) // "DZS"
                .padding(.horizontal, 12)
                .foregroundStyle(Cartoon.letters[(piece.pair + roundNo) % Cartoon.letters.count])
        } else if let emoji = piece.emoji {
            ObjectPicture(emoji: emoji, size: card.height * 0.76)
        } else if let n = piece.dots {
            dots(n, card)
        } else if let n = piece.number {
            Text("\(n)")
                .font(.fredoka(card.height * 0.72, .bold))
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .foregroundStyle(Cartoon.letters[(piece.pair + roundNo) % Cartoon.letters.count])
        }
    }

    private func dots(_ n: Int, _ card: CGSize) -> some View {
        let perRow = 5
        let rows = n > perRow ? 2 : 1
        // Five dots and four gaps are 6.2 dots wide: keep them inside the card with padding (corners are round).
        let d = min(card.width * 0.78 / 6.2, card.height * 0.66 / (rows == 2 ? 2.3 : 1.0))
        let first = min(n, perRow)
        return VStack(spacing: d * 0.3) {
            HStack(spacing: d * 0.3) { ForEach(0..<first, id: \.self) { _ in dot(d) } }
            if rows == 2 {
                HStack(spacing: d * 0.3) { ForEach(0..<(n - perRow), id: \.self) { _ in dot(d) } }
            }
        }
    }

    private func dot(_ d: CGFloat) -> some View {
        Circle().fill(round.dotColour)
            .overlay(Circle().strokeBorder(Cartoon.ink, lineWidth: 3))
            .frame(width: d, height: d)
    }

    // MARK: Game

    private func begin(_ k: Kind) {
        kind = k
        round = Self.makeRound(k)
        done = []
        dragFrom = nil
        selected = nil
        shakes = [:]
        hint = nil
        hintPulse = false
        advancing = false
        hintTick += 1
    }

    private func tapPiece(_ p: (side: Int, index: Int)) {
        hint = nil
        hintTick += 1
        if let first = selected {
            if first.side == p.side {
                // Same side: pick this one instead (or drop the pick on a second tap).
                selected = (first.index == p.index) ? nil : p
                if selected != nil { Sound.tap.play() }
            } else {
                selected = nil
                try_(first, p)
            }
        } else {
            selected = p
            Sound.tap.play()
        }
    }

    private func try_(_ a: (side: Int, index: Int), _ b: (side: Int, index: Int)) {
        selected = nil
        hint = nil
        hintTick += 1
        let left = a.side == 0 ? a : b
        let right = a.side == 0 ? b : a
        let l = round.left[left.index]
        let r = round.right[right.index]
        if l.pair == r.pair {
            PackSound.joined.play(else: .pop)
            withAnimation(.spring(response: 0.35, dampingFraction: 0.6)) { done.append(l.pair) }
            say(l)
            if done.count >= Self.pairs {
                advancing = true
                Sound.fanfare.play()
                Speech.praise(interrupt: false)
                nextTask?.cancel()
                nextTask = Task {
                    do { try await Task.sleep(nanoseconds: 2_200_000_000) } catch { return }
                    guard !Task.isCancelled else { return }
                    next()
                }
            }
        } else {
            Sound.tap.play()
            withAnimation(.linear(duration: 0.4)) {
                shakes["pairs-L-\(left.index)", default: 0] += 1
                shakes["pairs-R-\(right.index)", default: 0] += 1
            }
        }
    }

    private func say(_ l: Piece) {
        if let n = l.number {
            Speech.number(n)
        } else if let letter = l.letter, let item = Alphabet.letter(letter) {
            Speech.say(item.spoken)
        }
    }

    private func next() {
        guard advancing else { return }
        roundNo += 1
        withAnimation(.easeInOut(duration: 0.3)) {
            begin(kind == .numberDots ? .letterPicture : .numberDots)
        }
    }
}
