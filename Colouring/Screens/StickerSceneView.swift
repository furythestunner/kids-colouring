import SwiftUI

/// "Matricás jelenet": an empty background (forest, sea or room) and the child's own finished drawings, cut out like
/// stickers. She pulls a figure up from the tray (or taps it), moves it with one finger and scales it with two. The
/// figure touched last has three buttons: smaller, mirror, bigger. Pulled back to the tray it is gone from the scene.
/// Each background keeps its figures; the bin empties the one on the screen, after a question. The green "done" starts a party, and the scene goes to Kész rajzok.
struct StickerSceneView: View {
    @EnvironmentObject private var router: Router
    @EnvironmentObject private var store: ArtworkStore
    @EnvironmentObject private var library: ThemeLibrary
    @StateObject private var model = StickerSceneModel()
    @State private var party: Celebration?
    @State private var dragging = false
    @State private var askClear = false

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .topLeading) {
                Image("scene_\(StickerSceneModel.backgrounds[model.background].name)_\(geo.size.width > geo.size.height ? "land" : "port")")
                    .resizable()
                    .scaledToFill()
                    .frame(width: geo.size.width, height: geo.size.height, alignment: .bottom)
                    .clipped()
                    .accessibilityHidden(true)
                StickerBoard(model: model, figures: model.figures, images: model.images, tray: model.tray, selected: model.selected,
                             dancing: model.dancing, dragging: $dragging)
                if party == nil {
                    HStack(spacing: 14) {
                        ForEach(StickerSceneModel.backgrounds.indices, id: \.self, content: backgroundButton)
                        Spacer()
                        if !model.figures.isEmpty {
                            RoundIconButton(symbol: "trash.fill", fill: Cartoon.delete, label: "Mind törlése") { askClear = true }
                                .accessibilityIdentifier("scene-clear")
                        }
                        RoundIconButton(symbol: "chevron.backward", fill: Cartoon.back, label: "Vissza") { router.tapBack() }
                            .accessibilityIdentifier("back")
                    }
                    .padding(.horizontal, 28)
                    .padding(.top, 20)
                    RoundIconButton(symbol: "checkmark.circle", fill: Cartoon.done, label: "Kész") { finish() }
                        .disabled(!model.ready)
                        .accessibilityIdentifier("scene-done")
                        .position(x: geo.size.width - 60, y: geo.size.height - 82)
                    if !dragging, let figure = model.figures.first(where: { $0.id == model.selected }),
                       let box = model.frame(figure, in: geo.size) {
                        tools(figure.id, geo.size).position(toolPlace(box, in: geo.size))
                    }
                }
                if askClear { clearCheck.frame(width: geo.size.width, height: geo.size.height) }
                if let party {
                    CelebrationOverlay(party: party) {
                        guard self.party?.id == party.id else { return }
                        self.party = nil
                        model.dancing = false
                    }
                    .id(party.id)
                }
            }
        }
        .ignoresSafeArea()
        .animation(.spring(response: 0.3, dampingFraction: 0.8), value: askClear)
        .toolbar(.hidden, for: .navigationBar)
        .onAppear {
            model.start(store: store, library: library)
            backgroundSound(model.background)
        }
        .onChange(of: model.background) { _, n in backgroundSound(n) }
        .onDisappear {
            model.save()
            Speech.stop()
            backgroundSound(nil)
        }
    }

    /// The quiet sound of the background on the screen: forest, sea or room.
    private func backgroundSound(_ n: Int?) {
        for (i, sound) in [PackSound.forest, .sea, .room].enumerated() { SoundBank.shared.background(sound, on: i == n) }
    }

    private func backgroundButton(_ i: Int) -> some View {
        let on = model.background == i
        return Button { Sound.tap.play(); model.show(i) } label: {
            Image("scene_\(StickerSceneModel.backgrounds[i].name)_thumb")
                .resizable()
                .frame(width: 98, height: 66)
                .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                .padding(on ? 6 : 3)
        }
        .buttonStyle(CartoonButtonStyle(fill: on ? Cartoon.selected : .white, radius: 21, selected: on))
        .accessibilityLabel(StickerSceneModel.backgrounds[i].label)
        .accessibilityAddTraits(on ? .isSelected : [])
        .accessibilityIdentifier("scene-background-\(i)")
    }

    // MARK: Start again

    /// The same question as before "clear all" on a drawing.
    private var clearCheck: some View {
        ZStack {
            Cartoon.ink.opacity(0.42)
                .onTapGesture { askClear = false }
            HStack(spacing: 40) {
                clearButton("fn_cancel", .white, "Mégse", "scene-clear-no") {
                    Sound.tap.play()
                    askClear = false
                }
                clearButton("fn_trash", Cartoon.delete, "Törlés", "scene-clear-yes") {
                    Sound.clear.play()
                    askClear = false
                    model.clear()
                }
            }
            .padding(36)
            .cartoonPanel(radius: 28)
            .transition(.scale(scale: 0.7).combined(with: .opacity))
        }
    }

    private func clearButton(_ glyph: String, _ fill: Color, _ label: String, _ id: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(glyph).resizable().frame(width: 64, height: 64).frame(width: 96, height: 96)
        }
        .buttonStyle(CartoonButtonStyle(fill: fill, radius: 26, edge: 8))
        .accessibilityLabel(label)
        .accessibilityIdentifier(id)
    }

    // MARK: The buttons of the selected figure

    private static let toolSize = CGSize(width: 212, height: 66)

    /// Above the figure; under its feet when there is no room above.
    private func toolPlace(_ box: CGRect, in size: CGSize) -> CGPoint {
        let half = Self.toolSize.width / 2
        let x = min(max(box.midX, half + 16), size.width - half - 16)
        var y = box.minY - 50
        if y < 142 { y = min(box.maxY + 46, size.height - StickerSceneModel.trayZone - 46) }
        return CGPoint(x: x, y: max(y, 142))
    }

    private func tools(_ id: UUID, _ size: CGSize) -> some View {
        HStack(spacing: 16) {
            toolButton("fn_minus", "Kisebb", "scene-smaller") { model.resize(id, by: 1 / 1.22, in: size) }
            toolButton("fn_mirror", "Tükrözés", "scene-flip") { model.flip(id) }
            toolButton("fn_plus", "Nagyobb", "scene-bigger") { model.resize(id, by: 1.22, in: size) }
        }
        .frame(width: Self.toolSize.width, height: Self.toolSize.height)
    }

    private func toolButton(_ glyph: String, _ label: String, _ id: String, action: @escaping () -> Void) -> some View {
        Button { Sound.tap.play(); action() } label: {
            Image(glyph).resizable().frame(width: 38, height: 38).frame(width: 60, height: 60)
        }
        .buttonStyle(CartoonButtonStyle(fill: .white, radius: 30))
        .accessibilityLabel(label)
        .accessibilityIdentifier(id)
    }

    // MARK: Done

    private func finish() {
        guard party == nil, model.ready else { return }
        model.selected = nil
        model.save()
        model.keepPicture(in: store)
        model.dancing = true
        party = Celebration.random()
        Sound.fanfare.play()
        Speech.praise(.drawing, interrupt: false)
    }
}
