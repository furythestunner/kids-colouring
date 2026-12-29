import SwiftUI

/// The cards of the books that read themselves aloud: first the folders ("... kalandjai", `AudioBook.series`; Balázs,
/// 2026-12-29), then the books without one (the songs). On the home tab, and inside a folder (`BookSeriesView`).
struct AudioBookGrid: View {
    /// The folders to show, by title, and the books that lie beside them.
    let series: [String]
    let loose: [AudioBook]
    let all: [AudioBook]
    @EnvironmentObject private var router: Router

    /// The home tab: a folder for each series, in the order of its first book, and the books without a series.
    init(home books: [AudioBook]) {
        series = books.compactMap(\.series).reduce(into: []) { if !$0.contains($1) { $0.append($1) } }
        loose = books.filter { $0.series == nil }
        all = books
    }

    /// The books of one folder.
    init(books: [AudioBook], in name: String) {
        series = []
        loose = books.filter { $0.series == name }
        all = []
    }

    var body: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 280), spacing: 24)], spacing: 28) {
            ForEach(series, id: \.self, content: folder)
            ForEach(loose, content: card)
        }
    }

    /// One book: its first picture, with a speaker in the corner.
    private func card(_ book: AudioBook) -> some View {
        FolderCard(title: book.title, tint: HomeTab.stories.colour, id: "audio-book-\(book.id)",
                   action: { router.go(.audioBook(book.id)) }) {
            Color.clear
                .overlay { Image(uiImage: book.picture(0) ?? UIImage()).resizable().scaledToFill() }
                .clipped()
                .overlay(alignment: .topTrailing) {
                    IconGlyph(symbol: "speaker.wave.2.fill", size: 36)
                        .frame(width: 52, height: 52)
                        .background(Circle().fill(.white))
                        .overlay(Circle().strokeBorder(Cartoon.ink, lineWidth: 3))
                        .padding(10)
                }
        }
    }

    /// One folder: the first pictures of its books as a fanned pile, so it does not look like a single book.
    private func folder(_ name: String) -> some View {
        let covers = Array(all.filter { $0.series == name }.prefix(3))
        return FolderCard(title: name, tint: HomeTab.stories.colour, id: "book-series-\(name)",
                          action: { router.go(.bookSeries(name)) }) {
            GeometryReader { geo in
                let shape = RoundedRectangle(cornerRadius: 12, style: .continuous)
                ZStack {
                    ForEach(Array(covers.enumerated()), id: \.offset) { n, book in
                        let side = Double(n) - Double(covers.count - 1) / 2 // the pile stays in the middle
                        Image(uiImage: book.picture(0) ?? UIImage())
                            .resizable()
                            .aspectRatio(4 / 3, contentMode: .fit)
                            .clipShape(shape)
                            .overlay(shape.strokeBorder(Cartoon.ink, lineWidth: 3))
                            .frame(height: geo.size.height * 0.72)
                            .rotationEffect(.degrees(covers.count == 1 ? -3 : side * 7))
                            .offset(x: side * geo.size.width * 0.17)
                            .zIndex(Double(-n)) // the first book lies on top
                    }
                }
                .frame(width: geo.size.width, height: geo.size.height * 0.94)
            }
        }
    }
}

/// The books of one folder of the stories tab.
struct BookSeriesView: View {
    let name: String
    @EnvironmentObject private var router: Router
    @State private var books: [AudioBook] = []

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Spacer()
                RoundIconButton(symbol: "chevron.backward", fill: Cartoon.back, label: "Vissza") { router.tapBack() }
                    .accessibilityIdentifier("back")
            }
            .padding(.horizontal, 28)
            .padding(.top, 20)
            ScrollView {
                AudioBookGrid(books: books, in: name)
                    .padding(.horizontal, 34)
                    .padding(.vertical, 24)
            }
        }
        .background(AppBackground())
        .toolbar(.hidden, for: .navigationBar)
        .onAppear { books = AudioBook.all() }
    }
}
