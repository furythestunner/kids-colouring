import SwiftUI

/// How hard a game is (Balázs, 2026-12-29: the old level buttons were unclear even to grown-ups). Every game has the
/// same button, top left: a staircase whose coloured steps show the level, with a short caption under it. It opens a
/// panel with one card per level: a small picture of what changes, the staircase and the caption. A tap beside the
/// panel closes it and changes nothing. The captions are for grown-ups, an exception to "no text" he asked for.
struct LevelSteps: View {
    let level: Int
    let count: Int
    var height: CGFloat = 40

    /// Green is easy, red (purple with five levels) is hard.
    private static func tint(_ level: Int, of count: Int) -> Color {
        let easy: UInt32 = 0x74C98C, yellow: UInt32 = 0xFFC93C, orange: UInt32 = 0xFF9F4A, red: UInt32 = 0xF2746B
        let all: [UInt32] = count <= 3 ? [easy, yellow, red] : [easy, yellow, orange, red, 0xC65BA5]
        return Color(rgb: all[min(max(level, 0), all.count - 1)])
    }

    var body: some View {
        HStack(alignment: .bottom, spacing: height * 0.09) {
            ForEach(0..<count, id: \.self) { i in
                let on = i <= level
                let shape = RoundedRectangle(cornerRadius: height * 0.09, style: .continuous)
                shape.fill(on ? Self.tint(level, of: count) : Color(rgb: 0xEDE6DA))
                    .overlay(shape.strokeBorder(on ? Cartoon.ink : Color(rgb: 0xB9ABA8), lineWidth: max(2, height * 0.065)))
                    .frame(width: height * 0.32, height: height * (0.32 + 0.68 * CGFloat(i) / CGFloat(max(count - 1, 1))))
            }
        }
        .frame(height: height, alignment: .bottom)
        .accessibilityHidden(true)
    }
}

/// The one level button of a game. `id` is the start of the identifiers: "maze-level" gives "maze-level-open" here and
/// "maze-level-0" ... on the cards.
struct LevelButton: View {
    let id: String
    let level: Int
    let captions: [String]
    @Binding var open: Bool

    var body: some View {
        let now = min(max(level, 0), captions.count - 1)
        Button {
            Sound.tap.play()
            withAnimation(.easeOut(duration: 0.15)) { open = true }
        } label: {
            HStack(spacing: 8) {
                LevelSteps(level: now, count: captions.count)
                Image(systemName: "chevron.down")
                    .font(.system(size: 16, weight: .heavy))
                    .foregroundStyle(Cartoon.ink)
            }
            .padding(.horizontal, 14)
            .frame(height: 60)
        }
        .buttonStyle(CartoonButtonStyle(fill: .white, radius: 20))
        .captionBelow(captions[now])
        .accessibilityElement()
        .accessibilityAddTraits(.isButton)
        .accessibilityLabel("Nehézség")
        .accessibilityValue(captions[now])
        .accessibilityIdentifier("\(id)-open")
    }
}

extension View {
    /// A caption under a button that takes no room, so the button stays in line with its neighbours.
    func captionBelow(_ text: String) -> some View {
        overlay(alignment: .bottom) {
            Caption(text: text).fixedSize().offset(y: 27).allowsHitTesting(false)
        }
    }

    /// The panel of the level button, over the whole screen while `open`. `pick` is called only for another level.
    func levelPanel<Picture: View>(id: String, level: Int, captions: [String], open: Binding<Bool>,
                                   pick: @escaping (Int) -> Void,
                                   @ViewBuilder picture: @escaping (Int) -> Picture) -> some View {
        overlay {
            if open.wrappedValue {
                LevelPanel(id: id, level: min(max(level, 0), captions.count - 1), captions: captions, open: open,
                           pick: pick, picture: picture)
                    .transition(.opacity)
            }
        }
    }
}

private struct LevelPanel<Picture: View>: View {
    let id: String
    let level: Int
    let captions: [String]
    @Binding var open: Bool
    let pick: (Int) -> Void
    @ViewBuilder let picture: (Int) -> Picture
    @EnvironmentObject private var router: Router

    private static var gap: CGFloat { 16 }
    private static var edge: CGFloat { 24 }

    var body: some View {
        GeometryReader { geo in
            let n = CGFloat(captions.count)
            let room = geo.size.width - 2 * 28 - 2 * Self.edge - (n - 1) * Self.gap
            let width = max(80, min(captions.count <= 3 ? 240 : 200, room / n))
            ZStack(alignment: .topLeading) {
                Cartoon.ink.opacity(0.5)
                    .ignoresSafeArea()
                    .contentShape(Rectangle())
                    .onTapGesture { close() }
                    .accessibilityElement()
                    .accessibilityLabel("Bezár")
                    .accessibilityIdentifier("\(id)-close")
                HStack(spacing: Self.gap) {
                    ForEach(captions.indices, id: \.self) { card($0, width) }
                }
                .padding(Self.edge)
                .cartoonPanel(radius: 32)
                .padding(.leading, 28)
                .padding(.top, 112)
            }
        }
        // The Home button lies over every screen (RootView): it goes while the panel is open.
        .onAppear { router.levelsOpen = true }
        .onDisappear { router.levelsOpen = false }
    }

    private func card(_ i: Int, _ width: CGFloat) -> some View {
        let inside = width - 20
        let frame = RoundedRectangle(cornerRadius: 14, style: .continuous)
        return Button {
            Sound.tap.play()
            close()
            if i != level { pick(i) }
        } label: {
            VStack(spacing: 10) {
                picture(i)
                    .frame(width: LevelArt.size.width, height: LevelArt.size.height)
                    .scaleEffect(inside / LevelArt.size.width)
                    .frame(width: inside, height: inside * LevelArt.size.height / LevelArt.size.width)
                    .background(Cartoon.background)
                    .clipShape(frame)
                    .overlay(frame.strokeBorder(Cartoon.ink, lineWidth: 2.5))
                LevelSteps(level: i, count: captions.count, height: 46)
                Text(captions[i])
                    .font(.fredoka(20, .semibold))
                    .foregroundStyle(Cartoon.ink)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
            }
            .padding(10)
            .frame(width: width)
        }
        .buttonStyle(CartoonButtonStyle(fill: i == level ? Cartoon.selected : .white, radius: 24, edge: 6))
        .accessibilityElement()
        .accessibilityAddTraits(i == level ? [.isButton, .isSelected] : .isButton)
        .accessibilityLabel(captions[i])
        .accessibilityIdentifier("\(id)-\(i)")
    }

    private func close() {
        withAnimation(.easeOut(duration: 0.15)) { open = false }
    }
}

/// The small pictures on the level cards, drawn on 320 x 240 and made smaller by the panel.
enum LevelArt {
    static let size = CGSize(width: 320, height: 240)

    /// Memória: the cards on the table, two of them open.
    static func cards(cols: Int, rows: Int) -> some View {
        let side = min(296 / CGFloat(cols), 220 / CGFloat(rows))
        return VStack(spacing: 0) {
            ForEach(0..<rows, id: \.self) { r in
                HStack(spacing: 0) {
                    ForEach(0..<cols, id: \.self) { c in
                        let open = (r == 0 && c == 0) || (r == 1 && c == 1)
                        let shape = RoundedRectangle(cornerRadius: side * 0.12, style: .continuous)
                        shape.fill(open ? Color.white : Cartoon.sound)
                            .overlay(shape.strokeBorder(Cartoon.ink, lineWidth: 2.5))
                            .overlay {
                                if open {
                                    Image("obj_lion").resizable().scaledToFit().padding(side * 0.12)
                                } else {
                                    Image(systemName: "pawprint.fill")
                                        .font(.system(size: side * 0.38, weight: .bold)).foregroundStyle(.white)
                                }
                            }
                            .padding(side * 0.05)
                            .frame(width: side, height: side)
                    }
                }
            }
        }
    }

    /// Labirintus: a real maze of that size.
    static func maze(_ maze: Maze, world: MazeWorld) -> some View {
        let cell: CGFloat = 60
        let width = cell * CGFloat(maze.cols), height = cell * CGFloat(maze.rows)
        return ZStack {
            MazeScenery(maze: maze, world: world, cell: cell)
            mazeFigure(Mascot.cat, at: maze.start, cell: cell)
            mazeFigure(Mascot.princess, at: maze.goal, cell: cell)
        }
        .frame(width: width, height: height)
        .scaleEffect(min(300 / width, 220 / height))
        .frame(width: size.width, height: size.height)
    }

    private static func mazeFigure(_ who: Mascot, at place: Maze.Cell, cell: CGFloat) -> some View {
        Image(who.rawValue).resizable().scaledToFit().frame(width: cell * 0.8, height: cell * 0.8)
            .position(x: (CGFloat(place.col) + 0.5) * cell, y: (CGFloat(place.row) + 0.5) * cell)
    }

    static func photo(_ image: Image) -> some View {
        image.resizable().scaledToFill().frame(width: size.width, height: size.height).clipped()
    }

    /// Kirakó: the picture in plain squares, every second one paler, so the number of pieces is easy to see.
    static func pieces(_ image: Image, cols: Int, rows: Int, line: CGFloat) -> some View {
        photo(image).overlay {
            Canvas { context, size in
                let w = size.width / CGFloat(cols), h = size.height / CGFloat(rows)
                var pale = Path(), cuts = Path()
                for r in 0..<rows {
                    for c in 0..<cols where (r + c) % 2 == 1 {
                        pale.addRect(CGRect(x: CGFloat(c) * w, y: CGFloat(r) * h, width: w, height: h))
                    }
                }
                for c in 1..<cols {
                    cuts.move(to: CGPoint(x: CGFloat(c) * w, y: 0))
                    cuts.addLine(to: CGPoint(x: CGFloat(c) * w, y: size.height))
                }
                for r in 1..<rows {
                    cuts.move(to: CGPoint(x: 0, y: CGFloat(r) * h))
                    cuts.addLine(to: CGPoint(x: size.width, y: CGFloat(r) * h))
                }
                context.fill(pale, with: .color(.white.opacity(0.45)))
                context.stroke(cuts, with: .color(.white), lineWidth: line + 3)
                context.stroke(cuts, with: .color(Cartoon.ink), lineWidth: line)
            }
        }
    }

    /// Lufipukkasztó: longer lines behind faster balloons, and the animal or vehicle of the speed.
    static func balloons(level: Int, picture: String, signs: [String]) -> some View {
        let spots = [CGPoint(x: 60, y: 70), CGPoint(x: 135, y: 110), CGPoint(x: 210, y: 60), CGPoint(x: 280, y: 105)]
        let line = CGFloat([24, 50, 84][min(max(level, 0), 2)])
        return ZStack {
            Color(rgb: 0xDFF0FC)
            ForEach(spots.indices, id: \.self) { i in
                let spot = spots[i]
                Path { p in
                    for dx in [CGFloat(-14), 0, 14] {
                        p.move(to: CGPoint(x: spot.x + dx, y: spot.y + 44))
                        p.addLine(to: CGPoint(x: spot.x + dx, y: spot.y + 44 + line * (dx == 0 ? 1 : 0.65)))
                    }
                }
                .stroke(Color(rgb: 0x8DB9DC), style: StrokeStyle(lineWidth: 5, lineCap: .round))
                Ellipse()
                    .fill(Color(rgb: BalloonGameView.paints[i].light))
                    .overlay(Ellipse().strokeBorder(Cartoon.ink, lineWidth: 3))
                    .overlay(Text(signs[i % signs.count]).font(.fredoka(32, .bold)).foregroundStyle(Cartoon.ink))
                    .frame(width: 58, height: 70)
                    .position(spot)
            }
            badge(Image(picture)).position(x: 52, y: 192)
        }
    }

    /// Mi jön ezután?: the pattern twice as big as on the string, with the place that is asked.
    static func pattern(_ lanterns: [Lantern]) -> some View {
        VStack(spacing: 6) {
            ForEach(0..<2, id: \.self) { row in
                HStack(spacing: 2) {
                    ForEach(0..<3, id: \.self) { col in
                        let i = row * 3 + col
                        if i < 5 {
                            LanternView(lantern: lanterns[i % lanterns.count]).frame(width: 100, height: 100)
                        } else {
                            Circle()
                                .fill(Color.white.opacity(0.5))
                                .overlay(Circle().strokeBorder(Cartoon.ink, style: StrokeStyle(lineWidth: 4, dash: [9, 8])))
                                .padding(12)
                                .frame(width: 100, height: 100)
                        }
                    }
                }
            }
        }
        .frame(width: size.width, height: size.height)
        .background(Color(rgb: 0xD3E3F8))
    }

    /// Színkeverő: the doses that go into the bowl, and the colour they give.
    static func mix(_ doses: [ColourMixView.Paint]) -> some View {
        VStack(spacing: 6) {
            HStack(spacing: 6) {
                ForEach(doses.indices, id: \.self) { i in
                    if i > 0 { Text("+").font(.fredoka(40, .bold)).foregroundStyle(Cartoon.ink) }
                    paint(doses[i].colour, size: 72)
                }
            }
            Image(systemName: "arrow.down").font(.system(size: 30, weight: .heavy)).foregroundStyle(Cartoon.ink)
            paint(ColourMixView.Mix.of(doses)?.colour ?? 0xFFFFFF, size: 96)
        }
        .frame(width: size.width, height: size.height)
    }

    private static func paint(_ colour: UInt32, size: CGFloat) -> some View {
        Circle().fill(Color(rgb: colour))
            .overlay(Circle().strokeBorder(Cartoon.ink, lineWidth: 4))
            .frame(width: size, height: size)
    }

    /// Mennyi van?: the most things there can be, and how far she counts.
    static func things(_ most: Int) -> some View {
        let perRow = most > 5 ? 5 : most
        let side = min(290 / CGFloat(perRow), 92)
        return VStack(spacing: 14) {
            VStack(spacing: 4) {
                ForEach(0..<((most + perRow - 1) / perRow), id: \.self) { _ in
                    HStack(spacing: 0) {
                        ForEach(0..<perRow, id: \.self) { _ in
                            ObjectPicture(emoji: "🍎", size: side * 0.86).frame(width: side, height: side)
                        }
                    }
                }
            }
            Text(most > 5 ? "1 … \(most)" : (1...most).map(String.init).joined(separator: "  "))
                .font(.fredoka(42, .bold))
                .foregroundStyle(Cartoon.ink)
        }
        .frame(width: size.width, height: size.height)
    }

    /// Kaparós: how much of the rubbed part is still open after a while, and how fast it grows back.
    static func scratch(growth: Int) -> some View {
        let ends: [CGFloat] = [1, 0.62, 0.34]
        let reach = ends[min(max(growth, 0), 2)]
        return photo(Image("scene_lion")).overlay {
            ZStack {
                Color(rgb: 0xEAF4FC)
                Path { p in
                    for y in [CGFloat(60), 115, 170] {
                        p.move(to: CGPoint(x: 45, y: y))
                        p.addLine(to: CGPoint(x: 45 + 230 * reach, y: y))
                    }
                }
                .stroke(Color.black, style: StrokeStyle(lineWidth: 58, lineCap: .round))
                .blendMode(.destinationOut)
            }
            .compositingGroup()
        }
        .overlay {
            if growth > 0 {
                badge(Image(growth == 1 ? "obj_snail" : "obj_bunny")).position(x: 262, y: 188)
            }
        }
    }

    private static func badge(_ image: Image) -> some View {
        let shape = RoundedRectangle(cornerRadius: 18, style: .continuous)
        return image.resizable().scaledToFit().padding(8)
            .frame(width: 92, height: 82)
            .background(shape.fill(Color.white))
            .overlay(shape.strokeBorder(Cartoon.ink, lineWidth: 4))
    }
}
