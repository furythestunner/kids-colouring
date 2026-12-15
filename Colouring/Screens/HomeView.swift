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
            ? [GridItem(.adaptive(minimum: 250), spacing: 36)]
            : [GridItem(.adaptive(minimum: 260), spacing: 36)]
    }

    var body: some View {
        ScrollView {
            LazyVGrid(columns: columns, spacing: 36) {
                if section == nil {
                    // First level: the game first, then its pictures.
                    ForEach(Self.modes, id: \.self) { mode in
                        folder(title: mode.label, tint: Self.tint(mode), id: "mode-\(mode.rawValue)",
                               action: { router.go(.modeHome(mode)) }) {
                            ModePreview(mode: mode)
                                .padding(24)
                        }
                    }
                    folder(title: "Rajzolás", tint: Color(red: 1.0, green: 0.80, blue: 0.55), id: "menu-drawing",
                           action: { router.go(.menu(.drawing)) }) {
                        drawingCover
                    }
                    folder(title: "Feladatok", tint: Color(red: 0.80, green: 0.90, blue: 1.0), id: "menu-tasks",
                           action: { router.go(.menu(.tasks)) }) {
                        learnCover("123")
                    }
                    folder(title: "Betűvadászat", tint: Color(red: 0.72, green: 0.90, blue: 0.98), id: "letter-hunt",
                           action: { router.go(.letterHunt) }) {
                        huntCover
                    }
                } else if section == .drawing {
                    folder(title: "Rajzlap", tint: Color.white, id: "paper", action: { pickPaper = true }) {
                        paperCover
                    }
                    folder(title: "Tükörrajz", tint: Color(red: 0.93, green: 0.88, blue: 1.0), id: "mirror-menu",
                           action: { router.go(.mirrorMenu) }) {
                        MirrorPreview(fold: 6)
                            .padding(14)
                    }
                    folder(title: "Kaparós kép", tint: Color(red: 0.15, green: 0.10, blue: 0.28), id: "scratch",
                           action: { router.go(.scratch) }) {
                        scratchCover
                    }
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
                } else {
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
                    folder(title: "Pixel", tint: Color(red: 0.70, green: 0.90, blue: 0.75), id: "pixel",
                           action: { router.go(.pixelList) }) {
                        if let cover = PixelLibrary.all.first(where: { $0.id == "fox" }) ?? PixelLibrary.all.first {
                            PixelThumb(picture: cover, filled: Array(repeating: true, count: cover.cells.count))
                                .padding(26)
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
            // Small and pale on purpose: the parent area sits behind a sum anyway.
            Button { Sound.tap.play(); showParent = true } label: {
                Image(systemName: "gearshape.fill")
                    .font(.system(size: 30, weight: .bold))
                    .foregroundStyle(.white)
                    .frame(width: 56, height: 56)
                    .background(Circle().fill(Color.gray.opacity(0.55)))
                    .padding(16)
            }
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
                        .offset(y: -6)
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
    private static let modes: [GameMode] = GameMode.available + [.parts]

    private static func tint(_ mode: GameMode) -> Color {
        switch mode {
        case .tapFill: return Color(red: 1.0, green: 0.86, blue: 0.62)
        case .numbers: return Color(red: 0.80, green: 0.90, blue: 1.0)
        case .assisted: return Color(red: 0.78, green: 0.93, blue: 0.80)
        case .dots: return Color(red: 1.0, green: 0.82, blue: 0.86)
        case .trace: return Color(red: 0.88, green: 0.82, blue: 1.0)
        case .free: return Color(red: 1.0, green: 0.95, blue: 0.70)
        case .parts: return Color(red: 0.72, green: 0.88, blue: 1.0)
        }
    }

    /// A card with two paper edges behind it (so it reads as a pile), a small title under it.
    private func folder<Cover: View>(title: String, tint: Color, id: String, action: @escaping () -> Void,
                                     @ViewBuilder cover: () -> Cover) -> some View {
        FolderCard(title: title, tint: tint, id: id, action: action, cover: cover)
    }
}

/// A card with two paper edges behind it (so it reads as a pile), a small title under it.
/// Shared by the home screen and the theme folders.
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
            VStack(spacing: 12) {
                ZStack {
                    RoundedRectangle(cornerRadius: 28, style: .continuous)
                        .fill(tint.opacity(0.55))
                        .overlay(RoundedRectangle(cornerRadius: 28, style: .continuous).strokeBorder(Cartoon.ink, lineWidth: 3))
                        .rotationEffect(.degrees(-5))
                        .offset(x: -8, y: 6)
                    RoundedRectangle(cornerRadius: 28, style: .continuous)
                        .fill(tint.opacity(0.8))
                        .overlay(RoundedRectangle(cornerRadius: 28, style: .continuous).strokeBorder(Cartoon.ink, lineWidth: 3))
                        .rotationEffect(.degrees(4))
                        .offset(x: 8, y: 4)
                    ZStack {
                        tint
                        cover
                    }
                    .card()
                }
                .aspectRatio(4 / 3, contentMode: .fit)

                Text(title)
                    .font(.fredoka(20, .bold))
                    .foregroundStyle(Cartoon.ink)
            }
        }
        .buttonStyle(PressableStyle())
        .accessibilityIdentifier(id)
    }
}
