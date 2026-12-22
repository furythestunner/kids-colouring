import SwiftUI

/// What the parent is doing in the finished drawings. The home screen holds it, so the delete question covers the tabs too.
struct GalleryPicks {
    var selecting = false
    var selected: Set<UUID> = []
    var askDelete = false
}

/// The third tab of the home screen: her pictures, newest first. Tap one to keep colouring it.
/// "Kijelölés" lets the parent pick several pictures and delete them together.
struct GalleryView: View {
    @EnvironmentObject private var store: ArtworkStore
    @EnvironmentObject private var router: Router
    @Binding var picks: GalleryPicks

    private let columns = [GridItem(.adaptive(minimum: 210), spacing: 24)]

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 16) {
                Spacer()
                if !store.artworks.isEmpty {
                    if picks.selecting {
                        PillButton(symbol: "trash.fill", text: "Törlés (\(picks.selected.count))", color: Cartoon.delete) {
                            picks.askDelete = true
                        }
                        .disabled(picks.selected.isEmpty)
                        .accessibilityIdentifier("delete-selected")
                        PillButton(symbol: "xmark", text: "Mégse", color: .white) {
                            picks = GalleryPicks()
                        }
                        .accessibilityIdentifier("select-cancel")
                    } else {
                        PillButton(symbol: "checkmark.circle", text: "Kijelölés", color: Cartoon.back) {
                            picks.selecting = true
                        }
                        .accessibilityIdentifier("select")
                    }
                }
            }
            .padding(.horizontal, 28)
            .padding(.top, 18)
            .padding(.bottom, 14) // the list starts below the buttons, not under them
            .zIndex(1) // tiles scroll under the buttons, no hard clip edge

            if store.artworks.isEmpty {
                Spacer()
                Image("menu_gallery")
                    .resizable()
                    .scaledToFit()
                    .frame(maxWidth: 320)
                    .opacity(0.6)
                Spacer()
            } else {
                ScrollView {
                    LazyVGrid(columns: columns, spacing: 24) {
                        ForEach(Array(store.artworks.enumerated()), id: \.element.id) { index, art in
                            Button { Sound.tap.play(); tapped(art.id) } label: {
                                ThumbView(url: store.thumbURL(art.id), version: art.updated)
                                    .aspectRatio(4 / 3, contentMode: .fit)
                                    .tilePicture()
                                    .opacity(picks.selecting && !picks.selected.contains(art.id) ? 0.75 : 1)
                            }
                            .buttonStyle(.tile)
                            .overlay(
                                RoundedRectangle(cornerRadius: 26, style: .continuous)
                                    .strokeBorder(Cartoon.selected, lineWidth: 6)
                                    .padding(-5)
                                    .opacity(picks.selecting && picks.selected.contains(art.id) ? 1 : 0)
                            )
                            .accessibilityIdentifier("art-\(index)")
                        }
                    }
                    .padding(28)
                }
            .scrollClipDisabled()
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func tapped(_ id: UUID) {
        guard picks.selecting else {
            router.go(.colouring(.existing(id)))
            return
        }
        if picks.selected.contains(id) { picks.selected.remove(id) } else { picks.selected.insert(id) }
    }
}

/// The delete question in the app's own look: icons only, no system alert.
struct GalleryDeleteCheck: View {
    @EnvironmentObject private var store: ArtworkStore
    @Binding var picks: GalleryPicks

    var body: some View {
        ZStack {
            Cartoon.ink.opacity(0.42)
                .ignoresSafeArea()
                .onTapGesture { picks.askDelete = false }
            HStack(spacing: 40) {
                deleteButton(glyph: "fn_cancel", fill: .white, id: "clear-no", label: "Mégse") { picks.askDelete = false }
                deleteButton(glyph: "fn_trash", fill: Cartoon.delete, id: "delete-yes", label: "Törlés") {
                    Sound.clear.play()
                    store.delete(picks.selected)
                    picks = GalleryPicks()
                }
            }
            .padding(36)
            .cartoonPanel(radius: 28)
            .transition(.scale(scale: 0.7).combined(with: .opacity))
        }
    }

    private func deleteButton(glyph: String, fill: Color, id: String, label: String, action: @escaping () -> Void) -> some View {
        Button { if id != "delete-yes" { Sound.tap.play() }; action() } label: {
            Image(glyph).resizable().frame(width: 64, height: 64).frame(width: 96, height: 96)
        }
        .buttonStyle(CartoonButtonStyle(fill: fill, radius: 26, edge: 8))
        .accessibilityLabel(label)
        .accessibilityIdentifier(id)
    }
}

/// A pill button with an icon and a short word, for parent actions (cartoon look).
struct PillButton: View {
    let symbol: String
    let text: String
    let color: Color
    let action: () -> Void

    var body: some View {
        Button { Sound.tap.play(); action() } label: {
            HStack(spacing: 8) {
                IconGlyph(symbol: symbol, size: 36)
                Text(text)
            }
            .font(.fredoka(20, .bold))
            .foregroundStyle(Cartoon.ink)
            .padding(.horizontal, 22)
            .frame(height: 56)
        }
        .buttonStyle(CartoonButtonStyle(fill: color, radius: 28, edge: 6))
    }
}
