import SwiftUI
import UniformTypeIdentifiers

/// The tabs of the home screen. The stories tab shows only when there is a book in it.
enum HomeTab: String, CaseIterable {
    case drawing, games, stories, gallery

    /// For the parent; the child goes by the picture.
    var title: String {
        switch self {
        case .drawing: return "Rajzolás"
        case .games: return "Játékok"
        case .stories: return "Mesék"
        case .gallery: return "Kész rajzok"
        }
    }

    var icon: String {
        switch self {
        case .drawing: return "menu_free"
        case .games: return "menu_puzzle"
        case .stories: return "menu_story"
        case .gallery: return "menu_gallery"
        }
    }

    /// The tab at the back, and (lighter) the open tab with its page.
    var colour: Color {
        switch self {
        case .drawing: return Color(rgb: 0xFFDD75)
        case .games: return Color(rgb: 0xA9D3F7)
        case .stories: return Color(rgb: 0xBCE3A6)
        case .gallery: return Color(rgb: 0xF9B9CB)
        }
    }

    var page: Color {
        switch self {
        case .drawing: return Color(rgb: 0xFFF0BF)
        case .games: return Color(rgb: 0xDDEEFC)
        case .stories: return Color(rgb: 0xE6F5DC)
        case .gallery: return Color(rgb: 0xFDE3EA)
        }
    }
}

/// The outline of a folder tab: round on top, open at the bottom, where it grows into the page.
private struct TabShape: Shape {
    var radius: CGFloat = 28

    func path(in rect: CGRect) -> Path {
        let r = rect.insetBy(dx: 1.5, dy: 0)
        var path = Path()
        path.move(to: CGPoint(x: r.minX, y: r.maxY))
        path.addArc(tangent1End: CGPoint(x: r.minX, y: r.minY + 1.5), tangent2End: CGPoint(x: r.midX, y: r.minY + 1.5), radius: radius)
        path.addArc(tangent1End: CGPoint(x: r.maxX, y: r.minY + 1.5), tangent2End: CGPoint(x: r.maxX, y: r.maxY), radius: radius)
        path.addLine(to: CGPoint(x: r.maxX, y: r.maxY))
        return path
    }
}

private struct TabButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.brightness(configuration.isPressed ? -0.06 : 0)
    }
}

/// Start screen: a folder with tabs (drawing, games, stories read aloud, finished drawings) and one card per game, four in a row, so nothing
/// needs scrolling on a lying iPad. A card opens the picture folders or the game itself. The drawing tab starts with
/// "Folytasd", the last picture she has not finished. Hold a card and drag it to move it inside its own tab.
struct HomeView: View {
    @EnvironmentObject private var library: ThemeLibrary
    @EnvironmentObject private var store: ArtworkStore
    @EnvironmentObject private var router: Router
    @EnvironmentObject private var sync: ThemeSync
    @Environment(\.scenePhase) private var scenePhase
    @State private var tab = HomeTab.drawing
    @State private var showParent = false
    @State private var pickPaper = false
    @State private var picks = GalleryPicks()
    @State private var books: [AudioBook] = []
    @AppStorage(MenuOrder.drawingKey) private var drawingOrder = ""
    @AppStorage(MenuOrder.tasksKey) private var gameOrder = ""
    @AppStorage(HiddenCards.key) private var hidden = ""
    @State private var drag = CardDrag()
    @AppStorage("music.on") private var musicOn = true // the parents' switch
    @State private var musicMuted = Sound.musicMuted

    var body: some View {
        GeometryReader { geo in
            let columns = geo.size.width >= 950 ? 4 : 3
            VStack(spacing: -3) { // the open tab covers the page's upper line
                header.zIndex(1)
                page(columns: columns)
            }
        }
        .background(AppBackground())
        .overlay {
            if pickPaper {
                PaperPicker(onPick: { id in
                    pickPaper = false
                    router.go(.colouring(.new(themeID: BlankPaper.themeID, sheetID: id, mode: .free)))
                }, onClose: { pickPaper = false })
            }
        }
        .animation(.spring(response: 0.3, dampingFraction: 0.8), value: pickPaper)
        .overlay { if picks.askDelete { GalleryDeleteCheck(picks: $picks) } }
        .animation(.spring(response: 0.3, dampingFraction: 0.8), value: picks.askDelete)
        .fullScreenCover(isPresented: $showParent) {
            ParentGate(onClose: { showParent = false })
                .environmentObject(library)
                .environmentObject(sync)
        }
        .toolbar(.hidden, for: .navigationBar)
        .onAppear {
            store.emptyBin(library: library)
            musicMuted = Sound.musicMuted // the Hang panel of a drawing may have changed it
        }
        .onChange(of: showParent) { _, _ in musicMuted = Sound.musicMuted } // the parents' switch too
        // At the start, and when the sync brought something: it reloads the library then.
        .onReceive(library.$themes) { _ in
            books = AudioBook.all()
            if books.isEmpty, tab == .stories { show(.drawing) }
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active, router.path.isEmpty { store.emptyBin(library: library) }
        }
    }

    // MARK: Tabs

    /// The tabs run from edge to edge of the page, so the outline has no step at the corners (Balázs, 2026-12-22).
    private var header: some View {
        HStack(alignment: .bottom, spacing: 10) {
            ForEach(HomeTab.allCases.filter { $0 != .stories || !books.isEmpty }, id: \.self, content: tabButton)
        }
        .padding(.horizontal, 14)
        .padding(.top, 16)
    }

    private func tabButton(_ item: HomeTab) -> some View {
        let open = tab == item
        return Button { PackSound.tab.play(else: .tap); show(item) } label: {
            HStack(spacing: 4) {
                Image(item.icon).resizable().scaledToFit().frame(height: open ? 74 : 56)
                Text(item.title)
                    .font(.fredoka(open ? 25 : 22, .bold))
                    .foregroundStyle(Cartoon.ink)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
            }
            .padding(.horizontal, 10)
            .frame(maxWidth: .infinity)
            .frame(height: open ? 99 : 76)
            .background(TabShape().fill(open ? item.page : item.colour))
            .overlay(TabShape().stroke(Cartoon.ink, lineWidth: 3))
            .contentShape(Rectangle())
        }
        .buttonStyle(TabButtonStyle())
        .padding(.bottom, open ? 0 : 3)
        .accessibilityLabel(item.title)
        .accessibilityAddTraits(open ? .isSelected : [])
        .accessibilityIdentifier("tab-\(item.rawValue)")
    }

    /// The height of the parents' strip at the bottom of the page. The lists end above it, and fade out behind it.
    static let stripHeight: CGFloat = 52

    /// The strip under the cards: the music switch on the left (Balázs, 2026-12-29), and on the right the parents' button, a
    /// plain gear, not a tab (Balázs, 2026-12-22). Cards that scroll behind them have faded out there. The area behind the
    /// gear opens with a sum anyway.
    private var bottomStrip: some View {
        HStack {
            if musicOn { musicButton } // the parents turned the music off: nothing to switch here
            Spacer()
            Button { Sound.tap.play(); showParent = true } label: {
                Image("fn_parent")
                    .resizable()
                    .frame(width: 38, height: 38)
                    .frame(width: 70, height: 48)
                    .contentShape(Rectangle())
            }
            .buttonStyle(TabButtonStyle())
            .accessibilityLabel("Szülőknek")
            .accessibilityIdentifier("parent")
        }
        .padding(.horizontal, 10)
        .padding(.bottom, 4)
    }

    /// Background music on or off: the same switch as in the Hang panel of the drawing screen. A line crosses the note when it is off.
    private var musicButton: some View {
        Button {
            musicMuted.toggle()
            Sound.setMusicMuted(musicMuted)
            Music.settingsChanged()
            Sound.tap.play()
        } label: {
            ZStack {
                IconGlyph(symbol: "music.note", size: 38).opacity(musicMuted ? 0.5 : 1)
                if musicMuted {
                    Capsule().fill(Cartoon.ink)
                        .frame(width: 5, height: 44)
                        .rotationEffect(.degrees(-45))
                }
            }
            .frame(width: 70, height: 48)
            .contentShape(Rectangle())
        }
        .buttonStyle(TabButtonStyle())
        .accessibilityLabel("Zene")
        .accessibilityValue(musicMuted ? "ki" : "be")
        .accessibilityIdentifier("home-music")
    }

    /// The page of the folder, in the colour of the open tab.
    private func page(columns: Int) -> some View {
        let shape = UnevenRoundedRectangle(bottomLeadingRadius: 30, bottomTrailingRadius: 30, style: .continuous)
        return ZStack(alignment: .bottom) {
            tabContent(columns: columns)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            bottomStrip
        }
        .clipShape(shape)
        .background(shape.fill(tab.page))
        .background(shape.fill(Cartoon.ink).offset(y: 7))
        .overlay(shape.strokeBorder(Cartoon.ink, lineWidth: 3).allowsHitTesting(false))
        .padding(.horizontal, 14)
        .padding(.bottom, 20)
    }

    @ViewBuilder private func tabContent(columns: Int) -> some View {
        switch tab {
        case .drawing: cardPage(MenuCard.drawing, saved: $drawingOrder, columns: columns, unfinished: unfinished)
        case .games: cardPage(MenuCard.games, saved: $gameOrder, columns: columns, unfinished: nil)
        case .stories: bookPage
        case .gallery:
            GalleryView(picks: $picks) { id in
                // Out of the bin: she goes on with it, and it is on the "Folytasd" card afterwards.
                store.takeFromBin(id)
                show(.drawing)
                router.go(.colouring(.existing(id)))
            }
        }
    }

    /// The books that read themselves aloud, one card each: the first picture, with a speaker in the corner.
    private var bookPage: some View {
        ScrollView {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 280), spacing: 24)], spacing: 28) {
                ForEach(books) { book in
                    FolderCard(title: book.title, tint: HomeTab.stories.colour, id: "audio-book-\(book.id)",
                               action: { router.go(.audioBook(book.id)) }) {
                        Color.clear
                            .overlay { Image(uiImage: book.picture(0) ?? UIImage()).resizable().scaledToFill() }
                            .clipped()
                            .overlay(alignment: .topTrailing) {
                                IconGlyph(symbol: "speaker.wave.2.fill", size: 36)
                                    .frame(width: 52, height: 52)
                                    .background(Circle().fill(.white))
                                    .overlay(Circle().strokeBorder(Cartoon.ink, lineWidth: 3))
                                    .padding(10)
                            }
                    }
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, 20)
            .padding(.bottom, 10 + Self.stripHeight)
        }
        .softEdges(tab.page, top: 20)
    }

    private func show(_ item: HomeTab) {
        picks = GalleryPicks()
        tab = item
    }

    // MARK: Cards

    private func cardPage(_ cards: [MenuCard], saved: Binding<String>, columns: Int, unfinished: ArtworkMeta?) -> some View {
        GeometryReader { geo in
            // Three rows fit a lying iPad of any size, whole, above the parents' strip. With a fourth row the cards are a
            // little lower, so that its top shows and the child sees that there is more below.
            let top: CGFloat = 20, bottom: CGFloat = 10, gap: CGFloat = 28
            let height = geo.size.height - Self.stripHeight
            let places = HiddenCards.visible(cards, hidden: hidden).count + (unfinished == nil ? 0 : 2)
            let fit = max(120, places > 12 ? (height - top - 3 * gap) / 3.35
                                           : (height - top - bottom - 2 * gap) / 3)
            let grid = MenuGrid(columns: columns, spacing: 18, rowSpacing: gap, maxCell: columns == 4 ? fit : .infinity)
            let row = grid.cellHeight(grid.cellWidth(geo.size.width - 40)) + gap
            let rows = CGFloat((places + columns - 1) / columns)
            // The list stops with a whole row on top, also at its end: the last stop gets the space it needs below.
            let end = top + rows * row - gap + bottom - height
            let rest = end > 0.5 ? max(0, ((end - 0.5) / row).rounded(.up) * row - end) : 0 // 0.5: rounding is no extra row
            ScrollView {
                grid {
                    if let unfinished { continueCard(unfinished) }
                    movableCards(cards, saved: saved)
                }
                .padding(.horizontal, 20)
                .padding(.top, top)
                .padding(.bottom, bottom + rest + Self.stripHeight)
                .onDrop(of: [UTType.data], delegate: GapDrop(drag: $drag))
            }
            .scrollTargetBehavior(RowStops(row: row))
            .softEdges(tab.page, top: top)
        }
        .id(tab) // each tab starts at its top
    }

    /// The visible cards of one tab in the saved order.
    private func movableCards(_ cards: [MenuCard], saved: Binding<String>) -> some View {
        let all = cards.map(\.id)
        let shown = HiddenCards.visible(cards, hidden: hidden)
        let ordered = MenuOrder.ids(saved: saved.wrappedValue, all: all).compactMap { id in shown.first { $0.id == id } }
        return ForEach(ordered) { card in
            FolderCard(title: card.title, tint: card.tint, id: card.id, size: .menu, action: { open(card) }) {
                Image(card.icon)
                    .resizable()
                    .scaledToFit()
                    .padding(EdgeInsets(top: 5, leading: 12, bottom: 18, trailing: 12))
            }
            .modifier(MovableCard(id: card.id, drag: $drag) { moved, target in
                // The order holds the hidden cards too, so each keeps its place for when it comes back.
                let old = MenuOrder.ids(saved: saved.wrappedValue, all: all)
                let new = MenuOrder.moving(moved, to: target, in: old)
                guard new != old else { return }
                withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) { saved.wrappedValue = new.joined(separator: ",") }
            })
        }
    }

    private func open(_ card: MenuCard) {
        if let route = card.route { router.go(route) } else { pickPaper = true }
    }

    /// The newest picture without the green "done" (and whose sheet is still on the iPad).
    private var unfinished: ArtworkMeta? {
#if DEBUG
        if UserDefaults.standard.bool(forKey: "test.noContinue") { return nil }
#endif
        return store.continued(in: library)
    }

    /// Two places wide, always first: a small picture of the drawing and an arrow. It does not move.
    private func continueCard(_ art: ArtworkMeta) -> some View {
        FolderCard(title: "Folytasd", tint: Color(rgb: 0xFFC4D2), id: "continue", size: .menuWide,
                   action: { router.go(.colouring(.existing(art.id))) }) {
            HStack(spacing: 34) {
                ThumbView(url: store.thumbURL(art.id), version: art.updated)
                    .aspectRatio(4 / 3, contentMode: .fit)
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(Cartoon.ink, lineWidth: 3))
                    .rotationEffect(.degrees(-3))
                Image("fn_next")
                    .resizable()
                    .frame(width: 50, height: 50)
                    .frame(width: 70, height: 70)
                    .background(RoundedRectangle(cornerRadius: 24, style: .continuous).fill(Cartoon.done))
                    .background(RoundedRectangle(cornerRadius: 24, style: .continuous).fill(Cartoon.ink).offset(y: 5))
                    .overlay(RoundedRectangle(cornerRadius: 24, style: .continuous).strokeBorder(Cartoon.ink, lineWidth: 3))
            }
            .padding(EdgeInsets(top: 7, leading: 12, bottom: 20, trailing: 12))
        }
        .layoutValue(key: MenuGrid.Span.self, value: 2)
    }
}

/// A game card, "1C Vastag keret": one button with a thick darker frame and a solid edge below. Inside it a
/// window in the game's pastel colour holds the preview, and a white pill with the title hangs on the window's
/// lower edge. Shared by the home screen and the theme folders.
struct FolderCard<Cover: View>: View {
    let size: FolderCardSize
    let title: String
    let tint: Color
    let id: String
    let action: () -> Void
    let cover: Cover

    init(title: String, tint: Color, id: String, size: FolderCardSize = .large, action: @escaping () -> Void,
         @ViewBuilder cover: () -> Cover) {
        self.title = title
        self.size = size
        self.tint = tint
        self.id = id
        self.action = action
        self.cover = cover()
    }

    private var small: Bool { size != .large }

    /// The preview in the game's colour. The home cards fill the height that `MenuGrid` gives, the others keep one shape.
    @ViewBuilder private var window: some View {
        let picture = ZStack {
            tint
            cover
        }
        if small {
            picture.frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            picture.aspectRatio(346 / 206, contentMode: .fit)
        }
    }

    var body: some View {
        Button { Sound.tap.play(); action() } label: {
            ZStack(alignment: .bottom) {
                window
                    .clipShape(RoundedRectangle(cornerRadius: small ? 19 : 22, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: small ? 19 : 22, style: .continuous).strokeBorder(Cartoon.ink, lineWidth: 3))
                    .padding(small ? FolderCardSize.smallFrame
                                   : EdgeInsets(top: 16, leading: 16, bottom: 34, trailing: 16))

                Text(title)
                    .font(.fredoka(small ? 19 : 23, .bold))
                    .foregroundStyle(Cartoon.ink)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                    .padding(.horizontal, small ? 15 : 22)
                    .padding(.vertical, small ? 3 : 6)
                    .background(Capsule().fill(Color.white))
                    .overlay(Capsule().strokeBorder(Cartoon.ink, lineWidth: 3))
                    .padding(.horizontal, 12)
                    .padding(.bottom, small ? 10 : 16)
            }
        }
        .buttonStyle(CartoonButtonStyle(fill: tint.mixedWithInk(0.14), radius: small ? 28 : 32, edge: small ? 7 : 8))
        .accessibilityLabel(title)
        .accessibilityIdentifier(id)
    }
}

/// `large`: the folder screens. `menu`: the home screen, four in a row. `menuWide`: two places, as high as its neighbours.
enum FolderCardSize {
    case large, menu, menuWide

    /// The frame around the window of a home card.
    static let smallFrame = EdgeInsets(top: 10, leading: 10, bottom: 26, trailing: 10)
}

/// A scroll of the home cards comes to rest with a whole row on top, never with a card cut in half.
private struct RowStops: ScrollTargetBehavior {
    let row: CGFloat

    func updateTarget(_ target: inout ScrollTarget, context: TargetContext) {
        let end = max(0, context.contentSize.height - context.containerSize.height)
        guard row > 0 else { return }
        target.rect.origin.y = min(end, max(0, (target.rect.minY / row).rounded() * row))
    }
}

extension View {
    /// Cards that scroll out of the page fade into its colour instead of a hard cut (Balázs, 2026-12-23). `top` is the
    /// empty space above the first row, so nothing is faded before she scrolls. Below, the fade lies on the parents' strip.
    func softEdges(_ page: Color, top: CGFloat) -> some View {
        overlay(alignment: .top) {
            LinearGradient(stops: [.init(color: page, location: 0.2), .init(color: page.opacity(0), location: 1)],
                           startPoint: .top, endPoint: .bottom)
                .frame(height: top)
                .allowsHitTesting(false)
        }
        .overlay(alignment: .bottom) {
            LinearGradient(stops: [.init(color: page.opacity(0), location: 0), .init(color: page, location: 0.65)],
                           startPoint: .top, endPoint: .bottom)
                .frame(height: HomeView.stripHeight)
                .allowsHitTesting(false)
        }
    }
}

extension Color {
    /// This colour with `amount` of the ink colour mixed in (the card frame is 14% darker than its window).
    func mixedWithInk(_ amount: Double) -> Color {
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        UIColor(self).getRed(&r, green: &g, blue: &b, alpha: &a)
        let ink: (Double, Double, Double) = (74 / 255, 47 / 255, 58 / 255)
        return Color(red: (1 - amount) * Double(r) + amount * ink.0,
                     green: (1 - amount) * Double(g) + amount * ink.1,
                     blue: (1 - amount) * Double(b) + amount * ink.2)
    }
}
