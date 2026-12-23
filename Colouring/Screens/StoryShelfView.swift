import SwiftUI

/// The shelf of "Mese": eight picture books, only their covers (the child cannot read). A tap opens the book.
struct StoryShelfView: View {
    @EnvironmentObject private var router: Router
    /// What the child coloured in each book, by its id. Read again every time the shelf comes back.
    @State private var own: [String: [String: UInt32]] = [:]

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Spacer()
                RoundIconButton(symbol: "chevron.backward", fill: Cartoon.back, label: "Vissza") { router.tapBack() }
                    .accessibilityIdentifier("back")
            }
            .padding(.horizontal, 28)
            .padding(.top, 20)
            GeometryReader { geo in
                // Four books in a row on a lying iPad, two on a standing one, as big as fits: no scrolling.
                let columns = geo.size.width >= geo.size.height ? 4 : 2
                let rows = (Story.all.count + columns - 1) / columns
                let gap: CGFloat = 34
                let widest = (geo.size.width - 56 - gap * CGFloat(columns - 1)) / CGFloat(columns)
                let highest = (geo.size.height - 48 - gap * CGFloat(rows - 1)) / CGFloat(rows)
                let width = max(120, min(widest, highest * BookCover.ratio))
                VStack(spacing: gap) {
                    ForEach(0..<rows, id: \.self) { row in
                        HStack(spacing: gap) {
                            ForEach(Story.all.dropFirst(row * columns).prefix(columns)) { story in
                                Button { Sound.tap.play(); router.go(.story(story.id)) } label: {
                                    BookCover(story: story, own: own[story.id] ?? [:]).frame(width: width, height: width / BookCover.ratio)
                                }
                                .buttonStyle(PressableStyle())
                                .accessibilityLabel(story.title)
                                .accessibilityValue("\(own[story.id]?.count ?? 0)")
                                .accessibilityIdentifier("story-book-\(story.id)")
                            }
                        }
                    }
                }
                .frame(width: geo.size.width, height: geo.size.height)
            }
        }
        .background(AppBackground())
        .onAppear { own = Dictionary(uniqueKeysWithValues: Story.all.map { ($0.id, StoryProgress.latest($0)) }) }
        .toolbar(.hidden, for: .navigationBar)
    }
}

/// A closed book: a coloured cover with a spine on the left and one page of the story on it.
/// The page has the child's own colours; a part not coloured yet has the colour of the book.
private struct BookCover: View {
    let story: Story
    let own: [String: UInt32]

    /// Width to height of the whole book.
    static let ratio: CGFloat = 1.32
    private static let covers: [UInt32] = [0xB99AE6, 0x79B4EC, 0x9AD493, 0xF9AE62, 0xEF7C78, 0x79C9C0, 0xF9B9CB, 0xFBD562]

    private var colour: Color {
        let n = Story.all.firstIndex { $0.id == story.id } ?? 0
        return Color(rgb: Self.covers[n % Self.covers.count])
    }

    var body: some View {
        let book = UnevenRoundedRectangle(topLeadingRadius: 10, bottomLeadingRadius: 10, bottomTrailingRadius: 22, topTrailingRadius: 22, style: .continuous)
        let window = RoundedRectangle(cornerRadius: 14, style: .continuous)
        ZStack {
            // The pages under the cover, then the cover.
            book.fill(Cartoon.ink).offset(x: 5, y: 9)
            book.fill(colour)
            HStack(spacing: 0) {
                Color.black.opacity(0.12).frame(width: 18)
                Cartoon.ink.opacity(0.6).frame(width: 2.5)
                Spacer(minLength: 0)
            }
            .clipShape(book)
            StoryPageView(page: story.pages[story.cover], colours: story.colours.mapValues(\.value).merging(own) { $1 }, done: true, cover: true)
                .clipShape(window)
                .overlay(window.strokeBorder(Cartoon.ink, lineWidth: 3))
                .padding(EdgeInsets(top: 13, leading: 32, bottom: 13, trailing: 13))
            book.strokeBorder(Cartoon.ink, lineWidth: 3.5)
        }
        .contentShape(book)
    }
}
