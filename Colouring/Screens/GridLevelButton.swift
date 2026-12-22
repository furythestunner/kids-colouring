import SwiftUI

/// A level choice for a child who cannot read: a small grid with as many squares as the level has pieces.
struct GridLevelButton: View {
    let cols: Int
    let rows: Int
    let selected: Bool
    let label: String
    let action: () -> Void

    var body: some View {
        Button {
            Sound.tap.play()
            action()
        } label: {
            VStack(spacing: 3) {
                ForEach(0..<rows, id: \.self) { _ in
                    HStack(spacing: 3) {
                        ForEach(0..<cols, id: \.self) { _ in
                            RoundedRectangle(cornerRadius: 2).fill(Cartoon.ink)
                        }
                    }
                }
            }
            .frame(width: 36, height: 32)
            .frame(width: 60, height: 60)
        }
        .buttonStyle(CartoonButtonStyle(fill: selected ? Cartoon.selected : .white, radius: 20, selected: selected))
        .accessibilityLabel(label)
    }
}
