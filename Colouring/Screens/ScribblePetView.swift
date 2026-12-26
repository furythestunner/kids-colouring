import SwiftUI

/// "Firkalény": the child scribbles anything, pulls eyes, a mouth, legs, arms or horns onto it, and the green button
/// wakes it: it hops from the paper to a meadow and walks about there. A tap makes it jump and giggle. The pencil
/// button brings a new paper; the last five creatures stay in the meadow, also when the app was closed.
struct ScribblePetView: View {
    @EnvironmentObject private var router: Router
    @Environment(\.scenePhase) private var phase
    @StateObject private var model = ScribblePetModel()

    var body: some View {
        GeometryReader { geo in
            let layout = PetLayout(geo.size)
            ZStack(alignment: .topLeading) {
                AppBackground()
                ScribblePetBoard(model: model)
                if model.mode == .draw {
                    ForEach(ScribblePetModel.colours.indices, id: \.self) { i in
                        colourDot(i).position(layout.dots[i])
                    }
                    button("fn_undo", .white, "Visszavonás", "pet-undo") { Sound.undo.play(); model.undo() }
                        .disabled(!model.canUndo || model.carrying)
                        .position(layout.undo)
                    button("fn_trash", Cartoon.delete, "Törlés", "pet-clear") { Sound.clear.play(); model.clear() }
                        .disabled(model.drawing.isEmpty || model.carrying)
                        .position(layout.bin)
                    if model.body != nil {
                        button("fn_done", Cartoon.done, "Kész", "pet-done") { finish() }
                            .disabled(model.carrying)
                            .position(layout.done)
                    }
                } else {
                    button("tool_pencil", .white, "Új firka", "pet-new") { Sound.tap.play(); model.newPaper() }
                        .position(layout.done)
                }
                HStack {
                    Spacer()
                    RoundIconButton(symbol: "chevron.backward", fill: Cartoon.back, label: "Vissza") {
                        if !model.backToMeadow() { router.tapBack() }
                    }
                    .disabled(model.carrying)
                    .accessibilityIdentifier("back")
                }
                .padding(.horizontal, 28)
                .padding(.top, 20)
                if model.askClear { clearCheck }
            }
        }
        .animation(.spring(response: 0.3, dampingFraction: 0.8), value: model.askClear)
        .ignoresSafeArea()
        .toolbar(.hidden, for: .navigationBar)
        .onAppear {
            meadowSound(model.mode)
            if model.mode == .draw, model.drawing.isEmpty { Speech.say("Firkálj valamit! Aztán adj neki szemet és lábat!") }
        }
        .onChange(of: model.mode) { _, mode in meadowSound(mode) }
        .onChange(of: phase) { _, now in if now != .active { model.save() } }
        .onDisappear {
            model.save()
            Speech.stop()
            SoundBank.shared.background(.meadow, on: false)
        }
    }

    private func meadowSound(_ mode: ScribblePetModel.Mode) { SoundBank.shared.background(.meadow, on: mode != .draw) }

    /// The same question as before "clear all" on a drawing.
    private var clearCheck: some View {
        ZStack {
            Cartoon.ink.opacity(0.42)
                .onTapGesture { model.askClear = false }
            HStack(spacing: 40) {
                askButton("fn_cancel", .white, "Mégse", "pet-clear-no") {
                    Sound.tap.play()
                    model.askClear = false
                }
                askButton("fn_trash", Cartoon.delete, "Törlés", "pet-clear-yes") {
                    Sound.clear.play()
                    model.askClear = false
                    model.clearPets()
                }
            }
            .padding(36)
            .cartoonPanel(radius: 28)
            .transition(.scale(scale: 0.7).combined(with: .opacity))
        }
    }

    private func askButton(_ glyph: String, _ fill: Color, _ label: String, _ id: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(glyph).resizable().frame(width: 64, height: 64).frame(width: 96, height: 96)
        }
        .buttonStyle(CartoonButtonStyle(fill: fill, radius: 26, edge: 8))
        .accessibilityLabel(label)
        .accessibilityIdentifier(id)
    }

    private func finish() {
        guard model.mode == .draw else { return }
        PackSound.petWake.play(else: .wake)
        model.finish()
        Speech.praise(.drawing)
    }

    private func button(_ glyph: String, _ fill: Color, _ label: String, _ id: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(glyph).resizable().scaledToFit().frame(width: 50, height: 50).frame(width: 72, height: 72)
        }
        .buttonStyle(CartoonButtonStyle(fill: fill, radius: 24))
        .accessibilityLabel(label)
        .accessibilityIdentifier(id)
    }

    private func colourDot(_ i: Int) -> some View {
        let on = model.colour == ScribblePetModel.colours[i]
        return Button { Sound.colour.play(); model.colour = ScribblePetModel.colours[i] } label: {
            Circle()
                .fill(Color(rgb: ScribblePetModel.colours[i]))
                .overlay(Circle().strokeBorder(Cartoon.ink, lineWidth: 3.5))
                .frame(width: on ? 48 : 44, height: on ? 48 : 44)
                .background(Circle().fill(.white).padding(-7).overlay(Circle().stroke(Cartoon.ink, lineWidth: 4).padding(-7)).opacity(on ? 1 : 0))
                .frame(width: 66, height: 66)
                .contentShape(Circle())
        }
        .buttonStyle(PressableStyle())
        .accessibilityLabel("Szín \(i + 1)")
        .accessibilityAddTraits(on ? .isSelected : [])
        .accessibilityIdentifier("pet-colour-\(i)")
    }
}
