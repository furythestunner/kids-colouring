import SwiftUI

/// Her pictures, newest first. Tap one to keep colouring it.
/// "Kijelölés" lets the parent pick several pictures and delete them together.
struct GalleryView: View {
    @EnvironmentObject private var store: ArtworkStore
    @EnvironmentObject private var router: Router
    @State private var selecting = false
    @State private var selected: Set<UUID> = []
    @State private var askDelete = false

    private let columns = [GridItem(.adaptive(minimum: 210), spacing: 24)]

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 16) {
                Spacer()
                if !store.artworks.isEmpty {
                    if selecting {
                        PillButton(symbol: "trash.fill", text: "Törlés (\(selected.count))", color: Cartoon.delete) {
                            askDelete = true
                        }
                        .disabled(selected.isEmpty)
                        .accessibilityIdentifier("delete-selected")
                        PillButton(symbol: "xmark", text: "Mégse", color: .white) {
                            selecting = false
                            selected = []
                        }
                        .accessibilityIdentifier("select-cancel")
                    } else {
                        PillButton(symbol: "checkmark.circle", text: "Kijelölés", color: Cartoon.back) {
                            selecting = true
                        }
                        .accessibilityIdentifier("select")
                    }
                }
                RoundIconButton(symbol: "chevron.backward", fill: Cartoon.back, label: "Vissza") { router.back() }
                    .accessibilityIdentifier("back")
            }
            .padding(.horizontal, 28)
            .padding(.top, 20)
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
                                    .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
                                    .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).strokeBorder(Cartoon.ink, lineWidth: 3))
                                    .opacity(selecting && !selected.contains(art.id) ? 0.75 : 1)
                            }
                            .buttonStyle(.tile)
                            .overlay(
                                RoundedRectangle(cornerRadius: 26, style: .continuous)
                                    .strokeBorder(Cartoon.selected, lineWidth: 6)
                                    .padding(-5)
                                    .opacity(selecting && selected.contains(art.id) ? 1 : 0)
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
        .background(AppBackground())
        .toolbar(.hidden, for: .navigationBar)
        .overlay { if askDelete { deleteCheck } }
        .animation(.spring(response: 0.3, dampingFraction: 0.8), value: askDelete)
    }

    /// The delete question in the app's own look: icons only, no system alert.
    private var deleteCheck: some View {
        ZStack {
            Cartoon.ink.opacity(0.42)
                .ignoresSafeArea()
                .onTapGesture { askDelete = false }
            HStack(spacing: 40) {
                deleteButton(glyph: "fn_cancel", fill: .white, id: "clear-no", label: "Mégse") { askDelete = false }
                deleteButton(glyph: "fn_trash", fill: Cartoon.delete, id: "delete-yes", label: "Törlés") {
                    Sound.clear.play()
                    store.delete(selected)
                    selected = []
                    selecting = false
                    askDelete = false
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

    private func tapped(_ id: UUID) {
        guard selecting else {
            router.go(.colouring(.existing(id)))
            return
        }
        if selected.contains(id) { selected.remove(id) } else { selected.insert(id) }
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
