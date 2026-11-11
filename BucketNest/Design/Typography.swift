import SwiftUI
import UIKit

// MARK: - Type
// SF Pro only, as in Sillage. Titles and names are regular weight; numbers ask for
// regular or medium. All type goes through these few functions.

extension Font {
    /// Display text at a fixed size: titles, names, big numbers.
    static func display(_ size: CGFloat, weight: Font.Weight = .regular) -> Font {
        .system(size: size, weight: weight)
    }

    /// UI text that follows Dynamic Type.
    static func ui(_ style: Font.TextStyle) -> Font { .system(style) }

    /// UI text at a fixed size.
    static func ui(size: CGFloat, weight: Font.Weight = .regular) -> Font {
        .system(size: size, weight: weight)
    }
}

extension UIFont {
    /// SF Pro at a weight, for UIKit (navigation titles).
    static func display(_ style: UIFont.TextStyle, weight: UIFont.Weight, size: CGFloat? = nil) -> UIFont {
        let base = UIFont.preferredFont(forTextStyle: style)
        let descriptor = base.fontDescriptor.addingAttributes([.traits: [UIFontDescriptor.TraitKey.weight: weight]])
        return UIFont(descriptor: descriptor, size: size ?? 0)
    }
}
