import SwiftUI

/// When the main menu opens, one of the mascots dances in along the bottom, turns around, jumps, waves and dances out.
/// It only shows: every tap goes through to the cards under it. After the welcome screen, and when she comes back from a
/// game, but not again within a minute; the two mascots take turns.
struct MenuGreeting: Identifiable, Equatable {
    let id = UUID()
    let mascot: Mascot
    let start = Date()

    static let length = 6.2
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

    private static let moves: [MascotMove] = [.dance, .jump, .turn]
    /// Starts when the pictures are decoded, so the first steps do not get lost while the menu is still loading.
    @State private var began: Date?

    var body: some View {
        GeometryReader { geo in
            TimelineView(.animation) { timeline in
                if let began {
                    scene(t: max(0, timeline.date.timeIntervalSince(began)), size: geo.size)
                }
            }
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .onAppear { MascotSheets.preload([greeting.mascot], Self.moves) }
        .onDisappear { MascotSheets.release([greeting.mascot], Self.moves) }
        .task {
            do {
                for _ in 0..<100 where !MascotSheets.isReady(greeting.mascot, Self.moves) {
                    try await Task.sleep(nanoseconds: 50_000_000)
                }
                began = Date()
                try await Task.sleep(nanoseconds: UInt64(MenuGreeting.length * 1_000_000_000))
            } catch {
                return
            }
            onDone()
        }
    }

    private func scene(t: Double, size: CGSize) -> some View {
        let height = min(230, size.height * 0.28)
        let centre = size.width / 2
        // The arms are out to the sides at each change of the move: no cut.
        let turn = 1.5, jump = turn + 0.95, wave = jump + 0.9, leave = wave + 2 * MascotStep.waveLength
        var x = centre
        let step: MascotStep
        if t < turn {
            x = -height + (centre + height) * CGFloat(sin(t / turn * .pi / 2))
            step = .dance(t, phase: 0.5, hop: 22)
        } else if t < jump {
            step = .turn((t - turn) / (jump - turn), hop: 30)
        } else if t < wave {
            step = .jump((t - jump) / (wave - jump), height: 70)
        } else if t < leave {
            step = .wave(t - wave)
        } else {
            let u = min(1, (t - leave) / (MenuGreeting.length - leave))
            x = centre + (size.width + height - centre) * CGFloat(u * u)
            step = .dance(t - leave, phase: 0.5, hop: 22)
        }
        return MascotDancerView(mascot: greeting.mascot, size: height, step: step)
            .position(x: x, y: size.height - height / 2 - 14)
    }
}
