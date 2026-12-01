import SwiftUI

// The Pearl look's shared modifiers, buttons and motion. Colour tokens are in Colors.swift.

// MARK: - Shared modifiers

/// A card: near white, a bright rim, a wide soft shadow. The shadow sits on the
/// shape only, so text inside never gets one.
struct CardBackground: ViewModifier {
    var radius: CGFloat = 28
    func body(content: Content) -> some View {
        content.background {
            let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
            shape.fill(Color.surface)
                .overlay(shape.strokeBorder(Color.rim, lineWidth: 1.5))
                .shadow(color: .black.opacity(0.035), radius: 1.5, y: 1)
                .shadow(color: .black.opacity(0.07), radius: 22, y: 10)
        }
    }
}

extension View {
    func card(radius: CGFloat = 28) -> some View { modifier(CardBackground(radius: radius)) }

    /// The pearl page behind a screen.
    func pageBackground() -> some View {
        background { PearlBackground().ignoresSafeArea() }
    }

    /// A text field in a grey well with a leading symbol.
    func pearlField(icon: String? = nil, multiline: Bool = false) -> some View {
        HStack(alignment: multiline ? .top : .center, spacing: 12) {
            if let icon {
                Image(systemName: icon)
                    .font(.ui(.body))
                    .foregroundStyle(Color.inkSoft)
                    // On the first line of a multi-line field (body line height is ~22pt).
                    .frame(width: 22, height: multiline ? 22 : nil)
            }
            self
        }
        .padding(.horizontal, 16)
        .padding(.vertical, multiline ? 15 : 0)
        .frame(minHeight: 52, alignment: multiline ? .topLeading : .leading)
        .background(Color.track, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }
}

// MARK: - Motion
// One vocabulary for every tap: the finger goes down fast, comes back on a soft
// spring, selections slide to their new place, and a view is never cross-faded
// into a different layout of itself.

enum Motion {
    /// Finger down: quick, no bounce.
    static let pressIn = Animation.easeOut(duration: 0.12)
    /// Finger up: springs back with a little give.
    static let release = Animation.spring(response: 0.4, dampingFraction: 0.6)
    /// A selection moving to another option.
    static let select = Animation.spring(response: 0.38, dampingFraction: 0.82)
    /// Something switching on or off: a tick, a toggle.
    static let toggle = Animation.spring(response: 0.32, dampingFraction: 0.6)
    /// Content replacing other content in place.
    static let swap = Animation.spring(response: 0.46, dampingFraction: 0.86)
    /// A progress bar filling.
    static let fill = Animation.spring(response: 0.55, dampingFraction: 0.8)

    /// One view giving way to a different one in the same place. The old one is gone in
    /// a tenth of a second and the new one settles in just after, so two layouts are never
    /// seen cross-fading on top of each other. Plain fades under Reduce Motion.
    static func handoff(reduceMotion: Bool = false) -> AnyTransition {
        .asymmetric(
            insertion: (reduceMotion ? AnyTransition.opacity : AnyTransition.opacity.combined(with: .scale(scale: 0.98)))
                .animation(swap.delay(0.08)),
            removal: .opacity.animation(.easeIn(duration: 0.1)))
    }
}

/// The press every tappable thing shares: a small squeeze and dim, then a spring back.
private struct PressEffect: ViewModifier {
    var pressed: Bool
    var scale: CGFloat
    var dim: Double
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content
            .scaleEffect(pressed && !reduceMotion ? scale : 1)
            .opacity(pressed ? dim : 1)
            .animation(pressed ? Motion.pressIn : Motion.release, value: pressed)
    }
}

extension View {
    func pressEffect(_ pressed: Bool, scale: CGFloat = 0.96, dim: Double = 0.88) -> some View {
        modifier(PressEffect(pressed: pressed, scale: scale, dim: dim))
    }
}

// MARK: - Buttons

/// How wide a capsule button is.
enum CapsuleSize {
    /// The full width of its container.
    case wide
    /// As wide as its label, full height: the floating buttons.
    case regular
    /// A small capsule inside a card.
    case small

    var height: CGFloat {
        switch self {
        case .wide: 54
        case .regular: 52
        case .small: 36
        }
    }

    var padding: CGFloat {
        switch self {
        case .wide: 18
        case .regular: 24
        case .small: 14
        }
    }

    var font: Font {
        self == .small ? .ui(.subheadline).weight(.semibold) : .ui(.body).weight(.semibold)
    }
}

/// The primary button: an ink capsule (black, white in dark mode).
/// `fill: .alert` makes it the red button for an action that can't be undone.
struct InkButtonStyle: ButtonStyle {
    var size: CapsuleSize = .wide
    var fill: Color = .ink

    func makeBody(configuration: Configuration) -> some View {
        Face(configuration: configuration, size: size, fill: fill)
    }

    private struct Face: View {
        let configuration: ButtonStyleConfiguration
        let size: CapsuleSize
        let fill: Color
        @Environment(\.isEnabled) private var isEnabled

        var body: some View {
            configuration.label
                .font(size.font)
                .foregroundStyle(Color.onInk)
                .lineLimit(1)
                .padding(.horizontal, size.padding)
                .frame(maxWidth: size == .wide ? .infinity : nil, minHeight: size.height)
                .background(fill, in: Capsule())
                .contentShape(Capsule())
                .opacity(isEnabled ? 1 : 0.35)
                .pressEffect(configuration.isPressed, scale: 0.97)
        }
    }
}

/// The secondary button: a raised near-white capsule with the card rim.
struct LineButtonStyle: ButtonStyle {
    var size: CapsuleSize = .wide

    func makeBody(configuration: Configuration) -> some View {
        Face(configuration: configuration, size: size)
    }

    private struct Face: View {
        let configuration: ButtonStyleConfiguration
        let size: CapsuleSize
        @Environment(\.isEnabled) private var isEnabled

        var body: some View {
            configuration.label
                .font(size == .small ? .ui(.subheadline).weight(.medium) : .ui(.body).weight(.medium))
                .foregroundStyle(Color.ink)
                .lineLimit(1)
                .padding(.horizontal, size.padding)
                .frame(maxWidth: size == .wide ? .infinity : nil, minHeight: size.height)
                .background {
                    Capsule().fill(Color.pill)
                        .overlay(Capsule().strokeBorder(Color.rim, lineWidth: 1))
                        .shadow(color: .black.opacity(0.07), radius: 10, y: 4)
                }
                .contentShape(Capsule())
                .opacity(isEnabled ? 1 : 0.45)
                .pressEffect(configuration.isPressed, scale: 0.97, dim: 0.75)
        }
    }
}

/// A quiet grey capsule for small actions on cards and sheets.
struct SoftButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.ui(.subheadline))
            .foregroundStyle(Color.ink)
            .lineLimit(1)
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .background(Color.track, in: Capsule())
            .contentShape(Capsule())
            .pressEffect(configuration.isPressed, scale: 0.94, dim: 0.7)
    }
}

/// Press feedback for cards, tiles, chips and small icon buttons.
/// Smaller things squeeze a little more so the press still reads.
struct PressableStyle: ButtonStyle {
    var scale: CGFloat = 0.96
    var dim: Double = 0.88
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .pressEffect(configuration.isPressed, scale: scale, dim: dim)
    }
}

extension ButtonStyle where Self == PressableStyle {
    static var pressable: PressableStyle { PressableStyle() }
    /// For small targets: icons, text links, chips.
    static func pressable(_ scale: CGFloat, dim: Double = 0.7) -> PressableStyle {
        PressableStyle(scale: scale, dim: dim)
    }
}
