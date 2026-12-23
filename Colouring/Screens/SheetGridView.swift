import SwiftUI
import UIKit

/// Every picture of one home folder, theme after theme, for the game picked on the home screen.
/// Tapping a picture opens it in that game (no second choice).
struct SheetGridView: View {
    /// Either a whole home group (basic folder), one theme, or (both nil) the easy colour by number pictures.
    private let group: ThemeGroup?
    private let themeID: String?
    private let mode: GameMode

    init(group: ThemeGroup, mode: GameMode) {
        self.group = group
        self.themeID = nil
        self.mode = mode
    }

    init(themeID: String, mode: GameMode) {
        self.group = nil
        self.themeID = themeID
        self.mode = mode
    }

    /// The easy colour by number pictures of all themes (`EasyNumbers`).
    init() {
        self.group = nil
        self.themeID = nil
        self.mode = .numbers
    }

    private var easy: Bool { group == nil && themeID == nil }

    @EnvironmentObject private var library: ThemeLibrary
    @EnvironmentObject private var router: Router
    @EnvironmentObject private var favourites: Favourites
    /// Part game only: keys ("theme/sheet") of the sheets found simple enough so far.
    @State private var partsOK: Set<String> = []

    private let columns = [GridItem(.adaptive(minimum: 210), spacing: 24)]

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Spacer()
                RoundIconButton(symbol: "chevron.backward", fill: Cartoon.back, label: "Vissza") { router.tapBack() }
                    .accessibilityIdentifier("back")
            }
            .padding(.horizontal, 28)
            .padding(.top, 20)
            .padding(.bottom, 14) // the list starts below the buttons, not under them
            .zIndex(1) // tiles scroll under the buttons, no hard clip edge

            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    // Favourites row first: the hearted sheets of this folder (row ids "fav-sheet-n").
                    if !favouriteItems.isEmpty {
                        // The favourites band: dashed frame, a red heart circle at its start.
                        HStack(alignment: .center, spacing: 16) {
                            IconGlyph(symbol: "heart.fill", size: 38)
                                .frame(width: 54, height: 54)
                                .background(Circle().fill(Color.white))
                                .overlay(Circle().strokeBorder(Cartoon.ink, lineWidth: 3))
                            ScrollView(.horizontal, showsIndicators: false) {
                                HStack(spacing: 24) {
                                    ForEach(Array(favouriteItems.enumerated()), id: \.element.key) { index, item in
                                        sheetCard(item, id: "fav-sheet-\(index)", heartID: "fav-heart-\(index)")
                                            .frame(width: 230)
                                    }
                                }
                                .padding(.vertical, 18)
                                .padding(.horizontal, 14)
                            }
                            .accessibilityIdentifier("favourites-row")
                        }
                        .padding(.horizontal, 14)
                        .overlay(RoundedRectangle(cornerRadius: 28, style: .continuous)
                            .strokeBorder(Color(rgb: 0xBDB6CC), style: StrokeStyle(lineWidth: 3, dash: [10, 8])))
                        .padding(.vertical, 4)
                    }
                    LazyVGrid(columns: columns, spacing: 24) {
                        // Identifiers count across the whole folder: "sheet-0" is the folder's first picture.
                        ForEach(items, id: \.key) { item in
                            sheetCard(item, id: "sheet-\(item.index)", heartID: "heart-\(item.index)")
                        }
                    }
                }
                .padding(28)
            }
            .scrollClipDisabled()
        }
        .background(AppBackground())
        .toolbar(.hidden, for: .navigationBar)
        .task(id: mode) { await findPartsSheets() }
    }

    /// The folder's pictures, theme after theme in library order.
    private var allItems: [(theme: Theme, sheet: SheetInfo, key: String)] {
        if easy { return EasyNumbers.sheets(library: library).map { ($0.theme, $0.sheet, $0.theme.id + "/" + $0.sheet.id) } }
        return library.themes.filter { theme -> Bool in
            if let themeID { return theme.id == themeID }
            return theme.group == group
        }
            .flatMap { theme in theme.sheets.map { (theme, $0, theme.id + "/" + $0.id) } }
    }

    /// The pictures this game works on, each with its place in the whole folder (its identifier stays the same).
    private var items: [(index: Int, theme: Theme, sheet: SheetInfo, key: String)] {
        allItems.enumerated().compactMap { index, item -> (index: Int, theme: Theme, sheet: SheetInfo, key: String)? in
            guard SheetFilter.shows(mode, sheet: item.sheet, library: library) else { return nil }
            if mode == .parts && !partsOK.contains(item.key) { return nil }
            return (index: index, theme: item.theme, sheet: item.sheet, key: item.key)
        }
    }

    /// The part game fits simple sheets only: check them one by one off the main thread (answers are kept).
    private func findPartsSheets() async {
        guard mode == .parts else { return }
        let cached = Set(allItems.filter { PartsCheck.cached(theme: $0.theme, sheet: $0.sheet) == true }.map(\.key))
        if !cached.isEmpty { partsOK.formUnion(cached) }
        for item in allItems {
            guard !Task.isCancelled else { return }
            let ok = await PartsCheck.run(theme: item.theme, sheet: item.sheet)
            guard !Task.isCancelled else { return }
            if ok { withAnimation { _ = partsOK.insert(item.key) } }
        }
        // Nothing simple in this folder (e.g. a mosaic): do not leave a white page.
        if partsOK.isEmpty, !Task.isCancelled { router.back() }
    }

    private var favouriteItems: [(index: Int, theme: Theme, sheet: SheetInfo, key: String)] {
        items.filter { favourites.contains(theme: $0.theme.id, sheet: $0.sheet.id) }
    }

    /// One picture card with its heart in the top right corner. The heart is a big target for a small finger.
    private func sheetCard(_ item: (index: Int, theme: Theme, sheet: SheetInfo, key: String), id: String, heartID: String) -> some View {
        let isFavourite = favourites.contains(theme: item.theme.id, sheet: item.sheet.id)
        return ZStack(alignment: .topTrailing) {
            Button { Sound.tap.play(); open(theme: item.theme, sheet: item.sheet) } label: {
                ThumbView(url: item.theme.url(for: item.sheet.thumb))
                    .aspectRatio(4 / 3, contentMode: .fit)
                    .tilePicture()
            }
            .buttonStyle(.tile)
            .accessibilityIdentifier(id)

            HeartBadge(isOn: isFavourite) {
                withAnimation(.spring(response: 0.3, dampingFraction: 0.5)) {
                    favourites.toggle(theme: item.theme.id, sheet: item.sheet.id)
                }
            }
            .offset(x: 14, y: -14)
            .accessibilityIdentifier(heartID)
        }
    }

    private func open(theme: Theme, sheet: SheetInfo) {
        router.go(.colouring(.new(themeID: theme.id, sheetID: sheet.id, mode: mode, easy: easy)))
    }
}

/// Is a sheet simple enough for the part game? Worked out once per sheet, off the main thread, then kept.
enum PartsCheck {
    /// The sizes of the files the answer depends on are in the key (theme.json holds the colours), so an
    /// updated sheet is checked again.
    private static func key(_ theme: Theme, _ sheet: SheetInfo) -> String {
        let sizes = [sheet.image, sheet.barrier, "theme.json"].compactMap { $0 }.map { name -> String in
            let path = theme.url(for: name).path
            return String((try? FileManager.default.attributesOfItem(atPath: path))?[.size] as? Int ?? 0)
        }
        return "parts.simple.v2.\(theme.id).\(sheet.id).\(sizes.joined(separator: "-"))"
    }

    static func cached(theme: Theme, sheet: SheetInfo) -> Bool? {
        UserDefaults.standard.object(forKey: key(theme, sheet)) as? Bool
    }

    /// Checks the themes one by one, each until its first simple sheet (answers are kept), so busy themes
    /// (mosaic) drop out of the folder lists. `done` runs on the main actor after each theme.
    static func scan(themes: [Theme], done: @MainActor () -> Void) async {
        for theme in themes {
            guard !Task.isCancelled else { return }
            for sheet in theme.sheets {
                guard !Task.isCancelled else { return }
                if await run(theme: theme, sheet: sheet) { break }
            }
            await done()
        }
    }

    static func run(theme: Theme, sheet: SheetInfo) async -> Bool {
        if let known = cached(theme: theme, sheet: sheet) { return known }
        let path = theme.url(for: sheet.image).path
        let barrierPath = sheet.barrier.map { theme.url(for: $0).path }
        let colours = sheet.colours
        let ok = await Task.detached(priority: .userInitiated) { () -> Bool in
            guard let line = UIImage(contentsOfFile: path)?.cgImage,
                  // The same areas as in the game (barrier and joined hair), or the answer is about another picture.
                  let map = RegionMap.build(lineArt: line,
                                            barrier: barrierPath.flatMap { UIImage(contentsOfFile: $0)?.cgImage },
                                            sameColour: colours) else { return false }
            return map.bodyParts().isSimple
        }.value
        UserDefaults.standard.set(ok, forKey: key(theme, sheet))
        return ok
    }
}
