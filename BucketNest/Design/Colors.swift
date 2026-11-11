import SwiftUI
import UIKit

// MARK: - Colour tokens
// The Pearl look, shared with Sillage and the Firebase todo app: a soft grey-white page,
// near-white cards with a bright rim and a wide soft shadow, quiet grey type.
// The only colour comes from the five category tints (GoalCategory).

extension Color {
    init(hex: UInt32, alpha: Double = 1) {
        self.init(.sRGB,
                  red: Double((hex >> 16) & 0xFF) / 255,
                  green: Double((hex >> 8) & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255,
                  opacity: alpha)
    }

    /// A colour with a light and a dark version. Hex values are 0xRRGGBB.
    static func dynamic(light: UInt32, dark: UInt32, lightAlpha: CGFloat = 1, darkAlpha: CGFloat = 1) -> Color {
        Color(UIColor { traits in
            let isDark = traits.userInterfaceStyle == .dark
            let hex = isDark ? dark : light
            return UIColor(red: CGFloat((hex >> 16) & 0xFF) / 255,
                           green: CGFloat((hex >> 8) & 0xFF) / 255,
                           blue: CGFloat(hex & 0xFF) / 255,
                           alpha: isDark ? darkAlpha : lightAlpha)
        })
    }

    /// Page colour, where a flat colour is needed. Pages draw `PearlBackground`.
    static let page = Color.dynamic(light: 0xEBEAE8, dark: 0x111113)
    static let pageTop = Color.dynamic(light: 0xF3F2F1, dark: 0x18181A)
    static let pageBottom = Color.dynamic(light: 0xE5E4E2, dark: 0x0C0C0D)
    /// Sheets: near white.
    static let sheet = Color.dynamic(light: 0xFBFBFA, dark: 0x1A1A1C)
    /// Cards.
    static let surface = Color.dynamic(light: 0xF8F8F7, dark: 0x1F1F21)
    /// The bright edge round every card.
    static let rim = Color.dynamic(light: 0xFFFFFF, dark: 0xFFFFFF, lightAlpha: 0.95, darkAlpha: 0.07)
    /// A solid well: the empty part of a progress bar.
    static let well = Color.dynamic(light: 0xE6E5E3, dark: 0x2E2E31)
    /// The see-through grey under segmented controls, chips and text fields.
    static let track = Color.dynamic(light: 0x000000, dark: 0xFFFFFF, lightAlpha: 0.055, darkAlpha: 0.08)
    /// The raised pill that marks a selection on a track.
    static let pill = Color.dynamic(light: 0xFFFFFF, dark: 0x3A3A3E)
    /// The filled part of a progress bar: dark grey.
    static let barFill = Color.dynamic(light: 0x6E6E73, dark: 0xAEAEB2)
    /// Primary ink.
    static let ink = Color.dynamic(light: 0x1C1C1E, dark: 0xF2F2F3)
    /// Secondary ink, 4.5:1 or better on the page and on cards.
    static let inkSoft = Color.dynamic(light: 0x68686D, dark: 0x9C9CA2)
    /// Hairlines between rows inside a card.
    static let hairline = Color.dynamic(light: 0xE3E2E0, dark: 0x2E2E31)
    /// Text on an ink button.
    static let onInk = Color.dynamic(light: 0xFAFAFA, dark: 0x111113)
    /// Overdue deadlines and errors: a soft red that still reads on cards.
    static let alert = Color.dynamic(light: 0xC0392B, dark: 0xFF8A80)
}

enum Hex {
    /// Blends two 0xRRGGBB colours. `amount` 0 gives `a`, 1 gives `b`.
    static func mix(_ a: UInt32, _ b: UInt32, _ amount: Double) -> UInt32 {
        func channel(_ shift: UInt32) -> UInt32 {
            let x = Double((a >> shift) & 0xFF), y = Double((b >> shift) & 0xFF)
            return UInt32((x * (1 - amount) + y * amount).rounded()) << shift
        }
        return channel(16) | channel(8) | channel(0)
    }
}
