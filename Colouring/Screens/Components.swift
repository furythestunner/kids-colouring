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

/// A square cartoon button with a drawn icon, named by its system symbol (back, close, next, ...). The fill passed by the callers is
/// mapped to the pastel of the same meaning.
struct RoundIconButton: View {
    let symbol: String
    var size: CGFloat = 72
    var fill: Color = .orange
    var label: String? = nil
    let action: () -> Void

    private var pastel: Color {
        if fill == .blue || fill == Cartoon.back { return Cartoon.back }
        if fill == .red || fill == Cartoon.delete { return Cartoon.delete }
        if fill == .purple || fill == Cartoon.mirror { return Cartoon.mirror }
        if fill == .gray || fill == Cartoon.muted { return Cartoon.muted }
        if fill == .orange || fill == Cartoon.sound { return Cartoon.sound }
        if fill == .yellow || fill == Cartoon.selected { return Cartoon.selected }
        if fill == Color(red: 0.95, green: 0.45, blue: 0.45) { return Cartoon.delete }
        if fill == Color(red: 0.25, green: 0.72, blue: 0.35) || fill == Cartoon.done { return Cartoon.done }
        return fill
    }

    var body: some View {
        let side = max(size, 60)
        Button(action: { if symbol == "chevron.backward" { PackSound.back.play(else: .tap) } else { Sound.tap.play() }; action() }) {
            IconGlyph(symbol: symbol, size: side * 0.7)
                .frame(width: side, height: side)
        }
        .buttonStyle(CartoonButtonStyle(fill: pastel, radius: side * 0.33))
        .accessibilityLabel(label ?? "")
    }
}

/// Loads a picture file off the main thread. `version` forces a reload after a save.
struct ThumbView: View {
    let url: URL
    var version: Date?
    /// On a coloured card window: the white of the picture takes the window colour (no white box).
    var onColour = false

    @State private var image: UIImage?
    private static let cache: NSCache<NSString, UIImage> = {
        let c = NSCache<NSString, UIImage>()
        c.countLimit = 40
        c.totalCostLimit = 25_000_000
        return c
    }()

    static func clearCache() { cache.removeAllObjects() }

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
            let key = "\(url.path)|\(version?.timeIntervalSince1970 ?? 0)" as NSString
            if let cached = Self.cache.object(forKey: key) {
                image = cached
                return
            }
            let path = url.path
            let loaded = await Task.detached(priority: .userInitiated) { () -> UIImage? in
                UIImage(contentsOfFile: path)?.preparingThumbnail(of: CGSize(width: 520, height: 520))
            }.value
            guard !Task.isCancelled else { return }
            if let loaded {
                let cost = Int(loaded.size.width * loaded.size.height * loaded.scale * loaded.scale * 4)
                Self.cache.setObject(loaded, forKey: key, cost: cost)
            }
            image = loaded
        }
    }
}
