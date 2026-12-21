import SwiftUI

/// "Mennyi van?" (counting game): things appear, the child taps them one by one and the voice counts aloud.
/// Then three big number buttons show up and the child picks how many there were. A wrong pick only wiggles
/// (no penalty, no text); the right one starts a party and then the next round. Needs no network.
struct CountGameView: View {
    @EnvironmentObject private var router: Router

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
                    Spacer()
                    RoundIconButton(symbol: "chevron.backward", fill: Cartoon.back, label: "Vissza") { router.back() }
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

    private func things(in size: CGSize) -> some View {
        let cols = total <= 5 ? max(total, 1) : (total + 1) / 2
        let rows = total <= 5 ? 1 : 2
        let gap: CGFloat = 20
        let cell = max(48, min(170,
                               (size.width - gap * CGFloat(cols - 1)) / CGFloat(cols),
                               (size.height - gap * CGFloat(rows - 1)) / CGFloat(rows)))
        let columns = Array(repeating: GridItem(.fixed(cell), spacing: gap), count: cols)
        return LazyVGrid(columns: columns, spacing: gap) {
            ForEach(0..<things.count, id: \.self) { i in
                Button { tapThing(i) } label: {
                    ZStack(alignment: .topTrailing) {
                        Text(things[i])
                            .font(.system(size: cell * 0.62))
                            .frame(width: cell, height: cell)
                            .background(Circle().fill(Color.white))
                            .overlay(Circle().strokeBorder(Cartoon.ink, lineWidth: 3))
                            .scaleEffect((hops[i] ?? 0) > 0 ? 1.0 : 0.92)
                        if let order = hops[i] {
                            Text("\(order)")
                                .font(.fredoka(max(22, cell * 0.25), .bold))
                                .foregroundStyle(Cartoon.ink)
                                .frame(width: max(34, cell * 0.33), height: max(34, cell * 0.33))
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
        var n = Int.random(in: 1...10)
        while n == total && things.count > 0 { n = Int.random(in: 1...10) }
        total = n
        things = Array(repeating: Self.emojis.randomElement() ?? "🍎", count: n)
        hops = [:]
        counted = 0
        wrongPick = nil
        var set: Set<Int> = [n]
        while set.count < 3 { set.insert(Int.random(in: 1...10)) }
        options = set.shuffled()
    }
}
