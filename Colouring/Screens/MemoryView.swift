import SwiftUI
import UIKit

/// "Memória": cards lie face down; the child turns two at a time and looks for the same picture. A pair stays up;
/// two different cards turn back by themselves (or at once when the next card is tapped, so a tap always works).
/// All pairs found: a party, then new pictures. 8, 12, 16 or 20 cards (small grid buttons, remembered).
/// No score, no timer. The pictures are random sheets in their real colours.
struct MemoryView: View {
    @EnvironmentObject private var router: Router
    @EnvironmentObject private var library: ThemeLibrary
    /// A new key since the levels went up from 4-12 to 8-20 cards: everybody starts at the easiest one again.
    @AppStorage("memory.level2") private var level = 0

    /// Columns and rows per level (for a wide space).
    static let levels: [(cols: Int, rows: Int)] = [(4, 2), (4, 3), (4, 4), (5, 4)]
    private static let captions = levels.map { "\($0.cols * $0.rows) kártya" }

    private struct Job: Hashable {
        var level: Int
        var round: Int
    }

    @State private var round = 0
    /// Counts the deals; changes together with the cards.
    @State private var dealt = 0
    /// The picture number of each card.
    @State private var cards: [Int] = []
    @State private var pictures: [(theme: Theme, sheet: SheetInfo)] = []
    /// The coloured pictures, as they get ready. Until then a card shows the line drawing.
    @State private var coloured: [Int: UIImage] = [:]
    @State private var levelsOpen = false
    @State private var open: [Int] = []
    @State private var done: Set<Int> = []
    @State private var party: Celebration?
    @State private var closing: Task<Void, Never>?
    @State private var finishing: Task<Void, Never>?
    @State private var hintTick = 0
    @State private var hint = -1

    var body: some View {
        ZStack {
            AppBackground()
            VStack(spacing: 14) {
                HStack(spacing: 12) {
                    LevelButton(id: "memory-level", level: level, captions: Self.captions, open: $levelsOpen)
                    Spacer(minLength: 0)
                    RoundIconButton(symbol: "chevron.backward", fill: Cartoon.back, label: "Vissza") { router.tapBack() }
                        .accessibilityIdentifier("back")
                }
                .frame(height: 78)
                GeometryReader { geo in board(geo.size) }
            }
            .padding(.horizontal, 28)
            .padding(.top, 17)
            .padding(.bottom, 24)

            if let party {
                CelebrationOverlay(party: party) {
                    guard self.party?.id == party.id else { return }
                    self.party = nil
                    round += 1
                }
                .id(party.id)
            }
        }
        .levelPanel(id: "memory-level", level: level, captions: Self.captions, open: $levelsOpen, pick: { level = $0 }) { i in
            LevelArt.cards(cols: Self.levels[i].cols, rows: Self.levels[i].rows)
        }
        .toolbar(.hidden, for: .navigationBar)
        .task(id: Job(level: level, round: round)) { await deal() }
        .task(id: hintTick) {
            // Idle for 10 s: a card hops, without a word. With one card up, it is its pair.
            do { try await Task.sleep(nanoseconds: 10_000_000_000) } catch { return }
            guard party == nil, let card = hintCard() else { return }
            hint = card
            do { try await Task.sleep(nanoseconds: 350_000_000) } catch { hint = -1; return }
            hint = -1
        }
        .onDisappear {
            closing?.cancel()
            finishing?.cancel()
            Speech.stop()
        }
    }

    // MARK: Views

    private func board(_ size: CGSize) -> some View {
        let n = max(cards.count, 1)
        let gap: CGFloat = 20
        // The number of columns that leaves the cards biggest.
        var best: (side: CGFloat, cols: Int) = (0, 1)
        for cols in 1...n where n % cols == 0 {
            let rows = CGFloat(n / cols)
            let side = min((size.width - gap * CGFloat(cols - 1)) / CGFloat(cols), (size.height - gap * rows) / rows)
            if side > best.side { best = (side, cols) }
        }
        let side = max(1, min(best.side, 330)), cols = best.cols
        return VStack(spacing: gap) {
            ForEach(0..<(cards.count / cols), id: \.self) { r in
                HStack(spacing: gap) {
                    ForEach(0..<cols, id: \.self) { c in card(r * cols + c, side) }
                }
            }
        }
        .frame(width: size.width, height: size.height)
        .id(dealt) // new cards come face down, without turning
    }

    private func card(_ i: Int, _ side: CGFloat) -> some View {
        let picture = cards[i]
        let isDone = done.contains(i)
        let isUp = isDone || open.contains(i)
        return Button { tap(i) } label: {
            Color.clear.frame(width: side, height: side)
                .modifier(TurnCard(angle: isUp ? 180 : 0, side: side, done: isDone, paper: paper(picture), front: { front(picture) }))
        }
        .buttonStyle(PressableStyle())
        .animation(.easeInOut(duration: 0.35), value: isUp)
        .scaleEffect(hint == i ? 1.12 : 1)
        .animation(.spring(response: 0.3, dampingFraction: 0.4), value: hint == i)
        .accessibilityElement()
        .accessibilityAddTraits(.isButton)
        .accessibilityIdentifier("memory-card-\(i)")
        .accessibilityLabel("\(picture)")
        .accessibilityValue(isDone ? "done" : (isUp ? "open" : "closed"))
    }

    /// The colour around the drawing: it fills the whole open card, so the picture has no visible frame.
    private func paper(_ picture: Int) -> Color {
        guard pictures.indices.contains(picture) else { return .white }
        return Color(rgb: ColouredSheet.paper(for: pictures[picture].sheet.id))
    }

    @ViewBuilder
    private func front(_ picture: Int) -> some View {
        if let image = coloured[picture] {
            Image(uiImage: image).resizable().scaledToFit()
        } else if pictures.indices.contains(picture) {
            ThumbView(url: pictures[picture].theme.url(for: pictures[picture].sheet.thumb), onColour: true)
        }
    }

    // MARK: Game

    private func deal() async {
        closing?.cancel()
        finishing?.cancel()
        let grid = Self.levels[min(max(level, 0), Self.levels.count - 1)]
        let pairs = grid.cols * grid.rows / 2
        // From different themes when possible: two pictures of the same character are hard to tell apart.
        var themes: Set<String> = []
        var first: [(theme: Theme, sheet: SheetInfo)] = [], rest: [(theme: Theme, sheet: SheetInfo)] = []
        for item in ColouredSheet.randomSheets(60, library: library) {
            if themes.insert(item.theme.id).inserted { first.append(item) } else { rest.append(item) }
        }
        let picked = Array((first + rest).prefix(pairs))
        dealt += 1
        open = []
        done = []
        party = nil
        coloured = [:]
        pictures = picked
        cards = (Array(picked.indices) + Array(picked.indices)).shuffled()
        hintTick += 1
        for (i, item) in picked.enumerated() {
            let image = await ColouredSheet.small(theme: item.theme, sheet: item.sheet)
            guard !Task.isCancelled else { return }
            coloured[i] = image
        }
    }

    private func tap(_ i: Int) {
        guard party == nil, cards.indices.contains(i), !done.contains(i), !open.contains(i) else { return }
        hint = -1
        hintTick += 1
        closing?.cancel()
        if open.count >= 2 { open = [] } // the two different cards turn back at once
        open.append(i)
        PackSound.card.play(else: .tap)
        guard open.count == 2 else { return }
        if cards[open[0]] == cards[open[1]] {
            done.formUnion(open)
            open = []
            PackSound.pair.play(else: .twinkle)
            if done.count == cards.count { finish() }
        } else {
            closing = Task {
                do { try await Task.sleep(nanoseconds: 1_400_000_000) } catch { return }
                open = []
            }
        }
    }

    private func finish() {
        finishing = Task {
            // The last card turns first.
            do { try await Task.sleep(nanoseconds: 700_000_000) } catch { return }
            Sound.fanfare.play()
            party = Celebration.random()
            Speech.praise(interrupt: false)
        }
    }

    private func hintCard() -> Int? {
        if open.count == 1, let up = open.first {
            return cards.indices.first { $0 != up && cards[$0] == cards[up] }
        }
        return cards.indices.first { !done.contains($0) && !open.contains($0) }
    }
}

/// A card that turns around its middle: the paw side below 90 degrees, the picture above.
private struct TurnCard<Front: View>: ViewModifier, Animatable {
    var angle: Double
    let side: CGFloat
    let done: Bool
    let paper: Color
    @ViewBuilder let front: () -> Front

    var animatableData: Double {
        get { angle }
        set { angle = newValue }
    }

    func body(content: Content) -> some View {
        let up = angle > 90
        let shape = RoundedRectangle(cornerRadius: side * 0.12, style: .continuous)
        return content
            .overlay {
                ZStack {
                    shape.fill(up ? paper : Cartoon.sound)
                    if up {
                        front()
                            .padding(side * 0.06)
                            .scaleEffect(x: -1) // the card is turned over: undo the mirror
                    } else {
                        Image(systemName: "pawprint.fill")
                            .font(.system(size: side * 0.4, weight: .bold))
                            .foregroundStyle(.white)
                    }
                    // A found pair has a green edge; its face stays the picture's own colour.
                    shape.strokeBorder(up && done ? Color(rgb: 0x3FA66B) : Cartoon.ink, lineWidth: up && done ? 6 : 4)
                }
                .clipShape(shape)
                .compositingGroup() // the line drawing multiplies with the card only
            }
            .rotation3DEffect(.degrees(angle), axis: (x: 0, y: 1, z: 0), perspective: 0.4)
            .background(shape.fill(Cartoon.ink).offset(y: 7).opacity(abs(angle - 90) > 60 ? 1 : 0))
            .contentShape(Rectangle())
    }
}
