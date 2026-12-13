import SwiftUI

/// Start screen in sections: simple pictures, character pictures, pixel games, finished drawings.
/// Each section starts with a coloured icon only (the child cannot read); the title is for VoiceOver.
struct HomeView: View {
    @EnvironmentObject private var library: ThemeLibrary
    @EnvironmentObject private var store: ArtworkStore
    @EnvironmentObject private var router: Router
    @EnvironmentObject private var sync: ThemeSync
    @State private var showParent = false
    @State private var pickPaper = false
    @State private var stickers = StickerBook.count

    private let columns = [GridItem(.adaptive(minimum: 230), spacing: 24)]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 30) {
                themeSection(.basic, title: "Egyszerű rajzok", symbol: "scribble.variable",
                             colour: Color(red: 0.98, green: 0.55, blue: 0.25))
                section(title: "Tanulás", symbol: "graduationcap.fill", colour: Color(red: 0.90, green: 0.30, blue: 0.45)) {
                    learnCard(text: "123", kind: .numbers, id: "learn-numbers",
                              background: Color(red: 1.0, green: 0.88, blue: 0.70))
                    learnCard(text: "ABC", kind: .letters, id: "learn-letters",
                              background: Color(red: 0.80, green: 0.90, blue: 1.0))
                    stickerBookCard
                }
                themeSection(.characters, title: "Mesehősök", symbol: "sparkles",
                             colour: Color(red: 0.62, green: 0.35, blue: 0.90))
                section(title: "Pixel", symbol: "square.grid.3x3.fill", colour: Color(red: 0.25, green: 0.70, blue: 0.45)) {
                    pixelCard
                }
                section(title: "Rajzlap", symbol: "paintpalette.fill", colour: Color(red: 0.55, green: 0.40, blue: 0.85)) {
                    paperCard
                    scratchCard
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
        .overlay {
            if pickPaper {
                PaperPicker(onPick: { id in
                    pickPaper = false
                    router.go(.colouring(.new(themeID: BlankPaper.themeID, sheetID: id, mode: .free)))
                }, onClose: { pickPaper = false })
            }
        }
        .animation(.spring(response: 0.3, dampingFraction: 0.8), value: pickPaper)
        .onAppear { stickers = StickerBook.count }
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

    private func learnCard(text: String, kind: LearnKind, id: String, background: Color) -> some View {
        Button { Sound.tap.play(); router.go(.learn(kind)) } label: {
            ZStack {
                background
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
            .aspectRatio(4 / 3, contentMode: .fit)
            .card()
        }
        .buttonStyle(PressableStyle())
        .accessibilityIdentifier(id)
    }

    /// The sticker book: one sticker for each finished thing, with the number of stickers.
    private var stickerBookCard: some View {
        Button { Sound.tap.play(); router.go(.stickerBook) } label: {
            ZStack {
                Color(red: 1.0, green: 0.93, blue: 0.60)
                Image(systemName: "book.closed.fill")
                    .font(.system(size: 80, weight: .bold))
                    .foregroundStyle(Color(red: 0.95, green: 0.55, blue: 0.20))
                Text("\(stickers)")
                    .font(.system(size: 40, weight: .heavy, design: .rounded))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 16)
                    .background(Capsule().fill(Color.orange))
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
                    .padding(14)
                Image(systemName: "star.fill")
                    .font(.system(size: 34))
                    .foregroundStyle(.yellow)
                    .shadow(radius: 2)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                    .padding(14)
            }
            .aspectRatio(4 / 3, contentMode: .fit)
            .card()
        }
        .buttonStyle(PressableStyle())
        .accessibilityIdentifier("sticker-book")
    }

    /// Empty paper in a colour, for free drawing.
    private var paperCard: some View {
        Button { Sound.tap.play(); pickPaper = true } label: {
            ZStack {
                Color.white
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
            .aspectRatio(4 / 3, contentMode: .fit)
            .card()
        }
        .buttonStyle(PressableStyle())
        .accessibilityIdentifier("paper")
    }

    /// Scratch art: rub off the night sky to find a rainbow picture.
    private var scratchCard: some View {
        Button { Sound.tap.play(); router.go(.scratch) } label: {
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
            .aspectRatio(4 / 3, contentMode: .fit)
            .card()
        }
        .buttonStyle(PressableStyle())
        .accessibilityIdentifier("scratch")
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
