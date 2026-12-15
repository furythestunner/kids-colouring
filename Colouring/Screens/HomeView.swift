import SwiftUI

/// Start screen: first the game (one big card per game with its example picture, then the extra drawing folder and
/// the tasks folder); a game opens the picture folders for that game. Each card has a small title under it
/// (for the parent; the child goes by the picture).
/// The two groups of the home screen.
enum HomeSection: String, Hashable {
    case drawing, tasks
}

struct HomeView: View {
    /// nil: the first level (drawing or tasks).
    var section: HomeSection? = nil
    @EnvironmentObject private var library: ThemeLibrary
    @EnvironmentObject private var store: ArtworkStore
    @EnvironmentObject private var router: Router
    @EnvironmentObject private var sync: ThemeSync
    @State private var showParent = false
    @State private var pickPaper = false

    private var columns: [GridItem] {
        section == nil
            ? [GridItem(.adaptive(minimum: 250), spacing: 44)]
            : [GridItem(.adaptive(minimum: 260), spacing: 44)]
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 44) {
            if section == nil {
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
                }
                // The child's finished drawings sit alone at the bottom, behind one more line.
                sectionLine("Kész rajzok")
                LazyVGrid(columns: columns, spacing: 50) {
                    galleryFolder
                }
            } else {
            LazyVGrid(columns: columns, spacing: 50) {
                if section == .drawing {
                    drawingFolders
                } else {
                    taskCards
                }
            }
            }
            }
            .padding(.horizontal, section == nil ? 60 : 40)
            .padding(.top, section == nil ? 90 : 100)
            .padding(.bottom, 40)
        }
        .background(AppBackground())
        .overlay(alignment: .topTrailing) {
            if section != nil {
                RoundIconButton(symbol: "chevron.backward") { router.back() }
                    .accessibilityIdentifier("back")
                    .padding(.horizontal, 28)
                    .padding(.top, 20)
            }
        }
        .overlay(alignment: .bottomTrailing) {
            if section == nil {
            // Small white function button (52): the parent area sits behind a sum anyway.
            Button { Sound.tap.play(); showParent = true } label: {
                Image("fn_parent")
                    .resizable()
                    .frame(width: 28, height: 28)
                    .frame(width: 52, height: 52)
            }
            .buttonStyle(CartoonButtonStyle(fill: .white, radius: 19))
            .accessibilityLabel("Szülőknek")
            .padding(.trailing, 28)
            .padding(.bottom, 28)
            .accessibilityIdentifier("parent")
            }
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
            learnCover("123")
        }
        folder(title: "Betűk", tint: Color(red: 0.80, green: 0.90, blue: 1.0), id: "learn-letters",
               action: { router.go(.learn(.letters)) }) {
            learnCover("ABC")
        }
        folder(title: "Mennyi van?", tint: Color(red: 1.0, green: 0.93, blue: 0.62), id: "count-game",
               action: { router.go(.countGame) }) {
            HStack(spacing: 6) { Text("🍎"); Text("🍎"); Text("🍎") }
                .font(.system(size: 54))
        }
        folder(title: "Párosító", tint: Color(red: 0.86, green: 0.80, blue: 0.98), id: "pairs-game",
               action: { router.go(.pairs) }) {
            pairsCover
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

    /// Crayons, for the drawing group.
    private var drawingCover: some View {
        HStack(spacing: 14) {
            ForEach(0..<4, id: \.self) { i in
                Image(systemName: "pencil.tip")
                    .font(.system(size: 62, weight: .bold))
                    .foregroundStyle(LearnKind.tint(i))
                    .rotationEffect(.degrees(180 + Double(i - 2) * 8))
            }
        }
        .shadow(color: .white, radius: 2)
    }

    /// Big coloured digits or letters, each tilted a little.
    private func learnCover(_ text: String) -> some View {
        HStack(spacing: 2) {
            ForEach(Array(text.enumerated()), id: \.offset) { i, ch in
                Text(String(ch))
                    .font(.system(size: 76, weight: .heavy, design: .rounded))
                    .foregroundStyle(LearnKind.tint(i))
                    .rotationEffect(.degrees(i % 2 == 0 ? -6 : 6))
            }
        }
        .shadow(color: .white, radius: 2)
    }

    /// A digit, a line and its dots.
    private var pairsCover: some View {
        HStack(spacing: 8) {
            Text("3")
                .font(.system(size: 70, weight: .heavy, design: .rounded))
                .foregroundStyle(LearnKind.tint(1))
            Capsule().fill(Color.black.opacity(0.55)).frame(width: 34, height: 8)
            HStack(spacing: 5) {
                ForEach(0..<3, id: \.self) { _ in
                    Circle().fill(LearnKind.tint(3)).frame(width: 22, height: 22)
                }
            }
        }
        .shadow(color: .white, radius: 2)
    }

    /// Balloons with hiding letters.
    private var huntCover: some View {
        HStack(spacing: 6) {
            ForEach(Array("ABC".enumerated()), id: \.offset) { i, ch in
                ZStack {
                    Text("🎈").font(.system(size: 84))
                    Text(String(ch))
                        .font(.system(size: 40, weight: .heavy, design: .rounded))
                        .foregroundStyle(LearnKind.tint(i + 2))
                        .shadow(color: .white, radius: 1)
                        .offset(x: -9, y: -19) // the balloon emoji body sits up and to the left of its centre
                }
                .rotationEffect(.degrees(i % 2 == 0 ? -8 : 8))
                .offset(y: i == 1 ? -10 : 6)
            }
        }
    }

    /// The papers side by side, with a drawing hand.
    private var paperCover: some View {
        ZStack {
            HStack(spacing: -18) {
                ForEach(BlankPaper.papers) { paper in
                    RoundedRectangle(cornerRadius: 10)
                        .fill(Color(uiColor: UIColor(hex: paper.hex)))
                        .frame(width: 54, height: 72)
                        .overlay(RoundedRectangle(cornerRadius: 10).stroke(Color.black.opacity(0.15), lineWidth: 2))
                }
            }
            Image(systemName: "hand.draw.fill")
                .font(.system(size: 44, weight: .bold))
                .foregroundStyle(.purple)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
                .padding(16)
        }
    }

    /// A night sky with a rainbow stripe scratched into it.
    private var scratchCover: some View {
        ZStack {
            LinearGradient(colors: [Color(red: 0.10, green: 0.10, blue: 0.22), Color(red: 0.20, green: 0.08, blue: 0.30)],
                           startPoint: .topLeading, endPoint: .bottomTrailing)
            LinearGradient(colors: [.red, .orange, .yellow, .green, .blue, .purple], startPoint: .leading, endPoint: .trailing)
                .mask(Capsule().frame(width: 150, height: 44).rotationEffect(.degrees(-20)))
            Image(systemName: "sparkles")
                .font(.system(size: 44, weight: .bold))
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
                .padding(16)
        }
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
                        paperCover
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
                        MirrorPreview(fold: 6)
                            .padding(14)
                    }
                    folder(title: "Kaparós kép", tint: Color(red: 0.15, green: 0.10, blue: 0.28), id: "scratch",
                           action: { router.go(.scratch) }) {
                        scratchCover
                    }
    }

    private var galleryFolder: some View {
        folder(title: "Kész rajzok", tint: Color(red: 0.55, green: 0.80, blue: 1.0), id: "gallery",
                           action: { router.go(.gallery) }) {
                        if let latest = store.artworks.first {
                            ThumbView(url: store.thumbURL(latest.id), version: latest.updated)
                                .padding(22)
                                .rotationEffect(.degrees(-3))
                        } else {
                            Image(systemName: "photo.on.rectangle.angled")
                                .font(.system(size: 70, weight: .bold))
                                .foregroundStyle(.white)
                                .shadow(radius: 4)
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
        let ink: (Double, Double, Double) = (42 / 255, 36 / 255, 56 / 255)
        return Color(red: (1 - amount) * Double(r) + amount * ink.0,
                     green: (1 - amount) * Double(g) + amount * ink.1,
                     blue: (1 - amount) * Double(b) + amount * ink.2)
    }
}
