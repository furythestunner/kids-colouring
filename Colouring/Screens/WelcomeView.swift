import SwiftUI

/// The welcome screen when the app opens (issue 150): Balázs's mockup picture (rainbow band, paint ring, snowflakes
/// and sparkles on cream paper, asset `welcome_bg`) with "Gyere, játsszunk!" in the middle of the ring. Both
/// mascots (the rigged puppets of the celebration party) rise from the bottom corners, wave hello and blink. Then the
/// view zooms into the middle of the ring: a round hole grows from there and the home screen opens out of it.
/// A tap skips the greeting. No buttons, nothing to buy, no links.
struct WelcomeView: View {
    let onDone: () -> Void

    @State private var start = Date()
    /// Clock time (seconds since the start) at which the zoom begins. A tap sets it early.
    @State private var leaveAt: Double?

    private let greetEnd = 3.9
    private let zoomLength = 1.1

    /// The empty middle of the ring in the picture, as a share of the picture's width and height.
    private let ringCentre = CGPoint(x: 0.4946, y: 0.5332)
    /// Radius of that empty middle as a share of the picture's width.
    private let ringRadius: CGFloat = 0.16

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
        let centre = CGPoint(x: size.width * ringCentre.x, y: size.height * ringCentre.y)
        let far = hypot(max(centre.x, size.width - centre.x), max(centre.y, size.height - centre.y))
        let hole: CGFloat = CGFloat(u * u) * far * 2.1
        let zoom: CGFloat = 1 + CGFloat(u * u) * 3.2
        return content(t: t, size: size, centre: centre, u: u)
            .frame(width: size.width, height: size.height)
            .scaleEffect(zoom, anchor: UnitPoint(x: ringCentre.x, y: ringCentre.y))
            .mask {
                Rectangle()
                    .overlay {
                        Circle()
                            .frame(width: hole, height: hole)
                            .position(centre)
                            .blendMode(.destinationOut)
                    }
                    .compositingGroup()
            }
    }

    private func content(t: Double, size: CGSize, centre: CGPoint, u: Double) -> some View {
        let w = size.width
        let h = size.height
        let textIn = easeOutBack((t - 0.9) / 0.5)
        let textOut = 1 - min(1, u * 4)
        let mascot: CGFloat = min(w * 0.46, h * 0.62)
        return ZStack {
            Cartoon.background
            backdrop(t: t, size: size)
            greetingText(t: t, width: w * ringRadius * 2, opacity: min(1, max(0, textIn)) * textOut, grow: textIn)
                .position(x: centre.x + w * 0.012, y: centre.y)
            mascotView(.cat, size: mascot, t: t, phase: 0, enter: 0.5)
                .position(x: w * 0.21, y: mascotY(size: size, mascot: mascot, t: t, enter: 0.5))
            mascotView(.princess, size: mascot, t: t, phase: 1.3, enter: 0.75)
                .position(x: w * 0.79, y: mascotY(size: size, mascot: mascot, t: t, enter: 0.75))
        }
    }

    // MARK: Parts

    /// The mockup picture, filling the screen (it is 4:3, like the iPad). It eases in from a little larger.
    private func backdrop(t: Double, size: CGSize) -> some View {
        let settle = ease(t / 1.2)
        return Image("welcome_bg")
            .resizable()
            .scaledToFill()
            .frame(width: size.width, height: size.height)
            .clipped()
            .scaleEffect(1.05 - 0.05 * CGFloat(settle), anchor: UnitPoint(x: ringCentre.x, y: ringCentre.y))
            .opacity(settle)
    }

    private func mascotY(size: CGSize, mascot: CGFloat, t: Double, enter: Double) -> CGFloat {
        let base: CGFloat = size.height - mascot * 0.5 + 14
        return base + mascotRise(t, enter: enter, size: mascot)
    }

    /// "Gyere, játsszunk!" in two lines, inside the empty middle of the ring (it never touches the paint).
    private func greetingText(t: Double, width: CGFloat, opacity: Double, grow: Double) -> some View {
        let pulse: CGFloat = 1 + 0.025 * CGFloat(sin(t * 4.0))
        return VStack(spacing: 0) {
            Text("Gyere,")
            Text("játsszunk!")
        }
        .font(Font.fredoka(width * 0.14, .bold))
        .foregroundStyle(Cartoon.ink)
        .multilineTextAlignment(.center)
        .scaleEffect(CGFloat(grow) * pulse)
        .opacity(opacity)
    }

    private func mascotView(_ mascot: Mascot, size: CGFloat, t: Double, phase: Double, enter: Double) -> some View {
        MascotPuppetView(mascot: mascot, size: size, pose: greetPose(mascot, t: t, phase: phase, enter: enter))
    }

    /// How far below its place the mascot is: it rises with a small overshoot.
    private func mascotRise(_ t: Double, enter: Double, size: CGFloat) -> CGFloat {
        (1 - CGFloat(easeOutBack((t - enter) / 0.8))) * size * 1.2
    }

    /// Greeting: the free arm waves hello inside the range where its layer has no seam (checked frame by frame at
    /// these angles: princess -4 to 12 degrees, cat -10 to 2). The cape stays still, so no part of it turns with the
    /// hand. The body sways a little, so the greeting still reads as a big wave.
    private func greetPose(_ mascot: Mascot, t: Double, phase: Double, enter: Double) -> PuppetPose {
        let p = t + phase
        let waving = max(0, min(1, (t - enter - 1.0) / 0.3, (greetEnd - 0.2 - t) / 0.3))
        let swing = sin(p * 9.0)
        let base: Double = mascot == .cat ? -4 : 4
        let amp: Double = mascot == .cat ? 6 : 8
        return PuppetPose(
            bodyTilt: sin(p * 2.2) * 2.0 + waving * swing * 1.5,
            headTilt: sin(p * 3.4) * 4.5,
            armLAngle: base + amp * swing * waving,
            armRAngle: sin(p * 4.4) * 3,
            capeAngle: 0,
            tailAngle: sin(p * 4.2) * 6,
            braidLAngle: sin(p * 3.6) * 4,
            braidRAngle: sin(p * 3.6 + 1.2) * 4,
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
