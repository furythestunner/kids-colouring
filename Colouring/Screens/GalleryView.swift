import SwiftUI

/// Her pictures, newest first. Tap one to keep colouring it.
struct GalleryView: View {
    @EnvironmentObject private var store: ArtworkStore
    @EnvironmentObject private var router: Router

    private let columns = [GridItem(.adaptive(minimum: 210), spacing: 24)]

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                RoundIconButton(symbol: "chevron.backward") { router.back() }
                    .accessibilityIdentifier("back")
                Spacer()
            }
            .padding(.horizontal, 28)
            .padding(.top, 20)

            if store.artworks.isEmpty {
                Spacer()
                Image(systemName: "photo.on.rectangle.angled")
                    .font(.system(size: 120, weight: .bold))
                    .foregroundStyle(.white.opacity(0.8))
                Spacer()
            } else {
                ScrollView {
                    LazyVGrid(columns: columns, spacing: 24) {
                        ForEach(Array(store.artworks.enumerated()), id: \.element.id) { index, art in
                            Button { router.go(.colouring(.existing(art.id))) } label: {
                                ThumbView(url: store.thumbURL(art.id), version: art.updated)
                                    .aspectRatio(4 / 3, contentMode: .fit)
                                    .card()
                            }
                            .buttonStyle(PressableStyle())
                            .accessibilityIdentifier("art-\(index)")
                        }
                    }
                    .padding(28)
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(AppBackground())
        .toolbar(.hidden, for: .navigationBar)
    }
}
