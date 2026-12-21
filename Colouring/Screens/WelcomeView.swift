import SwiftUI

/// The welcome screen when the app opens (issue 150): a rainbow draws across the cream paper, a paint ring splashes
/// in with "Gyere, játsszunk!" in the middle, and both mascots (the rigged puppets of the celebration party) rise
/// from the bottom corners, wave hello and blink. Then the view zooms into the ring: a round hole grows from the
/// middle of the ring and the home screen opens out of it. A tap skips the greeting. No buttons, nothing to buy, no links.
struct WelcomeView: View {
    let onDone: () -> Void

    @State private var start = Date()
    /// Clock time (seconds since the start) at which the zoom begins. A tap sets it early.
    @State private var leaveAt: Double?

    private let greetEnd = 3.9
    private let zoomLength = 1.0

    private let rainbow: [Color] = [
        Color(rgb: 0xF7A8B8), Color(rgb: 0xFFC98A), Color(rgb: 0xFFE79A),
        Color(rgb: 0xB5E3B5), Color(rgb: 0xA9D8F2), Color(rgb: 0xC9B6F0)
    ]

    var body: some View {
        GeometryReader { geo in
            TimelineView(.animation) { timeline in
                scene(t: timeline.date.timeIntervalSince(start), size: geo.size)
            }
        }
        .ignoresSafeArea()
        .contentShape(Rectangle())
        .onTapGesture {
            let t = Date().timeIntervalSince(start)
            if t > 0.5, leaveAt == nil, t < greetEnd { leaveAt = t }
        }
        .task(id: leaveAt) {
            let leave = leaveAt ?? greetEnd
            let wait = leave + zoomLength - Date().timeIntervalSince(start)
            do {
                try await Task.sleep(nanoseconds: UInt64(max(0, wait) * 1_000_000_000))
            } catch {
                return
            }
            guard !Task.isCancelled else { return }
            onDone()
        }
        .accessibilityElement(children: .ignore)
        .accessibilityIdentifier("welcome")
    }

    // MARK: Scene

    private func scene(t: Double, size: CGSize) -> some View {
        let leave = leaveAt ?? greetEnd
        let u = min(1, max(0, (t - leave) / zoomLength))
        let cy = size.height * 0.54
        let reach = hypot(size.width / 2, max(cy, size.height - cy)) * 2.1
        let hole = CGFloat(u * u) * reach
        let zoom = 1 + CGFloat(u * u) * 1.5
        return content(t: t, size: size, cy: cy, u: u)
            .frame(width: size.width, height: size.height)
            .scaleEffect(zoom, anchor: UnitPoint(x: 0.5, y: cy / size.height))
            .mask {
                Rectangle()
                    .overlay {
                        Circle()
                            .frame(width: hole, height: hole)
                            .position(x: size.width / 2, y: cy)
                            .blendMode(.destinationOut)
                    }
                    .compositingGroup()
            }
    }

    private func content(t: Double, size: CGSize, cy: CGFloat, u: Double) -> some View {
        let w = size.width
        let h = size.height
        let ringD: CGFloat = min(w, h) * 0.46
        let band: CGFloat = ringD * 0.12
        let draw = ease((t - 0.1) / 1.2)
        let ringIn = easeOutBack((t - 0.45) / 0.8)
        let textIn = easeOutBack((t - 1.05) / 0.5)
        let textOut = 1 - min(1, u * 4)
        let mascot: CGFloat = min(w * 0.3, h * 0.38)
        let rainbowCentre = CGPoint(x: w / 2, y: cy + ringD * 0.12)
        let rainbowOuter: CGFloat = min(w * 0.46, rainbowCentre.y - 16)
        return ZStack {
            Cartoon.background

            rainbowArcs(centre: rainbowCentre, outer: rainbowOuter, progress: draw)

            sparkles(t: t, size: size)

            paintRing(t: t, ringD: ringD, band: band, ringIn: ringIn)
                .position(x: w / 2, y: cy)

            greetingText(t: t, ringD: ringD, opacity: min(1, max(0, textIn)) * textOut, grow: textIn)
                .position(x: w / 2, y: cy)

            mascotView(.cat, size: mascot, t: t, phase: 0, enter: 0.5)
                .position(x: w * 0.17, y: mascotY(size: size, mascot: mascot, t: t, enter: 0.5))
            mascotView(.princess, size: mascot, t: t, phase: 1.3, enter: 0.75)
                .position(x: w * 0.83, y: mascotY(size: size, mascot: mascot, t: t, enter: 0.75))
        }
    }

    // MARK: Parts

    private func mascotY(size: CGSize, mascot: CGFloat, t: Double, enter: Double) -> CGFloat {
        let base: CGFloat = size.height - mascot * 0.45 + 12
        return base + mascotRise(t, enter: enter, size: mascot)
    }

    /// Paint ring with ink outlines, a slow turn and little paint splashes around it.
    private func paintRing(t: Double, ringD: CGFloat, band: CGFloat, ringIn: Double) -> some View {
        let spin: Double = (1 - ringIn) * -50 + sin(t * 1.4) * 2
        let grow: CGFloat = CGFloat(ringIn) * CGFloat(1 + 0.018 * sin(t * 3.2))
        return ZStack {
            Circle()
                .strokeBorder(AngularGradient(colors: rainbow + [rainbow[0]], center: .center), lineWidth: band)
            Circle().strokeBorder(Cartoon.ink, lineWidth: 4)
            Circle().inset(by: band).strokeBorder(Cartoon.ink, lineWidth: 4)
            ForEach(0..<12, id: \.self) { i in
                splash(i, t: t, ringD: ringD, band: band)
            }
        }
        .frame(width: ringD, height: ringD)
        .rotationEffect(.degrees(spin))
        .scaleEffect(grow)
    }

    private func splash(_ i: Int, t: Double, ringD: CGFloat, band: CGFloat) -> some View {
        let pop = CGFloat(easeOutBack((t - 0.9 - Double(i) * 0.05) / 0.35))
        let a = Double(i) / 12 * 2 * Double.pi + 0.2
        let r: CGFloat = ringD / 2 + band * (i % 2 == 0 ? 0.95 : 1.35)
        let d: CGFloat = band * (i % 3 == 0 ? 0.62 : 0.42)
        return Circle()
            .fill(rainbow[i % rainbow.count])
            .overlay(Circle().strokeBorder(Cartoon.ink, lineWidth: 3))
            .frame(width: d, height: d)
            .scaleEffect(pop)
            .offset(x: CGFloat(cos(a)) * r, y: CGFloat(sin(a)) * r)
    }

    private func greetingText(t: Double, ringD: CGFloat, opacity: Double, grow: Double) -> some View {
        let pulse: CGFloat = 1 + 0.03 * CGFloat(sin(t * 4.0))
        return VStack(spacing: 0) {
            Text("Gyere,")
            Text("játsszunk!")
        }
        .font(Font.fredoka(ringD * 0.115, .bold))
        .foregroundStyle(Cartoon.ink)
        .multilineTextAlignment(.center)
        .scaleEffect(CGFloat(grow) * pulse)
        .opacity(opacity)
    }

    private func rainbowArcs(centre: CGPoint, outer: CGFloat, progress: Double) -> some View {
        let stripe = outer * 0.055
        return ZStack {
            ForEach(rainbow.indices, id: \.self) { i in
                let r = outer - stripe * (CGFloat(i) + 0.5)
                RainbowArc(radius: r)
                    .trim(from: 0, to: CGFloat(progress))
                    .stroke(rainbow[i], style: StrokeStyle(lineWidth: stripe + 0.5, lineCap: .round))
                    .frame(width: r * 2, height: r * 2)
                    .position(x: centre.x, y: centre.y)
            }
        }
    }

    private func sparkles(t: Double, size: CGSize) -> some View {
        let spots: [(CGFloat, CGFloat, String, Color, Double)] = [
            (0.09, 0.14, "sparkle", Cartoon.selected, 0.0), (0.93, 0.18, "sparkle", Cartoon.selected, 0.7),
            (0.22, 0.34, "snowflake", Color(rgb: 0x9CCBEF), 0.3), (0.80, 0.36, "snowflake", Color(rgb: 0x9CCBEF), 1.1),
            (0.06, 0.58, "snowflake", Color(rgb: 0xB9DDF6), 0.9), (0.95, 0.60, "sparkle", Cartoon.selected, 1.6),
            (0.36, 0.90, "sparkle", Cartoon.selected, 0.4), (0.64, 0.92, "snowflake", Color(rgb: 0xB9DDF6), 1.9)
        ]
        return ZStack {
            ForEach(spots.indices, id: \.self) { i in
                let s = spots[i]
                let tw = 0.5 + 0.5 * sin(t * 3 + s.4 * 4)
                Image(systemName: s.2)
                    .font(.system(size: 34 + 14 * CGFloat(tw), weight: .bold))
                    .foregroundStyle(s.3)
                    .opacity(0.45 + 0.55 * tw)
                    .rotationEffect(.degrees(s.2 == "snowflake" ? t * 20 + s.4 * 30 : 0))
                    .position(x: size.width * s.0, y: size.height * s.1)
            }
        }
        .opacity(ease((t - 0.8) / 0.6))
    }

    private func mascotView(_ mascot: Mascot, size: CGFloat, t: Double, phase: Double, enter: Double) -> some View {
        MascotPuppetView(mascot: mascot, size: size, pose: greetPose(t: t, phase: phase, enter: enter))
    }

    /// How far below its place the mascot is: it rises with a small overshoot.
    private func mascotRise(_ t: Double, enter: Double, size: CGFloat) -> CGFloat {
        (1 - CGFloat(easeOutBack((t - enter) / 0.8))) * size * 1.2
    }

    /// Rising: arms up and a lean. Greeting (from 1.6 s): the free arm waves hello. Blinks all the time.
    private func greetPose(t: Double, phase: Double, enter: Double) -> PuppetPose {
        let p = t + phase
        let waving = max(0, min(1, (t - enter - 1.1) / 0.3, (greetEnd - 0.2 - t) / 0.3))
        let hello = 8 + sin(p * 11.0) * 26
        let idle = -sin(p * 5.0) * 5
        let rising = max(0, 1 - (t - enter) / 0.8)
        return PuppetPose(
            bodyTilt: sin(p * 2.2) * 2.2 + rising * 6,
            headTilt: sin(p * 3.4) * 4.5,
            armLAngle: hello * waving + idle * (1 - waving) - rising * 20,
            armRAngle: sin(p * 4.4) * 6,
            capeAngle: sin(p * 5.5) * 6.5,
            blink: isBlinking(p),
            bob: CGFloat(sin(p * 6.0)) * 0.008
        )
    }

    private func isBlinking(_ p: Double) -> Bool {
        let first = max(0, p + 0.6).truncatingRemainder(dividingBy: 2.7)
        let second = max(0, p + 1.9).truncatingRemainder(dividingBy: 4.1)
        return first < 0.13 || second < 0.11
    }

    // MARK: Easing

    private func ease(_ x: Double) -> Double {
        let c = min(1, max(0, x))
        return c * c * (3 - 2 * c)
    }

    /// 0 before the start, overshoots a little, settles at 1.
    private func easeOutBack(_ x: Double) -> Double {
        let c = min(1, max(0, x))
        if c <= 0 { return 0 }
        let k = 1.5
        return 1 + (k + 1) * pow(c - 1, 3) + k * pow(c - 1, 2)
    }
}

/// The upper half of a circle around the middle of its frame, from the left end to the right end.
private struct RainbowArc: Shape {
    let radius: CGFloat

    func path(in rect: CGRect) -> Path {
        var p = Path()
        p.addArc(center: CGPoint(x: rect.midX, y: rect.midY), radius: radius, startAngle: .degrees(180), endAngle: .degrees(360), clockwise: false)
        return p
    }
}
