import SwiftUI

/// A goal as a reference-style card: the category mark on the left, the title with a grey
/// subtitle, the steps' progress, and a quiet status on the right.
///
/// The mark sits the same distance from the top, bottom and left edges, and the card's
/// corners share its centre, so the circle and the corner curve run parallel.
struct GoalRow: View {
    let goal: Goal
    var orbSize: CGFloat = 52

    private let inset: CGFloat = 12

    var body: some View {
        let radius = concentricRadius(orb: orbSize, inset: inset)
        HStack(spacing: 14) {
            CategoryMark(category: goal.category, size: orbSize)
            // The title gets the whole first line; the subtitle and the quiet status share
            // the second, so long titles aren't squeezed by the status.
            VStack(alignment: .leading, spacing: 2) {
                Text(goal.title)
                    .font(.display(17))
                    .foregroundStyle(Color.ink)
                    .lineLimit(1)
                    .frame(maxWidth: .infinity, alignment: .leading)
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(subtitle)
                        .foregroundStyle(Color.inkSoft)
                        .lineLimit(1)
                        .contentTransition(.numericText())
                    Spacer(minLength: 0)
                    status
                }
                .font(.ui(.footnote))
                if !goal.steps.isEmpty && !goal.isAchieved {
                    ProgressBar(value: goal.progress, height: 3)
                        .padding(.top, 5)
                }
            }
        }
        .frame(minHeight: orbSize)
        .padding(.leading, inset)
        .padding(.trailing, 20)
        .padding(.vertical, inset)
        .frame(maxWidth: .infinity, alignment: .leading)
        .card(radius: radius)
        .contentShape(RoundedRectangle(cornerRadius: radius, style: .continuous))
        .contentShape(.contextMenuPreview, RoundedRectangle(cornerRadius: radius, style: .continuous))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityText)
    }

    private var subtitle: String {
        if goal.isAchieved {
            return goal.memoryNote.isEmpty ? goal.category.title : goal.memoryNote
        }
        return goal.steps.isEmpty ? goal.metaLine : goal.stepsLabel
    }

    @ViewBuilder
    private var status: some View {
        let overdue = goal.isOverdue()
        Text(goal.isAchieved ? goal.achievedLabel : goal.dueLabel())
            .foregroundStyle(overdue ? Color.alert : Color.inkSoft)
            .lineLimit(1)
            .fixedSize()
            .layoutPriority(1)
    }

    private var accessibilityText: String {
        var parts = [goal.title, goal.category.title]
        if goal.isAchieved {
            parts.append(goal.achievedLabel)
        } else {
            if !goal.steps.isEmpty { parts.append(goal.stepsLabel) }
            parts.append(goal.dueLabel())
        }
        return parts.joined(separator: ", ")
    }
}
