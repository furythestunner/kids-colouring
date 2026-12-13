import SwiftUI
import UIKit

/// The 24 big colour swatches, in rainbow rows of 6 (the colour panel's grid):
/// bright, light, dark, then browns, grey, black and white. Index 0 stays red.
enum Palette {
    static let entries: [(hex: UInt32, name: String)] = [
        (0xE53935, "piros"), (0xFB8C00, "narancssárga"), (0xFDD835, "sárga"),
        (0x43A047, "zöld"), (0x1E88E5, "kék"), (0x8E24AA, "lila"),
        (0xF8BBD0, "halvány rózsaszín"), (0xFFB74D, "világos narancs"), (0xFFF59D, "világossárga"),
        (0xAED581, "világoszöld"), (0x81D4FA, "világoskék"), (0xCE93D8, "világoslila"),
        (0xB71C1C, "bordó"), (0xEC407A, "rózsaszín"), (0xFFCCBC, "barack"),
        (0x26A69A, "türkiz"), (0x1B5E20, "sötétzöld"), (0x283593, "sötétkék"),
        (0xE0AC69, "drapp"), (0x8D6E63, "világosbarna"), (0x4E342E, "barna"),
        (0x9E9E9E, "szürke"), (0x212121, "fekete"), (0xFFFFFF, "fehér"),
    ]
    static let columns = 6
    static let hex: [UInt32] = entries.map(\.hex)
    static let names: [String] = entries.map(\.name)
    static let uiColors: [UIColor] = hex.map { UIColor(hex: $0) }
    static let colors: [Color] = uiColors.map { Color(uiColor: $0) }
}

/// Colour by number: number n (1 to 5) always means the same colour.
enum NumberPalette {
    static let hex: [UInt32] = [0xE53935, 0xFDD835, 0x1E88E5, 0x43A047, 0xFB8C00]
    static let names = ["piros", "sárga", "kék", "zöld", "narancssárga"]
    static let uiColors: [UIColor] = hex.map { UIColor(hex: $0) }
    static let colors: [Color] = uiColors.map { Color(uiColor: $0) }
}

extension UIColor {
    convenience init(hex: UInt32) {
        self.init(red: CGFloat((hex >> 16) & 0xFF) / 255,
                  green: CGFloat((hex >> 8) & 0xFF) / 255,
                  blue: CGFloat(hex & 0xFF) / 255,
                  alpha: 1)
    }
}
