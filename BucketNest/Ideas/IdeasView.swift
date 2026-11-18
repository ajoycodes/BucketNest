import SwiftUI

/// The Ideas tab: the bundled ideas by category, each one a tap away from the list.
struct IdeasView: View {
    @Environment(GoalStore.self) private var store
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var category: GoalCategory?

    private let ideas = IdeaLibrary.all

    var body: some View {
        let added = store.titleKeys
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    Text("\(ideas.count) ideas to get you started. Add one to your list in a tap, then make it your own.")
                        .font(.ui(.subheadline))
                        .foregroundStyle(Color.inkSoft)
                        .padding(.horizontal, 4)
                    CategoryFilter(selection: $category)
                        .padding(.bottom, 4)

                    ZStack(alignment: .top) {
                        list(added: added)
                            .id(category)
                            .transition(Motion.handoff(reduceMotion: reduceMotion))
                    }
                    .animation(Motion.swap, value: category)
                }
                .padding(.horizontal, 16)
                .padding(.top, 6)
                .padding(.bottom, 24)
            }
            .pageBackground()
            .navigationTitle("Ideas")
            .navigationBarTitleDisplayMode(.inline)
            .accountToolbar()
        }
    }

    private func list(added: Set<String>) -> some View {
        LazyVStack(alignment: .leading, spacing: 12) {
            if let category {
                ForEach(ideas.filter { $0.category == category }) { idea in
                    row(idea, added: added)
                }
            } else {
                ForEach(GoalCategory.allCases) { group in
                    SectionTitle(title: group.title)
                        .padding(.top, group == GoalCategory.allCases.first ? 0 : 14)
                    ForEach(ideas.filter { $0.category == group }) { idea in
                        row(idea, added: added)
                    }
                }
            }
        }
    }

    private func row(_ idea: Idea, added: Set<String>) -> some View {
        IdeaRow(idea: idea, isAdded: added.contains(GoalStore.key(idea.title))) {
            store.add(idea: idea)
        }
    }
}

/// An idea as a reference-style card: the mark on the left, the title and description,
/// and a round Add button on the right. Both circles are set in so the card's corners
/// run parallel to them: 28 + 12 on the left, 18 + 22 on the right, both 40.
private struct IdeaRow: View {
    let idea: Idea
    let isAdded: Bool
    let onAdd: () -> Void

    private let orb: CGFloat = 56
    private let inset: CGFloat = 12
    private let button: CGFloat = 36

    var body: some View {
        let radius = concentricRadius(orb: orb, inset: inset)
        HStack(spacing: 14) {
            CategoryMark(category: idea.category, size: orb)
            VStack(alignment: .leading, spacing: 2) {
                Text(idea.title)
                    .font(.display(17))
                    .foregroundStyle(Color.ink)
                    .lineLimit(1)
                Text(isAdded ? "On your list" : idea.description)
                    .font(.ui(.footnote))
                    .foregroundStyle(Color.inkSoft)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
                    .contentTransition(.opacity)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            AddButton(isAdded: isAdded, size: button, action: onAdd)
        }
        .frame(minHeight: orb)
        .padding(.leading, inset)
        .padding(.trailing, radius - button / 2)
        .padding(.vertical, inset)
        .card(radius: radius)
        .animation(Motion.swap, value: isAdded)
        .sensoryFeedback(.success, trigger: isAdded) { _, added in added }
        .accessibilityElement(children: .combine)
        .accessibilityAction(named: "Add to my list") { if !isAdded { onAdd() } }
    }
}

/// A round "Add to my list" button that turns into an ink tick once the idea is on the list.
private struct AddButton: View {
    let isAdded: Bool
    let size: CGFloat
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            ZStack {
                Circle().fill(isAdded ? Color.ink : Color.track)
                Image(systemName: isAdded ? "checkmark" : "plus")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(isAdded ? Color.onInk : Color.ink)
                    .contentTransition(.symbolEffect(.replace))
            }
            .frame(width: size, height: size)
            .contentShape(Circle())
        }
        .buttonStyle(.pressable(0.88, dim: 0.8))
        .disabled(isAdded)
        .accessibilityLabel(isAdded ? "Added to your list" : "Add to my list")
    }
}
