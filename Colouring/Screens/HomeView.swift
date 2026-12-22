import SwiftUI
import UniformTypeIdentifiers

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
    @AppStorage(MenuOrder.drawingKey) private var drawingOrder = ""
    @AppStorage(MenuOrder.tasksKey) private var taskOrder = ""
    @State private var drag = CardDrag()

    private let columns = [GridItem(.adaptive(minimum: 250), spacing: 44)]

    var body: some View {
        ScrollView {
            VStack(spacing: 44) {
                // Drawing and colouring first, a black line, then the learning games.
                sectionLine("Rajzolás")
                cardGrid(drawingCards, saved: $drawingOrder)
                sectionLine("Feladatok")
                cardGrid(taskCards, saved: $taskOrder)
                // The child's finished drawings sit alone at the bottom, behind one more line.
                sectionLine("Kész rajzok")
                LazyVGrid(columns: columns, spacing: 50) {
                    galleryFolder
                }
            }
            .padding(.horizontal, 60)
            .padding(.top, 28)
            .padding(.bottom, 96)
            .onDrop(of: [UTType.data], delegate: GapDrop(drag: $drag))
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

    /// One movable card of the menu.
    private struct MenuCard: Identifiable {
        let id: String
        let title: String
        let tint: Color
        let icon: String
        let action: () -> Void
    }

    /// The cards of one group in the saved order. Hold a card and drag it to move it (inside its own group).
    private func cardGrid(_ cards: [MenuCard], saved: Binding<String>) -> some View {
        let all = cards.map(\.id)
        let ordered = MenuOrder.ids(saved: saved.wrappedValue, all: all).compactMap { id in cards.first { $0.id == id } }
        return LazyVGrid(columns: columns, spacing: 50) {
            ForEach(ordered) { card in
                folder(title: card.title, tint: card.tint, id: card.id, action: card.action) {
                    menuIcon(card.icon)
                }
                .modifier(MovableCard(id: card.id, drag: $drag) { moved, target in
                    let old = MenuOrder.ids(saved: saved.wrappedValue, all: all)
                    let new = MenuOrder.moving(moved, to: target, in: old)
                    guard new != old else { return }
                    withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) { saved.wrappedValue = new.joined(separator: ",") }
                })
            }
        }
    }

    /// The drawing group in its original order.
    private var drawingCards: [MenuCard] {
        var cards = [
            modeCard(.free),
            MenuCard(id: "paper", title: "Rajzlap", tint: .white, icon: "menu_paper") { pickPaper = true },
            MenuCard(id: "mirror-menu", title: "Tükörrajz", tint: Color(red: 0.93, green: 0.88, blue: 1.0),
                     icon: "menu_mirror") { router.go(.mirrorMenu) },
            MenuCard(id: "scratch", title: "Kaparós kép", tint: Color(rgb: 0xD9D6F5), icon: "menu_scratch") { router.go(.scratch) },
        ]
        cards += Self.modes.filter { Self.drawingModes.contains($0) && $0 != .free }.map(modeCard)
        cards.append(MenuCard(id: "pixel", title: "Pixel", tint: Color(rgb: 0xCDEFC9), icon: "menu_pixel") { router.go(.pixelList) })
        return cards
    }

    /// The tasks group in its original order. A new game goes to the end.
    private var taskCards: [MenuCard] {
        var cards = Self.modes.filter { !Self.drawingModes.contains($0) }.map(modeCard)
        cards += [
            MenuCard(id: "learn-numbers", title: "Számok", tint: Color(red: 1.0, green: 0.88, blue: 0.70),
                     icon: "menu_digits") { router.go(.learn(.numbers)) },
            MenuCard(id: "learn-letters", title: "Betűk", tint: Color(red: 0.80, green: 0.90, blue: 1.0),
                     icon: "menu_letters") { router.go(.learn(.letters)) },
            MenuCard(id: "count-game", title: "Mennyi van?", tint: Color(red: 1.0, green: 0.93, blue: 0.62),
                     icon: "menu_count") { router.go(.countGame) },
            MenuCard(id: "pairs-game", title: "Párosító", tint: Color(red: 0.86, green: 0.80, blue: 0.98),
                     icon: "menu_pairs") { router.go(.pairs) },
        ]
        cards += [
            MenuCard(id: "letter-hunt", title: "Betűvadászat", tint: Color(rgb: 0xBFE6F8), icon: "menu_hunt") { router.go(.letterHunt) },
            MenuCard(id: "puzzle-game", title: "Kirakó", tint: Color(rgb: 0xFFDCA0), icon: "menu_puzzle") { router.go(.puzzleList) },
            MenuCard(id: "memory-game", title: "Memória", tint: Color(rgb: 0xCFE3FF), icon: "menu_memory") { router.go(.memory) },
            MenuCard(id: "maze-game", title: "Labirintus", tint: Color(rgb: 0xD3F2C4), icon: "menu_maze") { router.go(.maze) },
            MenuCard(id: "colour-mix", title: "Színkeverő", tint: Color(rgb: 0xFFD9C7), icon: "menu_mix") { router.go(.colourMix) },
            MenuCard(id: "next-game", title: "Mi jön ezután?", tint: Color(rgb: 0xDCD9FA), icon: "menu_next") { router.go(.whatNext) },
            MenuCard(id: "balloon-game", title: "Lufipukkasztó", tint: Color(rgb: 0xD6ECFB), icon: "menu_balloons") { router.go(.balloons) },
        ]
        return cards
    }

    private func modeCard(_ mode: GameMode) -> MenuCard {
        MenuCard(id: "mode-\(mode.rawValue)", title: mode.label, tint: Self.tint(mode), icon: Self.icon(mode)) {
            router.go(.modeHome(mode))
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
