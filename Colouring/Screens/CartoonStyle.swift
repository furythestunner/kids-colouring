import SwiftUI
import UIKit
import CoreText

/// The look of the app: "Rajzfilm A, pasztell lapok" (Claude Design spec). Flat pastel buttons with a dark
/// outline and a solid edge underneath. No gradients, no blurred shadows.
enum Cartoon {
    static let ink = Color(rgb: 0x2A2438)
    static let background = Color(rgb: 0xFFF4DC)
    static let selected = Color(rgb: 0xFFD23F)
    static let back = Color(rgb: 0x8FBAFF)
    static let sound = Color(rgb: 0xFFB661)
    static let delete = Color(rgb: 0xFF8A8A)
    static let done = Color(rgb: 0x7DDCA4)
    static let mirror = Color(rgb: 0xC6A6FF)
    static let muted = Color(rgb: 0xD3CABB)
    static let dotOff = Color(rgb: 0xD3CABB)

    /// Fredoka is bundled in the app (Colouring/Fonts), so it works offline. Registered once at launch.
    static func registerFonts() {
        let urls = Bundle.main.urls(forResourcesWithExtension: "ttf", subdirectory: nil) ?? []
        for url in urls {
            CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)
        }
    }
}

extension Color {
    init(rgb: UInt32) {
        self.init(red: Double((rgb >> 16) & 0xFF) / 255, green: Double((rgb >> 8) & 0xFF) / 255,
                  blue: Double(rgb & 0xFF) / 255)
    }
}

extension Font {
    /// Fredoka in the three bundled weights (500, 600, 700).
    static func fredoka(_ size: CGFloat, _ weight: Font.Weight = .semibold) -> Font {
        let name: String
        switch weight {
        case .bold, .heavy, .black: name = "Fredoka-Bold"
        case .medium, .regular, .light, .thin, .ultraLight: name = "Fredoka-Medium"
        default: name = "Fredoka-SemiBold"
        }
        return .custom(name, fixedSize: size)
    }
}

/// A flat button: fill, 3 px dark outline, solid edge underneath. Pressed it sinks by the edge. Selected it
/// tilts, jumps up and gets a taller edge.
struct CartoonButtonStyle: ButtonStyle {
    var fill: Color
    var radius: CGFloat = 22
    var selected = false
    var edge: CGFloat = 5
    /// The colour button: a white ring inside the outline.
    var ring = false
    @Environment(\.isEnabled) private var enabled

    func makeBody(configuration: Configuration) -> some View {
        let pressed = configuration.isPressed
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        let edgeNow: CGFloat = pressed ? 0 : (selected ? 10 : edge)
        return configuration.label
            .background(
                ZStack {
                    shape.fill(Cartoon.ink).offset(y: edgeNow)
                    shape.fill(fill)
                    if ring { shape.strokeBorder(Color.white, lineWidth: 5).padding(3) }
                    shape.strokeBorder(Cartoon.ink, lineWidth: 3)
                }
            )
            .rotationEffect(.degrees(selected ? -6 : 0))
            .scaleEffect(selected ? 1.06 : 1)
            .offset(y: selected ? -5 : (pressed ? 5 : 0))
            .opacity(enabled ? 1 : 0.45)
            .animation(.spring(response: 0.25, dampingFraction: 0.6), value: selected)
            .animation(.easeOut(duration: 0.12), value: pressed)
    }
}

/// The label under every button: 15 px, 600.
struct Caption: View {
    let text: String
    var body: some View {
        Text(text)
            .font(.fredoka(15, .semibold))
            .foregroundStyle(Cartoon.ink)
            .lineLimit(1)
            .minimumScaleFactor(0.7)
    }
}

/// A function button (60 x 60, radius 22) with a dark glyph and a label under it.
struct FnButton: View {
    let glyph: String
    let fill: Color
    let label: String
    let id: String
    var on = false
    var enabled = true
    var tapSound = true
    let action: () -> Void

    var body: some View {
        VStack(spacing: 7) {
            Button { if tapSound { Sound.tap.play() }; action() } label: {
                Image(glyph)
                    .resizable()
                    .frame(width: 28, height: 28)
                    .frame(width: 60, height: 60)
            }
            .buttonStyle(CartoonButtonStyle(fill: fill, radius: 22, selected: on))
            .disabled(!enabled)
            .accessibilityLabel(label)
            .accessibilityIdentifier(id)
            Caption(text: label)
        }
    }
}

/// A function button with a system symbol instead of a drawn glyph (zoom reset and the like).
struct FnSymbolButton: View {
    let symbol: String
    let fill: Color
    let label: String
    let id: String
    let action: () -> Void

    var body: some View {
        VStack(spacing: 7) {
            Button { Sound.tap.play(); action() } label: {
                Image(systemName: symbol)
                    .font(.system(size: 24, weight: .heavy))
                    .foregroundStyle(Cartoon.ink)
                    .frame(width: 60, height: 60)
            }
            .buttonStyle(CartoonButtonStyle(fill: fill, radius: 22))
            .accessibilityLabel(label)
            .accessibilityIdentifier(id)
            Caption(text: label)
        }
    }
}

extension Tool {
    var iconName: String { "tool_\(rawValue)" }

    /// The pastel sheet behind the tool's icon.
    var tint: Color {
        switch self {
        case .pencil, .glitter: return Color(rgb: 0xFFD9DF)
        case .crayon, .rainbow: return Color(rgb: 0xFFE2C6)
        case .marker, .stamp: return Color(rgb: 0xFFF1B0)
        case .brush, .sticker: return Color(rgb: 0xCDF1DD)
        case .roller, .bucket: return Color(rgb: 0xD3E6FF)
        case .spray, .eraser, .pattern: return Color(rgb: 0xE8DCFF)
        }
    }
}

extension View {
    /// The pop-up panel look: white, 3 px outline, solid edge to the lower right.
    func cartoonPanel(radius: CGFloat) -> some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        return self
            .background(
                ZStack {
                    shape.fill(Cartoon.ink).offset(x: 7, y: 7)
                    shape.fill(Color.white)
                    shape.strokeBorder(Cartoon.ink, lineWidth: 3)
                }
            )
    }
}
