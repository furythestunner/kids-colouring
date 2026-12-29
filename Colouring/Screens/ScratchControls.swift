import SwiftUI

/// The five tools of the scratch game: in a column on a lying iPad, in a row on a standing one.
struct ScratchTools: View {
    let wide: Bool
    @AppStorage(ScratchSettings.toolKey) private var toolName = ScratchTool.night.rawValue

    var body: some View {
        let around = wide ? AnyLayout(VStackLayout(spacing: 16)) : AnyLayout(HStackLayout(spacing: 16))
        around { ForEach(ScratchTool.allCases, content: button) }
    }

    private func button(_ t: ScratchTool) -> some View {
        let on = toolName == t.rawValue
        return Button {
            guard !on else { return }
            toolName = t.rawValue
            if !Sound.rub(t, hold: 0.6) { Sound.tap.play() }
        } label: {
            Image(t.icon)
                .resizable()
                .scaledToFit()
                .frame(width: 58, height: 58)
                .frame(width: 74, height: 74)
        }
        .buttonStyle(CartoonButtonStyle(fill: on ? Cartoon.selected : .white, radius: 24, selected: on))
        .accessibilityLabel(t.label)
        .accessibilityIdentifier("scratch-tool-\(t.rawValue)")
    }
}

/// What lies under the cover: one picture, or a scene with five hidden things.
enum ScratchMode: String, CaseIterable {
    case picture, treasure

    var icon: String { self == .picture ? "menu_scratch" : "menu_treasure" }
    var label: String { self == .picture ? "Egy kép" : "Kincskeresés" }
}

/// Kaparós kép: one card in the menu, two ways to play. The two picture buttons top left switch between them.
struct ScratchGameView: View {
    @AppStorage(ScratchSettings.modeKey) private var modeName = ScratchMode.picture.rawValue

    var body: some View {
        switch ScratchMode(rawValue: modeName) ?? .picture {
        case .picture: ScratchView()
        case .treasure: TreasureView()
        }
    }
}

/// The level (does the cover grow back: no, slowly, fast), how wide the mark is (three dots; not a level), and before
/// them what lies under the cover (two pictures). Fits the 712 points of a standing iPad beside the next and back buttons.
struct ScratchChoices: View {
    @AppStorage(ScratchSettings.modeKey) private var modeName = ScratchMode.picture.rawValue
    @AppStorage(ScratchSettings.sizeKey) private var size = 1
    @AppStorage(ScratchSettings.growthKey) private var growth = 0
    @Binding var levelsOpen: Bool

    static let captions = ["Nem nő vissza", "Lassan visszanő", "Gyorsan visszanő"]

    private static let dots: [CGFloat] = [12, 22, 36]
    private static let names = ["Kicsi", "Közepes", "Nagy"]

    var body: some View {
        HStack(spacing: 14) {
            ForEach(ScratchMode.allCases, id: \.self) { mode in
                button(on: modeName == mode.rawValue, label: mode.label, id: "scratch-mode-\(mode.rawValue)") {
                    guard modeName != mode.rawValue else { return }
                    Speech.stop() // the praise belongs to the other board
                    modeName = mode.rawValue
                } picture: {
                    Image(mode.icon).resizable().scaledToFit().padding(4)
                }
            }
            LevelButton(id: "scratch-growth", level: growth, captions: Self.captions, open: $levelsOpen)
            ForEach(Self.dots.indices, id: \.self) { i in
                button(on: size == i, label: Self.names[i], id: "scratch-size-\(i)") {
                    size = i
                } picture: {
                    Circle().fill(Cartoon.ink).frame(width: Self.dots[i], height: Self.dots[i])
                }
            }
        }
    }

    private func button<Picture: View>(on: Bool, label: String, id: String, action: @escaping () -> Void,
                                       @ViewBuilder picture: () -> Picture) -> some View {
        Button {
            Sound.tap.play()
            action()
        } label: {
            picture().frame(width: 60, height: 60)
        }
        .buttonStyle(CartoonButtonStyle(fill: on ? Cartoon.selected : .white, radius: 20, selected: on))
        .accessibilityLabel(label)
        .accessibilityIdentifier(id)
    }
}

extension View {
    /// The level panel of both ways to play.
    func scratchLevels(open: Binding<Bool>, growth: Binding<Int>) -> some View {
        levelPanel(id: "scratch-growth", level: growth.wrappedValue, captions: ScratchChoices.captions, open: open,
                   pick: { growth.wrappedValue = $0 }) { i in
            LevelArt.scratch(growth: i)
        }
    }
}
