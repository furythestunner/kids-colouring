import SwiftUI
import UIKit

/// The colour swatches of the colour panel (6 per row). Index 0 stays red.
enum Palette {
    /// 24 colours in 4 rows of 6: the 12 main ones of the cartoon look first (2 rows), then light ones, then dark and neutral ones.
    static let entries: [(hex: UInt32, name: String)] = [
        (0xE2413C, "piros"), (0xF39A1E, "narancssárga"), (0xF7CD2E, "sárga"),
        (0x8CCF3F, "világoszöld"), (0x3FB35C, "zöld"), (0x3EC1D3, "türkiz"),
        (0x3D6FE0, "kék"), (0x8C55D6, "lila"), (0xF07BB5, "rózsaszín"),
        (0x8A5A3B, "barna"), (0x2B2B33, "fekete"), (0xFFFFFF, "fehér"),
        (0xF8BBD0, "halvány rózsaszín"), (0xFFB74D, "világos narancs"), (0xFFF59D, "világossárga"),
        (0xAED581, "halványzöld"), (0x81D4FA, "világoskék"), (0xCE93D8, "világoslila"),
        (0xB71C1C, "bordó"), (0x1B5E20, "sötétzöld"), (0x283593, "sötétkék"),
        (0xE0AC69, "drapp"), (0x9E9E9E, "szürke"), (0x8D6E63, "világosbarna"),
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

    /// White, or a grey so light that it looks white on the sheet. Pale blue, cream and pink are colours.
    static func isWhite(_ hex: UInt32) -> Bool {
        let c = [(hex >> 16) & 255, (hex >> 8) & 255, hex & 255]
        guard let low = c.min(), let high = c.max() else { return false }
        return low >= 0xE0 && high - low <= 8
    }
}

extension UIColor {
    convenience init(hex: UInt32) {
        self.init(red: CGFloat((hex >> 16) & 0xFF) / 255,
                  green: CGFloat((hex >> 8) & 0xFF) / 255,
                  blue: CGFloat(hex & 0xFF) / 255,
                  alpha: 1)
    }
}
