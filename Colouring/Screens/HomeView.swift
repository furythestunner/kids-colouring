import SwiftUI

/// Start screen: one folder per category. A folder opens every drawing in it.
/// Each folder has a small title under it (for the parent; the child goes by the picture).
struct HomeView: View {
    @EnvironmentObject private var library: ThemeLibrary
    @EnvironmentObject private var store: ArtworkStore
    @EnvironmentObject private var router: Router
    @EnvironmentObject private var sync: ThemeSync
    @State private var showParent = false

    private let columns = [GridItem(.adaptive(minimum: 260), spacing: 36)]

    var body: some View {
        ScrollView {
            LazyVGrid(columns: columns, spacing: 36) {
                themeFolder(.basic, title: "Egyszerű rajzok", tint: Color(red: 1.0, green: 0.80, blue: 0.55))
                themeFolder(.characters, title: "Mesehősök", tint: Color(red: 0.82, green: 0.72, blue: 1.0))

                folder(title: "Pixel", tint: Color(red: 0.70, green: 0.90, blue: 0.75), id: "pixel",
                       action: { router.go(.pixelList) }) {
                    if let cover = PixelLibrary.all.first(where: { $0.id == "fox" }) ?? PixelLibrary.all.first {
                        PixelThumb(picture: cover, filled: Array(repeating: true, count: cover.cells.count))
                            .padding(26)
                    }
                }

                folder(title: "Kész rajzok", tint: Color(red: 0.55, green: 0.80, blue: 1.0), id: "gallery",
                       action: { router.go(.gallery) }) {
                    if let latest = store.artworks.first {
                        ThumbView(url: store.thumbURL(latest.id), version: latest.updated)
                            .padding(22)
                            .rotationEffect(.degrees(-3))
                    } else {
                        Image(systemName: "photo.on.rectangle.angled")
                            .font(.system(size: 70, weight: .bold))
                            .foregroundStyle(.white)
                            .shadow(radius: 4)
                    }
                }
            }
            .padding(40)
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

    /// A folder of themes; hidden when no theme belongs to the group. The cover is the first theme's cover.
    @ViewBuilder
    private func themeFolder(_ group: ThemeGroup, title: String, tint: Color) -> some View {
        if let first = library.themes.first(where: { $0.group == group }) {
            folder(title: title, tint: tint, id: "folder-\(group.rawValue)",
                   action: { router.go(.folder(group)) }) {
                ThumbView(url: first.url(for: first.cover))
                    .padding(14)
            }
        }
    }

    /// A card with two paper edges behind it (so it reads as a pile), a small title under it.
    private func folder<Cover: View>(title: String, tint: Color, id: String, action: @escaping () -> Void,
                                     @ViewBuilder cover: () -> Cover) -> some View {
        Button { Sound.tap.play(); action() } label: {
            VStack(spacing: 12) {
                ZStack {
                    RoundedRectangle(cornerRadius: 28, style: .continuous)
                        .fill(tint.opacity(0.55))
                        .rotationEffect(.degrees(-5))
                        .offset(x: -8, y: 6)
                    RoundedRectangle(cornerRadius: 28, style: .continuous)
                        .fill(tint.opacity(0.8))
                        .rotationEffect(.degrees(4))
                        .offset(x: 8, y: 4)
                    ZStack {
                        tint
                        cover()
                    }
                    .card()
                }
                .aspectRatio(4 / 3, contentMode: .fit)

                Text(title)
                    .font(.system(size: 20, weight: .heavy, design: .rounded))
                    .foregroundStyle(Color(white: 0.3))
            }
        }
        .buttonStyle(PressableStyle())
        .accessibilityIdentifier(id)
    }
}
