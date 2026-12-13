import SwiftUI

/// Start screen: one big card per theme, plus the gallery card. No text.
struct HomeView: View {
    @EnvironmentObject private var library: ThemeLibrary
    @EnvironmentObject private var store: ArtworkStore
    @EnvironmentObject private var router: Router

    private let columns = [GridItem(.adaptive(minimum: 250), spacing: 28)]

    var body: some View {
        ScrollView {
            LazyVGrid(columns: columns, spacing: 28) {
                ForEach(library.themes) { theme in
                    Button { router.go(.theme(theme.id)) } label: {
                        ThumbView(url: theme.url(for: theme.cover))
                            .aspectRatio(4 / 3, contentMode: .fit)
                            .card()
                    }
                    .buttonStyle(PressableStyle())
                    .accessibilityIdentifier("theme-\(theme.id)")
                }

                Button { router.go(.gallery) } label: {
                    ZStack {
                        Color(red: 0.55, green: 0.80, blue: 1.0)
                        if let latest = store.artworks.first {
                            ThumbView(url: store.thumbURL(latest.id), version: latest.updated)
                                .padding(26)
                                .rotationEffect(.degrees(-4))
                        }
                        Image(systemName: "photo.on.rectangle.angled")
                            .font(.system(size: 54, weight: .bold))
                            .foregroundStyle(.white)
                            .shadow(radius: 4)
                            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
                            .padding(18)
                    }
                    .aspectRatio(4 / 3, contentMode: .fit)
                    .card()
                }
                .buttonStyle(PressableStyle())
                .accessibilityIdentifier("gallery")
            }
            .padding(36)
        }
        .background(AppBackground())
        .toolbar(.hidden, for: .navigationBar)
    }
}
