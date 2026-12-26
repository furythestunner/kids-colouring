import SpriteKit
import SwiftUI

/// "Akvárium": the sea animals she coloured swim in a tank. A finger held in the water calls them, the jar feeds them, a tap
/// on one makes it turn or jump. The fish button opens the tray: the brush offers the white sheets, and a tap on a drawing
/// lets it into the water or out of it. A finished animal drops into the water by itself.
struct AquariumView: View {
    @EnvironmentObject private var router: Router
    @EnvironmentObject private var store: ArtworkStore
    @EnvironmentObject private var library: ThemeLibrary
    @StateObject private var model = AquariumModel()
    @State private var trayOpen = false
    /// The tray shows the white sheets instead of her drawings.
    @State private var choosing = false
    /// false while the drawing screen is over this one: a finished animal waits until the child is back and sees it drop in.
    @State private var showing = false

    var body: some View {
        ZStack(alignment: .topTrailing) {
            AquariumWater(scene: model.scene)
            RoundIconButton(symbol: "chevron.backward", fill: Cartoon.back, label: "Vissza") { router.tapBack() }
                .accessibilityIdentifier("back")
                .padding(.trailing, 28)
                .padding(.top, 20)
            HStack(alignment: .bottom, spacing: 20) {
                if trayOpen {
                    tray.transition(.move(edge: .bottom).combined(with: .opacity))
                } else {
                    bigButton("fn_food", Cartoon.sound, "Etetés", "aquarium-food") { model.scene.feed() }
                    Spacer()
                }
                bigButton("obj_fish", Cartoon.selected, "Rajzaim", "aquarium-mine") {
                    choosing = model.drawings.isEmpty // nothing of hers yet: the white sheets at once
                    withAnimation(.easeOut(duration: 0.25)) { trayOpen.toggle() }
                }
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 26)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
        }
        .ignoresSafeArea()
        .toolbar(.hidden, for: .navigationBar)
        .onAppear {
            showing = true
            model.scene.onWhite = { sheet in open(sheet) }
            model.scene.isPaused = false
            SoundBank.shared.background(.water, on: true)
            model.start(store: store, library: library)
        }
        .onChange(of: store.artworks) { if showing { model.start(store: store, library: library) } }
        .onDisappear {
            showing = false
            model.scene.isPaused = true
            SoundBank.shared.background(.water, on: false)
            model.scene.onWhite = nil // it holds this view, and so the whole water
        }
    }

    private func bigButton(_ glyph: String, _ fill: Color, _ label: String, _ id: String, action: @escaping () -> Void) -> some View {
        Button { Sound.tap.play(); action() } label: {
            Image(glyph).resizable().scaledToFit().frame(width: 78, height: 78).frame(width: 104, height: 104)
        }
        .buttonStyle(CartoonButtonStyle(fill: fill, radius: 32))
        .accessibilityLabel(label)
        .accessibilityIdentifier(id)
    }

    /// The drawing screen; paint stays inside the lines. The green "done" steps back here at once: no letter card, no party
    /// (Balázs, 2026-12-23).
    private func open(_ sheet: String) {
        trayOpen = false
        choosing = false
        router.go(.colouring(.new(themeID: SeaAnimal.themeID, sheetID: sheet, mode: .assisted, quiet: true)))
    }

    // MARK: Tray

    private var tray: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            LazyHStack(spacing: 10) {
                Button { Sound.tap.play(); choosing.toggle() } label: {
                    Image("tool_brush").resizable().scaledToFit().frame(width: 72, height: 72).frame(width: 106, height: 90)
                }
                .buttonStyle(CartoonButtonStyle(fill: choosing ? Cartoon.selected : Color(rgb: 0xFFE58A), radius: 20))
                .accessibilityLabel("Új állat")
                .accessibilityIdentifier("aquarium-new")
                if choosing {
                    ForEach(SeaAnimal.all, id: \.sheet) { animal in
                        if let theme = library.theme(id: SeaAnimal.themeID), let sheet = theme.sheet(id: animal.sheet) {
                            Button { Sound.tap.play(); open(sheet.id) } label: {
                                ThumbView(url: theme.url(for: sheet.thumb))
                                    .frame(width: 112, height: 92)
                                    .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                                    .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous)
                                        .strokeBorder(Cartoon.ink.opacity(0.35), lineWidth: 2))
                            }
                            .buttonStyle(PressableStyle())
                            .accessibilityLabel(animal.label)
                            .accessibilityIdentifier("aquarium-sheet-\(animal.sheet)")
                        }
                    }
                } else {
                    ForEach(Array(model.drawings.enumerated()), id: \.element.id) { n, drawing in
                        let inWater = model.wet.contains(drawing.id)
                        Button {
                            Sound.sticker.play()
                            model.toggle(drawing)
                        } label: {
                            TrayAnimal(job: drawing.job, inWater: inWater)
                        }
                        .buttonStyle(PressableStyle())
                        .accessibilityLabel(drawing.animal.label)
                        .accessibilityValue(inWater ? "in" : "out")
                        .accessibilityIdentifier("aquarium-drawing-\(n)")
                    }
                }
            }
            .padding(.horizontal, 14)
        }
        .frame(height: 118)
        .background(Color(rgb: 0xFFFDF8))
        .clipShape(RoundedRectangle(cornerRadius: 30, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 30, style: .continuous).strokeBorder(Cartoon.ink, lineWidth: 3))
    }
}

/// One of her drawings in the tray; only its grey shadow while it is in the water.
private struct TrayAnimal: View {
    let job: FigureCut.Job
    let inWater: Bool
    @State private var image: UIImage?

    var body: some View {
        ZStack {
            Color(rgb: 0xE4F4FB)
            if let image {
                Image(uiImage: image)
                    .renderingMode(inWater ? .template : .original)
                    .resizable()
                    .scaledToFit()
                    .foregroundStyle(Cartoon.ink.opacity(0.16))
                    .padding(7)
            }
        }
        .frame(width: 112, height: 92)
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .task(id: job.key) {
            guard let whole = await FigureCut.picture(job) else { return }
            let k = min(1, 220 / max(whole.size.width, whole.size.height, 1))
            image = await whole.byPreparingThumbnail(ofSize: CGSize(width: whole.size.width * k, height: whole.size.height * k)) ?? whole
        }
    }
}

// MARK: Water

private struct AquariumWater: UIViewRepresentable {
    let scene: AquariumScene

    func makeUIView(context: Context) -> AquariumSceneView {
        let view = AquariumSceneView(frame: .zero)
        view.water = scene
        view.ignoresSiblingOrder = true
        view.isAccessibilityElement = true
        view.accessibilityIdentifier = "aquarium-water"
        view.accessibilityLabel = "Akvárium"
        return view
    }

    func updateUIView(_ view: AquariumSceneView, context: Context) {}
}

private final class AquariumSceneView: SKView {
    var water: AquariumScene?

    override func layoutSubviews() {
        super.layoutSubviews()
        guard let water, bounds.width > 1, bounds.height > 1 else { return }
        // The same animals, as big, on every iPad: the short side is always 768.
        let k = 768 / min(bounds.width, bounds.height)
        let size = CGSize(width: bounds.width * k, height: bounds.height * k)
        if water.size != size { water.size = size }
        if water.view !== self { presentScene(water) }
    }

    /// For the screen test: how many animals, how many flakes, and if they are still white.
    override var accessibilityValue: String? {
        get { water?.state }
        set {}
    }
}
