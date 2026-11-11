import SwiftUI

// The Pearl pieces, from Sillage: soft pages, rimmed cards with a round item, a grey
// segmented track with a raised white pill, category marks on one track, quiet progress bars.

// MARK: - Page

/// The page: a soft vertical grey-white with a faint warm glow at the top.
struct PearlBackground: View {
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let dark = scheme == .dark
        let warm = Color(hex: 0xE8CFC6)
        let cool = Color(hex: 0xD6D3E6)
        ZStack {
            LinearGradient(colors: [.pageTop, .pageBottom], startPoint: .top, endPoint: .bottom)
            RadialGradient(colors: [warm.opacity(dark ? 0.14 : 0.5), warm.opacity(0)],
                           center: UnitPoint(x: 0.92, y: 0.0), startRadius: 0, endRadius: 440)
            RadialGradient(colors: [cool.opacity(dark ? 0.05 : 0.35), cool.opacity(0)],
                           center: UnitPoint(x: 0.0, y: 0.62), startRadius: 0, endRadius: 380)
        }
    }
}

// MARK: - Category mark

/// The radius that keeps a card's corner concentric with a round item set `inset` in
/// from its edges, so the two curves run parallel.
func concentricRadius(orb: CGFloat, inset: CGFloat) -> CGFloat { orb / 2 + inset }

/// A category as a round item: one flat, soft tint of the category's colour with its
/// symbol in the middle. Never a gradient.
struct CategoryMark: View {
    let category: GoalCategory
    var size: CGFloat = 52

    var body: some View {
        ZStack {
            Circle().fill(category.disc)
            Image(systemName: category.symbol)
                // About 40% of the circle, so the symbol keeps clear room on every side.
                .font(.system(size: size * 0.38, weight: .regular))
                .foregroundStyle(category.glyph)
        }
        .frame(width: size, height: size)
        .overlay(Circle().strokeBorder(Color.rim, lineWidth: max(1, size / 50)))
        .shadow(color: .black.opacity(0.06), radius: size * 0.08, y: size * 0.03)
        .accessibilityHidden(true)
    }
}

// MARK: - Controls

/// The segmented control: a grey track with a raised white pill that slides.
struct Segmented<Value: Hashable>: View {
    @Binding var selection: Value
    let options: [Value]
    let label: (Value) -> String
    @Namespace private var pill

    var body: some View {
        HStack(spacing: 0) {
            ForEach(options, id: \.self) { option in
                let selected = selection == option
                Button {
                    guard !selected else { return }
                    withAnimation(Motion.select) { selection = option }
                } label: {
                    Text(label(option))
                        .font(.ui(.subheadline))
                        .foregroundStyle(selected ? Color.ink : Color.inkSoft)
                        .lineLimit(1)
                        .frame(maxWidth: .infinity, minHeight: 36)
                        .background {
                            if selected {
                                Capsule().fill(Color.pill)
                                    .shadow(color: .black.opacity(0.08), radius: 6, y: 2)
                                    .matchedGeometryEffect(id: "segment.pill", in: pill)
                            }
                        }
                        .contentShape(Capsule())
                }
                .buttonStyle(.pressable(0.97, dim: 0.9))
                .accessibilityAddTraits(selected ? .isSelected : [])
            }
        }
        .padding(3)
        .background(Color.track, in: Capsule())
        .sensoryFeedback(.selection, trigger: selection)
    }
}

/// The small spaced capitals for control labels. Only used inside sheets.
struct FieldLabel: View {
    let text: String
    init(_ text: String) { self.text = text }
    var body: some View {
        Text(text.uppercased())
            .font(.ui(size: 12, weight: .medium))
            .tracking(0.9)
            .foregroundStyle(Color.inkSoft)
            .padding(.leading, 4)
    }
}

/// The five categories as labelled marks on one grey track, for filtering a list. Tap
/// one to show only that category, and tap it again to show them all. `count` puts a
/// number after each name.
struct CategoryFilter: View {
    @Binding var selection: GoalCategory?
    var count: ((GoalCategory) -> Int)? = nil
    @Namespace private var pill

    var body: some View {
        HStack(spacing: 0) {
            ForEach(GoalCategory.allCases) { category in
                slot(category)
            }
        }
        .padding(3)
        // 18 + 3: the track's corners run parallel to the pill's.
        .background(Color.track, in: RoundedRectangle(cornerRadius: 21, style: .continuous))
        .sensoryFeedback(.selection, trigger: selection)
    }

    private func slot(_ category: GoalCategory) -> some View {
        let selected = category == selection
        let number = count?(category)
        return Button {
            withAnimation(Motion.select) { selection = selected ? nil : category }
        } label: {
            VStack(spacing: 6) {
                CategoryMark(category: category, size: 34)
                HStack(spacing: 3) {
                    Text(category.title)
                    if let number {
                        Text("\(number)")
                            .monospacedDigit()
                            .foregroundStyle(Color.inkSoft.opacity(0.8))
                            .contentTransition(.numericText())
                    }
                }
                .font(.ui(size: 11))
                .foregroundStyle(selected ? Color.ink : Color.inkSoft)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .padding(.horizontal, 2)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 9)
            .background {
                if selected {
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .fill(Color.pill)
                        .shadow(color: .black.opacity(0.08), radius: 6, y: 2)
                        .matchedGeometryEffect(id: "filter.pill", in: pill)
                }
            }
            // Says the chosen one can be tapped again to clear it.
            .overlay(alignment: .topTrailing) {
                if selected {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 12))
                        .foregroundStyle(Color.inkSoft.opacity(0.45))
                        .padding(4)
                        .transition(.opacity)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.pressable(0.94, dim: 0.85))
        .accessibilityLabel(number.map { "\(category.title), \($0)" } ?? category.title)
        .accessibilityHint(selected ? "Shows every category" : "Shows only \(category.title)")
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

/// The five categories as marks on one grey track, for the goal editor.
/// The raised pill slides to the chosen one.
struct CategoryPicker: View {
    @Binding var selection: GoalCategory
    @Namespace private var pill

    var body: some View {
        HStack(spacing: 0) {
            ForEach(GoalCategory.allCases) { category in
                let selected = category == selection
                Button {
                    guard !selected else { return }
                    withAnimation(Motion.select) { selection = category }
                } label: {
                    VStack(spacing: 7) {
                        CategoryMark(category: category, size: 36)
                        Text(category.title)
                            .font(.ui(size: 11))
                            .foregroundStyle(selected ? Color.ink : Color.inkSoft)
                            .lineLimit(1)
                            .fixedSize()
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 10)
                    .background {
                        if selected {
                            RoundedRectangle(cornerRadius: 18, style: .continuous)
                                .fill(Color.pill)
                                .shadow(color: .black.opacity(0.08), radius: 6, y: 2)
                                .matchedGeometryEffect(id: "category.pill", in: pill)
                        }
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.pressable(0.94, dim: 0.85))
                .accessibilityLabel(category.title)
                .accessibilityAddTraits(selected ? .isSelected : [])
            }
        }
        .padding(3)
        // 18 + 3: the track's corners run parallel to the pill's.
        .background(Color.track, in: RoundedRectangle(cornerRadius: 21, style: .continuous))
        .sensoryFeedback(.selection, trigger: selection)
    }
}

// MARK: - Progress

/// A thin grey track with a dark grey fill that grows on a soft spring.
struct ProgressBar: View {
    var value: Double
    var height: CGFloat = 4
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let clamped = min(max(value, 0), 1)
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(Color.well)
                Capsule().fill(Color.barFill)
                    .frame(width: clamped == 0 ? 0 : max(height, geo.size.width * clamped))
            }
        }
        .frame(height: height)
        .animation(reduceMotion ? .easeOut(duration: 0.2) : Motion.fill, value: clamped)
        .accessibilityElement()
        .accessibilityLabel("Progress")
        .accessibilityValue("\(Int((clamped * 100).rounded())) percent")
    }
}

/// The round tick in front of a step. Ticking fills it with ink and bounces the check.
struct Tick: View {
    let done: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack {
            Circle()
                .strokeBorder(Color.inkSoft.opacity(0.55), lineWidth: 1.5)
                .opacity(done ? 0 : 1)
            Circle()
                .fill(Color.ink)
                .scaleEffect(done || reduceMotion ? 1 : 0.5)
                .opacity(done ? 1 : 0)
            Image(systemName: "checkmark")
                .font(.system(size: 12, weight: .bold))
                .foregroundStyle(Color.onInk)
                .opacity(done ? 1 : 0)
                .symbolEffect(.bounce, value: reduceMotion ? false : done)
        }
        .frame(width: 26, height: 26)
        .animation(reduceMotion ? .easeOut(duration: 0.15) : Motion.toggle, value: done)
    }
}

// MARK: - Text pieces

/// A heading above a group of cards, with an optional grey count.
struct SectionTitle: View {
    let title: String
    var detail: String? = nil

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text(title)
                .font(.display(20))
                .foregroundStyle(Color.ink)
            if let detail {
                Text(detail)
                    .font(.ui(.subheadline))
                    .foregroundStyle(Color.inkSoft)
                    .contentTransition(.numericText())
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 4)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }
}

/// A sheet's title with a round close button.
struct SheetHeader: View {
    let title: String
    var disabled = false
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        HStack {
            Text(title)
                .font(.display(24))
                .foregroundStyle(Color.ink)
            Spacer()
            Button {
                dismiss()
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(Color.inkSoft)
                    .frame(width: 32, height: 32)
                    .background(Color.track, in: Circle())
                    .contentShape(Circle())
            }
            .buttonStyle(.pressable(0.88))
            .disabled(disabled)
            .accessibilityLabel("Close")
        }
    }
}

/// A red-tinted capsule for an overdue deadline.
struct OverdueFlag: View {
    let text: String

    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: "exclamationmark")
                .font(.system(size: 10, weight: .bold))
            Text(text)
                .font(.ui(.footnote))
        }
        .foregroundStyle(Color.alert)
        .padding(.horizontal, 9)
        .padding(.vertical, 4)
        .background(Color.alert.opacity(0.12), in: Capsule())
        .fixedSize()
    }
}

// MARK: - Cards

/// A centred card with a symbol in a soft circle, a title and a message, for empty,
/// error and "nothing matches" states. Optional buttons below.
struct MessageCard<Actions: View>: View {
    let symbol: String
    let title: String
    let message: String
    @ViewBuilder var actions: () -> Actions

    var body: some View {
        VStack(spacing: 0) {
            Image(systemName: symbol)
                .font(.system(size: 26, weight: .light))
                .foregroundStyle(Color.inkSoft)
                .frame(width: 64, height: 64)
                .background(Color.track, in: Circle())
            Text(title)
                .font(.display(21))
                .foregroundStyle(Color.ink)
                .multilineTextAlignment(.center)
                .padding(.top, 16)
            Text(message)
                .font(.ui(.subheadline))
                .foregroundStyle(Color.inkSoft)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 6)
            actions()
                .padding(.top, 20)
        }
        .padding(.horizontal, 24)
        .padding(.top, 28)
        .padding(.bottom, 26)
        .frame(maxWidth: .infinity)
        .card(radius: 30)
    }
}

extension MessageCard where Actions == EmptyView {
    init(symbol: String, title: String, message: String) {
        self.init(symbol: symbol, title: title, message: message, actions: { EmptyView() })
    }
}

/// A big-number tile. Tiles in one row share the tallest one's height
/// (put the row in `.fixedSize(horizontal: false, vertical: true)`).
struct StatTile<Footer: View>: View {
    let value: String
    let label: String
    @ViewBuilder var footer: () -> Footer

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(value)
                .font(.display(40))
                .monospacedDigit()
                .foregroundStyle(Color.ink)
                .contentTransition(.numericText())
            Text(label)
                .font(.ui(.subheadline))
                .foregroundStyle(Color.ink)
                .padding(.top, 2)
            Spacer(minLength: 12)
            footer()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .padding(18)
        .card(radius: 26)
        .accessibilityElement(children: .combine)
    }
}
