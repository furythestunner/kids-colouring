import SwiftUI

/// The party after a finished picture: an animal runs, jumps, flies or watches fireworks, with confetti.
/// All drawn in code from emoji and shapes. A tap or the end of the time closes it.
enum CelebrationKind: CaseIterable {
    case runner, parade, jumper, balloons, fireworks

    var duration: Double {
        switch self {
        case .runner: return 3.8
        case .parade: return 4.4
        case .jumper: return 3.8
        case .balloons: return 4.6
        case .fireworks: return 4.4
        }
    }
}

struct Celebration: Identifiable {
    struct Bit {
        let x: CGFloat
        let y: CGFloat
        let delay: Double
        let speed: CGFloat
        let size: CGFloat
        let spin: Double
        let colour: Color
        let symbol: String
    }

    let id = UUID()
    let kind: CelebrationKind
    let animals: [String]
    let confetti: [Bit]
    let sparks: [Bit]
    let start = Date()

    /// Whole-body emoji: they face left, so they run from right to left.
    static let runners = ["🐕", "🐈", "🐇", "🐿️", "🦔", "🐢", "🦆", "🐖", "🐎", "🦄", "🐘", "🐓", "🐁", "🦙"]
    static let faces = ["🐶", "🐱", "🐰", "🦊", "🐻", "🐼", "🐨", "🐯", "🦁", "🐸", "🐷", "🐵", "🐮", "🐹"]
    static let colours: [Color] = ([0xE53935, 0xFB8C00, 0xFDD835, 0x43A047, 0x1E88E5, 0x8E24AA, 0xEC407A, 0x26A69A] as [UInt32])
        .map { Color(uiColor: UIColor(hex: $0)) }

    private static var lastKind: CelebrationKind?

    /// A random party, never the same kind twice in a row.
    static func random() -> Celebration {
        let kinds = CelebrationKind.allCases.filter { $0 != lastKind }
        let kind = kinds.randomElement() ?? .runner
        lastKind = kind
        return Celebration(kind: kind)
    }

    init(kind: CelebrationKind) {
        self.kind = kind
        switch kind {
        case .runner:
            animals = [Self.runners.randomElement() ?? "🐶"]
        case .parade:
            animals = Array(Self.runners.shuffled().prefix(3))
        case .jumper, .balloons, .fireworks:
            animals = [Self.faces.randomElement() ?? "🐱"]
        }

        let confettiCount = kind == .fireworks ? 30 : 60
        confetti = (0..<confettiCount).map { _ in
            Bit(x: .random(in: 0...1), y: 0, delay: .random(in: 0...1.6), speed: .random(in: 180...340),
                size: .random(in: 14...26), spin: .random(in: -6...6), colour: Self.colours.randomElement() ?? .orange,
                symbol: Int.random(in: 0..<5) == 0 ? "⭐️" : "")
        }

        switch kind {
        case .fireworks:
            // x, y: burst centre; delay: when it pops.
            sparks = (0..<6).map { k in
                Bit(x: .random(in: 0.18...0.82), y: .random(in: 0.15...0.5), delay: 0.3 + Double(k) * 0.55,
                    speed: .random(in: 160...260), size: 18, spin: .random(in: 0...1),
                    colour: Self.colours.randomElement() ?? .yellow, symbol: "")
            }
        case .balloons:
            sparks = (0..<9).map { _ in
                Bit(x: .random(in: 0.05...0.95), y: 0, delay: .random(in: 0...2.2), speed: .random(in: 170...260),
                    size: .random(in: 60...90), spin: .random(in: 0...360), colour: .red, symbol: "🎈")
            }
        default:
            // Hearts and stars that float up from the happy animal.
            sparks = (0..<16).map { _ in
                Bit(x: .random(in: -1...1), y: 0, delay: .random(in: 0...1.3), speed: .random(in: 120...220),
                    size: .random(in: 34...54), spin: .random(in: -1...1), colour: .red,
                    symbol: ["❤️", "💖", "⭐️", "✨"].randomElement() ?? "✨")
            }
        }
    }
}

struct CelebrationOverlay: View {
    let party: Celebration
    let onDone: () -> Void

    var body: some View {
        GeometryReader { geo in
            TimelineView(.animation) { timeline in
                let t = timeline.date.timeIntervalSince(party.start)
                ZStack {
                    Color.clear
                    scene(t: t, size: geo.size)
                    confettiLayer(t: t, size: geo.size)
                }
                .opacity(fade(t))
            }
        }
        .ignoresSafeArea()
        .contentShape(Rectangle())
        .onTapGesture {
            if Date().timeIntervalSince(party.start) > 0.7 { onDone() }
        }
        .task {
            do {
                try await Task.sleep(nanoseconds: UInt64(party.kind.duration * 1_000_000_000))
            } catch {
                return
            }
            guard !Task.isCancelled else { return }
            onDone()
        }
        .accessibilityIdentifier("celebration")
    }

    private func fade(_ t: Double) -> Double {
        min(1, max(0, (party.kind.duration - t) / 0.4), max(0, t / 0.15))
    }

    @ViewBuilder
    private func scene(t: Double, size: CGSize) -> some View {
        switch party.kind {
        case .runner: runner(t: t, size: size)
        case .parade: parade(t: t, size: size)
        case .jumper: jumper(t: t, size: size)
        case .balloons: balloons(t: t, size: size)
        case .fireworks: fireworks(t: t, size: size)
        }
    }

    // MARK: Confetti, for every kind

    private func confettiLayer(t: Double, size: CGSize) -> some View {
        ZStack {
            ForEach(party.confetti.indices, id: \.self) { i in
                let b = party.confetti[i]
                let local = t - b.delay
                if local > 0 {
                    piece(b)
                        .rotationEffect(.radians(local * b.spin))
                        .position(x: b.x * size.width + CGFloat(sin(local * 2 + b.spin)) * 30,
                                  y: -30 + CGFloat(local) * b.speed)
                }
            }
        }
        .allowsHitTesting(false)
    }

    @ViewBuilder
    private func piece(_ b: Celebration.Bit) -> some View {
        if b.symbol.isEmpty {
            RoundedRectangle(cornerRadius: 3).fill(b.colour).frame(width: b.size, height: b.size * 0.55)
        } else {
            Text(b.symbol).font(.system(size: b.size))
        }
    }

    // MARK: Runner: runs in, jumps for joy twice, runs off

    private func runner(t: Double, size: CGSize) -> some View {
        let ground = size.height * 0.70
        let centre = size.width / 2
        let enter = size.width + 160
        var x: CGFloat
        var y: CGFloat = ground
        var squash: CGFloat = 1
        if t < 1.2 {
            x = enter + (centre - enter) * CGFloat(t / 1.2)
            y = ground - CGFloat(abs(sin(t * 12))) * 34
        } else if t < 2.4 {
            let u = (t - 1.2) / 1.2
            x = centre
            let hop = abs(sin(u * .pi * 2))
            y = ground - CGFloat(hop) * 170
            squash = hop < 0.15 ? 0.85 : 1
        } else {
            let u = (t - 2.4) / 1.1
            x = centre + (-200 - centre) * CGFloat(u)
            y = ground - CGFloat(abs(sin(t * 12))) * 34
        }
        return ZStack {
            sparksUp(t: t - 1.2, from: CGPoint(x: centre, y: ground - 60), until: 2.6)
            Text(party.animals[0])
                .font(.system(size: 170))
                .scaleEffect(x: 1, y: squash, anchor: .bottom)
                .position(x: x, y: y)
        }
    }

    // MARK: Parade: three animals hop across, one after the other

    private func parade(t: Double, size: CGSize) -> some View {
        let ground = size.height * 0.72
        return ZStack {
            ForEach(party.animals.indices, id: \.self) { i in
                let local = t - 0.2 - Double(i) * 0.55
                let span = size.width + 360
                let x = size.width + 180 - span * CGFloat(max(0, local) / 3.0)
                let y = ground - CGFloat(abs(sin(local * 10 + Double(i)))) * 60
                Text(party.animals[i])
                    .font(.system(size: i == 2 ? 110 : 150))
                    .position(x: x, y: y)
                    .opacity(local > 0 ? 1 : 0)
            }
        }
    }

    // MARK: Jumper: pops up in the middle, jumps three times, spins away

    private func jumper(t: Double, size: CGSize) -> some View {
        let centre = CGPoint(x: size.width / 2, y: size.height * 0.62)
        var scale: CGFloat = 1
        var lift: CGFloat = 0
        var angle: Double = 0
        if t < 0.5 {
            let u = t / 0.5
            scale = CGFloat(sin(u * Double.pi * 0.75) / sin(Double.pi * 0.75)) // grows past full size, lands on 1
        } else if t < 2.9 {
            let u = (t - 0.5) / 2.4
            lift = CGFloat(abs(sin(u * .pi * 3))) * 150
            angle = sin(u * .pi * 6) * 10
        } else {
            let u = min(1, (t - 2.9) / 0.6)
            scale = CGFloat(1 - u)
            angle = u * 360
        }
        return ZStack {
            sparksUp(t: t - 0.5, from: centre, until: 2.6)
            Text(party.animals[0])
                .font(.system(size: 190))
                .rotationEffect(.degrees(angle))
                .scaleEffect(scale)
                .position(x: centre.x, y: centre.y - lift)
        }
    }

    // MARK: Balloons: the animal floats up under a bunch of balloons

    private func balloons(t: Double, size: CGSize) -> some View {
        let speedScale = max(1, size.height / 768)
        let rise = CGFloat(max(0, t - 0.3)) * 230 * speedScale
        let x = size.width / 2 + CGFloat(sin(t * 2)) * 40
        let y = size.height + 120 - rise
        let tops: [CGPoint] = [CGPoint(x: -70, y: -230), CGPoint(x: 0, y: -260), CGPoint(x: 70, y: -230),
                               CGPoint(x: -36, y: -300), CGPoint(x: 36, y: -305)]
        return ZStack {
            ForEach(party.sparks.indices, id: \.self) { i in
                let b = party.sparks[i]
                let local = max(0, t - b.delay)
                Text(b.symbol)
                    .font(.system(size: b.size))
                    .hueRotation(.degrees(b.spin))
                    .position(x: b.x * size.width + CGFloat(sin(local * 1.5 + b.spin)) * 25,
                              y: size.height + 80 - CGFloat(local) * b.speed * speedScale)
            }
            ZStack {
                Path { p in
                    for top in tops {
                        p.move(to: CGPoint(x: 150, y: 330))
                        p.addLine(to: CGPoint(x: 150 + top.x, y: 360 + top.y))
                    }
                }
                .stroke(Color(white: 0.4), lineWidth: 2)
                ForEach(tops.indices, id: \.self) { k in
                    Text("🎈")
                        .font(.system(size: 80))
                        .hueRotation(.degrees(Double(k) * 70))
                        .position(x: 150 + tops[k].x, y: 330 + tops[k].y)
                }
                Text(party.animals[0])
                    .font(.system(size: 140))
                    .rotationEffect(.degrees(sin(t * 3) * 8))
                    .position(x: 150, y: 380)
            }
            .frame(width: 300, height: 460)
            .position(x: x, y: y - 150)
        }
    }

    // MARK: Fireworks: bursts in the sky, the animal cheers at the bottom

    private func fireworks(t: Double, size: CGSize) -> some View {
        let bottom = size.height * 0.80
        let hop = CGFloat(abs(sin(t * 5))) * 50
        return ZStack {
            ForEach(party.sparks.indices, id: \.self) { i in
                burst(party.sparks[i], t: t, size: size)
            }
            Text(party.animals[0])
                .font(.system(size: 160))
                .position(x: size.width / 2, y: bottom - hop)
        }
    }

    private func burst(_ b: Celebration.Bit, t: Double, size: CGSize) -> some View {
        let local = t - b.delay
        let centre = CGPoint(x: b.x * size.width, y: b.y * size.height)
        let r = CGFloat(max(0, local)) * b.speed
        let alpha = local < 0 ? 0 : max(0, 1 - local / 1.3)
        return ZStack {
            ForEach(0..<14, id: \.self) { k in
                let a = Double(k) / 14 * 2 * .pi + b.spin
                Circle()
                    .fill(Celebration.colours[(k + Int(b.spin * 10)) % Celebration.colours.count])
                    .frame(width: b.size, height: b.size)
                    .position(x: centre.x + CGFloat(cos(a)) * r,
                              y: centre.y + CGFloat(sin(a)) * r + CGFloat(max(0, local) * max(0, local)) * 40)
            }
            Text("⭐️")
                .font(.system(size: 50))
                .scaleEffect(CGFloat(min(1, max(0, local) * 4)))
                .position(centre)
        }
        .opacity(alpha)
    }

    // MARK: Hearts and stars floating up

    private func sparksUp(t: Double, from: CGPoint, until: Double) -> some View {
        ZStack {
            ForEach(party.sparks.indices, id: \.self) { i in
                let b = party.sparks[i]
                let local = t - b.delay
                if local > 0 && t < until + 1 {
                    Text(b.symbol)
                        .font(.system(size: b.size))
                        .position(x: from.x + b.x * 130 + CGFloat(sin(local * 3)) * 20,
                                  y: from.y - CGFloat(local) * b.speed)
                        .opacity(max(0, 1 - local / 1.4))
                }
            }
        }
    }
}
