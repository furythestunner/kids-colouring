import SwiftUI

/// The puzzle for grown-ups, first screen: how many pieces (48, 108, 192; remembered) and which picture. Started
/// puzzles come first and show how much is done. Reached from "Kirakó" through the parents' sum, so digits may show here.
struct JigsawPickerView: View {
    @EnvironmentObject private var router: Router
    @EnvironmentObject private var library: ThemeLibrary
    @AppStorage("jigsaw.level") private var level = 0
    @State private var items: [Item] = []

    private struct Item: Identifiable {
        let source: PuzzleSource
        /// nil: one of the puzzle's own pictures.
        let sheet: (theme: Theme, info: SheetInfo)?
        /// Done pieces in percent; nil: not started.
        let done: Int?
        var id: String { "\(source.themeID)/\(source.sheetID)" }
    }

    private let columns = Array(repeating: GridItem(.flexible(), spacing: 18), count: 4)

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 14) {
                Spacer()
                ForEach(Jigsaw.levels.indices, id: \.self, content: levelButton)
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
                    ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                        tile(item)
                            .overlay(alignment: .bottomTrailing) {
                                if let done = item.done { badge(done).padding(10).allowsHitTesting(false) }
                            }
                            .accessibilityLabel(item.source.sheetID)
                            .accessibilityIdentifier("jigsaw-sheet-\(index)")
                    }
                }
                .padding(28)
            }
            .scrollClipDisabled()
        }
        .background(AppBackground())
        .toolbar(.hidden, for: .navigationBar)
        .onAppear { refresh() }
        .onChange(of: level) { refresh() }
    }

    @ViewBuilder private func tile(_ item: Item) -> some View {
        if let sheet = item.sheet {
            PuzzleTile(theme: sheet.theme, sheet: sheet.info) { router.go(.jigsaw(item.source, level: level)) }
        } else {
            OwnPictureTile(name: item.source.sheetID) { router.go(.jigsaw(item.source, level: level)) }
        }
    }

    private func levelButton(_ i: Int) -> some View {
        Button { Sound.tap.play(); level = i } label: {
            Text("\(Jigsaw.count(i))")
                .font(.fredoka(30, .bold))
                .foregroundStyle(Cartoon.ink)
                .frame(width: 100, height: 72)
        }
        .buttonStyle(CartoonButtonStyle(fill: level == i ? Cartoon.selected : .white, radius: 24, selected: level == i))
        .accessibilityLabel("\(Jigsaw.count(i)) darab")
        .accessibilityIdentifier("jigsaw-level-\(i)")
    }

    private func badge(_ done: Int) -> some View {
        Text("\(done)%")
            .font(.fredoka(20, .bold))
            .foregroundStyle(Cartoon.ink)
            .padding(.horizontal, 12)
            .padding(.vertical, 5)
            .background(Capsule().fill(Cartoon.selected))
            .overlay(Capsule().strokeBorder(Cartoon.ink, lineWidth: 3))
    }

    private func refresh() {
        func item(_ source: PuzzleSource, _ sheet: (theme: Theme, info: SheetInfo)?) -> Item {
            let save = JigsawSave.load(source, level: level)
            return Item(source: source, sheet: sheet, done: save.map { $0.placed.count * 100 / Jigsaw.count(level) })
        }
        let own = Jigsaw.ownPictures.map { item(PuzzleSource(themeID: Jigsaw.ownTheme, sheetID: $0), nil) }
        let all = own + Jigsaw.sheets(library: library).map { theme, sheet in
            item(PuzzleSource(themeID: theme.id, sheetID: sheet.id), (theme: theme, info: sheet))
        }
        items = all.filter { $0.done != nil } + all.filter { $0.done == nil }
    }
}

/// One of the puzzle's own pictures in the list. The picture is cut to a square first: one that is wider than its tile
/// (scaledToFill) sticks out of the button, and in the test a tap then opened the puzzle one row lower.
private struct OwnPictureTile: View {
    let name: String
    let action: () -> Void
    @State private var picture: UIImage?

    var body: some View {
        Button { Sound.tap.play(); action() } label: {
            Color.white
                .overlay { if let picture { Image(uiImage: picture).resizable().scaledToFit() } }
                .aspectRatio(1, contentMode: .fit)
                .tilePicture()
        }
        .buttonStyle(.tile)
        .task {
            guard let whole = UIImage(named: "jigsaw_\(name)")?.cgImage else { return }
            let side = min(whole.width, whole.height)
            let square = CGRect(x: (whole.width - side) / 2, y: (whole.height - side) / 2, width: side, height: side)
            guard let middle = whole.cropping(to: square) else { return }
            picture = await UIImage(cgImage: middle).byPreparingThumbnail(ofSize: CGSize(width: 480, height: 480))
        }
    }
}

/// The puzzle for grown-ups: the empty board, and a tray that scrolls. The board zooms with two fingers. Buttons:
/// only the edge pieces in the tray, the tray over the whole screen, zoom out. The small picture in the corner opens large.
/// No voice, and nothing on the board shows where a piece goes (Balázs, 2026-12-23).
struct JigsawView: View {
    @EnvironmentObject private var router: Router
    @EnvironmentObject private var library: ThemeLibrary
    @StateObject private var game: JigsawGame
    @State private var edgesOnly = false
    @State private var trayOpen = false
    @State private var showPicture = false
    @State private var zoomed = false
    @State private var zoomOut = 0
    @State private var party: Celebration?

    init(source: PuzzleSource, level: Int) {
        _game = StateObject(wrappedValue: JigsawGame(source: source, level: level))
    }

    var body: some View {
        ZStack {
            AppBackground()
            VStack(spacing: 14) {
                header
                if let art = game.art {
                    JigsawBoard(game: game, art: art, edgesOnly: edgesOnly, trayOpen: trayOpen, zoomOut: zoomOut, zoomed: $zoomed)
                        .id(game.seed)
                } else {
                    ProgressView().scaleEffect(1.6).frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }
            .padding(.horizontal, 28)
            .padding(.top, 17)
            .padding(.bottom, 20)

            if showPicture, let art = game.art { largePicture(art.full) }

            if let party {
                CelebrationOverlay(party: party) { if self.party?.id == party.id { self.party = nil } }
                    .id(party.id)
            }
        }
        .toolbar(.hidden, for: .navigationBar)
        // A drag into a corner must not open the Dock or the Control Centre.
        .defersSystemGestures(on: .all)
        .animation(.easeOut(duration: 0.15), value: showPicture)
        .task { if await !game.start(library: library) { router.back() } }
        .onChange(of: game.finished) { _, finished in
            guard finished else { return }
            trayOpen = false
            Sound.fanfare.play()
            party = Celebration.random()
        }
    }

    private var header: some View {
        HStack(spacing: 12) {
            if game.finished {
                RoundIconButton(symbol: "arrow.counterclockwise", fill: Cartoon.mirror, label: "Újra") {
                    edgesOnly = false
                    Task { await game.restart(library: library) }
                }
                .accessibilityIdentifier("jigsaw-again")
            } else {
                if let art = game.art { smallPicture(art.small) }
                toggle("square.dashed", on: edgesOnly, label: "Csak a szélek", id: "jigsaw-edges") { edgesOnly.toggle() }
                toggle("square.grid.3x3.fill", on: trayOpen, label: "Minden darab", id: "jigsaw-tray-open") { trayOpen.toggle() }
                if zoomed && !trayOpen {
                    toggle("arrow.down.right.and.arrow.up.left", on: false, label: "Egész kép", id: "jigsaw-zoom-out") { zoomOut += 1 }
                }
            }
            Spacer(minLength: 0)
            if game.art != nil {
                Text("\(game.placed.count) / \(Jigsaw.count(game.level))")
                    .font(.fredoka(28, .bold))
                    .foregroundStyle(Cartoon.ink)
                    .monospacedDigit()
                    .accessibilityIdentifier("jigsaw-count")
            }
            Spacer(minLength: 0)
            // The Home button (RootView) sits between these and Back.
            Color.clear.frame(width: 76, height: 1)
            RoundIconButton(symbol: "chevron.backward", fill: Cartoon.back, label: "Vissza") { router.tapBack() }
                .accessibilityIdentifier("back")
        }
        .frame(height: 78)
    }

    private func smallPicture(_ picture: UIImage) -> some View {
        Button { Sound.tap.play(); showPicture = true } label: {
            Image(uiImage: picture)
                .resizable()
                .scaledToFit()
                .frame(maxWidth: 96, maxHeight: 72)
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(Cartoon.ink, lineWidth: 3))
        }
        .buttonStyle(PressableStyle())
        .accessibilityLabel("Kész kép")
        .accessibilityIdentifier("jigsaw-picture")
    }

    /// The finished picture, as large as the screen allows. A tap anywhere closes it.
    private func largePicture(_ picture: UIImage) -> some View {
        ZStack {
            Cartoon.ink.opacity(0.6).ignoresSafeArea()
            Image(uiImage: picture)
                .resizable()
                .scaledToFit()
                .overlay(Rectangle().strokeBorder(Cartoon.ink, lineWidth: 3))
                .padding(24)
        }
        .contentShape(Rectangle())
        .onTapGesture { showPicture = false }
        .accessibilityElement()
        .accessibilityAddTraits(.isButton)
        .accessibilityLabel("Bezár")
        .accessibilityIdentifier("jigsaw-picture-large")
        .transition(.opacity)
    }

    private func toggle(_ symbol: String, on: Bool, label: String, id: String, action: @escaping () -> Void) -> some View {
        Button { Sound.tap.play(); action() } label: {
            IconGlyph(symbol: symbol, size: 44).frame(width: 60, height: 60)
        }
        .buttonStyle(CartoonButtonStyle(fill: on ? Cartoon.selected : .white, radius: 20, selected: on))
        .accessibilityLabel(label)
        .accessibilityValue(on ? "be" : "ki")
        .accessibilityIdentifier(id)
    }
}
