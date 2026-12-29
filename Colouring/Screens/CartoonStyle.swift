import SwiftUI
import UIKit
import CoreText

/// The look of the app: "Rajzfilm A, pasztell lapok" (Claude Design spec). Flat pastel buttons with a dark
/// outline and a solid edge underneath. No gradients, no blurred shadows. The outline and the pastels follow the
/// mascot-style icons (2026-12-22), so buttons and pictures look like one set.
enum Cartoon {
    /// The outline and text colour: the warm brown of the drawn icons and the mascots (was a cold near-black).
    static let ink = Color(rgb: inkHex)
    static let inkHex: UInt32 = 0x4A2F3A
    static let background = Color(rgb: 0xFFF4DC)
    static let selected = Color(rgb: 0xFFD23F)
    static let back = Color(rgb: 0xA6CBF5)
    static let sound = Color(rgb: 0xFFC583)
    static let delete = Color(rgb: 0xFBA09C)
    static let done = Color(rgb: 0x9BDDB2)
    static let mirror = Color(rgb: 0xCFB8F2)
    static let muted = Color(rgb: 0xD3CABB)
    static let dotOff = Color(rgb: 0xD3CABB)

    /// The colours of digits, letters and lines in the learning games: red, orange, green, blue, purple, pink of the
    /// drawn icons, deep enough to read on white.
    static let letters: [Color] = ([0xE8696B, 0xEE9440, 0x5FB06D, 0x5B9BD8, 0x9A79D3, 0xE57A9C] as [UInt32]).map { Color(rgb: $0) }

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
                    // The soft light on the upper edge, as on the drawn icons.
                    if !ring {
                        shape.strokeBorder(Color.white.opacity(0.55), lineWidth: 3)
                            .padding(3)
                            .mask(LinearGradient(colors: [.white, .clear], startPoint: .top, endPoint: .center))
                    }
                    if ring { shape.strokeBorder(Color.white, lineWidth: 5).padding(3) }
                    shape.strokeBorder(Cartoon.ink, lineWidth: 3)
                }
            )
            .rotationEffect(.degrees(selected ? -6 : 0))
            .scaleEffect(selected ? 1.06 : 1)
            .offset(y: selected ? -5 : (pressed ? edge : 0))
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

/// The drawn picture for a system symbol name, in the style of the tool icons. The screens keep naming their buttons
/// by symbol ("house.fill"); a symbol without a drawn picture shows as the plain symbol.
struct IconGlyph: View {
    let symbol: String
    /// The size of the picture; a plain symbol is drawn at 0.64 of it.
    let size: CGFloat

    private static let drawn: [String: String] = [
        "chevron.backward": "fn_back", "arrow.right": "fn_next", "house.fill": "fn_home",
        "arrow.counterclockwise": "fn_again", "xmark": "fn_cancel", "trash.fill": "fn_trash",
        "checkmark.circle": "fn_done", "speaker.wave.2.fill": "fn_sound", "speaker.slash.fill": "fn_sound_off",
        "arrow.down.right.and.arrow.up.left": "fn_zoom", "music.note": "fn_music", "heart.fill": "fn_heart",
        "star.fill": "fn_star", "paintpalette.fill": "fn_palette", "paintbrush.pointed.fill": "tool_brush",
        "square.grid.2x2.fill": "tool_pattern", "sparkles": "tool_glitter", "dice.fill": "fn_dice",
    ]

    var body: some View {
        if let name = Self.drawn[symbol] {
            Image(name)
                .resizable()
                .scaledToFit()
                .frame(width: size, height: size)
        } else {
            Image(systemName: symbol)
                .font(.system(size: size * 0.64, weight: .heavy))
                .foregroundStyle(Cartoon.ink)
        }
    }
}

/// A function button (60 x 60, radius 22) with a drawn icon and a label under it.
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
            Button {
                if tapSound { if glyph == "fn_back" { PackSound.back.play(else: .tap) } else { Sound.tap.play() } }
                action()
            } label: {
                Image(glyph)
                    .resizable()
                    .frame(width: 44, height: 44)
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

/// A function button named by its system symbol (home, zoom reset).
struct FnSymbolButton: View {
    let symbol: String
    let fill: Color
    let label: String
    let id: String
    let action: () -> Void

    var body: some View {
        VStack(spacing: 7) {
            Button { Sound.tap.play(); action() } label: {
                IconGlyph(symbol: symbol, size: 44)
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

    /// One plain white sheet behind every tool icon (Balázs, 2026-12-15: uniform, no per-tool tints).
    var tint: Color { .white }
}

extension View {
    /// The pop-up panel look: white, 3 px outline, solid edge to the lower right.
    func cartoonPanel(radius: CGFloat) -> some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        return self
            .background(
                ZStack {
                    shape.fill(Cartoon.ink).offset(x: 8, y: 8)
                    shape.fill(Color.white)
                    shape.strokeBorder(Cartoon.ink, lineWidth: 3)
                }
            )
    }
}

/// The heart badge on a picture tile: 40 px white circle, dark outline, grey heart or red when a favourite.
/// The touch area is 52 px.
struct HeartBadge: View {
    let isOn: Bool
    let action: () -> Void

    var body: some View {
        Button { if isOn { Sound.tap.play() } else { PackSound.heart.play(else: .tap) }; action() } label: {
            Image(systemName: "heart.fill")
                .font(.system(size: 19, weight: .bold))
                .foregroundStyle(isOn ? Color(rgb: 0xFF5D5D) : Color(rgb: 0xD9D3E3))
                .frame(width: 40, height: 40)
                .background(Circle().fill(Color.white))
                .overlay(Circle().strokeBorder(Cartoon.ink, lineWidth: 3))
                .scaleEffect(isOn ? 1.08 : 1)
                .frame(width: 52, height: 52)
                .contentShape(Circle())
        }
        .buttonStyle(PressableStyle())
        .accessibilityLabel("Kedvenc")
        .accessibilityValue(isOn ? "be" : "ki")
    }
}

extension View {
    /// A page of a book on its way over the left edge: 0 lies flat, 1 is turned. Without perspective on purpose: with it the
    /// free edge comes towards the child first, so the page grew by a tenth before it turned, a jump (Balázs, 2026-12-29).
    /// The page gets a little darker instead.
    func pageTurn(_ turned: Double) -> some View { modifier(PageTurn(turned: turned)) }

    /// A picture that fills a `.tile` button: round corners and the outline on top (the picture covers the tile's own).
    func tilePicture() -> some View {
        let shape = RoundedRectangle(cornerRadius: 22, style: .continuous)
        return clipShape(shape).overlay(shape.strokeBorder(Cartoon.ink, lineWidth: 3))
    }
}

extension ButtonStyle where Self == CartoonButtonStyle {
    /// A white tile (sheet, picture, letter): 22 radius, 6 px edge.
    static var tile: CartoonButtonStyle { CartoonButtonStyle(fill: .white, radius: 22, edge: 6) }
}

/// See `View.pageTurn`. Animatable, so the page is gone in the very frame its turn ends: left on its edge, it showed as a
/// thin line along the next page.
private struct PageTurn: ViewModifier, Animatable {
    var turned: Double
    var animatableData: Double {
        get { turned }
        set { turned = newValue }
    }

    func body(content: Content) -> some View {
        content
            .brightness(-0.18 * turned)
            .rotation3DEffect(.degrees(-89 * turned), axis: (x: 0, y: 1, z: 0), anchor: .leading, perspective: 0)
            .opacity(turned > 0.99 ? 0 : 1)
    }
}
