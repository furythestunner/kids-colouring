import SwiftUI

/// One game card of the home screen. The home screen draws and opens it; the parents' menu can hide it.
struct MenuCard: Identifiable {
    let id: String
    let title: String
    let tint: Color
    let icon: String
    let route: Route?

    /// Blank paper is the only card without a screen of its own: it opens the paper picker over the menu.
    static let paperID = "paper"

    /// The drawing group in its original order.
    static let drawing: [MenuCard] = {
        var cards = [
            mode(.free),
            MenuCard(id: paperID, title: "Rajzlap", tint: .white, icon: "menu_paper", route: nil),
            MenuCard(id: "mirror-menu", title: "Tükörrajz", tint: Color(red: 0.93, green: 0.88, blue: 1.0),
                     icon: "menu_mirror", route: .mirrorMenu),
            MenuCard(id: "scratch", title: "Kaparós kép", tint: Color(rgb: 0xD9D6F5), icon: "menu_scratch", route: .scratch),
        ]
        cards += modes.filter { drawingModes.contains($0) && $0 != .free }.map(mode)
        cards.append(MenuCard(id: "pixel", title: "Pixel", tint: Color(rgb: 0xCDEFC9), icon: "menu_pixel", route: .pixelList))
        return cards
    }()

    /// The games in their original order. A new game goes to the end.
    static let games: [MenuCard] = modes.filter { !drawingModes.contains($0) }.map(mode) + [
        MenuCard(id: "learn-numbers", title: "Számok", tint: Color(red: 1.0, green: 0.88, blue: 0.70),
                 icon: "menu_digits", route: .learn(.numbers)),
        MenuCard(id: "learn-letters", title: "Betűk", tint: Color(red: 0.80, green: 0.90, blue: 1.0),
                 icon: "menu_letters", route: .learn(.letters)),
        MenuCard(id: "count-game", title: "Mennyi van?", tint: Color(red: 1.0, green: 0.93, blue: 0.62),
                 icon: "menu_count", route: .countGame),
        MenuCard(id: "pairs-game", title: "Párosító", tint: Color(red: 0.86, green: 0.80, blue: 0.98),
                 icon: "menu_pairs", route: .pairs),
        MenuCard(id: "letter-hunt", title: "Betűvadászat", tint: Color(rgb: 0xBFE6F8), icon: "menu_hunt", route: .letterHunt),
        MenuCard(id: "puzzle-game", title: "Kirakó", tint: Color(rgb: 0xFFDCA0), icon: "menu_puzzle", route: .puzzleList),
        MenuCard(id: "memory-game", title: "Memória", tint: Color(rgb: 0xCFE3FF), icon: "menu_memory", route: .memory),
        MenuCard(id: "maze-game", title: "Labirintus", tint: Color(rgb: 0xD3F2C4), icon: "menu_maze", route: .maze),
        MenuCard(id: "colour-mix", title: "Színkeverő", tint: Color(rgb: 0xFFD9C7), icon: "menu_mix", route: .colourMix),
        MenuCard(id: "next-game", title: "Mi jön ezután?", tint: Color(rgb: 0xDCD9FA), icon: "menu_next", route: .whatNext),
        MenuCard(id: "balloon-game", title: "Lufipukkasztó", tint: Color(rgb: 0xD6ECFB), icon: "menu_balloons", route: .balloons),
        MenuCard(id: "sticker-scene", title: "Matricás jelenet", tint: Color(rgb: 0xFFE3C2), icon: "menu_stickers", route: .stickerScene),
        MenuCard(id: "story", title: "Mese", tint: Color(rgb: 0xE4DAFA), icon: "menu_story", route: .stories),
        MenuCard(id: "aquarium", title: "Akvárium", tint: Color(rgb: 0xC4EBF8), icon: "menu_aquarium", route: .aquarium),
        MenuCard(id: "scribble-pet", title: "Firkalény", tint: Color(rgb: 0xCBEBC6), icon: "menu_pet", route: .scribblePet),
        MenuCard(id: "railway", title: "Rajzvasút", tint: Color(rgb: 0xCFEBC4), icon: "menu_railway", route: .railway),
        MenuCard(id: "dress-up", title: "Öltöztető", tint: Color(rgb: 0xFBD9E4), icon: "menu_dress", route: .dressUp),
        MenuCard(id: "sound-quiz", title: "Hangfelismerő", tint: Color(rgb: 0xFFE8C2), icon: "menu_soundquiz", route: .soundQuiz),
    ]

    /// The games that open picture folders, in the order of the cards.
    private static let drawingModes: Set<GameMode> = [.free, .tapFill, .assisted, .parts, .numbers, .trace]
    private static let modes: [GameMode] = GameMode.available + [.parts]

    private static func mode(_ mode: GameMode) -> MenuCard {
        MenuCard(id: "mode-\(mode.rawValue)", title: mode.label, tint: tint(mode), icon: icon(mode), route: .modeHome(mode))
    }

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
}

/// The cards the parent switched off, kept as a comma separated list of ids.
enum HiddenCards {
    static let key = "menu.hidden"

    static func ids(_ saved: String) -> Set<String> { Set(saved.split(separator: ",").map(String.init)) }

    /// The cards the child sees. A save that hides a whole group (cannot be made by hand) shows all of it.
    static func visible(_ cards: [MenuCard], hidden: String) -> [MenuCard] {
        let off = ids(hidden)
        let left = cards.filter { !off.contains($0.id) }
        return left.isEmpty ? cards : left
    }

    static func setting(_ id: String, shown: Bool, in saved: String) -> String {
        var off = ids(saved)
        if shown { off.remove(id) } else { off.insert(id) }
        return off.sorted().joined(separator: ",")
    }
}

/// Parents' menu: a switch for every card of the home screen. Nothing is deleted, a hidden card only does not show.
struct MenuCardSettings: View {
    @AppStorage(HiddenCards.key) private var hidden = ""

    private let columns = [GridItem(.adaptive(minimum: 300), spacing: 32)]

    var body: some View {
        Form {
            section("Rajzolás", MenuCard.drawing)
            section("Játékok", MenuCard.games)
            Section {
                Button("Mind látszik") { hidden = "" }
                    .disabled(hidden.isEmpty)
                    .accessibilityIdentifier("show-all-cards")
            } footer: {
                Text("A kikapcsolt kártya eltűnik a főmenüből, a többi a helyére csúszik. Semmi sem törlődik. "
                     + "Mindkét fülön legalább egy kártya marad.")
            }
        }
        .navigationTitle("Főmenü kártyái")
    }

    private func section(_ title: String, _ cards: [MenuCard]) -> some View {
        let off = HiddenCards.ids(hidden)
        let shown = cards.filter { !off.contains($0.id) }
        return Section(title) {
            LazyVGrid(columns: columns, spacing: 12) {
                ForEach(cards) { card in
                    let on = !off.contains(card.id)
                    Toggle(isOn: Binding(get: { on },
                                         set: { hidden = HiddenCards.setting(card.id, shown: $0, in: hidden) })) {
                        HStack(spacing: 14) {
                            Image(card.icon)
                                .resizable()
                                .scaledToFit()
                                .padding(4)
                                .frame(width: 60, height: 44)
                                .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(card.tint))
                                .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(Cartoon.ink, lineWidth: 2))
                                .opacity(on ? 1 : 0.35)
                            Text(card.title).foregroundStyle(on ? .primary : .secondary)
                        }
                    }
                    .disabled(on && shown.count == 1) // the last card of a tab stays
                    .accessibilityIdentifier("show-\(card.id)")
                }
            }
            .padding(.vertical, 4)
        }
    }
}

/// The card grid of the home screen: equal cells, and a card may take two places (LazyVGrid cannot do that).
/// Every card stays one and the same view when it moves, so a drag goes on while the others make room.
struct MenuGrid: Layout {
    var columns: Int
    var spacing: CGFloat = 20
    var rowSpacing: CGFloat = 30
    /// The highest a card may be, so that the rows fit the page. A card is lower than its natural shape then.
    var maxCell: CGFloat = .infinity

    struct Span: LayoutValueKey { static let defaultValue = 1 }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? 960
        let rows = CGFloat(places(subviews).rows)
        let height = cellHeight(cellWidth(width))
        return CGSize(width: width, height: max(0, rows * height + (rows - 1) * rowSpacing))
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let cell = cellWidth(bounds.width), height = cellHeight(cell)
        for (view, place) in zip(subviews, places(subviews).list) {
            let size = ProposedViewSize(width: CGFloat(place.span) * (cell + spacing) - spacing, height: height)
            view.place(at: CGPoint(x: bounds.minX + CGFloat(place.column) * (cell + spacing),
                                   y: bounds.minY + CGFloat(place.row) * (height + rowSpacing)),
                       anchor: .topLeading, proposal: size)
        }
    }

    func cellWidth(_ width: CGFloat) -> CGFloat { max(0, (width + spacing) / CGFloat(columns) - spacing) }

    /// Every card, the wide one too, has this height: the natural shape of a small `FolderCard`, or less.
    func cellHeight(_ width: CGFloat) -> CGFloat {
        let frame = FolderCardSize.smallFrame
        let natural = max(0, width - frame.leading - frame.trailing) * 206 / 346 + frame.top + frame.bottom
        return min(natural, maxCell)
    }

    private func places(_ subviews: Subviews) -> (list: [(row: Int, column: Int, span: Int)], rows: Int) {
        var list: [(row: Int, column: Int, span: Int)] = [], row = 0, column = 0
        for view in subviews {
            let span = min(view[Span.self], columns)
            if column + span > columns { row += 1; column = 0 }
            list.append((row, column, span))
            column += span
        }
        return (list, list.isEmpty ? 0 : row + 1)
    }
}
