import SwiftUI
import UIKit

/// "Betűvadászat": letters hide in a picture (balloons, flowers, mushrooms, clouds ...).
/// The voice asks for one letter ("Keresd meg az A betűt!"). The child taps it (it shows twice); it lights up and
/// the voice cheers. A wrong letter only wiggles and the voice says what it is. No score, no penalty, no timer.
/// When both are found the next letter comes by itself.
struct LetterHuntView: View {
    @EnvironmentObject private var router: Router

    /// Every single-sign letter of the alphabet, accents included (no digraphs: they would not fit a hiding place).
    static let pool: [String] = Alphabet.all.map(\.text).filter { $0.count == 1 }

    /// One hiding place: where it sits (0...1 of the scene), what it looks like, and its size and tilt.
    struct Spot: Hashable {
        let x: CGFloat, y: CGFloat
        let emoji: String
        let size: CGFloat
        let tilt: Double
    }

    static let spots: [Spot] = [
        Spot(x: 0.12, y: 0.22, emoji: "🎈", size: 1.00, tilt: -8),
        Spot(x: 0.34, y: 0.14, emoji: "☁️", size: 1.20, tilt: 0),
        Spot(x: 0.60, y: 0.24, emoji: "🎈", size: 1.00, tilt: 7),
        Spot(x: 0.86, y: 0.15, emoji: "☁️", size: 1.15, tilt: 0),
        Spot(x: 0.14, y: 0.62, emoji: "🌼", size: 1.05, tilt: -6),
        Spot(x: 0.36, y: 0.52, emoji: "🍄", size: 1.00, tilt: 5),
        Spot(x: 0.64, y: 0.60, emoji: "🌼", size: 1.05, tilt: 8),
        Spot(x: 0.88, y: 0.50, emoji: "🍎", size: 0.95, tilt: -5),
        Spot(x: 0.24, y: 0.84, emoji: "🐞", size: 0.95, tilt: 10),
        Spot(x: 0.50, y: 0.82, emoji: "🌷", size: 1.05, tilt: -4),
        Spot(x: 0.76, y: 0.84, emoji: "🍄", size: 1.00, tilt: 6),
    ]

    /// How many spots hold the asked letter.
    static let targets = 2
    /// How many spots hold a letter in one round (the rest stay empty).
    static let filled = 8

    struct Round {
        /// Letter in each spot index (nil: no letter there).
        var letters: [Int: String]
        let target: String
    }

    @State private var order: [String] = LetterHuntView.pool.shuffled()
    @State private var roundNo = 0
    @State private var round = LetterHuntView.makeRound(target: "A")
    @State private var found: Set<Int> = []
    @State private var wiggles: [Int: Int] = [:]
    @State private var hint: Int?
    @State private var hintTick = 0
    @State private var advancing = false

    static func makeRound(target: String) -> Round {
        var idx = Array(spots.indices).shuffled()
        idx = Array(idx.prefix(filled))
        var others = pool.filter { $0 != target }.shuffled()
        var letters: [Int: String] = [:]
        for (n, i) in idx.enumerated() {
            if n < targets {
                letters[i] = target
            } else {
                letters[i] = others.removeFirst()
            }
        }
        return Round(letters: letters, target: target)
    }

    private static let colours: [UInt32] = [0xE53935, 0x1E88E5, 0x43A047, 0x8E24AA, 0xEF6C00, 0x00897B]

    var body: some View {
        ZStack {
            scene
            VStack {
                HStack(alignment: .top, spacing: 20) {
                    promptCard
                    Spacer()
                    RoundIconButton(symbol: "chevron.backward", fill: Cartoon.back, label: "Vissza") { Speech.stop(); router.back() }
                        .accessibilityIdentifier("back")
                }
                .padding(.horizontal, 28)
                .padding(.top, 20)
                Spacer()
            }
        }
        .toolbar(.hidden, for: .navigationBar)
        .onAppear {
            begin(target: order[0])
        }
        .onDisappear {
            speakTask?.cancel()
            speakNextTask?.cancel()
            safetyTask?.cancel()
            Speech.stop()
        }
        .task(id: hintTick) {
            // Stuck for 10 s: one asked letter hops, without a word.
            do { try await Task.sleep(nanoseconds: 10_000_000_000) } catch { return }
            guard !Task.isCancelled, !advancing else { return }
            hint = round.letters.filter { $0.value == round.target && !found.contains($0.key) }.keys.sorted().first
            hintPulse = false
            withAnimation(.easeInOut(duration: 0.4).repeatCount(6, autoreverses: true)) { hintPulse = true }
            do { try await Task.sleep(nanoseconds: 2_400_000_000) } catch { return }
            guard !Task.isCancelled else { return }
            hintPulse = false
        }
    }

    @State private var hintPulse = false
    @State private var speakTask: Task<Void, Never>?
    @State private var speakNextTask: Task<Void, Never>?
    @State private var safetyTask: Task<Void, Never>?

    /// The big asked letter and a speaker button; the child may hear the question again.
    private var promptCard: some View {
        HStack(spacing: 18) {
            Button {
                guard !advancing else { return }
                Sound.tap.play()
                ask()
            } label: {
                IconGlyph(symbol: "speaker.wave.2.fill", size: 52)
                    .frame(width: 72, height: 72)
            }
            .buttonStyle(CartoonButtonStyle(fill: Cartoon.sound, radius: 24))
            .accessibilityLabel("Hallgasd újra")
            .accessibilityIdentifier("hunt-say")
            Text(round.target)
                .font(.fredoka(84, .bold))
                .foregroundStyle(Color(uiColor: UIColor(hex: Self.colours[roundNo % Self.colours.count])))
                .frame(minWidth: 120)
                .padding(.horizontal, 16)
                .padding(.vertical, 8)
                .cartoonPanel(radius: 28)
                .accessibilityIdentifier("hunt-target")
                .accessibilityLabel(round.target)
            HStack(spacing: 8) {
                ForEach(0..<Self.targets, id: \.self) { i in
                    Image(systemName: i < found.count ? "star.fill" : "star")
                        .font(.system(size: 34, weight: .bold))
                        .foregroundStyle(i < found.count ? Cartoon.selected : Cartoon.muted)
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
            .cartoonPanel(radius: 24)
        }
    }

    private var scene: some View {
        GeometryReader { geo in
            ZStack {
                LinearGradient(colors: [Color(red: 0.62, green: 0.84, blue: 1.0), Color(red: 0.88, green: 0.96, blue: 1.0)],
                               startPoint: .top, endPoint: .bottom)
                    .ignoresSafeArea()
                // Hills.
                Ellipse().fill(Color(red: 0.55, green: 0.80, blue: 0.45))
                    .frame(width: geo.size.width * 1.4, height: geo.size.height * 0.75)
                    .position(x: geo.size.width * 0.3, y: geo.size.height * 1.02)
                Ellipse().fill(Color(red: 0.42, green: 0.72, blue: 0.40))
                    .frame(width: geo.size.width * 1.3, height: geo.size.height * 0.62)
                    .position(x: geo.size.width * 0.85, y: geo.size.height * 1.08)
                Text("☀️").font(.system(size: 90))
                    .position(x: geo.size.width * (geo.size.height > geo.size.width ? 0.72 : 0.50), y: geo.size.height * 0.08)
                    .opacity(0.9)
                let unit = min(geo.size.width, geo.size.height)
                ForEach(Self.spots.indices, id: \.self) { i in
                    spotView(i, unit: unit)
                        .position(x: geo.size.width * Self.spots[i].x, y: geo.size.height * (0.2 + 0.78 * Self.spots[i].y))
                }
            }
        }
        .ignoresSafeArea()
    }

    @ViewBuilder
    private func spotView(_ i: Int, unit: CGFloat) -> some View {
        let spot = Self.spots[i]
        let size = unit * 0.2 * spot.size
        let letter = round.letters[i]
        let isFound = found.contains(i)
        Button { tap(i) } label: {
            ZStack {
                if isFound {
                    Circle()
                        .fill(RadialGradient(colors: [Color(rgb: 0xFFE48A), Color(rgb: 0xFFE48A).opacity(0)], center: .center,
                                             startRadius: size * 0.35, endRadius: size * 0.8))
                        .frame(width: size * 1.6, height: size * 1.6)
                    Image(systemName: "sparkles")
                        .font(.system(size: size * 0.4, weight: .bold))
                        .foregroundStyle(.yellow)
                        .offset(x: size * 0.45, y: -size * 0.45)
                }
                Text(spot.emoji).font(.system(size: size))
                if let letter {
                    Text(letter)
                        .font(.fredoka(size * 0.48, .bold))
                        .foregroundStyle(isFound ? Color(red: 0.12, green: 0.62, blue: 0.25)
                                         : Color(uiColor: UIColor(hex: Self.colours[(i + roundNo) % Self.colours.count])))
                        .padding(.horizontal, size * 0.12)
                        .padding(.vertical, size * 0.02)
                        .background(Capsule().fill(Color.white.opacity(0.88)))
                        .offset(x: spot.emoji == "🎈" ? -size * 0.11 : 0,
                                y: spot.emoji == "🎈" ? -size * 0.23 : spot.emoji == "🍄" ? -size * 0.14 : 0)
                }
            }
            .frame(width: size * 1.5, height: size * 1.5)
            .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .rotationEffect(.degrees(isFound ? 0 : spot.tilt))
        .scaleEffect(isFound ? 1.3 : (hint == i && hintPulse ? 1.2 : 1))
        .zIndex(isFound ? 0 : 1)
        .modifier(WiggleEffect(amount: CGFloat(wiggles[i] ?? 0)))
        .animation(.spring(response: 0.35, dampingFraction: 0.55), value: isFound)
        // A found spot grows (1.3x, with a glow) and can cover a neighbour: let taps through to the spot below,
        // or the second asked letter cannot be tapped (seen as a flaky testLetterHunt on main, 2026-12-15).
        .allowsHitTesting(!isFound)
        .accessibilityElement()
        .accessibilityIdentifier("hunt-spot-\(i)")
        .accessibilityLabel(letter ?? "")
        .accessibilityValue(isFound ? "found" : (letter == round.target ? "target" : "other"))
    }

    // MARK: Game

    private func article(_ name: String) -> String {
        "aeiouáéíóöőúüű".contains(name.lowercased().first ?? "x") ? "az" : "a"
    }

    private func nameOf(_ letter: String) -> String { Alphabet.letter(letter)?.name ?? letter.lowercased() }

    private func ask() {
        let name = nameOf(round.target)
        Speech.say("Keresd meg \(article(name)) \(name) betűt!")
    }

    private func begin(target: String) {
        round = Self.makeRound(target: target)
        found = []
        wiggles = [:]
        hint = nil
        hintPulse = false
        advancing = false
        hintTick += 1
        speakTask?.cancel()
        speakTask = Task {
            do { try await Task.sleep(nanoseconds: 400_000_000) } catch { return }
            guard !Task.isCancelled else { return }
            ask()
        }
    }

    private func tap(_ i: Int) {
        guard !advancing, let letter = round.letters[i], !found.contains(i) else { return }
        hint = nil
        hintPulse = false
        hintTick += 1
        if letter == round.target {
            Sound.pop.play()
            found.insert(i)
            if found.count >= Self.targets {
                advancing = true
                Sound.fanfare.play()
                speakNextTask?.cancel()
                safetyTask?.cancel()
                // Safety: if the voice never reports back, the next letter still comes.
                safetyTask = Task {
                    do { try await Task.sleep(nanoseconds: 4_500_000_000) } catch { return }
                    guard !Task.isCancelled, advancing else { return }
                    next()
                }
                Speech.praise {
                    safetyTask?.cancel()
                    speakNextTask?.cancel()
                    speakNextTask = Task {
                        do { try await Task.sleep(nanoseconds: 600_000_000) } catch { return }
                        guard !Task.isCancelled, advancing else { return }
                        next()
                    }
                }
            } else {
                Sound.twinkle.play()
                Speech.say("Ez az! Van még egy.")
            }
        } else {
            withAnimation(.linear(duration: 0.4)) { wiggles[i, default: 0] += 1 }
            let name = nameOf(letter)
            let target = nameOf(round.target)
            Speech.say("Ez \(article(name)) \(name). Keresd \(article(target)) \(target) betűt!")
        }
    }

    private func next() {
        guard advancing else { return }
        speakNextTask?.cancel()
        safetyTask?.cancel()
        roundNo += 1
        if roundNo >= order.count { order.shuffle(); roundNo = 0 }
        withAnimation(.easeInOut(duration: 0.3)) { begin(target: order[roundNo]) }
    }
}
