import SwiftUI
import UIKit

struct AppBackground: View {
    var body: some View {
        Cartoon.background.ignoresSafeArea()
    }
}

/// The press feel for buttons that are not cartoon buttons (picture cards): a small squash.
struct PressableStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.93 : 1)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}

/// A square cartoon button with a system symbol (back, close, next, ...). The fill passed by the callers is
/// mapped to the pastel of the same meaning.
struct RoundIconButton: View {
    let symbol: String
    var size: CGFloat = 72
    var fill: Color = .orange
    let action: () -> Void

    private var pastel: Color {
        if fill == .blue { return Cartoon.back }
        if fill == .red { return Cartoon.delete }
        if fill == .purple { return Cartoon.mirror }
        if fill == .gray { return Cartoon.muted }
        if fill == .orange { return Cartoon.sound }
        if fill == Color(red: 0.95, green: 0.45, blue: 0.45) { return Cartoon.delete }
        if fill == Color(red: 0.25, green: 0.72, blue: 0.35) { return Cartoon.done }
        return Cartoon.sound
    }

    var body: some View {
        let side = max(size, 60)
        Button(action: { Sound.tap.play(); action() }) {
            Image(systemName: symbol)
                .font(.system(size: side * 0.4, weight: .heavy))
                .foregroundStyle(Cartoon.ink)
                .frame(width: side, height: side)
        }
        .buttonStyle(CartoonButtonStyle(fill: pastel, radius: side * 0.33))
    }
}

/// Loads a picture file off the main thread. `version` forces a reload after a save.
struct ThumbView: View {
    let url: URL
    var version: Date?
    /// On a coloured card window: the white of the picture takes the window colour (no white box).
    var onColour = false

    @State private var image: UIImage?

    var body: some View {
        ZStack {
            if !onColour { Color.white }
            if let image {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFit()
                    .padding(onColour ? 4 : 8)
                    .blendMode(onColour ? .multiply : .normal)
            }
        }
        .task(id: "\(url.path)|\(version?.timeIntervalSince1970 ?? 0)") {
            let path = url.path
            let loaded = await Task.detached(priority: .userInitiated) { () -> UIImage? in
                UIImage(contentsOfFile: path)?.preparingThumbnail(of: CGSize(width: 520, height: 520))
            }.value
            image = loaded
        }
    }
}

struct CardShape: ViewModifier {
    func body(content: Content) -> some View {
        content
            .clipShape(RoundedRectangle(cornerRadius: 30, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 30, style: .continuous).strokeBorder(Cartoon.ink, lineWidth: 3))
            .background(RoundedRectangle(cornerRadius: 30, style: .continuous).fill(Cartoon.ink).offset(x: 5, y: 7))
    }
}

extension View {
    func card() -> some View { modifier(CardShape()) }
}
