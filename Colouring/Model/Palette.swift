import SwiftUI
import UIKit

/// The 24 big colour swatches. Order = grid order in the colour panel (4 columns).
enum Palette {
    static let hex: [UInt32] = [
        0xE53935, 0xB71C1C, 0xEC407A, 0xF8BBD0,
        0xFB8C00, 0xFFB74D, 0xFDD835, 0xFFF59D,
        0xAED581, 0x43A047, 0x1B5E20, 0x26A69A,
        0x81D4FA, 0x1E88E5, 0x283593, 0x8E24AA,
        0xCE93D8, 0xFFCCBC, 0xE0AC69, 0x8D6E63,
        0x4E342E, 0x9E9E9E, 0x212121, 0xFFFFFF,
    ]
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
