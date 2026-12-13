import SwiftUI

/// Start screen: one big card per theme, plus the gallery card. No text.
struct HomeView: View {
    @EnvironmentObject private var library: ThemeLibrary
    @EnvironmentObject private var store: ArtworkStore
    @EnvironmentObject private var router: Router
    @EnvironmentObject private var sync: ThemeSync
    @State private var showParent = false

    private let columns = [GridItem(.adaptive(minimum: 250), spacing: 28)]

    var body: some View {
        ScrollView {
            LazyVGrid(columns: columns, spacing: 28) {
                ForEach(library.themes) { theme in
                    Button { Sound.tap.play(); router.go(.theme(theme.id)) } label: {
                        ThumbView(url: theme.url(for: theme.cover))
                            .aspectRatio(4 / 3, contentMode: .fit)
                            .card()
                    }
                    .buttonStyle(PressableStyle())
                    .accessibilityIdentifier("theme-\(theme.id)")
                }

                Button { Sound.tap.play(); router.go(.pixelList) } label: {
                    ZStack {
                        Color(red: 0.70, green: 0.90, blue: 0.75)
                        if let heart = PixelLibrary.all.first {
                            PixelThumb(picture: heart, filled: Array(repeating: true, count: heart.cells.count))
                                .padding(30)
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

                Button { Sound.tap.play(); router.go(.gallery) } label: {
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
}
