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
                        PillButton(symbol: "trash.fill", text: "Törlés (\(selected.count))", color: .red) {
                            askDelete = true
                        }
                        .disabled(selected.isEmpty)
                        .opacity(selected.isEmpty ? 0.5 : 1)
                        .accessibilityIdentifier("delete-selected")
                        PillButton(symbol: "xmark", text: "Mégse", color: .gray) {
                            selecting = false
                            selected = []
                        }
                        .accessibilityIdentifier("select-cancel")
                    } else {
                        PillButton(symbol: "checkmark.circle", text: "Kijelölés", color: .blue) {
                            selecting = true
                        }
                        .accessibilityIdentifier("select")
                    }
                }
                RoundIconButton(symbol: "chevron.backward") { router.back() }
                    .accessibilityIdentifier("back")
            }
            .padding(.horizontal, 28)
            .padding(.top, 20)
            .padding(.bottom, 14) // the list starts below the buttons, not under them
            .zIndex(1) // tiles scroll under the buttons, no hard clip edge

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
                            Button { Sound.tap.play(); tapped(art.id) } label: {
                                ThumbView(url: store.thumbURL(art.id), version: art.updated)
                                    .aspectRatio(4 / 3, contentMode: .fit)
                                    .card()
                                    .overlay(alignment: .topTrailing) {
                                        if selecting { mark(selected.contains(art.id)) }
                                    }
                                    .opacity(selecting && !selected.contains(art.id) ? 0.75 : 1)
                            }
                            .buttonStyle(PressableStyle())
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
        .alert("Törlöd a kijelölt \(selected.count) rajzot?", isPresented: $askDelete) {
            Button("Törlés", role: .destructive) {
                store.delete(selected)
                selected = []
                selecting = false
            }
            Button("Mégse", role: .cancel) {}
        } message: {
            Text("Ezt nem lehet visszavonni.")
        }
    }

    private func tapped(_ id: UUID) {
        guard selecting else {
            router.go(.colouring(.existing(id)))
            return
        }
        if selected.contains(id) { selected.remove(id) } else { selected.insert(id) }
    }

    private func mark(_ on: Bool) -> some View {
        Image(systemName: on ? "checkmark.circle.fill" : "circle")
            .font(.system(size: 40, weight: .bold))
            .foregroundStyle(on ? Color.blue : Color.white)
            .background(Circle().fill(on ? Color.white : Color.black.opacity(0.25)))
            .padding(12)
    }
}

/// A rounded button with an icon and a short word, for parent actions.
struct PillButton: View {
    let symbol: String
    let text: String
    let color: Color
    let action: () -> Void

    var body: some View {
        Button { Sound.tap.play(); action() } label: {
            HStack(spacing: 8) {
                Image(systemName: symbol)
                Text(text)
            }
            .font(.system(size: 20, weight: .bold, design: .rounded))
            .foregroundStyle(.white)
            .padding(.horizontal, 22)
            .frame(height: 56)
            .background(Capsule().fill(color))
            .shadow(color: .black.opacity(0.18), radius: 4, y: 3)
        }
        .buttonStyle(PressableStyle())
    }
}
