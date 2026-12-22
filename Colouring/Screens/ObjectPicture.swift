import SwiftUI

/// The drawn picture of a thing (apple, ladybug, cat ...) in the style of the menu pictures. The games keep naming their
/// things by emoji; one without a drawn picture shows as the emoji. Drawn by `tools/draw_objects.py`.
struct ObjectPicture: View {
    let emoji: String
    let size: CGFloat

    private static let drawn: [String: String] = [
        "🍎": "obj_apple", "🍓": "obj_strawberry", "⭐️": "obj_star", "🐞": "obj_ladybug", "🎈": "obj_balloon",
        "🐟": "obj_fish", "🌸": "obj_flower", "🍪": "obj_cookie", "⚽️": "obj_ball", "🚗": "obj_car",
        "🐥": "obj_chick", "🍌": "obj_banana",
        // The words of the letters.
        "🛏️": "obj_bed", "🐱": "obj_cat", "🐌": "obj_snail", "🦕": "obj_dino", "🌼": "obj_blossom",
        "🧥": "obj_jacket", "🐭": "obj_mouse", "🌙": "obj_moon", "🌳": "obj_tree", "🍄": "obj_mushroom",
        "🕯️": "obj_candle", "👕": "obj_shirt", "🏹": "obj_bow", "🧊": "obj_ice", "🐶": "obj_dog",
        "🐴": "obj_horse", "🕳️": "obj_hole", "🧸": "obj_teddy", "☀️": "obj_sun", "🐰": "obj_bunny",
        "🦁": "obj_lion", "⏰": "obj_clock", "🤗": "obj_hug", "🦌": "obj_deer", "🦋": "obj_butterfly",
        "🦊": "obj_fox", "🦔": "obj_hedgehog", "❤️": "obj_heart", "🐄": "obj_cow", "🐔": "obj_hen",
        "🥒": "obj_cucumber", "🛣️": "obj_road", "🫙": "obj_jar", "🚀": "obj_rocket", "🚂": "obj_train",
        "🚽": "obj_toilet", "🚕": "obj_taxi", "🦓": "obj_zebra", "🦒": "obj_giraffe",
    ]

    var body: some View {
        if let name = Self.drawn[emoji] {
            Image(name)
                .resizable()
                .scaledToFit()
                .frame(width: size, height: size)
        } else {
            Text(emoji).font(.system(size: size * 0.85))
        }
    }
}

/// One thing to count: a white card with its picture. Counted, it grows a little and shows its number.
struct CountCard: View {
    let emoji: String
    let order: Int?
    let size: CGFloat

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: size * 0.2, style: .continuous)
        ObjectPicture(emoji: emoji, size: size * 0.72)
            .frame(width: size, height: size)
            .background(
                ZStack {
                    shape.fill(Cartoon.ink).offset(y: 6)
                    shape.fill(order == nil ? Color.white : Color(rgb: 0xE4F6EA))
                    shape.strokeBorder(Cartoon.ink, lineWidth: 3)
                }
            )
            .scaleEffect(order == nil ? 0.94 : 1)
            .overlay(alignment: .topTrailing) {
                if let order {
                    let badge = max(38, size * 0.32)
                    Text("\(order)")
                        .font(.fredoka(badge * 0.66, .bold))
                        .foregroundStyle(Cartoon.ink)
                        .frame(width: badge, height: badge)
                        .background(Circle().fill(Cartoon.done))
                        .overlay(Circle().strokeBorder(Cartoon.ink, lineWidth: 3))
                        .offset(x: 6, y: -6)
                        .transition(.scale)
                }
            }
    }
}
