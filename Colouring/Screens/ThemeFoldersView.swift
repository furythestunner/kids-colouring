import SwiftUI

/// Folders inside a home folder. Characters, `family == nil`: one folder per brand (e.g. "Disney") and one per
/// character theme without a brand. `family != nil`: one folder per character theme of that brand.
/// Simple drawings (`group == .basic`): one folder per topic (Háziállatok, Vadállatok, ...).
/// Each folder has a small title under it, like the home folders.
/// The cover of a folder is the most recognisable character of it (`Theme.coverSheets`).
struct ThemeFoldersView: View {
    var group: ThemeGroup = .characters
    let family: String?
    /// The game picked on the home screen; folders without a sheet for it are hidden.
    let mode: GameMode
    @EnvironmentObject private var library: ThemeLibrary
    @EnvironmentObject private var router: Router
    /// Part game: counts finished sheet checks, so the folder list updates when a theme turns out too busy.
    @State private var scanned = 0

    private var tint: Color {
        group.tint
    }
    private let columns = [GridItem(.adaptive(minimum: 260), spacing: 36)]

    private enum Entry: Identifiable {
        case brand(name: String, first: Theme)
        case theme(Theme)

        var id: String {
            switch self {
            case .brand(let name, _): return "family-\(name.lowercased())"
            case .theme(let theme): return "theme-\(theme.id)"
            }
        }
    }

    /// The themes of this home folder, in library order.
    private var characterThemes: [Theme] {
        _ = scanned
        return library.themes.filter { $0.group == group && SheetFilter.hasSheets(for: mode, theme: $0, library: library) }
    }

    /// The folders to show, in the library order of each folder's first theme.
    private var entries: [Entry] {
        if let family {
            return characterThemes.filter { $0.family == family }.map { Entry.theme($0) }
        }
        var result: [Entry] = []
        var seenBrands: Set<String> = []
        for theme in characterThemes {
            if let brand = theme.family {
                if seenBrands.insert(brand).inserted {
                    result.append(.brand(name: brand, first: theme))
                }
            } else {
                result.append(.theme(theme))
            }
        }
        return result
    }

    var body: some View {
        ScrollView {
            LazyVGrid(columns: columns, spacing: 36) {
                ForEach(entries) { entry in
                    card(for: entry)
                }
            }
            .padding(.horizontal, 40)
            .padding(.top, 116) // clear of the Back button and its edge
            .padding(.bottom, 40)
        }
        .background(AppBackground())
        .overlay(alignment: .topTrailing) {
            RoundIconButton(symbol: "chevron.backward", fill: Cartoon.back, label: "Vissza") { router.tapBack() }
                .accessibilityIdentifier("back")
                .padding(.horizontal, 28)
                .padding(.top, 20)
        }
        .toolbar(.hidden, for: .navigationBar)
        .task(id: mode) {
            guard mode == .parts else { return }
            await PartsCheck.scan(themes: library.themes.filter { $0.group == group }) { scanned += 1 }
            if entries.isEmpty, !Task.isCancelled { router.back() }
        }
    }

    @ViewBuilder
    private func card(for entry: Entry) -> some View {
        switch entry {
        case .brand(let name, let first):
            FolderCard(title: name, tint: tint, id: entry.id,
                       action: { router.go(.family(name, mode)) }) {
                let coverTheme = Theme.brandCoverTheme[name].flatMap { id in
                    library.themes.first { $0.id == id && $0.family == name }
                } ?? first
                ThumbView(url: coverTheme.url(for: coverTheme.coverFile))
            }
        case .theme(let theme):
            FolderCard(title: theme.name, tint: tint, id: entry.id,
                       action: { router.go(.theme(theme.id, mode)) }) {
                ThumbView(url: theme.url(for: theme.coverFile))
            }
        }
    }
}

/// Which sheets a game offers. Colour by number needs a colour map (the numbers follow the character's real
/// colours); while no sheet in the library has a map yet (nothing downloaded), every sheet stays.
/// The part game is checked per sheet in `SheetGridView`.
enum SheetFilter {
    static func shows(_ mode: GameMode, sheet: SheetInfo, library: ThemeLibrary) -> Bool {
        guard mode == .numbers else { return true }
        let anyMap = library.themes.contains { $0.sheets.contains { $0.colours?.isEmpty == false } }
        return !anyMap || sheet.colours?.isEmpty == false
    }

    static func hasSheets(for mode: GameMode, theme: Theme, library: ThemeLibrary) -> Bool {
        // Part game: a theme whose sheets were all found too busy (mosaic) has nothing to play with.
        if mode == .parts {
            return theme.sheets.contains { PartsCheck.cached(theme: theme, sheet: $0) != false }
        }
        return theme.sheets.contains { shows(mode, sheet: $0, library: library) }
    }
}

extension ThemeGroup {
    /// The folder colour of the group.
    var tint: Color {
        switch self {
        case .basic: return Color(red: 1.0, green: 0.80, blue: 0.55)
        case .characters: return Color(red: 0.82, green: 0.72, blue: 1.0)
        case .mascots: return Color(red: 0.66, green: 0.86, blue: 0.95)
        }
    }
}

/// After a game is picked on the home screen: the folders of pictures that game works on.
/// Folders have a small title under them, like the home folders.
struct ModeFoldersView: View {
    let mode: GameMode
    @EnvironmentObject private var library: ThemeLibrary
    @EnvironmentObject private var router: Router

    private let columns = [GridItem(.adaptive(minimum: 260), spacing: 36)]
    @State private var scanned = 0

    var body: some View {
        ScrollView {
            LazyVGrid(columns: columns, spacing: 36) {
                if mode == .numbers { easyFolder }
                if mode == .numbers { hiddenFolder }
                folder(.basic, title: "Egyszerű rajzok")
                folder(.characters, title: "Mesehősök")
                folder(.mascots, title: "Kabalák")
            }
            .padding(.horizontal, 40)
            .padding(.top, 116) // clear of the Back button and its edge
            .padding(.bottom, 40)
        }
        .background(AppBackground())
        .overlay(alignment: .topTrailing) {
            RoundIconButton(symbol: "chevron.backward", fill: Cartoon.back, label: "Vissza") { router.tapBack() }
                .accessibilityIdentifier("back")
                .padding(.horizontal, 28)
                .padding(.top, 20)
        }
        .toolbar(.hidden, for: .navigationBar)
        .task(id: mode) {
            guard mode == .parts else { return }
            await PartsCheck.scan(themes: library.themes) { scanned += 1 }
        }
    }

    /// Colour by number, first folder: pictures with at most 4 colours on big areas. The star is the "easy" sign of the Kirakó list.
    @ViewBuilder
    private var easyFolder: some View {
        if let first = EasyNumbers.sheets(library: library).first {
            FolderCard(title: "Könnyű képek", tint: Color(rgb: 0xCDEFC9), id: "folder-easy",
                       action: { router.go(.easyNumbers) }) {
                ThumbView(url: first.theme.url(for: first.sheet.thumb))
                    .overlay(alignment: .topLeading) { IconGlyph(symbol: "star.fill", size: 48).padding(12) }
            }
        }
    }

    /// Colour by number, second folder: mosaics that show their picture only when they are coloured.
    @ViewBuilder
    private var hiddenFolder: some View {
        if let theme = library.hiddenPictures.first {
            FolderCard(title: theme.name, tint: Color(rgb: 0xFFE08A), id: "folder-hidden",
                       action: { router.go(.theme(theme.id, .numbers)) }) {
                ThumbView(url: theme.url(for: theme.coverFile))
            }
        }
    }

    /// A folder of themes; hidden when no theme in the group has a sheet for this game. The cover is the first theme's cover
    /// (Mesehősök: the Disney brand cover, see `Theme.brandCoverTheme`). Kabalák has one theme, so it opens the sheets at once.
    @ViewBuilder
    private func folder(_ group: ThemeGroup, title: String) -> some View {
        let shown = library.themes.filter { _ in scanned >= 0 }.filter { $0.group == group && SheetFilter.hasSheets(for: mode, theme: $0, library: library) }
        let preferred = Theme.brandCoverTheme.values.compactMap { id in shown.first { $0.id == id } }.first
        if let first = preferred ?? shown.first {
            FolderCard(title: title, tint: group.tint, id: "folder-\(group.rawValue)",
                       action: { router.go(group == .mascots && shown.count == 1 ? .theme(first.id, mode) : .folder(group, mode)) }) {
                ThumbView(url: first.url(for: first.coverFile))
            }
        }
    }
}
