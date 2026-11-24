import SwiftUI

/// The progress dashboard: totals, the achieved share, a count per category and the
/// next deadlines, with overdue ones flagged.
struct DashboardView: View {
    @Environment(GoalStore.self) private var store

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 14) {
                    tiles
                    categories
                    deadlines
                }
                .padding(.horizontal, 16)
                .padding(.top, 6)
                .padding(.bottom, 24)
            }
            .pageBackground()
            .navigationTitle("Dashboard")
            .navigationBarTitleDisplayMode(.inline)
            .accountToolbar()
            .navigationDestination(for: GoalRoute.self) { route in
                GoalDetailView(goalID: route.id)
            }
        }
    }

    // MARK: - Totals

    private var tiles: some View {
        let total = store.goals.count
        let achieved = store.achieved.count
        let share = total == 0 ? 0 : Double(achieved) / Double(total)
        return HStack(spacing: 12) {
            StatTile(value: "\(total)", label: total == 1 ? "Goal" : "Total goals") {
                Text("\(total - achieved) pending")
                    .font(.ui(.footnote))
                    .foregroundStyle(Color.inkSoft)
            }
            StatTile(value: "\(achieved)", label: "Achieved") {
                VStack(alignment: .leading, spacing: 8) {
                    Text("\(Int((share * 100).rounded()))% of your goals")
                        .font(.ui(.footnote))
                        .foregroundStyle(Color.inkSoft)
                        .contentTransition(.numericText())
                    ProgressBar(value: share)
                }
            }
        }
        // Both tiles take the taller one's height.
        .fixedSize(horizontal: false, vertical: true)
        .animation(Motion.swap, value: total)
        .animation(Motion.swap, value: achieved)
    }

    // MARK: - Categories

    private var categories: some View {
        let total = store.goals.count
        return VStack(alignment: .leading, spacing: 0) {
            cardTitle("By category")
            ForEach(Array(GoalCategory.allCases.enumerated()), id: \.element) { index, category in
                let inCategory = store.goals.filter { $0.category == category }
                let done = inCategory.filter(\.isAchieved).count
                if index > 0 {
                    Rectangle().fill(Color.hairline).frame(height: 1).padding(.leading, 54)
                }
                HStack(spacing: 14) {
                    CategoryMark(category: category, size: 40)
                    VStack(alignment: .leading, spacing: 7) {
                        HStack(alignment: .firstTextBaseline) {
                            Text(category.title)
                                .font(.display(17))
                                .foregroundStyle(Color.ink)
                            Text(done == 0 ? "" : "\(done) achieved")
                                .font(.ui(.footnote))
                                .foregroundStyle(Color.inkSoft)
                            Spacer()
                            Text("\(inCategory.count)")
                                .font(.display(19, weight: .medium))
                                .monospacedDigit()
                                .foregroundStyle(Color.ink)
                                .contentTransition(.numericText())
                        }
                        ProgressBar(value: total == 0 ? 0 : Double(inCategory.count) / Double(total), height: 4)
                    }
                }
                .padding(.vertical, 11)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(category.title): \(inCategory.count) goals, \(done) achieved")
            }
        }
        .padding(.horizontal, 18)
        .padding(.top, 18)
        .padding(.bottom, 10)
        .card(radius: 28)
    }

    // MARK: - Deadlines

    private var deadlines: some View {
        let upcoming = Array(store.pending.filter { $0.targetDate != nil }.prefix(5))
        return VStack(alignment: .leading, spacing: 0) {
            cardTitle("Upcoming deadlines")
            if upcoming.isEmpty {
                Text("No deadlines yet. Give a pending goal a target date and it will show up here.")
                    .font(.ui(.subheadline))
                    .foregroundStyle(Color.inkSoft)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 2)
                    .padding(.bottom, 10)
            }
            ForEach(Array(upcoming.enumerated()), id: \.element.id) { index, goal in
                if index > 0 {
                    Rectangle().fill(Color.hairline).frame(height: 1).padding(.leading, 54)
                }
                NavigationLink(value: GoalRoute(id: goal.id)) {
                    HStack(spacing: 14) {
                        CategoryMark(category: goal.category, size: 40)
                        // Title on its own line; the date and the status share the second.
                        VStack(alignment: .leading, spacing: 3) {
                            Text(goal.title)
                                .font(.display(17))
                                .foregroundStyle(Color.ink)
                                .lineLimit(1)
                                .frame(maxWidth: .infinity, alignment: .leading)
                            HStack(alignment: .center, spacing: 8) {
                                Text(goal.targetDate.map(GoalDates.weekday) ?? "")
                                    .font(.ui(.footnote))
                                    .foregroundStyle(Color.inkSoft)
                                    .lineLimit(1)
                                Spacer(minLength: 0)
                                if goal.isOverdue() {
                                    OverdueFlag(text: goal.dueLabel())
                                } else {
                                    Text(goal.dueLabel())
                                        .font(.ui(.footnote))
                                        .foregroundStyle(Color.inkSoft)
                                        .fixedSize()
                                }
                            }
                        }
                    }
                    .padding(.vertical, 10)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.pressable(0.98, dim: 0.8))
                .accessibilityLabel("\(goal.title), \(goal.dueLabel())")
            }
        }
        .padding(.horizontal, 18)
        .padding(.top, 18)
        .padding(.bottom, 8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .card(radius: 28)
    }

    private func cardTitle(_ text: String) -> some View {
        Text(text)
            .font(.display(20))
            .foregroundStyle(Color.ink)
            .padding(.bottom, 8)
            .accessibilityAddTraits(.isHeader)
    }
}
