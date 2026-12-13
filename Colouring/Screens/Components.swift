import SwiftUI
import UIKit

struct AppBackground: View {
    var body: some View {
        LinearGradient(colors: [Color(red: 1.0, green: 0.95, blue: 0.80), Color(red: 1.0, green: 0.84, blue: 0.88)],
                       startPoint: .topLeading, endPoint: .bottomTrailing)
            .ignoresSafeArea()
    }
}

/// Small grey label under a button, for the parent. The child goes by the icons.
struct Caption: View {
    let text: String
    var body: some View {
        Text(text)
            .font(.system(size: 12, weight: .semibold, design: .rounded))
            .foregroundStyle(Color(white: 0.35))
            .lineLimit(1)
            .minimumScaleFactor(0.7)
    }
}

struct PressableStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.93 : 1)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}

struct RoundIconButton: View {
    let symbol: String
    var size: CGFloat = 72
    var fill: Color = .orange
    let action: () -> Void

    var body: some View {
        Button(action: { Sound.tap.play(); action() }) {
            Image(systemName: symbol)
                .font(.system(size: size * 0.42, weight: .heavy))
                .foregroundStyle(.white)
                .frame(width: size, height: size)
                .background(Circle().fill(fill))
                .shadow(color: .black.opacity(0.18), radius: 4, y: 3)
        }
        .buttonStyle(PressableStyle())
    }
}

/// Loads a picture file off the main thread. `version` forces a reload after a save.
struct ThumbView: View {
    let url: URL
    var version: Date?

    @State private var image: UIImage?

    var body: some View {
        ZStack {
            Color.white
            if let image {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFit()
                    .padding(8)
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
            .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 28, style: .continuous).stroke(Color.white, lineWidth: 6))
            .shadow(color: .black.opacity(0.15), radius: 8, y: 5)
    }
}

extension View {
    func card() -> some View { modifier(CardShape()) }
}
