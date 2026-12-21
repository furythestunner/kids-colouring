import SwiftUI

/// The party after a finished picture: the app's own mascots (Hóhercegnő cica and Téli hercegnő)
/// run, parade, jump, float under balloons or watch fireworks with pastel cartoon confetti.
/// A tap or the end of the time closes it.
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

enum Mascot: String, CaseIterable {
    case cat = "mascot_cat"
    case princess = "mascot_princess"
}

enum SparkKind: CaseIterable {
    case star, heart, snowflake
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
        let kind: SparkKind?
    }

    let id = UUID()
    let kind: CelebrationKind
    let mascots: [Mascot]
    let confetti: [Bit]
    let sparks: [Bit]
    let start = Date()

    static let colours: [Color] = [
        Cartoon.selected, Cartoon.back, Cartoon.sound,
        Cartoon.delete, Cartoon.done, Cartoon.mirror
    ]

    private static var lastKind: CelebrationKind?
    private static var lastMascot: Mascot?

    /// A random party: never the same scene twice in a row, and solo mascots alternate.
    static func random() -> Celebration {
        let kinds = CelebrationKind.allCases.filter { $0 != lastKind }
        let kind = kinds.randomElement() ?? .runner
        lastKind = kind
        return Celebration(kind: kind)
    }

    init(kind: CelebrationKind) {
        self.kind = kind
        switch kind {
        case .parade:
            mascots = Mascot.allCases.shuffled()
        case .runner, .jumper, .balloons, .fireworks:
            let pool = Mascot.allCases.filter { $0 != Self.lastMascot }
            let chosen = pool.randomElement() ?? .cat
            Self.lastMascot = chosen
            mascots = [chosen]
        }

        let confettiCount = kind == .fireworks ? 30 : 56
        confetti = (0..<confettiCount).map { _ in
            let roll = Int.random(in: 0..<6)
            let sparkKind: SparkKind?
            if roll == 0 {
                sparkKind = .star
            } else if roll == 1 {
                sparkKind = .snowflake
            } else {
                sparkKind = nil
            }
            return Bit(
                x: .random(in: 0...1), y: 0,
                delay: .random(in: 0...1.6),
                speed: .random(in: 170...320),
                size: .random(in: 14...26),
                spin: .random(in: -5...5),
                colour: Self.colours.randomElement() ?? Cartoon.selected,
                kind: sparkKind
            )
        }

        switch kind {
        case .fireworks:
            // x, y: burst centre; delay: when it pops.
            sparks = (0..<6).map { k in
                Bit(
                    x: .random(in: 0.18...0.82),
                    y: .random(in: 0.15...0.50),
                    delay: 0.3 + Double(k) * 0.55,
                    speed: .random(in: 150...240),
                    size: 18,
                    spin: .random(in: 0...1),
                    colour: Self.colours.randomElement() ?? Cartoon.selected,
                    kind: .star
                )
            }
        case .balloons:
            sparks = (0..<9).map { _ in
                Bit(
                    x: .random(in: 0.06...0.94), y: 0,
                    delay: .random(in: 0...2.2),
                    speed: .random(in: 165...255),
                    size: .random(in: 62...92),
                    spin: .random(in: 0...360),
                    colour: Self.colours.randomElement() ?? Cartoon.delete,
                    kind: nil
                )
            }
        default:
            // Stars, hearts and snowflakes floating up from the happy mascot.
            sparks = (0..<16).map { _ in
                let kind = SparkKind.allCases.randomElement() ?? .star
                let colour: Color
                switch kind {
                case .star: colour = Cartoon.selected
                case .heart: colour = Cartoon.delete
                case .snowflake: colour = Cartoon.back
                }
                return Bit(
                    x: .random(in: -1...1), y: 0,
                    delay: .random(in: 0...1.3),
                    speed: .random(in: 120...220),
                    size: .random(in: 30...48),
                    spin: .random(in: -1...1),
                    colour: colour,
                    kind: kind
                )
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

    private func mascotView(_ mascot: Mascot, size: CGFloat) -> some View {
        Image(mascot.rawValue)
            .resizable()
            .scaledToFit()
            .frame(width: size, height: size)
    }

    @ViewBuilder
    private func sparkShape(_ kind: SparkKind, colour: Color, size: CGFloat) -> some View {
        switch kind {
        case .star:
            CartoonStar()
                .fill(colour)
                .overlay(CartoonStar().stroke(Cartoon.ink, style: StrokeStyle(lineWidth: 2, lineJoin: .round)))
                .frame(width: size, height: size)
        case .heart:
            CartoonHeart()
                .fill(colour)
                .overlay(CartoonHeart().stroke(Cartoon.ink, style: StrokeStyle(lineWidth: 2, lineJoin: .round)))
                .frame(width: size, height: size)
        case .snowflake:
            CartoonSnowflake()
                .stroke(Cartoon.ink, style: StrokeStyle(lineWidth: max(3.5, size * 0.16), lineCap: .round))
                .overlay(
                    CartoonSnowflake()
                        .stroke(colour, style: StrokeStyle(lineWidth: max(1.8, size * 0.08), lineCap: .round))
                )
                .frame(width: size, height: size)
        }
    }

    private func balloonView(colour: Color, size: CGFloat) -> some View {
        let width = size * 0.80
        return ZStack(alignment: .topLeading) {
            CartoonBalloon()
                .fill(colour)
                .overlay(CartoonBalloon().stroke(Cartoon.ink, style: StrokeStyle(lineWidth: 2.5, lineJoin: .round)))
            Capsule()
                .fill(Color.white.opacity(0.65))
                .frame(width: width * 0.14, height: size * 0.24)
                .rotationEffect(.degrees(18))
                .offset(x: width * 0.20, y: size * 0.14)
        }
        .frame(width: width, height: size)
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
                        .position(
                            x: b.x * size.width + CGFloat(sin(local * 2 + b.spin)) * 30,
                            y: -30 + CGFloat(local) * b.speed
                        )
                }
            }
        }
        .allowsHitTesting(false)
    }

    @ViewBuilder
    private func piece(_ b: Celebration.Bit) -> some View {
        if let kind = b.kind {
            sparkShape(kind, colour: b.colour, size: b.size * 1.15)
        } else {
            RoundedRectangle(cornerRadius: 4)
                .fill(b.colour)
                .overlay(RoundedRectangle(cornerRadius: 4).stroke(Cartoon.ink, lineWidth: 1.5))
                .frame(width: b.size, height: b.size * 0.56)
        }
    }

    // MARK: Runner: hops in, jumps for joy twice, hops off

    private func runner(t: Double, size: CGSize) -> some View {
        let ground = size.height * 0.68
        let centre = size.width / 2
        let enter = size.width + 200
        let x: CGFloat
        let y: CGFloat
        let squash: CGFloat
        if t < 1.2 {
            x = enter + (centre - enter) * CGFloat(t / 1.2)
            y = ground - CGFloat(abs(sin(t * 12))) * 34
            squash = 1
        } else if t < 2.4 {
            let u = (t - 1.2) / 1.2
            x = centre
            let hop = abs(sin(u * .pi * 2))
            y = ground - CGFloat(hop) * 165
            squash = hop < 0.15 ? 0.86 : 1
        } else {
            let u = (t - 2.4) / 1.1
            x = centre + (-220 - centre) * CGFloat(u)
            y = ground - CGFloat(abs(sin(t * 12))) * 34
            squash = 1
        }
        return ZStack {
            sparksUp(t: t - 1.2, from: CGPoint(x: centre, y: ground - 60), until: 2.6)
            mascotView(party.mascots[0], size: 230)
                .scaleEffect(x: 1, y: squash, anchor: .bottom)
                .position(x: x, y: y)
        }
    }

    // MARK: Parade: both mascots hop across together, one after the other

    private func parade(t: Double, size: CGSize) -> some View {
        let ground = size.height * 0.68
        return ZStack {
            sparksUp(t: t - 0.8, from: CGPoint(x: size.width / 2, y: ground - 60), until: 3.4)
            ForEach(party.mascots.indices, id: \.self) { i in
                let local = t - 0.15 - Double(i) * 0.68
                let span = size.width + 440
                let x = size.width + 220 - span * CGFloat(max(0, local) / 3.0)
                let y = ground - CGFloat(abs(sin(local * 9 + Double(i)))) * 62
                let tilt = sin(local * 9 + Double(i)) * 7
                mascotView(party.mascots[i], size: 220)
                    .rotationEffect(.degrees(tilt))
                    .position(x: x, y: y)
                    .opacity(local > 0 ? 1 : 0)
            }
        }
    }

    // MARK: Jumper: pops up in the middle, jumps three times, spins away

    private func jumper(t: Double, size: CGSize) -> some View {
        let centre = CGPoint(x: size.width / 2, y: size.height * 0.60)
        var scale: CGFloat = 1
        var lift: CGFloat = 0
        var angle: Double = 0
        if t < 0.5 {
            let u = t / 0.5
            scale = CGFloat(sin(u * Double.pi * 0.75) / sin(Double.pi * 0.75))
        } else if t < 2.9 {
            let u = (t - 0.5) / 2.4
            lift = CGFloat(abs(sin(u * .pi * 3))) * 145
            angle = sin(u * .pi * 6) * 9
        } else {
            let u = min(1, (t - 2.9) / 0.6)
            scale = CGFloat(1 - u)
            angle = u * 360
        }
        return ZStack {
            sparksUp(t: t - 0.5, from: centre, until: 2.6)
            mascotView(party.mascots[0], size: 250)
                .rotationEffect(.degrees(angle))
                .scaleEffect(scale)
                .position(x: centre.x, y: centre.y - lift)
        }
    }

    // MARK: Balloons: the mascot floats up under a bunch of pastel balloons

    private func balloons(t: Double, size: CGSize) -> some View {
        let speedScale = max(1, size.height / 768)
        let rise = CGFloat(max(0, t - 0.3)) * 225 * speedScale
        let x = size.width / 2 + CGFloat(sin(t * 2)) * 38
        let y = size.height + 120 - rise
        let tops: [CGPoint] = [
            CGPoint(x: -74, y: -230), CGPoint(x: 0, y: -265), CGPoint(x: 74, y: -230),
            CGPoint(x: -38, y: -305), CGPoint(x: 38, y: -310)
        ]
        let bunchColours: [Color] = [
            Cartoon.delete, Cartoon.selected, Cartoon.back, Cartoon.mirror, Cartoon.done
        ]
        return ZStack {
            ForEach(party.sparks.indices, id: \.self) { i in
                let b = party.sparks[i]
                let local = max(0, t - b.delay)
                balloonView(colour: b.colour, size: b.size)
                    .position(
                        x: b.x * size.width + CGFloat(sin(local * 1.5 + b.spin)) * 24,
                        y: size.height + 80 - CGFloat(local) * b.speed * speedScale
                    )
            }
            ZStack {
                Path { p in
                    for top in tops {
                        p.move(to: CGPoint(x: 160, y: 315))
                        p.addLine(to: CGPoint(x: 160 + top.x, y: 350 + top.y))
                    }
                }
                .stroke(Cartoon.ink, lineWidth: 2.5)
                ForEach(tops.indices, id: \.self) { k in
                    balloonView(colour: bunchColours[k % bunchColours.count], size: 84)
                        .position(x: 160 + tops[k].x, y: 325 + tops[k].y)
                }
                mascotView(party.mascots[0], size: 210)
                    .rotationEffect(.degrees(sin(t * 3) * 7))
                    .position(x: 160, y: 380)
            }
            .frame(width: 320, height: 490)
            .position(x: x, y: y - 150)
        }
    }

    // MARK: Fireworks: bursts in the sky, the mascot cheers at the bottom

    private func fireworks(t: Double, size: CGSize) -> some View {
        let bottom = size.height * 0.77
        let hop = CGFloat(abs(sin(t * 5))) * 46
        return ZStack {
            ForEach(party.sparks.indices, id: \.self) { i in
                burst(party.sparks[i], t: t, size: size)
            }
            mascotView(party.mascots[0], size: 225)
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
                    .overlay(Circle().stroke(Cartoon.ink, lineWidth: 2))
                    .frame(width: b.size, height: b.size)
                    .position(
                        x: centre.x + CGFloat(cos(a)) * r,
                        y: centre.y + CGFloat(sin(a)) * r + CGFloat(max(0, local) * max(0, local)) * 40
                    )
            }
            sparkShape(.star, colour: Cartoon.selected, size: 52)
                .scaleEffect(CGFloat(min(1, max(0, local) * 4)))
                .position(centre)
        }
        .opacity(alpha)
    }

    // MARK: Stars, hearts and snowflakes floating up

    private func sparksUp(t: Double, from: CGPoint, until: Double) -> some View {
        ZStack {
            ForEach(party.sparks.indices, id: \.self) { i in
                let b = party.sparks[i]
                let local = t - b.delay
                if let kind = b.kind, local > 0 && t < until + 1 {
                    sparkShape(kind, colour: b.colour, size: b.size)
                        .rotationEffect(.radians(local * b.spin * 1.4))
                        .position(
                            x: from.x + b.x * 145 + CGFloat(sin(local * 3)) * 20,
                            y: from.y - CGFloat(local) * b.speed
                        )
                        .opacity(max(0, 1 - local / 1.4))
                }
            }
        }
    }
}

// MARK: - Cartoon shapes matching CartoonStyle.swift

private struct CartoonStar: Shape {
    func path(in rect: CGRect) -> Path {
        let centre = CGPoint(x: rect.midX, y: rect.midY)
        let outer = min(rect.width, rect.height) / 2
        let inner = outer * 0.46
        var path = Path()
        for i in 0..<10 {
            let angle = Double(i) * .pi / 5 - .pi / 2
            let radius = i.isMultiple(of: 2) ? outer : inner
            let point = CGPoint(
                x: centre.x + CGFloat(cos(angle)) * radius,
                y: centre.y + CGFloat(sin(angle)) * radius
            )
            if i == 0 {
                path.move(to: point)
            } else {
                path.addLine(to: point)
            }
        }
        path.closeSubpath()
        return path
    }
}

private struct CartoonHeart: Shape {
    func path(in rect: CGRect) -> Path {
        let w = rect.width
        let h = rect.height
        var path = Path()
        path.move(to: CGPoint(x: rect.midX, y: rect.minY + h * 0.92))
        path.addCurve(
            to: CGPoint(x: rect.minX + w * 0.06, y: rect.minY + h * 0.34),
            control1: CGPoint(x: rect.minX + w * 0.22, y: rect.minY + h * 0.72),
            control2: CGPoint(x: rect.minX + w * 0.06, y: rect.minY + h * 0.56)
        )
        path.addCurve(
            to: CGPoint(x: rect.midX, y: rect.minY + h * 0.28),
            control1: CGPoint(x: rect.minX + w * 0.06, y: rect.minY + h * 0.08),
            control2: CGPoint(x: rect.midX - w * 0.08, y: rect.minY + h * 0.06)
        )
        path.addCurve(
            to: CGPoint(x: rect.maxX - w * 0.06, y: rect.minY + h * 0.34),
            control1: CGPoint(x: rect.midX + w * 0.08, y: rect.minY + h * 0.06),
            control2: CGPoint(x: rect.maxX - w * 0.06, y: rect.minY + h * 0.08)
        )
        path.addCurve(
            to: CGPoint(x: rect.midX, y: rect.minY + h * 0.92),
            control1: CGPoint(x: rect.maxX - w * 0.06, y: rect.minY + h * 0.56),
            control2: CGPoint(x: rect.maxX - w * 0.22, y: rect.minY + h * 0.72)
        )
        path.closeSubpath()
        return path
    }
}

private struct CartoonSnowflake: Shape {
    func path(in rect: CGRect) -> Path {
        let centre = CGPoint(x: rect.midX, y: rect.midY)
        let r = min(rect.width, rect.height) * 0.44
        var path = Path()
        for k in 0..<6 {
            let a = Double(k) * .pi / 3
            let cosA = CGFloat(cos(a))
            let sinA = CGFloat(sin(a))
            path.move(to: centre)
            path.addLine(to: CGPoint(x: centre.x + cosA * r, y: centre.y + sinA * r))
            let branchBase = CGPoint(x: centre.x + cosA * r * 0.58, y: centre.y + sinA * r * 0.58)
            for delta in [-0.6, 0.6] {
                let ba = a + delta
                path.move(to: branchBase)
                path.addLine(to: CGPoint(
                    x: branchBase.x + CGFloat(cos(ba)) * r * 0.30,
                    y: branchBase.y + CGFloat(sin(ba)) * r * 0.30
                ))
            }
        }
        return path
    }
}

private struct CartoonBalloon: Shape {
    func path(in rect: CGRect) -> Path {
        let bodyRect = CGRect(
            x: rect.minX + 2, y: rect.minY + 2,
            width: rect.width - 4, height: rect.height * 0.86
        )
        var path = Path()
        path.addEllipse(in: bodyRect)
        let knotTop = CGPoint(x: rect.midX, y: bodyRect.maxY - 1)
        path.move(to: knotTop)
        path.addLine(to: CGPoint(x: rect.midX - 6, y: rect.maxY - 2))
        path.addLine(to: CGPoint(x: rect.midX + 6, y: rect.maxY - 2))
        path.closeSubpath()
        return path
    }
}
