import SwiftUI
import UIKit

/// "Labirintus": the cat has to reach the winter princess. The child draws the way with a finger and the cat
/// follows, but never through a wall. A coloured trail shows the way; going back takes it up again. There: a party,
/// then a new maze. Four sizes (small grid buttons, remembered). No score, no timer, no way to lose.
struct MazeView: View {
    @EnvironmentObject private var router: Router
    @AppStorage("maze.level") private var level = 0

    /// Cells along the long and the short side per level.
    static let levels: [(long: Int, short: Int)] = [(4, 3), (5, 4), (7, 5), (9, 6)]

    @State private var maze: Maze?
    /// The cells the cat walked, from the start to where it stands.
    @State private var trail: [Maze.Cell] = []
    @State private var wide = true
    @State private var arrived = false
    @State private var party: Celebration?
    @State private var finishing: Task<Void, Never>?
    @State private var hintTick = 0
    /// The next cells of the right way, shown for a moment when the child is stuck.
    @State private var hint: [Maze.Cell] = []

    var body: some View {
        ZStack {
            AppBackground()
            VStack(spacing: 14) {
                HStack(spacing: 12) {
                    ForEach(Self.levels.indices, id: \.self) { i in
                        GridLevelButton(cols: i + 2, rows: i + 1, selected: level == i, label: "\(i + 1). nehézség") {
                            level = i
                            begin()
                        }
                        .accessibilityIdentifier("maze-level-\(i)")
                    }
                    Spacer(minLength: 0)
                    RoundIconButton(symbol: "chevron.backward", fill: Cartoon.back, label: "Vissza") { router.tapBack() }
                        .accessibilityIdentifier("back")
                }
                .frame(height: 78)
                GeometryReader { geo in
                    ZStack {
                        if let maze { board(maze, geo.size) }
                    }
                    .frame(width: geo.size.width, height: geo.size.height)
                    .onAppear {
                        wide = geo.size.width >= geo.size.height
                        if maze == nil { begin() }
                    }
                    .onChange(of: geo.size.width >= geo.size.height) { _, now in
                        // The iPad was turned: a maze that fits the new shape.
                        wide = now
                        begin()
                    }
                }
            }
            .padding(.horizontal, 28)
            .padding(.top, 17)
            .padding(.bottom, 24)

            if let party {
                CelebrationOverlay(party: party) {
                    guard self.party?.id == party.id else { return }
                    begin()
                }
                .id(party.id)
            }
        }
        .toolbar(.hidden, for: .navigationBar)
        .task(id: hintTick) {
            // Idle for 10 s: the next three steps light up, without a word.
            do { try await Task.sleep(nanoseconds: 10_000_000_000) } catch { return }
            guard let maze, let cat = trail.last, !arrived else { return }
            withAnimation(.easeInOut(duration: 0.4)) { hint = Array(maze.way(from: cat, to: maze.goal).prefix(3)) }
            do { try await Task.sleep(nanoseconds: 2_500_000_000) } catch { hint = []; return }
            withAnimation(.easeInOut(duration: 0.4)) { hint = [] }
        }
        .onDisappear {
            finishing?.cancel()
            Speech.stop()
        }
    }

    // MARK: Views

    private func board(_ maze: Maze, _ size: CGSize) -> some View {
        let cell = max(1, min((size.width - 12) / CGFloat(maze.cols), (size.height - 16) / CGFloat(maze.rows)))
        let width = cell * CGFloat(maze.cols), height = cell * CGFloat(maze.rows)
        func centre(_ c: Maze.Cell) -> CGPoint {
            CGPoint(x: (CGFloat(c.col) + 0.5) * cell, y: (CGFloat(c.row) + 0.5) * cell)
        }
        let cat = trail.last ?? maze.start
        return ZStack {
            RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Color.white)
            Path { p in
                guard let first = trail.first else { return }
                p.move(to: centre(first))
                for c in trail.dropFirst() { p.addLine(to: centre(c)) }
            }
            .stroke(Cartoon.selected, style: StrokeStyle(lineWidth: cell * 0.34, lineCap: .round, lineJoin: .round))
            ForEach(hint, id: \.self) { c in
                IconGlyph(symbol: "star.fill", size: cell * 0.46)
                    .position(centre(c))
                    .transition(.scale.combined(with: .opacity))
            }
            walls(maze, cell)
                .stroke(Cartoon.ink, style: StrokeStyle(lineWidth: max(6, cell * 0.07), lineCap: .round, lineJoin: .round))
            Image(Mascot.princess.rawValue)
                .resizable()
                .scaledToFit()
                .frame(width: cell * 0.86, height: cell * 0.86)
                .scaleEffect(arrived ? 0.62 : 1)
                .offset(x: arrived ? cell * 0.23 : 0)
                .position(centre(maze.goal))
                .accessibilityElement()
                .accessibilityIdentifier("maze-goal")
            Image(Mascot.cat.rawValue)
                .resizable()
                .scaledToFit()
                .frame(width: cell * 0.8, height: cell * 0.8)
                // At the goal the two stand side by side.
                .scaleEffect(arrived ? 0.62 : 1)
                .offset(x: arrived ? -cell * 0.23 : 0)
                .position(centre(cat))
                .animation(.easeOut(duration: 0.16), value: cat)
                .accessibilityElement()
                .accessibilityIdentifier("maze-cat")
                .accessibilityValue("\(cat.col),\(cat.row)")
        }
        .frame(width: width, height: height)
        .contentShape(Rectangle())
        .gesture(
            DragGesture(minimumDistance: 0)
                .onChanged { value in
                    lead(to: Maze.Cell(col: min(max(Int(value.location.x / cell), 0), maze.cols - 1),
                                       row: min(max(Int(value.location.y / cell), 0), maze.rows - 1)))
                }
                .onEnded { _ in hintTick += 1 }
        )
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("maze-board")
        .accessibilityValue("\(maze.cols)x\(maze.rows)")
        .overlay(alignment: .topLeading) { testWay(maze) }
        .position(x: size.width / 2, y: size.height / 2)
    }

    /// Invisible: the right way from the start, for the UI test only.
    @ViewBuilder
    private func testWay(_ maze: Maze) -> some View {
        if UserDefaults.standard.bool(forKey: "test.mazeWay") {
            Color.clear.frame(width: 1, height: 1)
                .accessibilityElement()
                .accessibilityIdentifier("maze-way")
                .accessibilityValue(maze.way(from: maze.start, to: maze.goal).map { "\($0.col),\($0.row)" }.joined(separator: " "))
        }
    }

    private func walls(_ maze: Maze, _ cell: CGFloat) -> Path {
        Path { p in
            p.addRoundedRect(in: CGRect(x: 0, y: 0, width: cell * CGFloat(maze.cols), height: cell * CGFloat(maze.rows)),
                             cornerSize: CGSize(width: 14, height: 14))
            for row in 0..<maze.rows {
                for col in 0..<maze.cols {
                    let c = Maze.Cell(col: col, row: row)
                    let x = CGFloat(col + 1) * cell, y = CGFloat(row + 1) * cell
                    if col < maze.cols - 1, !maze.isOpenRight(c) {
                        p.move(to: CGPoint(x: x, y: y - cell))
                        p.addLine(to: CGPoint(x: x, y: y))
                    }
                    if row < maze.rows - 1, !maze.isOpenDown(c) {
                        p.move(to: CGPoint(x: x - cell, y: y))
                        p.addLine(to: CGPoint(x: x, y: y))
                    }
                }
            }
        }
    }

    // MARK: Game

    private func begin() {
        finishing?.cancel()
        let size = Self.levels[min(max(level, 0), Self.levels.count - 1)]
        let new = Maze(cols: wide ? size.long : size.short, rows: wide ? size.short : size.long)
        maze = new
        trail = [new.start]
        arrived = false
        party = nil
        hint = []
        hintTick += 1
    }

    /// The finger is over `target`. The cat goes there only when the way is direct (no detour around a wall),
    /// so it never jumps through one; it waits until the finger is on a cell it can reach.
    private func lead(to target: Maze.Cell) {
        guard let maze, !arrived, let cat = trail.last, target != cat else { return }
        let way = maze.way(from: cat, to: target)
        guard !way.isEmpty, way.count == abs(target.col - cat.col) + abs(target.row - cat.row) else { return }
        for c in way {
            if let back = trail.firstIndex(of: c) {
                trail.removeSubrange((back + 1)...)
            } else {
                trail.append(c)
            }
            if c == maze.goal { break }
        }
        if !hint.isEmpty { hint = [] }
        hintTick += 1
        if trail.last == maze.goal {
            finish()
        } else {
            Sound.step(trail.count - 1)
        }
    }

    private func finish() {
        withAnimation(.spring(response: 0.35, dampingFraction: 0.6)) { arrived = true }
        PackSound.meow.play(else: .twinkle)
        finishing = Task {
            do { try await Task.sleep(nanoseconds: 700_000_000) } catch { return }
            Sound.fanfare.play()
            party = Celebration.random()
            Speech.praise(interrupt: false)
        }
    }
}
