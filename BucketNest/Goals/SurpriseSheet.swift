import SwiftUI

/// "Surprise me": one random pending goal to work on next, with "Open goal" and
/// "Another one". Says so kindly when nothing is pending.
struct SurpriseSheet: View {
    let onOpen: (String) -> Void
    let onNewGoal: () -> Void
    let onIdeas: () -> Void

    @Environment(GoalStore.self) private var store
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var currentID: String?
    @State private var rolls = 0

    var body: some View {
        let pending = store.pending
        let current = currentID.flatMap { id in pending.first { $0.id == id } }

        VStack(alignment: .leading, spacing: 0) {
            SheetHeader(title: "Surprise me")

            ZStack {
                if let current {
                    SurpriseCard(goal: current, isOnlyOne: pending.count < 2)
                        .id(current.id)
                        .transition(Motion.handoff(reduceMotion: reduceMotion))
                } else if pending.isEmpty {
                    nothingPending
                        .transition(Motion.handoff(reduceMotion: reduceMotion))
                }
            }
            .frame(maxWidth: .infinity)
            .padding(.top, 18)
            .animation(Motion.swap, value: currentID)

            if let current {
                HStack(spacing: 10) {
                    Button {
                        roll(from: pending)
                    } label: {
                        Label("Another one", systemImage: "dice")
                    }
                    .buttonStyle(LineButtonStyle())
                    .disabled(pending.count < 2)

                    Button("Open Goal") { onOpen(current.id) }
                        .buttonStyle(InkButtonStyle())
                }
                .padding(.top, 20)
            } else if pending.isEmpty {
                HStack(spacing: 10) {
                    Button("Browse Ideas", action: onIdeas)
                        .buttonStyle(LineButtonStyle())
                    Button("New Goal", action: onNewGoal)
                        .buttonStyle(InkButtonStyle())
                }
                .padding(.top, 20)
            }
        }
        .frame(maxHeight: .infinity, alignment: .top)
        .padding(.horizontal, 22)
        .padding(.top, 24)
        .padding(.bottom, 12)
        // Header, one card height for every goal, and the buttons: no empty gap.
        .presentationDetents([.height(SurpriseCard.height + 158)])
        .presentationDragIndicator(.visible)
        .presentationBackground(Color.sheet)
        .presentationCornerRadius(38)
        .sensoryFeedback(.selection, trigger: rolls)
        .onAppear { if currentID == nil { roll(from: pending) } }
        // The suggestion was achieved or deleted elsewhere, or the first pending goal
        // just arrived: pick again.
        .onChange(of: pending.map(\.id)) { _, ids in
            if currentID.map({ !ids.contains($0) }) ?? !ids.isEmpty { roll(from: pending) }
        }
    }

    /// Picks a random pending goal, never the one already showing.
    private func roll(from pending: [Goal]) {
        let others = pending.filter { $0.id != currentID }
        guard let pick = others.randomElement() ?? pending.first else {
            currentID = nil
            return
        }
        currentID = pick.id
        rolls += 1
    }

    private var nothingPending: some View {
        VStack(spacing: 0) {
            Image(systemName: "sparkles")
                .font(.system(size: 26, weight: .light))
                .foregroundStyle(Color.inkSoft)
                .frame(width: 72, height: 72)
                .background(Color.track, in: Circle())
            Text(store.goals.isEmpty ? "Nothing to pick from yet" : "Everything's achieved")
                .font(.display(22))
                .foregroundStyle(Color.ink)
                .padding(.top, 18)
            Text(store.goals.isEmpty
                 ? "Add a goal or two, and this will pick one for you to work on next."
                 : "There's no pending goal left to suggest. That's worth a moment. When you're ready, add a new one or find one in Ideas.")
                .font(.ui(.subheadline))
                .foregroundStyle(Color.inkSoft)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 6)
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 30)
        .frame(maxWidth: .infinity, minHeight: SurpriseCard.height)
        .card(radius: 30)
    }
}

/// The suggested goal: its mark, title, deadline, progress and next step.
private struct SurpriseCard: View {
    /// Tall enough for the fullest card (a two-line title, progress and the next step),
    /// so every suggestion is the same size and swaps in place.
    static let height: CGFloat = 330

    let goal: Goal
    var isOnlyOne = false

    var body: some View {
        VStack(spacing: 0) {
            Text(isOnlyOne ? "The only goal waiting right now" : "Try this next")
                .font(.ui(.footnote))
                .foregroundStyle(Color.inkSoft)
            CategoryMark(category: goal.category, size: 76)
                .padding(.top, 14)
            Text(goal.title)
                .font(.display(24))
                .foregroundStyle(Color.ink)
                .multilineTextAlignment(.center)
                .lineLimit(2)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 16)
            Text("\(goal.category.title) · \(goal.dueLabel())")
                .font(.ui(.subheadline))
                .foregroundStyle(goal.isOverdue() ? Color.alert : Color.inkSoft)
                .padding(.top, 4)

            if !goal.steps.isEmpty {
                VStack(spacing: 8) {
                    HStack {
                        Text(goal.stepsLabel)
                        Spacer()
                        Text("\(Int((goal.progress * 100).rounded()))%")
                            .monospacedDigit()
                    }
                    .font(.ui(.footnote))
                    .foregroundStyle(Color.inkSoft)
                    ProgressBar(value: goal.progress)
                    if let next = goal.nextStep {
                        Text("Next step: \(next.title)")
                            .font(.ui(.subheadline))
                            .foregroundStyle(Color.ink)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .lineLimit(1)
                            .padding(.top, 4)
                    }
                }
                .padding(.top, 20)
            } else if !goal.description.isEmpty {
                Text(goal.description)
                    .font(.ui(.subheadline))
                    .foregroundStyle(Color.inkSoft)
                    .multilineTextAlignment(.center)
                    .lineLimit(3)
                    .padding(.top, 14)
            }
        }
        .padding(.horizontal, 22)
        .padding(.vertical, 24)
        .frame(maxWidth: .infinity, minHeight: Self.height)
        .card(radius: 30)
    }
}
