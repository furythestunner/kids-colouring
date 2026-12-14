import SwiftUI
import UIKit

/// Every picture of one home folder, theme after theme. Tapping a picture opens it
/// (mode picker once there are more modes).
struct SheetGridView: View {
    /// Either a whole home group (basic folder) or one theme.
    private let group: ThemeGroup?
    private let themeID: String?

    init(group: ThemeGroup) {
        self.group = group
        self.themeID = nil
    }

    init(themeID: String) {
        self.group = nil
        self.themeID = themeID
    }

    @EnvironmentObject private var library: ThemeLibrary
    @EnvironmentObject private var router: Router
    @EnvironmentObject private var favourites: Favourites
    @State private var pickingFor: (theme: Theme, sheet: SheetInfo)?
    /// True when the open sheet is simple enough for the part game (the fifth icon).
    @State private var partsOK = false

    private let columns = [GridItem(.adaptive(minimum: 210), spacing: 24)]

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Spacer()
                RoundIconButton(symbol: "chevron.backward") { router.back() }
                    .accessibilityIdentifier("back")
            }
            .padding(.horizontal, 28)
            .padding(.top, 20)

            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    // Favourites row first: the hearted sheets of this folder (row ids "fav-sheet-n").
                    if !favouriteItems.isEmpty {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 24) {
                                ForEach(Array(favouriteItems.enumerated()), id: \.element.key) { index, item in
                                    sheetCard(item, id: "fav-sheet-\(index)", heartID: "fav-heart-\(index)")
                                        .frame(width: 230)
                                }
                            }
                            .padding(.vertical, 8)
                        }
                        .accessibilityIdentifier("favourites-row")
                        Divider().overlay(Color.white).padding(.vertical, 4)
                    }
                    LazyVGrid(columns: columns, spacing: 24) {
                        // Identifiers count across the whole folder: "sheet-0" is the folder's first picture.
                        ForEach(Array(items.enumerated()), id: \.element.key) { index, item in
                            sheetCard(item, id: "sheet-\(index)", heartID: "heart-\(index)")
                        }
                    }
                }
                .padding(28)
            }
        }
        .background(AppBackground())
        .toolbar(.hidden, for: .navigationBar)
        .overlay {
            if let pick = pickingFor {
                ModePicker(
                    modes: GameMode.available + (partsOK ? [.parts] : []),
                    onPick: { mode in
                        pickingFor = nil
                        router.go(.colouring(.new(themeID: pick.theme.id, sheetID: pick.sheet.id, mode: mode)))
                    },
                    onClose: { pickingFor = nil })
            }
        }
    }

    /// The folder's pictures, theme after theme in library order.
    private var items: [(theme: Theme, sheet: SheetInfo, key: String)] {
        library.themes.filter { theme -> Bool in
            if let themeID { return theme.id == themeID }
            return theme.group == group
        }
            .flatMap { theme in theme.sheets.map { (theme, $0, theme.id + "/" + $0.id) } }
    }

    private var favouriteItems: [(theme: Theme, sheet: SheetInfo, key: String)] {
        items.filter { favourites.contains(theme: $0.theme.id, sheet: $0.sheet.id) }
    }

    /// One picture card with its heart in the top right corner. The heart is a big target for a small finger.
    private func sheetCard(_ item: (theme: Theme, sheet: SheetInfo, key: String), id: String, heartID: String) -> some View {
        let isFavourite = favourites.contains(theme: item.theme.id, sheet: item.sheet.id)
        return ZStack(alignment: .topTrailing) {
            Button { Sound.tap.play(); open(theme: item.theme, sheet: item.sheet) } label: {
                ThumbView(url: item.theme.url(for: item.sheet.thumb))
                    .aspectRatio(4 / 3, contentMode: .fit)
                    .card()
            }
            .buttonStyle(PressableStyle())
            .accessibilityIdentifier(id)

            Button {
                Sound.tap.play()
                withAnimation(.spring(response: 0.3, dampingFraction: 0.5)) {
                    favourites.toggle(theme: item.theme.id, sheet: item.sheet.id)
                }
            } label: {
                Image(systemName: isFavourite ? "heart.fill" : "heart")
                    .font(.system(size: 26, weight: .bold))
                    .foregroundStyle(isFavourite ? Color.red : Color(white: 0.45))
                    .frame(width: 56, height: 56)
                    .background(Circle().fill(Color.white.opacity(0.92)))
                    .shadow(color: .black.opacity(0.18), radius: 3, y: 2)
                    .scaleEffect(isFavourite ? 1.08 : 1)
            }
            .buttonStyle(PressableStyle())
            .padding(10)
            .accessibilityIdentifier(heartID)
        }
    }

    private func open(theme: Theme, sheet: SheetInfo) {
        if GameMode.available.count == 1 {
            router.go(.colouring(.new(themeID: theme.id, sheetID: sheet.id, mode: GameMode.available[0])))
        } else {
            pickingFor = (theme, sheet)
            partsOK = PartsCheck.cached(theme: theme.id, sheet: sheet.id) ?? false
            let url = theme.url(for: sheet.image)
            Task {
                let ok = await PartsCheck.run(theme: theme.id, sheet: sheet.id, url: url)
                if pickingFor?.sheet.id == sheet.id && pickingFor?.theme.id == theme.id {
                    withAnimation(.spring(response: 0.35, dampingFraction: 0.7)) { partsOK = ok }
                }
            }
        }
    }
}

/// Big game icons: six for every sheet, a seventh (part game) on simple sheets.
struct ModePicker: View {
    let modes: [GameMode]
    let onPick: (GameMode) -> Void
    let onClose: () -> Void

    var body: some View {
        ZStack {
            Color.black.opacity(0.3).ignoresSafeArea().onTapGesture(perform: onClose)
            GeometryReader { geo in
                let spacing: CGFloat = 14
                // Room for the cards: screen width minus the outer margin and the white panel's padding.
                let avail = geo.size.width - 2 * 24 - 2 * 36
                let n = modes.count
                // One row when the cards stay at least 100 wide, otherwise two rows (portrait iPad).
                let oneRow = (avail - spacing * CGFloat(n - 1)) / CGFloat(n) >= 100
                let perRow = oneRow ? n : (n + 1) / 2
                let side = min(140, (avail - spacing * CGFloat(perRow - 1)) / CGFloat(perRow))
                let rows = oneRow ? [modes] : [Array(modes.prefix(perRow)), Array(modes.dropFirst(perRow))]
                VStack(spacing: 20) {
                    ForEach(0..<rows.count, id: \.self) { r in
                        HStack(spacing: spacing) {
                            ForEach(rows[r], id: \.self) { mode in
                                card(mode, side: side)
                            }
                        }
                    }
                }
                .padding(36)
                .background(RoundedRectangle(cornerRadius: 40).fill(Color.white))
                .frame(width: geo.size.width, height: geo.size.height)
            }
        }
    }

    private func card(_ mode: GameMode, side: CGFloat) -> some View {
        let accent = mode == .parts ? Color(red: 0.25, green: 0.6, blue: 0.95) : Color.purple
        return Button { Sound.tap.play(); onPick(mode) } label: {
            VStack(spacing: 8) {
                // A small example picture of what the game does (Balázs, 2026-12-14).
                ModePreview(mode: mode)
                    .padding(12)
                    .frame(width: side, height: side)
                    .background(RoundedRectangle(cornerRadius: 24, style: .continuous).fill(Color(white: 0.97)))
                    .overlay(RoundedRectangle(cornerRadius: 24, style: .continuous).stroke(accent, lineWidth: 4))
                Text(mode.label)
                    .font(.system(size: 15, weight: .semibold, design: .rounded))
                    .foregroundStyle(Color(white: 0.35))
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .frame(width: side)
            }
        }
        .buttonStyle(PressableStyle())
        .accessibilityIdentifier("mode-\(mode.rawValue)")
        .transition(.scale.combined(with: .opacity))
    }
}

/// Is a sheet simple enough for the part game? Worked out once per sheet, off the main thread, then kept.
enum PartsCheck {
    private static func key(_ theme: String, _ sheet: String) -> String { "parts.simple.v1.\(theme).\(sheet)" }

    static func cached(theme: String, sheet: String) -> Bool? {
        UserDefaults.standard.object(forKey: key(theme, sheet)) as? Bool
    }

    static func run(theme: String, sheet: String, url: URL) async -> Bool {
        if let known = cached(theme: theme, sheet: sheet) { return known }
        let path = url.path
        let ok = await Task.detached(priority: .userInitiated) { () -> Bool in
            guard let line = UIImage(contentsOfFile: path)?.cgImage,
                  let map = RegionMap.build(lineArt: line) else { return false }
            return map.bodyParts().isSimple
        }.value
        UserDefaults.standard.set(ok, forKey: key(theme, sheet))
        return ok
    }
}
