import SwiftUI

/// The party after a finished picture: the app's own mascots (Hóhercegnő cica and Téli hercegnő)
/// run, parade, jump, float under balloons, cheer at fireworks, paint a rainbow, play peekaboo
/// or spin in a pirouette with pastel cartoon confetti. Dancing, turning and jumping mascots are drawn picture by
/// picture (`MascotDancerView`); under balloons, on the rainbow and in peekaboo they are puppets rigged from sliced
/// layers of the original illustration.
/// A tap or the end of the time closes it.
enum CelebrationKind: CaseIterable {
    case runner, parade, jumper, balloons, fireworks, rainbow, peekaboo, spin, wave, dance, show

    var duration: Double {
        switch self {
        case .runner: return 3.8
        case .parade: return 4.4
        case .jumper: return 3.8
        case .balloons: return 4.6
        case .fireworks: return 4.4
        case .rainbow: return 4.4
        case .peekaboo: return 4.2
        case .spin: return 4.0
        case .wave: return 4.4
        case .dance: return 4.6
        case .show: return 7.0
        }
    }

    /// The drawn moves this scene plays, to load them before they are needed.
    var moves: [MascotMove] {
        switch self {
        case .balloons, .rainbow, .peekaboo: return []
        case .parade, .wave: return [.dance]
        case .runner: return [.dance, .jump]
        case .fireworks: return [.jump]
        case .jumper: return [.jump, .turn]
        case .spin, .dance: return [.dance, .turn]
        case .show: return MascotMove.allCases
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

struct PuppetPose {
    var bodyTilt: Double = 0
    var scaleX: CGFloat = 1
    var scaleY: CGFloat = 1
    var headTilt: Double = 0
    /// Not used by the puppet any more: the arms stay still, because a turning arm tore at its cut line (iPad,
    /// 2026-12-22). The scenes still fill them in; they are ignored.
    var armLAngle: Double = 0
    var armRAngle: Double = 0
    var capeAngle: Double = 0
    /// Legs step, the cat's tail and the princess's braids swing (degrees).
    var legLAngle: Double = 0
    var legRAngle: Double = 0
    var tailAngle: Double = 0
    var braidLAngle: Double = 0
    var braidRAngle: Double = 0
    /// Eyes shut for a moment: the head layer with closed eyes replaces the normal one.
    var blink = false
    /// Small up and down bob of the whole puppet, as a fraction of its size.
    var bob: CGFloat = 0
}

struct MascotPuppetView: View {
    let mascot: Mascot
    let size: CGFloat
    let pose: PuppetPose

    var body: some View {
        ZStack {
            switch mascot {
            case .cat:
                Image("mascot_cat_cape_l")
                    .resizable()
                    .scaledToFit()
                    .rotationEffect(.degrees(pose.capeAngle), anchor: UnitPoint(x: 258.0 / 768.0, y: 444.0 / 768.0))
                Image("mascot_cat_tail")
                    .resizable()
                    .scaledToFit()
                    .rotationEffect(.degrees(pose.tailAngle), anchor: UnitPoint(x: 272.0 / 768.0, y: 590.0 / 768.0))
                Image("mascot_cat_leg_l")
                    .resizable()
                    .scaledToFit()
                    .rotationEffect(.degrees(pose.legLAngle), anchor: UnitPoint(x: 298.0 / 768.0, y: 640.0 / 768.0))
                Image("mascot_cat_leg_r")
                    .resizable()
                    .scaledToFit()
                    .rotationEffect(.degrees(pose.legRAngle), anchor: UnitPoint(x: 540.0 / 768.0, y: 598.0 / 768.0))
                Image("mascot_cat_body")
                    .resizable()
                    .scaledToFit()
                Image("mascot_cat_arm_l")
                    .resizable()
                    .scaledToFit()
                Image("mascot_cat_arm_r")
                    .resizable()
                    .scaledToFit()
                Image(pose.blink ? "mascot_cat_head_blink" : "mascot_cat_head")
                    .resizable()
                    .scaledToFit()
                    .rotationEffect(.degrees(pose.headTilt), anchor: UnitPoint(x: 385.0 / 768.0, y: 405.0 / 768.0))
            case .princess:
                Image("mascot_princess_leg_l")
                    .resizable()
                    .scaledToFit()
                    .rotationEffect(.degrees(pose.legLAngle), anchor: UnitPoint(x: 415.0 / 1024.0, y: 870.0 / 1024.0))
                Image("mascot_princess_leg_r")
                    .resizable()
                    .scaledToFit()
                    .rotationEffect(.degrees(pose.legRAngle), anchor: UnitPoint(x: 580.0 / 1024.0, y: 870.0 / 1024.0))
                Image("mascot_princess_cape_l")
                    .resizable()
                    .scaledToFit()
                    .rotationEffect(.degrees(pose.capeAngle * 0.5), anchor: UnitPoint(x: 335.0 / 1024.0, y: 640.0 / 1024.0))
                Image("mascot_princess_cape_r")
                    .resizable()
                    .scaledToFit()
                    .rotationEffect(.degrees(-pose.capeAngle * 0.5), anchor: UnitPoint(x: 690.0 / 1024.0, y: 640.0 / 1024.0))
                Image("mascot_princess_body")
                    .resizable()
                    .scaledToFit()
                Image("mascot_princess_braid_l")
                    .resizable()
                    .scaledToFit()
                    .rotationEffect(.degrees(pose.braidLAngle * 0.5), anchor: UnitPoint(x: 365.0 / 1024.0, y: 505.0 / 1024.0))
                Image("mascot_princess_braid_r")
                    .resizable()
                    .scaledToFit()
                    .rotationEffect(.degrees(pose.braidRAngle * 0.5), anchor: UnitPoint(x: 645.0 / 1024.0, y: 505.0 / 1024.0))
                Image("mascot_princess_arm_l")
                    .resizable()
                    .scaledToFit()
                Image("mascot_princess_arm_r")
                    .resizable()
                    .scaledToFit()
                Image(pose.blink ? "mascot_princess_head_blink" : "mascot_princess_head")
                    .resizable()
                    .scaledToFit()
                    .rotationEffect(.degrees(pose.headTilt), anchor: UnitPoint(x: 512.0 / 1024.0, y: 490.0 / 1024.0))
            }
        }
        .frame(width: size, height: size)
        .scaleEffect(x: pose.scaleX, y: pose.scaleY, anchor: .bottom)
        .rotationEffect(.degrees(pose.bodyTilt))
        .offset(y: pose.bob * size)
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

    static let rainbowColours: [Color] = [
        Cartoon.delete, Cartoon.sound, Cartoon.selected,
        Cartoon.done, Cartoon.back, Cartoon.mirror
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
        case .parade, .show:
            mascots = Mascot.allCases.shuffled()
        case .runner, .jumper, .balloons, .fireworks, .rainbow, .peekaboo, .spin, .wave, .dance:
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
        .onAppear { MascotSheets.preload(party.mascots, party.kind.moves) }
        .onDisappear { MascotSheets.clear() }
        .contentShape(Rectangle())
        .onTapGesture {
            if Date().timeIntervalSince(party.start) > 0.7 { onDone() }
        }
        .task {
            // Under the fanfare and the praise, so it is quieter.
            switch party.kind {
            case .fireworks: PackSound.fireworks.play(volume: 0.6)
            case .balloons: PackSound.balloons.play(volume: 0.6)
            default: PackSound.cheer.play(volume: 0.5)
            }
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
        case .rainbow: rainbow(t: t, size: size)
        case .peekaboo: peekaboo(t: t, size: size)
        case .spin: spinScene(t: t, size: size)
        case .wave: waveScene(t: t, size: size)
        case .dance: danceScene(t: t, size: size)
        case .show: showScene(t: t, size: size)
        }
    }

    /// Eyes shut for about 0.13 s every 2.7 s, plus a quicker second blink now and then. `phase` moves
    /// the rhythm, so two mascots side by side do not blink together.
    private func isBlinking(_ p: Double) -> Bool {
        let first = max(0, p + 0.6).truncatingRemainder(dividingBy: 2.7)
        let second = max(0, p + 1.9).truncatingRemainder(dividingBy: 4.1)
        return first < 0.13 || second < 0.11
    }

    /// `wave`: the free arm waves hello with a wide, quick swing instead of the small cheer swing.
    private func livelyPose(t: Double, phase: Double = 0, bodyTilt: Double = 0,
                            scaleX: CGFloat = 1, scaleY: CGFloat = 1, energy: Double = 1,
                            wave: Double = 0, helloMid: Double = 6, helloSwing: Double = 22) -> PuppetPose {
        let p = t + phase
        let cheer = -sin(p * 9.0) * 12.0 * energy
        let hello = helloMid + sin(p * 11.0) * helloSwing
        return PuppetPose(
            bodyTilt: bodyTilt,
            scaleX: scaleX,
            scaleY: scaleY,
            headTilt: sin(p * 4.8) * 5.2 * energy,
            armLAngle: cheer * (1 - wave) + hello * wave,
            armRAngle: sin(p * 8.6) * 10.5 * energy,
            capeAngle: sin(p * 7.8) * 5.5 * energy,
            legLAngle: sin(p * 9.0) * 5.5 * energy,
            legRAngle: -sin(p * 9.0) * 5.5 * energy,
            tailAngle: sin(p * 6.2) * 9.0 * energy,
            braidLAngle: sin(p * 5.4 + 1.0) * 6.0 * energy,
            braidRAngle: sin(p * 5.4) * 6.0 * energy,
            blink: isBlinking(p),
            bob: CGFloat(sin(p * 9.4)) * 0.006 * CGFloat(energy)
        )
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

    // MARK: 1. Runner: dances in, jumps for joy twice, dances off

    private func runner(t: Double, size: CGSize) -> some View {
        let ground = size.height * 0.68
        let centre = size.width / 2
        let enter = size.width + 200
        let x: CGFloat
        var step = MascotStep.dance(t * 1.6)
        var lean: Double = -6
        if t < 1.1 {
            x = enter + (centre - enter) * CGFloat(t / 1.1)
            step.lift = CGFloat(abs(sin(t * 10))) * 34
        } else if t < 2.6 {
            x = centre
            step = .jump(((t - 1.1) / 0.75).truncatingRemainder(dividingBy: 1), height: 165)
            lean = 0
        } else {
            x = centre + (-220 - centre) * CGFloat((t - 2.6) / 1.1)
            step.lift = CGFloat(abs(sin(t * 10))) * 34
        }
        return ZStack {
            sparksUp(t: t - 1.2, from: CGPoint(x: centre, y: ground - 60), until: 2.6)
            MascotDancerView(mascot: party.mascots[0], size: 245, step: step, tilt: lean)
                .position(x: x, y: ground)
        }
    }

    // MARK: 2. Parade: both mascots dance across together

    private func parade(t: Double, size: CGSize) -> some View {
        let ground = size.height * 0.68
        return ZStack {
            sparksUp(t: t - 0.8, from: CGPoint(x: size.width / 2, y: ground - 60), until: 3.4)
            ForEach(party.mascots.indices, id: \.self) { i in
                let local = t - 0.15 - Double(i) * 0.72
                let span = size.width + 460
                let x = size.width + 230 - span * CGFloat(max(0, local) / 3.0)
                let hop = abs(sin(local * 9.0 + Double(i)))
                let y = ground - CGFloat(hop) * 50
                MascotDancerView(mascot: party.mascots[i], size: 230, step: .dance(local * 1.4, phase: Double(i) * 0.5), tilt: -4)
                    .position(x: x, y: y)
                    .opacity(local > 0 ? 1 : 0)
            }
        }
    }

    // MARK: 3. Jumper: pops up in the middle, jumps three times, turns away

    private func jumper(t: Double, size: CGSize) -> some View {
        let centre = CGPoint(x: size.width / 2, y: size.height * 0.60)
        var scale: CGFloat = 1
        let step: MascotStep
        if t < 0.5 {
            scale = CGFloat(sin(t / 0.5 * Double.pi * 0.75) / sin(Double.pi * 0.75))
            step = .jump(0)
        } else if t < 2.9 {
            step = .jump(((t - 0.5) / 0.8).truncatingRemainder(dividingBy: 1), height: 150)
        } else {
            let u = min(1, (t - 2.9) / 0.7)
            scale = CGFloat(1 - u * u)
            step = .turn(u, hop: 30)
        }
        return ZStack {
            sparksUp(t: t - 0.5, from: centre, until: 2.6)
            MascotDancerView(mascot: party.mascots[0], size: 260, step: step, scale: scale)
                .position(centre)
        }
    }

    // MARK: 4. Balloons: floats up swaying under pastel balloons

    private func balloons(t: Double, size: CGSize) -> some View {
        let speedScale = max(1, size.height / 768)
        let rise = CGFloat(max(0, t - 0.3)) * 225 * speedScale
        let sway = sin(t * 2.2)
        let x = size.width / 2 + CGFloat(sway) * 40
        let y = size.height + 125 - rise
        let tops: [CGPoint] = [
            CGPoint(x: -74, y: -230), CGPoint(x: 0, y: -265), CGPoint(x: 74, y: -230),
            CGPoint(x: -38, y: -305), CGPoint(x: 38, y: -310)
        ]
        let bunchColours: [Color] = [
            Cartoon.delete, Cartoon.selected, Cartoon.back, Cartoon.mirror, Cartoon.done
        ]
        let pose = livelyPose(t: t, bodyTilt: sway * 6.5, energy: 0.95)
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
                MascotPuppetView(mascot: party.mascots[0], size: 225, pose: pose)
                    .position(x: 160, y: 382)
            }
            .frame(width: 320, height: 490)
            .position(x: x, y: y - 150)
        }
    }

    // MARK: 5. Fireworks: bursts in the sky, mascot cheers below

    private func fireworks(t: Double, size: CGSize) -> some View {
        let bottom = size.height * 0.77
        let step = MascotStep.jump((t / 0.9).truncatingRemainder(dividingBy: 1), height: 70)
        return ZStack {
            ForEach(party.sparks.indices, id: \.self) { i in
                burst(party.sparks[i], t: t, size: size)
            }
            MascotDancerView(mascot: party.mascots[0], size: 240, step: step)
                .position(x: size.width / 2, y: bottom)
        }
    }

    // MARK: 6. Rainbow: leaps across painting a pastel rainbow arc

    private func rainbow(t: Double, size: CGSize) -> some View {
        let progress = min(1.0, max(0.0, (t - 0.15) / 2.5))
        let centre = CGPoint(x: size.width / 2, y: size.height * 0.74)
        let baseRadius = min(size.width * 0.40, size.height * 0.56)
        let stripeWidth = max(12, baseRadius * 0.085)

        let angle = Double.pi * (1.0 - progress)
        let mascotX = centre.x + CGFloat(cos(angle)) * baseRadius
        let mascotY = centre.y - CGFloat(sin(angle)) * baseRadius + 18
        let pose = livelyPose(t: t, bodyTilt: (0.5 - progress) * 14, energy: 1.15)

        return ZStack {
            ForEach(Celebration.rainbowColours.indices, id: \.self) { i in
                let r = baseRadius - CGFloat(i) * (stripeWidth - 1)
                let arc = Path { p in
                    p.addArc(
                        center: centre,
                        radius: r,
                        startAngle: .degrees(180),
                        endAngle: .degrees(360),
                        clockwise: false
                    )
                }
                arc.trim(from: 0, to: CGFloat(progress))
                    .stroke(Cartoon.ink, style: StrokeStyle(lineWidth: stripeWidth + 3.5, lineCap: .round))
                arc.trim(from: 0, to: CGFloat(progress))
                    .stroke(Celebration.rainbowColours[i], style: StrokeStyle(lineWidth: stripeWidth - 1, lineCap: .round))
            }
            sparksUp(t: t - 0.5, from: CGPoint(x: size.width / 2, y: size.height * 0.56), until: 3.6)
            MascotPuppetView(mascot: party.mascots[0], size: 220, pose: pose)
                .position(x: mascotX, y: mascotY)
        }
    }

    // MARK: 7. Peekaboo: peeks up from bottom, pops high waving, ducks down

    private func peekaboo(t: Double, size: CGSize) -> some View {
        let centreX = size.width / 2
        let hiddenY = size.height + 165
        let peekY = size.height - 65
        let fullY = size.height * 0.58

        let y: CGFloat
        let tilt: Double
        if t < 0.7 {
            let u = t / 0.7
            y = hiddenY + (peekY - hiddenY) * CGFloat(sin(u * .pi / 2))
            tilt = 12
        } else if t < 1.35 {
            y = peekY
            tilt = 12 + sin((t - 0.7) * 10) * 5
        } else if t < 1.75 {
            let u = (t - 1.35) / 0.4
            let pop = sin(u * .pi * 0.65) / sin(.pi * 0.65)
            y = peekY + (fullY - peekY) * CGFloat(pop)
            tilt = 12 * (1 - u)
        } else if t < 3.2 {
            let hop = abs(sin((t - 1.75) * 6.5))
            y = fullY - CGFloat(hop) * 44
            tilt = sin((t - 1.75) * 5) * 7
        } else {
            let u = min(1.0, (t - 3.2) / 0.75)
            y = fullY + (hiddenY - fullY) * CGFloat(u * u)
            tilt = -12 * u
        }

        let pose = livelyPose(t: t, bodyTilt: tilt, energy: 1.2)
        return ZStack {
            sparksUp(t: t - 1.35, from: CGPoint(x: centreX, y: fullY - 30), until: 3.2)
            MascotPuppetView(mascot: party.mascots[0], size: 270, pose: pose)
                .position(x: centreX, y: y)
        }
    }

    // MARK: 8. Spin: pops in, turns around twice in the air, dances, shrinks away

    private func spinScene(t: Double, size: CGSize) -> some View {
        let centre = CGPoint(x: size.width / 2, y: size.height * 0.58)
        var scale: CGFloat = 1
        let step: MascotStep
        if t < 0.5 {
            scale = CGFloat(sin(t / 0.5 * .pi * 0.72) / sin(.pi * 0.72))
            step = .turn(0)
        } else if t < 2.3 {
            step = .turn((t - 0.5) / 1.8, times: 2, hop: 85, backwards: party.mascots[0] == .cat)
        } else {
            step = .dance(t - 2.3)
            scale = CGFloat(1 - min(1, max(0, (t - 3.4) / 0.5)))
        }
        return ZStack {
            sparksUp(t: t - 0.5, from: centre, until: 3.1)
            MascotDancerView(mascot: party.mascots[0], size: 255, step: step, scale: scale)
                .position(centre)
        }
    }

    // MARK: 9. Wave: dances to the middle, waves hello with the free arm, dances out

    private func waveScene(t: Double, size: CGSize) -> some View {
        let ground = size.height * 0.64
        let centre = size.width / 2
        let x: CGFloat
        let step: MascotStep
        var lean: Double = 0
        if t < 0.9 {
            let u = t / 0.9
            x = -200 + (centre + 200) * CGFloat(sin(u * .pi / 2))
            step = .dance(t * 1.6)
            lean = 6 * (1 - u)
        } else if t < 3.6 {
            x = centre
            step = .wave(t - 0.9)
            lean = sin((t - 0.9) * 2.2) * 2
        } else {
            let u = min(1, (t - 3.6) / 0.8)
            x = centre + (size.width + 200 - centre) * CGFloat(u * u)
            step = .dance((t - 3.6) * 1.6)
            lean = 6 * min(1, u * 5)
        }
        return ZStack {
            sparksUp(t: t - 1.3, from: CGPoint(x: centre, y: ground - 90), until: 3.2)
            MascotDancerView(mascot: party.mascots[0], size: 260, step: step, tilt: lean)
                .position(x: x, y: ground)
        }
    }

    // MARK: 10. Dance: side-to-side steps, one turn around, more steps

    private func danceScene(t: Double, size: CGSize) -> some View {
        let ground = size.height * 0.64
        let centre = size.width / 2
        let enter = min(1.0, t / 0.6)
        let leave = max(0.0, (t - 4.0) / 0.6)
        let comeIn: CGFloat = (1 - CGFloat(enter)) * size.width * 0.6
        let goOut: CGFloat = CGFloat(leave * leave) * size.width * 0.7
        let step: MascotStep
        if t < 2 {
            step = .dance(t)
        } else if t < 3 {
            step = .turn(t - 2, hop: 55, backwards: party.mascots[0] == .cat)
        } else {
            step = .dance(t - 3)
        }
        return ZStack {
            sparksUp(t: t - 0.6, from: CGPoint(x: centre, y: ground - 120), until: 3.6)
            MascotDancerView(mascot: party.mascots[0], size: 270, step: step)
                .position(x: centre - comeIn + goOut, y: ground)
        }
    }

    // MARK: 11. Show: the two together: they dance as mirror pictures, turn, jump twice and wave

    private func showScene(t: Double, size: CGSize) -> some View {
        let ground = size.height * 0.62
        let height = min(300, size.width * 0.36)
        let pop = CGFloat(min(1, max(0, t / 0.35)))
        return ZStack {
            sparksUp(t: t - 0.4, from: CGPoint(x: size.width / 2, y: ground - 60), until: 2.6)
            sparksUp(t: t - 3.4, from: CGPoint(x: size.width / 2, y: ground - 60), until: 2.6)
            ForEach(party.mascots.indices, id: \.self) { i in
                MascotDancerView(mascot: party.mascots[i], size: height, step: showStep(t: t, second: i == 1), scale: pop)
                    .position(x: size.width / 2 + (i == 0 ? -0.56 : 0.56) * height, y: ground)
            }
        }
    }

    private func showStep(t: Double, second: Bool) -> MascotStep {
        if t < 2 { return .dance(t, phase: second ? 0.5 : 0) }
        if t < 3 { return .turn(t - 2, hop: 60, backwards: second) }
        if t < 4.9 { return .jump(((t - 3) / 0.95).truncatingRemainder(dividingBy: 1), height: 140) }
        return .wave(t - 4.9)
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


/// UI-test view (launch argument -test.mascots YES): both puppets in a still row of poses, so the layers,
/// the pivots and the blink can be checked on one screenshot.
struct MascotPreview: View {
    private let poses: [(String, PuppetPose)] = [
        ("rest", PuppetPose()),
        ("blink", PuppetPose(blink: true)),
        ("head left", PuppetPose(headTilt: -9, capeAngle: -8)),
        ("head right", PuppetPose(headTilt: 9, capeAngle: 8)),
        ("cape and tilt", PuppetPose(bodyTilt: 8, headTilt: 10, capeAngle: 14, blink: true)),
        ("legs, tail, braids", PuppetPose(legLAngle: 6, legRAngle: -6, tailAngle: -10, braidLAngle: 8, braidRAngle: -8))
    ]

    private let steps: [MascotStep] = [
        .dance(0), .dance(0.25), .dance(0.75), .jump(0.4), .turn(0.3), .turn(0.5)
    ]

    var body: some View {
        VStack(spacing: 6) {
            ForEach(Mascot.allCases, id: \.self) { mascot in
                HStack(spacing: 0) {
                    ForEach(poses.indices, id: \.self) { i in
                        MascotPuppetView(mascot: mascot, size: 170, pose: poses[i].1)
                    }
                }
            }
            // The drawn moves. Redrawn a few times, because the sheets come in a moment later.
            TimelineView(.periodic(from: .now, by: 0.25)) { _ in
                VStack(spacing: 6) {
                    ForEach(Mascot.allCases, id: \.self) { mascot in
                        HStack(spacing: 0) {
                            ForEach(steps.indices, id: \.self) { i in
                                MascotDancerView(mascot: mascot, size: 160, step: steps[i])
                            }
                        }
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(red: 1, green: 0.957, blue: 0.863))
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("mascot-preview")
    }
}

/// UI-test view (launch argument -test.party show): one party after the other of the named kind.
struct PartyPreview: View {
    @State private var party: Celebration

    init(kind: String) {
        let found = CelebrationKind.allCases.first { "\($0)" == kind }
        _party = State(initialValue: Celebration(kind: found ?? .show))
    }

    var body: some View {
        ZStack {
            Color(red: 1, green: 0.957, blue: 0.863).ignoresSafeArea()
            CelebrationOverlay(party: party) { party = Celebration(kind: party.kind) }.id(party.id)
        }
    }
}
