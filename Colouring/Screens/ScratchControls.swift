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

/// How wide the mark is (three dots), and whether the cover grows back: the snail slowly, the bunny faster.
/// A second tap on the snail or the bunny turns it off.
struct ScratchChoices: View {
    @AppStorage(ScratchSettings.sizeKey) private var size = 1
    @AppStorage(ScratchSettings.growthKey) private var growth = 0

    private static let dots: [CGFloat] = [12, 22, 36]
    private static let names = ["Kicsi", "Közepes", "Nagy"]

    var body: some View {
        HStack(spacing: 14) {
            ForEach(Self.dots.indices, id: \.self) { i in
                button(on: size == i, label: Self.names[i], id: "scratch-size-\(i)") {
                    size = i
                } picture: {
                    Circle().fill(Cartoon.ink).frame(width: Self.dots[i], height: Self.dots[i])
                }
            }
            Spacer().frame(width: 6)
            button(on: growth == 1, label: "Lassan visszanő", id: "scratch-growth-1") {
                growth = growth == 1 ? 0 : 1
            } picture: {
                ObjectPicture(emoji: "🐌", size: 46)
            }
            button(on: growth == 2, label: "Gyorsan visszanő", id: "scratch-growth-2") {
                growth = growth == 2 ? 0 : 2
            } picture: {
                ObjectPicture(emoji: "🐰", size: 46)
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
