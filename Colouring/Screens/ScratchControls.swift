import SwiftUI

/// The five tools of the scratch games: in a column on a lying iPad, in a row on a standing one.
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

/// The level (does the cover grow back: no, slowly, fast), and how wide the mark is (three dots; not a level).
struct ScratchChoices: View {
    @AppStorage(ScratchSettings.sizeKey) private var size = 1
    @AppStorage(ScratchSettings.growthKey) private var growth = 0
    @Binding var levelsOpen: Bool

    static let captions = ["Nem nő vissza", "Lassan visszanő", "Gyorsan visszanő"]

    private static let dots: [CGFloat] = [12, 22, 36]
    private static let names = ["Kicsi", "Közepes", "Nagy"]

    var body: some View {
        HStack(spacing: 14) {
            LevelButton(id: "scratch-growth", level: growth, captions: Self.captions, open: $levelsOpen)
                .padding(.trailing, 14)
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
    /// The level panel of the two scratch games.
    func scratchLevels(open: Binding<Bool>, growth: Binding<Int>) -> some View {
        levelPanel(id: "scratch-growth", level: growth.wrappedValue, captions: ScratchChoices.captions, open: open,
                   pick: { growth.wrappedValue = $0 }) { i in
            LevelArt.scratch(growth: i)
        }
    }
}
