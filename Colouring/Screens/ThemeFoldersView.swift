import SwiftUI

/// Folders inside the characters folder. `family == nil`: one folder per brand (e.g. "Disney") and one per
/// character theme without a brand. `family != nil`: one folder per character theme of that brand.
/// Each folder has a small title under it, like the home folders.
struct ThemeFoldersView: View {
    let family: String?
    @EnvironmentObject private var library: ThemeLibrary
    @EnvironmentObject private var router: Router

    private let tint = Color(red: 0.82, green: 0.72, blue: 1.0)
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

    /// Character themes, in library order.
    private var characterThemes: [Theme] {
        library.themes.filter { $0.group == .characters }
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
            .padding(.top, 100)
            .padding(.bottom, 40)
        }
        .background(AppBackground())
        .overlay(alignment: .topTrailing) {
            RoundIconButton(symbol: "chevron.backward") { router.back() }
                .accessibilityIdentifier("back")
                .padding(.horizontal, 28)
                .padding(.top, 20)
        }
        .toolbar(.hidden, for: .navigationBar)
    }

    @ViewBuilder
    private func card(for entry: Entry) -> some View {
        switch entry {
        case .brand(let name, let first):
            FolderCard(title: name, tint: tint, id: entry.id,
                       action: { router.go(.family(name)) }) {
                ThumbView(url: first.url(for: first.cover))
                    .padding(14)
            }
        case .theme(let theme):
            FolderCard(title: theme.name, tint: tint, id: entry.id,
                       action: { router.go(.theme(theme.id)) }) {
                ThumbView(url: theme.url(for: theme.cover))
                    .padding(14)
            }
        }
    }
}
