import SwiftUI

/// Start screen in sections: simple pictures, character pictures, pixel games, finished drawings.
/// Each section starts with a coloured icon only (the child cannot read); the title is for VoiceOver.
struct HomeView: View {
    @EnvironmentObject private var library: ThemeLibrary
    @EnvironmentObject private var store: ArtworkStore
    @EnvironmentObject private var router: Router
    @EnvironmentObject private var sync: ThemeSync
    @State private var showParent = false

    private let columns = [GridItem(.adaptive(minimum: 230), spacing: 24)]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 30) {
                themeSection(.basic, title: "Egyszerű rajzok", symbol: "scribble.variable",
                             colour: Color(red: 0.98, green: 0.55, blue: 0.25))
                themeSection(.characters, title: "Mesehősök", symbol: "sparkles",
                             colour: Color(red: 0.62, green: 0.35, blue: 0.90))
                section(title: "Pixel", symbol: "square.grid.3x3.fill", colour: Color(red: 0.25, green: 0.70, blue: 0.45)) {
                    pixelCard
                }
                section(title: "Kész rajzok", symbol: "photo.on.rectangle.angled",
                        colour: Color(red: 0.25, green: 0.55, blue: 0.95)) {
                    ForEach(Array(store.artworks.prefix(7).enumerated()), id: \.element.id) { index, art in
                        Button { Sound.tap.play(); router.go(.colouring(.existing(art.id))) } label: {
                            ThumbView(url: store.thumbURL(art.id), version: art.updated)
                                .aspectRatio(4 / 3, contentMode: .fit)
                                .card()
                        }
                        .buttonStyle(PressableStyle())
                        .accessibilityIdentifier("recent-\(index)")
                    }
                    galleryCard
                }
            }
            .padding(32)
        }
        .background(AppBackground())
        .overlay(alignment: .bottomTrailing) {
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
        .fullScreenCover(isPresented: $showParent) {
            ParentGate(onClose: { showParent = false })
                .environmentObject(library)
                .environmentObject(sync)
        }
        .toolbar(.hidden, for: .navigationBar)
    }

    // MARK: Sections

    @ViewBuilder
    private func themeSection(_ group: ThemeGroup, title: String, symbol: String, colour: Color) -> some View {
        let themes = library.themes.filter { $0.group == group }
        if !themes.isEmpty {
            section(title: title, symbol: symbol, colour: colour) {
                ForEach(themes) { theme in
                    Button { Sound.tap.play(); router.go(.theme(theme.id)) } label: {
                        ThumbView(url: theme.url(for: theme.cover))
                            .aspectRatio(4 / 3, contentMode: .fit)
                            .card()
                    }
                    .buttonStyle(PressableStyle())
                    .accessibilityIdentifier("theme-\(theme.id)")
                }
            }
        }
    }

    private func section<Content: View>(title: String, symbol: String, colour: Color,
                                        @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            Image(systemName: symbol)
                .font(.system(size: 26, weight: .bold))
                .foregroundStyle(.white)
                .frame(width: 54, height: 54)
                .background(Circle().fill(colour))
                .shadow(color: .black.opacity(0.15), radius: 3, y: 2)
                .accessibilityLabel(title)
            LazyVGrid(columns: columns, spacing: 24) {
                content()
            }
        }
    }

    // MARK: Cards

    private var pixelCard: some View {
        Button { Sound.tap.play(); router.go(.pixelList) } label: {
            ZStack {
                Color(red: 0.70, green: 0.90, blue: 0.75)
                if let cover = PixelLibrary.all.first(where: { $0.id == "fox" }) ?? PixelLibrary.all.first {
                    PixelThumb(picture: cover, filled: Array(repeating: true, count: cover.cells.count))
                        .padding(26)
                }
                Image(systemName: "square.grid.3x3.fill")
                    .font(.system(size: 50, weight: .bold))
                    .foregroundStyle(.white)
                    .shadow(radius: 4)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
                    .padding(18)
            }
            .aspectRatio(4 / 3, contentMode: .fit)
            .card()
        }
        .buttonStyle(PressableStyle())
        .accessibilityIdentifier("pixel")
    }

    /// Opens the whole gallery (select, delete, save to Photos).
    private var galleryCard: some View {
        Button { Sound.tap.play(); router.go(.gallery) } label: {
            ZStack {
                Color(red: 0.55, green: 0.80, blue: 1.0)
                Image(systemName: "photo.on.rectangle.angled")
                    .font(.system(size: 70, weight: .bold))
                    .foregroundStyle(.white)
                    .shadow(radius: 4)
            }
            .aspectRatio(4 / 3, contentMode: .fit)
            .card()
        }
        .buttonStyle(PressableStyle())
        .accessibilityIdentifier("gallery")
    }
}
