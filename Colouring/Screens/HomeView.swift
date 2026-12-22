import SwiftUI

/// Start screen: first the game (one big card per game with its example picture, then the extra drawing folder and
/// the tasks folder); a game opens the picture folders for that game. Each card has a small title under it
/// (for the parent; the child goes by the picture).
/// The two groups of the home screen.
struct HomeView: View {
    @EnvironmentObject private var library: ThemeLibrary
    @EnvironmentObject private var store: ArtworkStore
    @EnvironmentObject private var router: Router
    @EnvironmentObject private var sync: ThemeSync
    @State private var showParent = false
    @State private var pickPaper = false

    private let columns = [GridItem(.adaptive(minimum: 250), spacing: 44)]

    var body: some View {
        ScrollView {
            VStack(spacing: 44) {
                // Drawing and colouring first, a black line, then the learning games.
                sectionLine("Rajzolás")
                LazyVGrid(columns: columns, spacing: 50) {
                    modeCard(.free)
                    paperFolder
                    drawingFolders
                    ForEach(Self.modes.filter { Self.drawingModes.contains($0) && $0 != .free }, id: \.self) { mode in
                        modeCard(mode)
                    }
                    folder(title: "Pixel", tint: Color(rgb: 0xCDEFC9), id: "pixel",
                           action: { router.go(.pixelList) }) {
                        menuIcon("menu_pixel")
                    }
                }
                sectionLine("Feladatok")
                LazyVGrid(columns: columns, spacing: 50) {
                    ForEach(Self.modes.filter { !Self.drawingModes.contains($0) }, id: \.self) { mode in
                        modeCard(mode)
                    }
                    taskCards
                    folder(title: "Betűvadászat", tint: Color(rgb: 0xBFE6F8), id: "letter-hunt",
                           action: { router.go(.letterHunt) }) {
                        menuIcon("menu_hunt")
                    }
                    folder(title: "Kirakó", tint: Color(rgb: 0xFFDCA0), id: "puzzle-game",
                           action: { router.go(.puzzleList) }) {
                        menuIcon("menu_puzzle")
                    }
                    folder(title: "Memória", tint: Color(rgb: 0xCFE3FF), id: "memory-game",
                           action: { router.go(.memory) }) {
                        Image(systemName: "rectangle.on.rectangle.angled.fill")
                            .font(.system(size: 84, weight: .bold))
                            .foregroundStyle(Cartoon.sound)
                            .padding(.bottom, 18)
                    }
                    folder(title: "Labirintus", tint: Color(rgb: 0xD3F2C4), id: "maze-game",
                           action: { router.go(.maze) }) {
                        Image(systemName: "point.topleft.down.to.point.bottomright.curvepath.fill")
                            .font(.system(size: 84, weight: .bold))
                            .foregroundStyle(Cartoon.back)
                            .padding(.bottom, 18)
                    }
                }
                // The child's finished drawings sit alone at the bottom, behind one more line.
                sectionLine("Kész rajzok")
                LazyVGrid(columns: columns, spacing: 50) {
                    galleryFolder
                }
            }
            .padding(.horizontal, 60)
            .padding(.top, 28)
            .padding(.bottom, 96)
        }
        .background(AppBackground())
        .overlay(alignment: .bottomTrailing) {
            // Small white function button (52): the parent area sits behind a sum anyway.
            Button { Sound.tap.play(); showParent = true } label: {
                Image("fn_parent")
                    .resizable()
                    .frame(width: 38, height: 38)
                    .frame(width: 52, height: 52)
            }
            .buttonStyle(CartoonButtonStyle(fill: .white, radius: 19))
            .accessibilityLabel("Szülőknek")
            .padding(.trailing, 28)
            .padding(.bottom, 28)
            .accessibilityIdentifier("parent")
        }
        .overlay {
            if pickPaper {
                PaperPicker(onPick: { id in
                    pickPaper = false
                    router.go(.colouring(.new(themeID: BlankPaper.themeID, sheetID: id, mode: .free)))
                }, onClose: { pickPaper = false })
            }
        }
        .animation(.spring(response: 0.3, dampingFraction: 0.8), value: pickPaper)
        .fullScreenCover(isPresented: $showParent) {
            ParentGate(onClose: { showParent = false })
                .environmentObject(library)
                .environmentObject(sync)
        }
        .toolbar(.hidden, for: .navigationBar)
    }

    /// The task cards, lifted onto the main menu (they used to sit in the Feladatok folder).
    @ViewBuilder private var taskCards: some View {
        folder(title: "Számok", tint: Color(red: 1.0, green: 0.88, blue: 0.70), id: "learn-numbers",
               action: { router.go(.learn(.numbers)) }) {
            menuIcon("menu_digits")
        }
        folder(title: "Betűk", tint: Color(red: 0.80, green: 0.90, blue: 1.0), id: "learn-letters",
               action: { router.go(.learn(.letters)) }) {
            menuIcon("menu_letters")
        }
        folder(title: "Mennyi van?", tint: Color(red: 1.0, green: 0.93, blue: 0.62), id: "count-game",
               action: { router.go(.countGame) }) {
            menuIcon("menu_count")
        }
        folder(title: "Párosító", tint: Color(red: 0.86, green: 0.80, blue: 0.98), id: "pairs-game",
               action: { router.go(.pairs) }) {
            menuIcon("menu_pairs")
        }
    }

    /// A black separator line with the section name in the middle (for the parent; the child goes by the pictures).
    private func sectionLine(_ title: String) -> some View {
        HStack(spacing: 18) {
            Rectangle().fill(Cartoon.ink).frame(height: 3)
            Text(title)
                .font(.fredoka(24, .bold))
                .foregroundStyle(Cartoon.ink)
                .fixedSize()
            Rectangle().fill(Cartoon.ink).frame(height: 3)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(title)
    }

    /// The games that open picture folders, in the order of the cards.
    private static let drawingModes: Set<GameMode> = [.free, .tapFill, .assisted, .parts, .numbers, .trace]
    private static let modes: [GameMode] = GameMode.available + [.parts]

    private static func icon(_ mode: GameMode) -> String {
        switch mode {
        case .tapFill: return "menu_fill"
        case .numbers: return "menu_numbers"
        case .assisted: return "menu_assisted"
        case .dots: return "menu_dots"
        case .trace: return "menu_trace"
        case .free: return "menu_free"
        case .parts: return "menu_parts"
        }
    }

    /// The menu picture in a card window: 190 wide at most, a little up (the title pill hangs on the lower edge).
    private func menuIcon(_ name: String) -> some View {
        Image(name)
            .resizable()
            .scaledToFit()
            .frame(maxWidth: 190)
            .padding(EdgeInsets(top: 6, leading: 30, bottom: 22, trailing: 30))
    }

    private static func tint(_ mode: GameMode) -> Color {
        switch mode {
        case .tapFill: return Color(rgb: 0xFFDCA0)
        case .numbers: return Color(rgb: 0xCDE6FB)
        case .assisted: return Color(rgb: 0xC9EFD0)
        case .dots: return Color(rgb: 0xFFD5DF)
        case .trace: return Color(rgb: 0xE3D5FB)
        case .free: return Color(rgb: 0xFFF1B0)
        case .parts: return Color(rgb: 0xC4ECE6)
        }
    }

    private var paperFolder: some View {
        folder(title: "Rajzlap", tint: Color.white, id: "paper", action: { pickPaper = true }) {
                        menuIcon("menu_paper")
                    }
    }

    private func modeCard(_ mode: GameMode) -> some View {
        folder(title: mode.label, tint: Self.tint(mode), id: "mode-\(mode.rawValue)",
               action: { router.go(.modeHome(mode)) }) {
            menuIcon(Self.icon(mode))
        }
    }

    @ViewBuilder
    private var drawingFolders: some View {
        folder(title: "Tükörrajz", tint: Color(red: 0.93, green: 0.88, blue: 1.0), id: "mirror-menu",
                           action: { router.go(.mirrorMenu) }) {
                        menuIcon("menu_mirror")
                    }
                    folder(title: "Kaparós kép", tint: Color(rgb: 0xD9D6F5), id: "scratch",
                           action: { router.go(.scratch) }) {
                        menuIcon("menu_scratch")
                    }
    }

    private var galleryFolder: some View {
        folder(title: "Kész rajzok", tint: Cartoon.back, id: "gallery",
                           action: { router.go(.gallery) }) {
                        if let latest = store.artworks.first {
                            ThumbView(url: store.thumbURL(latest.id), version: latest.updated)
                                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                                .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(Cartoon.ink, lineWidth: 3))
                                .padding(.horizontal, 22)
                                .padding(.top, 16)
                                .padding(.bottom, 28)
                                .rotationEffect(.degrees(-3))
                        } else {
                            menuIcon("menu_gallery")
                        }
                    }
    }

    private func folder<Cover: View>(title: String, tint: Color, id: String, action: @escaping () -> Void,
                                     @ViewBuilder cover: () -> Cover) -> some View {
        FolderCard(title: title, tint: tint, id: id, action: action, cover: cover)
    }
}

/// A game card, "1C Vastag keret": one button with a thick darker frame and a solid edge below. Inside it a
/// window in the game's pastel colour holds the preview, and a white pill with the title hangs on the window's
/// lower edge. Shared by the home screen and the theme folders.
struct FolderCard<Cover: View>: View {
    let title: String
    let tint: Color
    let id: String
    let action: () -> Void
    let cover: Cover

    init(title: String, tint: Color, id: String, action: @escaping () -> Void,
         @ViewBuilder cover: () -> Cover) {
        self.title = title
        self.tint = tint
        self.id = id
        self.action = action
        self.cover = cover()
    }

    var body: some View {
        Button { Sound.tap.play(); action() } label: {
            ZStack(alignment: .bottom) {
                ZStack {
                    tint
                    cover
                }
                .aspectRatio(346 / 206, contentMode: .fit)
                .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).strokeBorder(Cartoon.ink, lineWidth: 3))
                .padding(EdgeInsets(top: 16, leading: 16, bottom: 34, trailing: 16))

                Text(title)
                    .font(.fredoka(23, .bold))
                    .foregroundStyle(Cartoon.ink)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                    .padding(.horizontal, 22)
                    .padding(.vertical, 6)
                    .background(Capsule().fill(Color.white))
                    .overlay(Capsule().strokeBorder(Cartoon.ink, lineWidth: 3))
                    .padding(.horizontal, 12)
                    .padding(.bottom, 16)
            }
        }
        .buttonStyle(CartoonButtonStyle(fill: tint.mixedWithInk(0.14), radius: 32, edge: 8))
        .accessibilityLabel(title)
        .accessibilityIdentifier(id)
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
