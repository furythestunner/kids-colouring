import SwiftUI
import UIKit

/// The picture of a puzzle: a sheet in its real colours, or an own scene (`PuzzlePicks.sceneTheme`).
struct PuzzleSource: Hashable {
    let themeID: String
    let sheetID: String
}

/// "Kirakó", first screen: pick the picture. The 15 best per group (`PuzzlePicks`),
/// in three groups: easy, medium, hard (the level button top left; the choice is remembered). Beside it the dice (a
/// surprise from the open group) and the way to the grown-up puzzle (`JigsawPickerView`), behind the parents' sum.
struct PuzzlePickerView: View {
    @EnvironmentObject private var router: Router
    @AppStorage("puzzle.group") private var group = 0
    @State private var sources: [PuzzleSource] = []
    @State private var askSum = false
    @State private var levelsOpen = false

    private static let captions = ["Könnyű", "Közepes", "Nehéz"]
    /// A typical picture of each group.
    private static let samples = ["scene_bunny", "scene_castle", "scene_fair"]

    private let columns = Array(repeating: GridItem(.flexible(), spacing: 18), count: 5)
    private var level: PuzzlePicks.Level { PuzzlePicks.Level(rawValue: group) ?? .easy }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                LevelButton(id: "puzzle-group", level: level.rawValue, captions: Self.captions, open: $levelsOpen)
                    .padding(.trailing, 14)
                RoundIconButton(symbol: "dice.fill", fill: Cartoon.selected, label: "Meglepetés") { surprise() }
                    .accessibilityIdentifier("puzzle-surprise")
                grownUpButton.padding(.leading, 6)
                Spacer()
                // The Home button (RootView) sits here.
                Color.clear.frame(width: 76, height: 1)
                RoundIconButton(symbol: "chevron.backward", fill: Cartoon.back, label: "Vissza") { router.tapBack() }
                    .accessibilityIdentifier("back")
            }
            .padding(.horizontal, 28)
            .padding(.top, 20)
            .padding(.bottom, 14)
            .zIndex(1)

            ScrollView {
                LazyVGrid(columns: columns, spacing: 22) {
                    ForEach(Array(sources.enumerated()), id: \.element) { index, source in
                        PuzzleTile(source: source) { router.go(.puzzle(source)) }
                        .accessibilityLabel(source.sheetID)
                        .accessibilityIdentifier("puzzle-sheet-\(index)")
                    }
                }
                .padding(28)
            }
            .scrollClipDisabled()
        }
        .background(AppBackground())
        .levelPanel(id: "puzzle-group", level: level.rawValue, captions: Self.captions, open: $levelsOpen, pick: { group = $0 }) { i in
            LevelArt.photo(Image(Self.samples[i]))
        }
        .toolbar(.hidden, for: .navigationBar)
        .onAppear { if sources.isEmpty { sources = PuzzlePicks.sources(level) } }
        .onChange(of: group) { sources = PuzzlePicks.sources(level) }
        .fullScreenCover(isPresented: $askSum) {
            ParentGate(onClose: { askSum = false }, onUnlock: {
                askSum = false
                router.go(.jigsawList)
            })
        }
    }

    /// Many tiny pieces: the puzzle for grown-ups. The sum keeps the child out.
    private var grownUpButton: some View {
        Button { Sound.tap.play(); askSum = true } label: {
            VStack(spacing: 2) {
                ForEach(0..<6, id: \.self) { _ in
                    HStack(spacing: 2) {
                        ForEach(0..<8, id: \.self) { _ in Rectangle().fill(Cartoon.ink) }
                    }
                }
            }
            .frame(width: 38, height: 28)
            .frame(width: 60, height: 60)
        }
        .buttonStyle(CartoonButtonStyle(fill: .white, radius: 20))
        .accessibilityLabel("Felnőtt kirakó")
        .accessibilityIdentifier("puzzle-grown-up")
    }

    private func surprise() {
        if let source = PuzzleBoardView.randomSource(level, not: nil) { router.go(.puzzle(source)) }
    }
}

/// One picture in the picker. The first time a sheet needs a moment to get its colours; until then its lines show.
struct PuzzleTile: View {
    let source: PuzzleSource
    @EnvironmentObject private var library: ThemeLibrary
    let action: () -> Void
    @State private var picture: UIImage?

    private var item: (theme: Theme, sheet: SheetInfo)? {
        guard let theme = library.theme(id: source.themeID), let sheet = theme.sheet(id: source.sheetID) else { return nil }
        return (theme, sheet)
    }

    var body: some View {
        Button { Sound.tap.play(); action() } label: {
            Color(rgb: ColouredSheet.paper(for: source.sheetID))
                .overlay {
                    if let picture {
                        Image(uiImage: picture).resizable().scaledToFit()
                    } else if let item {
                        ThumbView(url: item.theme.url(for: item.sheet.thumb))
                    }
                }
                .aspectRatio(1, contentMode: .fit)
                .tilePicture()
        }
        .buttonStyle(.tile)
        .accessibilityValue(picture == nil ? "lines" : "coloured")
        .task(id: source) {
            picture = nil
            let small: UIImage?
            if source.themeID == PuzzlePicks.sceneTheme {
                small = await PuzzlePicks.sceneTile(source.sheetID)
            } else if let item {
                small = await ColouredSheet.small(theme: item.theme, sheet: item.sheet)
            } else {
                small = nil
            }
            guard !Task.isCancelled else { return }
            picture = small
        }
    }
}

/// The puzzle: a pale copy of the picture with the cut lines, and the pieces beside it. The child drags a piece to
/// its place; near enough, it snaps in. Dropped on a wrong place of the board it sounds different and lies there for a moment
/// with an orange line around it, then it glides back (Balázs, 2026-12-29); beside the board it glides back at once. All in: a party, then again or
/// the next picture. Five levels (9, 12, 16, 20, 24 pieces) behind the level button; the choice is remembered. The button
/// with the small picture hides the pale copy, and shows it again at any time (Balázs, 2026-12-29); remembered too.
struct PuzzleBoardView: View {
    let source: PuzzleSource
    @EnvironmentObject private var router: Router
    @EnvironmentObject private var library: ThemeLibrary
    /// Not "puzzle.level": that one held the old levels, from 4 pieces.
    @AppStorage("puzzle.size") private var level = 0
    @AppStorage("puzzle.helper") private var helper = true
    @State private var levelsOpen = false
    private static let captions = PuzzleArt.levels.map { "\($0.short * $0.long) darab" }

    /// What is on the board. A new value cuts a new puzzle.
    private struct Job: Hashable {
        var source: PuzzleSource
        var level: Int
        var round = 0
    }
    private struct Held: Equatable {
        let piece: Int
        let move: CGSize
    }

    @State private var current: PuzzleSource?
    @State private var round = 0
    @State private var picture: UIImage?
    @State private var pictureOf: PuzzleSource?
    @State private var art: PuzzleArt?
    /// The tray place of each piece.
    @State private var slots: [Int] = []
    @State private var placed: Set<Int> = []
    @State private var finished = false
    @State private var party: Celebration?
    @State private var held = -1
    @State private var finishing: Task<Void, Never>?
    /// A piece put down on a wrong place of the board: it stays there for a moment with an orange line around it.
    private struct Wrong {
        let piece: Int
        let at: CGPoint
    }
    @State private var wrong: Wrong?
    @State private var goingBack: Task<Void, Never>?
    @State private var hintTick = 0
    @State private var hint = -1
    /// Resets by itself when the finger lifts or the system stops the touch, so a piece never hangs in the air.
    @GestureState(resetTransaction: Transaction(animation: .spring(response: 0.35, dampingFraction: 0.75)))
    private var drag: Held? = nil

    private var job: Job { Job(source: current ?? source, level: level, round: round) }

    var body: some View {
        ZStack {
            AppBackground()
            VStack(spacing: 14) {
                HStack(spacing: 8) {
                    LevelButton(id: "puzzle-level", level: level, captions: Self.captions, open: $levelsOpen)
                    Spacer(minLength: 0)
                    if let art, !finished { helperButton(art) }
                    if finished && party == nil {
                        RoundIconButton(symbol: "arrow.counterclockwise", fill: Cartoon.mirror, label: "Újra") { round += 1 }
                            .accessibilityIdentifier("puzzle-again")
                        RoundIconButton(symbol: "arrow.right", fill: Cartoon.done, label: "Következő") { next() }
                            .accessibilityIdentifier("puzzle-next")
                    }
                    // The Home button (RootView) sits between these and Back.
                    Color.clear.frame(width: 76, height: 1)
                    RoundIconButton(symbol: "chevron.backward", fill: Cartoon.back, label: "Vissza") { router.tapBack() }
                        .accessibilityIdentifier("back")
                }
                .frame(height: 78)
                GeometryReader { geo in
                    if let art {
                        board(art, Layout(art: art, size: geo.size))
                            .onChange(of: geo.size) { wrong = nil } // turned: its place on the screen is another one
                    } else {
                        ProgressView().scaleEffect(1.6)
                            .frame(width: geo.size.width, height: geo.size.height)
                    }
                }
            }
            .padding(.horizontal, 28)
            .padding(.top, 17)
            .padding(.bottom, 24)

            if let party {
                CelebrationOverlay(party: party) { if self.party?.id == party.id { self.party = nil } }
                    .id(party.id)
            }
        }
        .levelPanel(id: "puzzle-level", level: level, captions: Self.captions, open: $levelsOpen, pick: { level = $0 }) { i in
            LevelArt.pieces(art.map { Image(uiImage: $0.full) } ?? Image("scene_princess"),
                            cols: PuzzleArt.levels[i].long, rows: PuzzleArt.levels[i].short, line: 4)
        }
        .toolbar(.hidden, for: .navigationBar)
        .animation(.spring(response: 0.35), value: finished)
        .task(id: job) { await prepare(job) }
        .onChange(of: drag) { _, now in
            // The system stopped the touch (no onEnded): free the pieces again.
            guard now == nil else { return }
            DispatchQueue.main.async { if drag == nil { held = -1 } }
        }
        .onDisappear {
            finishing?.cancel()
            goingBack?.cancel()
            Speech.stop()
        }
        .task(id: hintTick) {
            // Stuck for 12 s: one piece in the tray hops, without a word.
            do { try await Task.sleep(nanoseconds: 12_000_000_000) } catch { return }
            guard let art, !finished, drag == nil else { return }
            hint = art.pieces.indices.first { !placed.contains($0) } ?? -1
            do { try await Task.sleep(nanoseconds: 350_000_000) } catch { hint = -1; return }
            hint = -1
        }
    }

    // MARK: Layout

    /// Where the board and the tray go: side by side when the space is wide, else one above the other.
    private struct Layout {
        let board: CGRect
        let cell: CGSize
        /// The whole picture of a piece, with the room for its knobs.
        let piece: CGSize
        let slotCentres: [CGPoint]
        /// Pieces in the tray are smaller, so they all fit.
        let trayScale: CGFloat

        init(art: PuzzleArt, size: CGSize) {
            let wide = size.width > size.height
            let gap: CGFloat = 26
            let room = wide ? CGSize(width: size.width * 0.58, height: size.height)
                            : CGSize(width: size.width, height: size.height * 0.6)
            let w = max(1, min(room.width, room.height * art.aspect)), h = w / art.aspect
            board = wide ? CGRect(x: 0, y: (size.height - h) / 2, width: w, height: h)
                         : CGRect(x: (size.width - w) / 2, y: 0, width: w, height: h)
            let tray = wide ? CGRect(x: w + gap, y: 0, width: max(1, size.width - w - gap), height: size.height)
                            : CGRect(x: 0, y: h + gap, width: size.width, height: max(1, size.height - h - gap))
            cell = CGSize(width: w / CGFloat(art.cols), height: h / CGFloat(art.rows))
            let margin = art.margin * w
            piece = CGSize(width: cell.width + 2 * margin, height: cell.height + 2 * margin)
            // The number of tray columns that leaves the pieces biggest.
            let n = art.pieces.count
            var best: (scale: CGFloat, cols: Int, rows: Int) = (0, 1, n)
            for cols in 1...n {
                let rows = (n + cols - 1) / cols
                let scale = min(1, tray.width / CGFloat(cols) / piece.width, tray.height / CGFloat(rows) / piece.height)
                if scale > best.scale { best = (scale, cols, rows) }
            }
            trayScale = best.scale
            let slot = CGSize(width: tray.width / CGFloat(best.cols), height: tray.height / CGFloat(best.rows))
            slotCentres = (0..<n).map { i in
                CGPoint(x: tray.minX + slot.width * (CGFloat(i % best.cols) + 0.5),
                        y: tray.minY + slot.height * (CGFloat(i / best.cols) + 0.5))
            }
        }

        func home(_ i: Int, cols: Int) -> CGPoint {
            CGPoint(x: board.minX + cell.width * (CGFloat(i % cols) + 0.5),
                    y: board.minY + cell.height * (CGFloat(i / cols) + 0.5))
        }
    }

    // MARK: Views

    private func board(_ art: PuzzleArt, _ layout: Layout) -> some View {
        ZStack {
            Image(uiImage: finished ? art.full : (helper ? art.guide : art.blank))
                .resizable()
                .frame(width: layout.board.width, height: layout.board.height)
                .overlay(Rectangle().strokeBorder(Cartoon.ink, lineWidth: 3))
                .background(Rectangle().fill(Cartoon.ink).offset(x: 7, y: 7))
                .accessibilityElement()
                .accessibilityIdentifier("puzzle-board")
                .accessibilityValue("\(art.cols)x\(art.rows)")
                .position(x: layout.board.midX, y: layout.board.midY)
            // The finished picture has no cut lines: the pieces go.
            if !finished {
                ForEach(art.pieces.indices, id: \.self) { i in piece(i, art, layout) }
            }
        }
        .id(round)
    }

    private func piece(_ i: Int, _ art: PuzzleArt, _ layout: Layout) -> some View {
        let isPlaced = placed.contains(i)
        let isHeld = drag?.piece == i
        let home = layout.home(i, cols: art.cols)
        let slot = layout.slotCentres[slots.indices.contains(i) ? slots[i] : i]
        let isWrong = !isPlaced && wrong?.piece == i
        let base = isPlaced ? home : (isWrong ? wrong?.at ?? slot : slot)
        let move = isHeld ? drag?.move ?? .zero : .zero
        return Image(uiImage: art.pieces[i])
            .resizable()
            .frame(width: layout.piece.width, height: layout.piece.height)
            .background { if isWrong && !isHeld { wrongLine(art.pieces[i], layout.piece) } }
            .contentShape(Rectangle())
            .scaleEffect(isPlaced || isHeld || isWrong ? 1 : layout.trayScale * (hint == i ? 1.18 : 1))
            .animation(.spring(response: 0.3, dampingFraction: 0.6), value: isHeld)
            .animation(.spring(response: 0.3, dampingFraction: 0.4), value: hint == i)
            .gesture(
                DragGesture(minimumDistance: 0, coordinateSpace: .global)
                    .updating($drag) { value, state, _ in
                        // One piece at a time: a second finger on another piece waits.
                        if state == nil || state?.piece == i { state = Held(piece: i, move: value.translation) }
                    }
                    .onChanged { _ in
                        if held == -1 {
                            held = i
                            PackSound.pieceUp.play(else: .tap)
                        }
                    }
                    .onEnded { value in
                        guard held == i else { return }
                        held = -1
                        hintTick += 1
                        drop(i, at: CGPoint(x: base.x + value.translation.width, y: base.y + value.translation.height),
                             home: home, reach: min(layout.cell.width, layout.cell.height) * 0.5, board: layout.board)
                    }
            )
            .allowsHitTesting(!isPlaced)
            .accessibilityElement()
            .accessibilityIdentifier("puzzle-piece-\(i)")
            .accessibilityValue(isPlaced ? "done" : (isWrong ? "wrong" : "open"))
            .position(x: base.x + move.width, y: base.y + move.height)
            .animation(.spring(response: 0.35, dampingFraction: 0.75), value: isWrong) // also when another wrong piece takes its turn
            .zIndex(isHeld ? 3 : (isWrong ? 2 : (isPlaced ? 0 : 1)))
    }

    /// The shape of the piece in orange, a little to every side: a line around it.
    private func wrongLine(_ piece: UIImage, _ size: CGSize) -> some View {
        ZStack {
            ForEach(0..<12, id: \.self) { k in
                let angle = Double(k) * .pi / 6
                Image(uiImage: piece)
                    .renderingMode(.template)
                    .resizable()
                    .frame(width: size.width, height: size.height)
                    .offset(x: cos(angle) * 7, y: sin(angle) * 7)
            }
        }
        .foregroundStyle(Color(rgb: 0xFF8A1F))
        .allowsHitTesting(false)
    }

    /// The small picture: yellow while the pale copy helps on the board, crossed out while it is hidden.
    private func helperButton(_ art: PuzzleArt) -> some View {
        Button { Sound.tap.play(); helper.toggle() } label: {
            Image(uiImage: art.full)
                .resizable()
                .scaledToFit()
                .frame(width: 44, height: 40)
                .opacity(helper ? 1 : 0.4)
                .overlay {
                    if !helper {
                        Capsule().fill(Cartoon.ink).frame(width: 54, height: 5).rotationEffect(.degrees(-40))
                    }
                }
                .frame(width: 60, height: 60)
        }
        .buttonStyle(CartoonButtonStyle(fill: helper ? Cartoon.selected : .white, radius: 20))
        .accessibilityLabel("Segítő kép")
        .accessibilityValue(helper ? "on" : "off")
        .accessibilityIdentifier("puzzle-helper")
    }

    // MARK: Game

    static func randomSource(_ level: PuzzlePicks.Level, not last: PuzzleSource?) -> PuzzleSource? {
        PuzzlePicks.sources(level).filter { $0 != last }.randomElement()
    }

    private func next() {
        // The next picture is as hard as this one.
        let now = current ?? source
        let level = PuzzlePicks.level(of: now)
        if let source = Self.randomSource(level, not: now) { current = source } else { round += 1 }
    }

    private func prepare(_ job: Job) async {
        finishing?.cancel()
        goingBack?.cancel()
        wrong = nil
        art = nil
        placed = []
        finished = false
        party = nil
        held = -1
        if pictureOf != job.source || picture == nil {
            let loaded = await load(job.source)
            guard !Task.isCancelled else { return }
            guard let loaded else {
                router.back() // the picture is gone (a deleted drawing or theme)
                return
            }
            picture = loaded
            pictureOf = job.source
        }
        guard let picture else { return }
        let cut = await PuzzleArt.make(picture, level: job.level)
        guard !Task.isCancelled else { return }
        slots = Array(cut.pieces.indices).shuffled()
        art = cut
        hintTick += 1
    }

    private func load(_ source: PuzzleSource) async -> UIImage? {
        if source.themeID == PuzzlePicks.sceneTheme { return await PuzzlePicks.scene(source.sheetID) }
        guard let theme = library.theme(id: source.themeID), let sheet = theme.sheet(id: source.sheetID) else { return nil }
        return await ColouredSheet.picture(theme: theme, sheet: sheet, maxSide: 1400)
    }

    private func drop(_ i: Int, at p: CGPoint, home: CGPoint, reach: CGFloat, board: CGRect) {
        guard let art, !finished, !placed.contains(i) else { return }
        guard hypot(p.x - home.x, p.y - home.y) <= reach else {
            if board.contains(p) {
                wrong = Wrong(piece: i, at: p)
                PackSound.pieceWrong.play(else: .undo)
                sendBack(i)
            } else if wrong?.piece == i {
                wrong = nil // pulled off the board: straight back to the tray
            }
            return
        }
        if wrong?.piece == i { wrong = nil }
        withAnimation(.spring(response: 0.25, dampingFraction: 0.7)) { _ = placed.insert(i) }
        PackSound.pieceIn.play(else: .pop)
        guard placed.count == art.pieces.count else { return }
        finishing = Task {
            // The last piece slides in first, then the picture shows without its cut lines.
            do { try await Task.sleep(nanoseconds: 450_000_000) } catch { return }
            guard self.placed.count == art.pieces.count, !finished else { return }
            finished = true
            Sound.fanfare.play()
            party = Celebration.random()
            Speech.praise(interrupt: false)
        }
    }

    /// The wrong piece glides back to the tray, but never out of the child's finger.
    private func sendBack(_ i: Int) {
        goingBack?.cancel()
        // The screen test needs more time to see it.
        let stay: UInt64 = UserDefaults.standard.bool(forKey: "test.wrongStays") ? 5_000_000_000 : 1_300_000_000
        goingBack = Task {
            repeat {
                do { try await Task.sleep(nanoseconds: stay) } catch { return }
            } while held == i
            guard !Task.isCancelled, wrong?.piece == i else { return }
            wrong = nil
        }
    }
}
