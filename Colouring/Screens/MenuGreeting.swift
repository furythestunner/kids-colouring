import SwiftUI

/// When the main menu opens, one of the mascots dances in along the bottom, turns around, jumps, waves and dances out.
/// It only shows: every tap goes through to the cards under it. After the welcome screen, and when she comes back from a
/// game, but not again within a minute; the two mascots take turns.
struct MenuGreeting: Identifiable, Equatable {
    let id = UUID()
    let mascot: Mascot
    let start = Date()

    static let length = 4.4
    private static let pause: TimeInterval = 60
    private static var last: MenuGreeting?

    /// Nil when the last one was less than a minute ago. The screen tests run without it (a moving picture holds them up).
    @MainActor
    static func next() -> MenuGreeting? {
        let set = UserDefaults.standard
        guard !set.bool(forKey: "test.noWelcome") || set.bool(forKey: "test.menuGreeting") else { return nil }
        if let last, Date().timeIntervalSince(last.start) < pause { return nil }
        let greeting = MenuGreeting(mascot: last.map { $0.mascot == .cat ? .princess : .cat } ?? Mascot.allCases.randomElement() ?? .cat)
        last = greeting
        return greeting
    }
}

struct MenuGreetingView: View {
    let greeting: MenuGreeting
    let onDone: () -> Void

    var body: some View {
        GeometryReader { geo in
            TimelineView(.animation) { timeline in
                scene(t: timeline.date.timeIntervalSince(greeting.start), size: geo.size)
            }
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .onAppear { MascotSheets.preload([greeting.mascot], [.dance, .jump, .turn]) }
        .onDisappear { MascotSheets.release([greeting.mascot], [.dance, .jump, .turn]) }
        .task {
            let left = MenuGreeting.length - Date().timeIntervalSince(greeting.start)
            do {
                try await Task.sleep(nanoseconds: UInt64(max(0, left) * 1_000_000_000))
            } catch {
                return
            }
            onDone()
        }
    }

    private func scene(t: Double, size: CGSize) -> some View {
        let height = min(230, size.height * 0.28)
        let centre = size.width / 2
        let x: CGFloat
        var step: MascotStep
        if t < 1.1 {
            let u = max(0, t / 1.1)
            x = -height + (centre + height) * CGFloat(sin(u * .pi / 2))
            step = .dance(t * 1.6)
            step.lift = CGFloat(abs(sin(t * 9))) * 22
        } else if t < 1.8 {
            x = centre
            step = .turn((t - 1.1) / 0.7, hop: 30)
        } else if t < 2.5 {
            x = centre
            step = .jump((t - 1.8) / 0.7, height: 70)
        } else if t < 3.5 {
            x = centre
            step = .wave(t - 2.5)
        } else {
            let u = min(1, (t - 3.5) / 0.85)
            x = centre + (size.width + height - centre) * CGFloat(u * u)
            step = .dance((t - 3.5) * 1.6)
            step.lift = CGFloat(abs(sin((t - 3.5) * 9))) * 22
        }
        return MascotDancerView(mascot: greeting.mascot, size: height, step: step)
            .position(x: x, y: size.height - height / 2 - 14)
    }
}
