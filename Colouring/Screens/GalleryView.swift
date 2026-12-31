import SwiftUI

/// What the parent is doing in the finished drawings. The home screen holds it, so the delete question covers the tabs too.
struct GalleryPicks {
    var selecting = false
    var selected: Set<UUID> = []
    var askDelete = false
    /// The bin is open instead of the finished drawings.
    var bin = false

    /// Selecting is over; the same page stays.
    mutating func endSelecting() { self = GalleryPicks(bin: bin) }
}

/// The third tab of the home screen: her finished pictures (green "done"), newest first. Tap one to keep colouring it.
/// "Kijelölés" lets the parent pick several pictures and delete them together. The small bin button opens the drawings
/// she left unfinished; a tap takes one out again, and each goes by itself after 7 days in the bin.
struct GalleryView: View {
    @EnvironmentObject private var store: ArtworkStore
    @EnvironmentObject private var router: Router
    @EnvironmentObject private var library: ThemeLibrary
    @Binding var picks: GalleryPicks
    let takeFromBin: (UUID) -> Void

    private let columns = [GridItem(.adaptive(minimum: 210), spacing: 24)]

    var body: some View {
        let binned = store.binned(in: library)
        content(picks.bin ? binned : store.doneArtworks, binEmpty: binned.isEmpty)
    }

    private func content(_ pictures: [ArtworkMeta], binEmpty: Bool) -> some View {
        VStack(spacing: 0) {
            HStack(spacing: 16) {
                Spacer()
                if !pictures.isEmpty {
                    if picks.selecting {
                        PillButton(symbol: "trash.fill", text: "Törlés (\(picks.selected.count))", color: Cartoon.delete) {
                            picks.askDelete = true
                        }
                        .disabled(picks.selected.isEmpty)
                        .accessibilityIdentifier("delete-selected")
                        PillButton(symbol: "xmark", text: "Mégse", color: .white) {
                            picks.endSelecting()
                        }
                        .accessibilityIdentifier("select-cancel")
                    } else {
                        PillButton(symbol: "checkmark.circle", text: "Kijelölés", color: Cartoon.back) {
                            picks.selecting = true
                        }
                        .accessibilityIdentifier("select")
                    }
                }
                if picks.bin {
                    barButton("fn_back", fill: Cartoon.back, label: "Vissza a kész rajzokhoz", id: "bin-close") {
                        picks = GalleryPicks()
                    }
                } else if !binEmpty, !picks.selecting {
                    barButton("fn_trash", fill: .white, label: "Félbehagyott rajzok", id: "bin-open") {
                        picks = GalleryPicks(bin: true)
                    }
                }
            }
            .padding(.horizontal, 20) // in line with the cards of the other tabs
            .padding(.top, 18)
            .padding(.bottom, 14) // the list starts below the buttons, not under them

            if pictures.isEmpty {
                Spacer()
                Image(picks.bin ? "fn_trash" : "menu_gallery")
                    .resizable()
                    .scaledToFit()
                    .frame(maxWidth: 320)
                    .opacity(0.6)
                Spacer()
            } else {
                ScrollView {
                    LazyVGrid(columns: columns, spacing: 24) {
                        ForEach(Array(pictures.enumerated()), id: \.element.id) { index, art in
                            Button { tapped(art) } label: {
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
                            .overlay(alignment: .bottomTrailing) {
                                if picks.bin, ArtworkStore.hasSheet(art, in: library) { daysLeft(ArtworkStore.binDaysLeft(art.id)) }
                            }
                            .accessibilityIdentifier(picks.bin ? "bin-\(index)" : "art-\(index)")
                        }
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 28)
                    .padding(.bottom, 28 + HomeView.stripHeight)
                }
                .softEdges(HomeTab.gallery.page, top: 28)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func barButton(_ glyph: String, fill: Color, label: String, id: String, action: @escaping () -> Void) -> some View {
        Button { Sound.tap.play(); action() } label: {
            Image(glyph).resizable().frame(width: 40, height: 40).frame(width: 56, height: 56)
        }
        .buttonStyle(CartoonButtonStyle(fill: fill, radius: 20, edge: 6))
        .accessibilityLabel(label)
        .accessibilityIdentifier(id)
    }

    /// For the parent: how long the picture stays in the bin.
    private func daysLeft(_ days: Int) -> some View {
        Text("\(max(1, days)) nap")
            .font(.fredoka(17, .bold))
            .foregroundStyle(Cartoon.ink)
            .padding(.horizontal, 12)
            .padding(.vertical, 3)
            .background(Capsule().fill(Color.white))
            .overlay(Capsule().strokeBorder(Cartoon.ink, lineWidth: 3))
            .padding(10)
            .allowsHitTesting(false)
    }

    private func tapped(_ art: ArtworkMeta) {
        let id = art.id
        guard picks.selecting else {
            if !picks.bin {
                if let sound = SoundQuizItem.sound(forSheetID: art.sheetID) {
                    sound.play(else: .tap)
                } else {
                    Sound.tap.play()
                }
                router.go(.colouring(.existing(id)))
            } else if ArtworkStore.hasSheet(art, in: library) {
                Sound.tap.play()
                takeFromBin(id)
            } else {
                Sound.tap.play()
            }
            return
        }
        Sound.tap.play()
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
                    picks.endSelecting()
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
