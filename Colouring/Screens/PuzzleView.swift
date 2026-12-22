import SwiftUI
import UIKit

/// The picture of a puzzle: one of the child's own drawings, or a sheet in its real colours.
enum PuzzleSource: Hashable {
    case artwork(UUID)
    case sheet(themeID: String, sheetID: String)
}

/// "Kirakó", first screen: pick the picture. The dice (a surprise), the child's own newest drawings (with a small
/// brush), then sheets in random order, new ones at every visit.
struct PuzzlePickerView: View {
    @EnvironmentObject private var router: Router
    @EnvironmentObject private var library: ThemeLibrary
    @EnvironmentObject private var store: ArtworkStore
    @State private var sheets: [(theme: Theme, sheet: SheetInfo)] = []

    private let columns = [GridItem(.adaptive(minimum: 210), spacing: 24)]

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Spacer()
                RoundIconButton(symbol: "chevron.backward", fill: Cartoon.back, label: "Vissza") { router.back() }
                    .accessibilityIdentifier("back")
            }
            .padding(.horizontal, 28)
            .padding(.top, 20)
            .padding(.bottom, 14)
            .zIndex(1)

            ScrollView {
                LazyVGrid(columns: columns, spacing: 24) {
                    Button { Sound.tap.play(); surprise() } label: {
                        Image(systemName: "dice.fill")
                            .font(.system(size: 84, weight: .bold))
                            .foregroundStyle(Cartoon.ink)
                            .frame(maxWidth: .infinity)
                            .aspectRatio(4 / 3, contentMode: .fit)
                    }
                    .buttonStyle(CartoonButtonStyle(fill: Cartoon.selected, radius: 22, edge: 6))
                    .accessibilityLabel("Meglepetés")
                    .accessibilityIdentifier("puzzle-surprise")

                    ForEach(Array(store.artworks.prefix(8))) { art in
                        tile(store.thumbURL(art.id), version: art.updated, source: .artwork(art.id))
                            .overlay(alignment: .topTrailing) {
                                Image(systemName: "paintbrush.pointed.fill")
                                    .font(.system(size: 20, weight: .bold))
                                    .foregroundStyle(Cartoon.ink)
                                    .frame(width: 42, height: 42)
                                    .background(Circle().fill(Cartoon.done))
                                    .overlay(Circle().strokeBorder(Cartoon.ink, lineWidth: 3))
                                    .offset(x: 6, y: -6)
                                    .allowsHitTesting(false)
                            }
                    }
                    ForEach(Array(sheets.enumerated()), id: \.offset) { index, item in
                        tile(item.theme.url(for: item.sheet.thumb), version: nil,
                             source: .sheet(themeID: item.theme.id, sheetID: item.sheet.id))
                            .accessibilityIdentifier("puzzle-sheet-\(index)")
                    }
                }
                .padding(28)
            }
            .scrollClipDisabled()
        }
        .background(AppBackground())
        .toolbar(.hidden, for: .navigationBar)
        .onAppear { if sheets.isEmpty { sheets = ColouredSheet.randomSheets(23, library: library) } }
    }

    private func tile(_ url: URL, version: Date?, source: PuzzleSource) -> some View {
        Button { Sound.tap.play(); router.go(.puzzle(source)) } label: {
            ThumbView(url: url, version: version)
                .aspectRatio(4 / 3, contentMode: .fit)
                .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        }
        .buttonStyle(.tile)
    }

    private func surprise() {
        if let source = PuzzleBoardView.randomSource(library: library, not: nil) { router.go(.puzzle(source)) }
    }
}

/// The puzzle: a pale copy of the picture with the cut lines, and the pieces beside it. The child drags a piece to
/// its place; near enough, it snaps in. A piece dropped elsewhere glides back. All in: a party, then again or
/// the next picture. Four levels (4, 6, 9, 12 pieces) as small grid buttons; the choice is remembered.
struct PuzzleBoardView: View {
    let source: PuzzleSource
    @EnvironmentObject private var router: Router
    @EnvironmentObject private var library: ThemeLibrary
    @EnvironmentObject private var store: ArtworkStore
    @AppStorage("puzzle.level") private var level = 0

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
                HStack(spacing: 12) {
                    ForEach(PuzzleArt.levels.indices, id: \.self) { levelButton($0) }
                    Spacer(minLength: 0)
                    if finished && party == nil {
                        RoundIconButton(symbol: "arrow.counterclockwise", fill: Cartoon.mirror, label: "Újra") { round += 1 }
                            .accessibilityIdentifier("puzzle-again")
                        RoundIconButton(symbol: "arrow.right", fill: Cartoon.done, label: "Következő") { next() }
                            .accessibilityIdentifier("puzzle-next")
                    }
                    // The Home button (RootView) sits between these and Back.
                    Color.clear.frame(width: 76, height: 1)
                    RoundIconButton(symbol: "chevron.backward", fill: Cartoon.back, label: "Vissza") { router.back() }
                        .accessibilityIdentifier("back")
                }
                .frame(height: 78)
                GeometryReader { geo in
                    if let art {
                        board(art, Layout(art: art, size: geo.size))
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
            Image(uiImage: finished ? art.full : art.guide)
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
        let base = isPlaced ? home : slot
        let move = isHeld ? drag?.move ?? .zero : .zero
        return Image(uiImage: art.pieces[i])
            .resizable()
            .frame(width: layout.piece.width, height: layout.piece.height)
            .contentShape(Rectangle())
            .scaleEffect(isPlaced || isHeld ? 1 : layout.trayScale * (hint == i ? 1.18 : 1))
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
                            Sound.tap.play()
                        }
                    }
                    .onEnded { value in
                        guard held == i else { return }
                        held = -1
                        hintTick += 1
                        drop(i, at: CGPoint(x: slot.x + value.translation.width, y: slot.y + value.translation.height),
                             home: home, reach: min(layout.cell.width, layout.cell.height) * 0.5)
                    }
            )
            .allowsHitTesting(!isPlaced)
            .accessibilityElement()
            .accessibilityIdentifier("puzzle-piece-\(i)")
            .accessibilityValue(isPlaced ? "done" : "open")
            .position(x: base.x + move.width, y: base.y + move.height)
            .zIndex(isHeld ? 2 : (isPlaced ? 0 : 1))
    }

    /// A small grid with as many squares as the puzzle has pieces.
    private func levelButton(_ i: Int) -> some View {
        let grid = PuzzleArt.levels[i]
        return Button {
            Sound.tap.play()
            level = i
        } label: {
            VStack(spacing: 3) {
                ForEach(0..<grid.short, id: \.self) { _ in
                    HStack(spacing: 3) {
                        ForEach(0..<grid.long, id: \.self) { _ in
                            RoundedRectangle(cornerRadius: 2).fill(Cartoon.ink)
                        }
                    }
                }
            }
            .frame(width: 36, height: 32)
            .frame(width: 60, height: 60)
        }
        .buttonStyle(CartoonButtonStyle(fill: level == i ? Cartoon.selected : .white, radius: 20, selected: level == i))
        .accessibilityLabel("\(grid.short * grid.long) darab")
        .accessibilityIdentifier("puzzle-level-\(i)")
    }

    // MARK: Game

    static func randomSource(library: ThemeLibrary, not last: PuzzleSource?) -> PuzzleSource? {
        ColouredSheet.randomSheets(4, library: library)
            .map { PuzzleSource.sheet(themeID: $0.theme.id, sheetID: $0.sheet.id) }
            .first { $0 != last }
    }

    private func next() {
        if let source = Self.randomSource(library: library, not: current ?? source) { current = source } else { round += 1 }
    }

    private func prepare(_ job: Job) async {
        finishing?.cancel()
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
        switch source {
        case .sheet(let themeID, let sheetID):
            guard let theme = library.theme(id: themeID), let sheet = theme.sheet(id: sheetID) else { return nil }
            return await ColouredSheet.picture(theme: theme, sheet: sheet, maxSide: 1400)
        case .artwork(let id):
            guard let meta = store.meta(id) else { return nil }
            var lineURL: URL?
            if meta.themeID != BlankPaper.themeID {
                guard let theme = library.theme(id: meta.themeID), let sheet = theme.sheet(id: meta.sheetID) else { return nil }
                lineURL = theme.url(for: sheet.image)
            }
            let paintURL = store.paintURL(id)
            return await Task.detached(priority: .userInitiated) { () -> UIImage? in
                let line = lineURL.map { UIImage(contentsOfFile: $0.path)?.cgImage } ?? BlankPaper.lineArt
                guard let line else { return nil }
                return Composer.composite(paint: UIImage(contentsOfFile: paintURL.path)?.cgImage, lineArt: line,
                                          stickers: meta.stickers, maxSide: 1400, paper: meta.paper)
            }.value
        }
    }

    private func drop(_ i: Int, at p: CGPoint, home: CGPoint, reach: CGFloat) {
        guard let art, !finished, !placed.contains(i), hypot(p.x - home.x, p.y - home.y) <= reach else { return }
        withAnimation(.spring(response: 0.25, dampingFraction: 0.7)) { _ = placed.insert(i) }
        Sound.dot(placed.count - 1)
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
}
