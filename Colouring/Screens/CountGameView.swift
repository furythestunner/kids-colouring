import SwiftUI

/// "Mennyi van?" (counting game): things appear, the child taps them one by one and the voice counts aloud.
/// Then three big number buttons show up and the child picks how many there were. A wrong pick only wiggles
/// (no penalty, no text); the right one starts a party and then the next round. Three buttons with dots set how many
/// things there can be: up to 3, 5 or 10 (remembered). Needs no network.
struct CountGameView: View {
    @EnvironmentObject private var router: Router

    @AppStorage("count.level") private var level = 0

    /// The most things per level.
    private static let levels = [3, 5, 10]
    private var most: Int { Self.levels[min(max(level, 0), Self.levels.count - 1)] }

    @State private var total = 3
    @State private var things: [String] = []
    @State private var hops: [Int: Int] = [:]
    @State private var counted = 0
    @State private var options: [Int] = []
    @State private var wrongPick: Int?
    @State private var wrongToken = 0
    @State private var wiggle = false
    @State private var party: Celebration?

    private static let emojis = ["🍎", "🍓", "⭐️", "🐞", "🎈", "🐟", "🌸", "🍪", "⚽️", "🚗", "🐥", "🍌"]
    private static let rainbow: [Color] = [Cartoon.back, Cartoon.done, Cartoon.sound, Cartoon.mirror, Cartoon.selected]

    private var allCounted: Bool { counted == total && total > 0 }

    var body: some View {
        ZStack {
            AppBackground()
            VStack(spacing: 16) {
                HStack(spacing: 20) {
                    ForEach(Self.levels.indices, id: \.self) { i in levelButton(i) }
                    Spacer()
                    RoundIconButton(symbol: "chevron.backward", fill: Cartoon.back, label: "Vissza") { router.tapBack() }
                        .accessibilityIdentifier("back")
                }
                .frame(height: 90)

                GeometryReader { geo in things(in: geo.size) }

                if allCounted {
                    HStack(spacing: 28) {
                        ForEach(options, id: \.self) { n in numberButton(n) }
                    }
                    .frame(height: 150)
                    .transition(.scale(scale: 0.8).combined(with: .opacity))
                } else {
                    Color.clear.frame(height: 150)
                }
            }
            .padding(20)

            if let party {
                CelebrationOverlay(party: party) {
                    if self.party?.id == party.id {
                        self.party = nil
                        nextRound()
                    }
                }
                .id(party.id)
            }
        }
        .toolbar(.hidden, for: .navigationBar)
        .animation(.spring(response: 0.45, dampingFraction: 0.75), value: allCounted)
        .onAppear { if things.isEmpty { nextRound() } }
    }

    /// As many dots as there can be things.
    private func levelButton(_ i: Int) -> some View {
        let n = Self.levels[i], perRow = n > 5 ? 5 : 3
        let picked = most == n
        return Button {
            Sound.tap.play()
            guard !picked, party == nil else { return }
            level = i
            nextRound()
        } label: {
            VStack(spacing: 5) {
                ForEach(0..<((n + perRow - 1) / perRow), id: \.self) { row in
                    HStack(spacing: 5) {
                        ForEach(0..<min(perRow, n - row * perRow), id: \.self) { _ in
                            Circle().fill(Cartoon.ink).frame(width: 9, height: 9)
                        }
                    }
                }
            }
            .frame(width: 80, height: 60)
        }
        .buttonStyle(CartoonButtonStyle(fill: picked ? Cartoon.selected : .white, radius: 20, selected: picked))
        .accessibilityLabel("\(n)-ig")
        .accessibilityIdentifier("count-level-\(i)")
    }

    private func things(in size: CGSize) -> some View {
        let cols = total <= 5 ? max(total, 1) : (total + 1) / 2
        let rows = total <= 5 ? 1 : 2
        let gap: CGFloat = 24
        let cell = max(48, min(250,
                               (size.width - gap * CGFloat(cols - 1)) / CGFloat(cols),
                               (size.height - 12 - gap * CGFloat(rows - 1)) / CGFloat(rows)))
        let columns = Array(repeating: GridItem(.fixed(cell), spacing: gap), count: cols)
        return LazyVGrid(columns: columns, spacing: gap) {
            ForEach(0..<things.count, id: \.self) { i in
                Button { tapThing(i) } label: {
                    CountCard(emoji: things[i], order: hops[i], size: cell)
                }
                .buttonStyle(PressableStyle())
                .accessibilityIdentifier("count-\(i)")
            }
        }
        .frame(width: size.width, height: size.height)
    }

    private func numberButton(_ n: Int) -> some View {
        Button { pick(n) } label: {
            Text("\(n)")
                .font(.fredoka(62, .bold))
                .foregroundStyle(Cartoon.ink)
                .frame(width: 130, height: 120)
        }
        .buttonStyle(CartoonButtonStyle(fill: Self.rainbow[n % Self.rainbow.count], radius: 36, edge: 7))
        .rotationEffect(.degrees(wrongPick == n ? (wiggle ? 6 : -6) : 0))
        .accessibilityIdentifier("count-pick-\(n)")
    }

    private func tapThing(_ i: Int) {
        guard hops[i] == nil, party == nil, !allCounted else { return }
        counted += 1
        withAnimation(.spring(response: 0.3, dampingFraction: 0.5)) { hops[i] = counted }
        Sound.pop.play()
        Speech.number(counted)
    }

    private func pick(_ n: Int) {
        guard party == nil else { return }
        if n == total {
            Sound.fanfare.play()
            party = Celebration.random()
            Speech.praise(interrupt: false)
        } else {
            Sound.tap.play()
            wrongToken += 1
            let token = wrongToken
            wrongPick = n
            wiggle = false
            withAnimation(.easeInOut(duration: 0.08).repeatCount(6, autoreverses: true)) { wiggle = true }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) {
                if wrongToken == token {
                    wrongPick = nil
                    wiggle = false
                }
            }
        }
    }

    private func nextRound() {
        var n = Int.random(in: 1...most)
        while n == total && things.count > 0 { n = Int.random(in: 1...most) }
        total = n
        things = Array(repeating: Self.emojis.randomElement() ?? "🍎", count: n)
        hops = [:]
        counted = 0
        wrongPick = nil
        var set: Set<Int> = [n]
        while set.count < 3 { set.insert(Int.random(in: 1...most)) }
        options = set.shuffled()
    }
}
