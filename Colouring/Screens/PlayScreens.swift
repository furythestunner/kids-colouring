import SwiftUI
import UIKit

// MARK: Word card (after the green check)

/// The picture's word in big letters. The letters light up one by one, the voice reads the word,
/// then the first letter hops until the child taps it. A wrong letter wiggles and says its name.
struct WordCard: View {
    let word: Word
    let onDone: () -> Void

    @State private var lit = 0
    @State private var ready = false
    @State private var hop = false
    @State private var wiggles: [Int: Int] = [:]
    @State private var finished = false
    @State private var tasks: [Task<Void, Never>] = []

    private static let colours = Cartoon.letters

    var body: some View {
        ZStack {
            Cartoon.ink.opacity(0.42).ignoresSafeArea()
            VStack(spacing: 30) {
                HStack(spacing: 10) {
                    ForEach(Array(word.letters.enumerated()), id: \.offset) { i, part in
                        Button { tap(i, part) } label: {
                            Text(part)
                                .font(.fredoka(word.letters.count > 7 ? 64 : 92, .bold))
                                .lineLimit(1)
                                .minimumScaleFactor(0.45)
                                .foregroundStyle(i < lit ? Self.colours[i % Self.colours.count] : Color(white: 0.82))
                                .padding(.horizontal, 6)
                                .background(
                                    RoundedRectangle(cornerRadius: 18)
                                        .stroke(Cartoon.sound, lineWidth: i == 0 && ready && !finished ? 6 : 0)
                                )
                                .scaleEffect(i == 0 && ready && hop && !finished ? 1.18 : 1)
                                .modifier(WiggleEffect(amount: CGFloat(wiggles[i] ?? 0)))
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("word-letter-\(i)")
                    }
                }
                .padding(.horizontal, 28)
                .padding(.vertical, 26)
                .cartoonPanel(radius: 36)
                .padding(.horizontal, 16)

                HStack(spacing: 30) {
                    RoundIconButton(symbol: "speaker.wave.2.fill", size: 72, fill: Cartoon.sound, label: "Hallgasd újra") {
                        guard !finished else { return }
                        Speech.say(Words.spoken(word.text)) {
                            guard !finished else { return }
                            if !ready && lit >= word.letters.count {
                                ready = true
                                withAnimation(.easeInOut(duration: 0.5).repeatForever()) { hop = true }
                            }
                        }
                    }
                    .accessibilityIdentifier("word-say")
                    RoundIconButton(symbol: "xmark", size: 60, fill: .gray, label: "Bezár") { close() }
                        .accessibilityIdentifier("word-close")
                }
            }
            .transition(.scale(scale: 0.7).combined(with: .opacity))
        }
        .onAppear(perform: start)
        .onDisappear { cancelTasks() }
    }

    private func cancelTasks() {
        for t in tasks { t.cancel() }
        tasks.removeAll()
    }

    private func start() {
        cancelTasks()
        let count = word.letters.count
        for i in 0..<count {
            let t = Task {
                let delay = UInt64((0.3 + 0.38 * Double(i)) * 1_000_000_000)
                do { try await Task.sleep(nanoseconds: delay) } catch { return }
                guard !Task.isCancelled, !finished else { return }
                withAnimation(.spring(response: 0.3)) { lit = i + 1 }
                Sound.dot(i)
            }
            tasks.append(t)
        }
        let speakTask = Task {
            let delay = UInt64((0.5 + 0.38 * Double(count)) * 1_000_000_000)
            do { try await Task.sleep(nanoseconds: delay) } catch { return }
            guard !Task.isCancelled, !finished else { return }
            Speech.say(Words.spoken(word.text)) {
                guard !finished else { return }
                ready = true
                withAnimation(.easeInOut(duration: 0.5).repeatForever()) { hop = true }
            }
        }
        tasks.append(speakTask)
    }

    private func tap(_ i: Int, _ part: String) {
        guard lit >= word.letters.count, !finished else { return }
        let name = Alphabet.letter(part)?.name ?? part.lowercased()
        if i == 0 {
            finished = true
            cancelTasks()
            Sound.twinkle.play()
            var left = false
            let leave = {
                guard !left else { return }
                left = true
                onDone()
            }
            Speech.say("\(name), mint \(Words.spoken(word.text))") { leave() }
            // Safety: if the voice never reports back, the card still goes away.
            let safety = Task {
                do { try await Task.sleep(nanoseconds: 3_500_000_000) } catch { return }
                guard !Task.isCancelled else { return }
                leave()
            }
            tasks.append(safety)
        } else {
            withAnimation(.linear(duration: 0.4)) { wiggles[i, default: 0] += 1 }
            Speech.say(name) {
                guard !finished else { return }
                if !ready && lit >= word.letters.count {
                    ready = true
                    withAnimation(.easeInOut(duration: 0.5).repeatForever()) { hop = true }
                }
            }
        }
    }

    private func close() {
        guard !finished else { return }
        finished = true
        cancelTasks()
        Speech.stop()
        onDone()
    }
}

/// A short side-to-side wiggle; each +1 plays it once.
struct WiggleEffect: GeometryEffect {
    var amount: CGFloat
    var animatableData: CGFloat {
        get { amount }
        set { amount = newValue }
    }

    func effectValue(size: CGSize) -> ProjectionTransform {
        ProjectionTransform(CGAffineTransform(translationX: 9 * sin(amount * .pi * 4), y: 0))
    }
}

// MARK: Blank paper picker

/// Five paper colours for free drawing on an empty sheet.
struct PaperPicker: View {
    let onPick: (String) -> Void
    let onClose: () -> Void

    private static let labels: [String: String] = [
        "white": "Fehér", "black": "Fekete", "blue": "Kék", "pink": "Rózsaszín", "yellow": "Sárga"
    ]

    var body: some View {
        ZStack {
            Cartoon.ink.opacity(0.42).ignoresSafeArea().onTapGesture(perform: onClose)
            HStack(spacing: 14) {
                ForEach(BlankPaper.papers) { paper in
                    Button { Sound.tap.play(); onPick(paper.id) } label: {
                        Color.clear.frame(width: 108, height: 148)
                    }
                    .buttonStyle(CartoonButtonStyle(fill: Color(uiColor: UIColor(hex: paper.hex)), radius: 18, edge: 6))
                    .accessibilityLabel(Self.labels[paper.id] ?? paper.id)
                    .accessibilityIdentifier("paper-\(paper.id)")
                }
            }
            .padding(20)
            .cartoonPanel(radius: 28)
            .transition(.scale(scale: 0.7).combined(with: .opacity))
        }
    }
}
