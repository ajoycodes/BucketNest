import SwiftUI

/// A goal's page, pushed from any tab. Reads the goal live from the store, so ticks,
/// edits and changes from another device show up straight away.
struct GoalDetailView: View {
    let goalID: String
    @Environment(GoalStore.self) private var store

    var body: some View {
        Group {
            if let goal = store.goal(id: goalID) {
                GoalPage(goal: goal)
            } else if store.isLoading {
                ProgressView()
            } else {
                VStack {
                    MessageCard(symbol: "questionmark.circle", title: "Goal not found",
                                message: "It may have been deleted.")
                    Spacer()
                }
                .padding(16)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .pageBackground()
    }
}

private struct GoalPage: View {
    let goal: Goal

    @Environment(GoalStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var editing: EditorTarget?
    @State private var achieving = false
    @State private var confirmingDelete = false
    @State private var newStep = ""
    @State private var renamingID: String?
    @State private var renameText = ""
    @State private var photos: GoalPhotos?
    @FocusState private var focus: StepFocus?

    private enum StepFocus: Hashable {
        case new
        case rename(String)
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                header
                if goal.isAchieved {
                    memory
                        .transition(Motion.handoff(reduceMotion: reduceMotion))
                }
                // Photos belong to the memory, so the card shows on achieved goals, and on
                // a goal moved back to pending only while it still has photos.
                if let photos, goal.isAchieved || !photos.photos.isEmpty {
                    PhotosCard(goal: goal, photos: photos)
                        .transition(Motion.handoff(reduceMotion: reduceMotion))
                }
                steps
            }
            .padding(.horizontal, 16)
            .padding(.top, 8)
            .padding(.bottom, 24)
            .animation(Motion.swap, value: goal.isAchieved)
        }
        .scrollDismissesKeyboard(.interactively)
        .navigationTitle(goal.category.title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    Button("Edit", systemImage: "pencil") { editing = .edit(goal) }
                    if goal.isAchieved {
                        Button("Move Back to Pending", systemImage: "arrow.uturn.backward") { store.reopen(goal) }
                    }
                    Button("Delete", systemImage: "trash", role: .destructive) { confirmingDelete = true }
                } label: {
                    Image(systemName: "ellipsis")
                }
                .tint(Color.ink)
                .accessibilityLabel("More")
            }
        }
        .safeAreaInset(edge: .bottom) {
            if !goal.isAchieved && focus == nil {
                Button {
                    achieving = true
                } label: {
                    Label("Mark as Achieved", systemImage: "checkmark")
                }
                .buttonStyle(InkButtonStyle(size: .regular))
                .shadow(color: .black.opacity(0.18), radius: 14, y: 8)
                .padding(.bottom, 10)
                .transition(.opacity.combined(with: .move(edge: .bottom)))
            }
        }
        .animation(Motion.swap, value: focus == nil)
        .sheet(item: $editing) { target in
            GoalEditorView(target: target)
        }
        .sheet(isPresented: $achieving) {
            AchieveSheet(goal: goal)
        }
        .confirmationDialog("Delete this goal?", isPresented: $confirmingDelete, titleVisibility: .visible) {
            Button("Delete Goal", role: .destructive) {
                let doomed = goal
                dismiss()
                store.delete(doomed)
            }
        } message: {
            Text("“\(goal.title)”, its steps and its photos will be removed for good.")
        }
        .sensoryFeedback(.success, trigger: goal.isAchieved) { _, achieved in achieved }
        .task {
            let live = GoalPhotos(store: store, goalID: goal.id)
            photos = live
            live.start()
        }
        .onDisappear { photos?.stop() }
        #if DEBUG
        .task { if DebugLaunch.takeFlag("-achieve") { achieving = true } }
        #endif
    }

    // MARK: - Header

    private var header: some View {
        VStack(spacing: 0) {
            CategoryMark(category: goal.category, size: 76)
            Text(goal.title)
                .font(.display(26))
                .foregroundStyle(Color.ink)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 16)
            Text(goal.metaLine)
                .font(.ui(.subheadline))
                .foregroundStyle(Color.inkSoft)
                .padding(.top, 4)
            dateBadge
                .padding(.top, 14)
            if !goal.description.isEmpty {
                Text(goal.description)
                    .font(.ui(.body))
                    .foregroundStyle(Color.ink.opacity(0.85))
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 16)
            }
        }
        .padding(.horizontal, 22)
        .padding(.top, 26)
        .padding(.bottom, 24)
        .frame(maxWidth: .infinity)
        .card(radius: 30)
    }

    @ViewBuilder
    private var dateBadge: some View {
        if goal.isAchieved {
            badge(goal.achievedLabel, symbol: "checkmark.seal", color: .inkSoft)
        } else if goal.isOverdue() {
            OverdueFlag(text: overdueText)
        } else if let target = goal.targetDate {
            badge("\(goal.dueLabel()) · \(GoalDates.short(target))", symbol: "calendar", color: .inkSoft)
        } else {
            badge("No target date", symbol: "calendar", color: .inkSoft)
        }
    }

    private var overdueText: String {
        guard let target = goal.targetDate else { return goal.dueLabel() }
        return "\(goal.dueLabel()) · \(GoalDates.short(target))"
    }

    private func badge(_ text: String, symbol: String, color: Color) -> some View {
        Label(text, systemImage: symbol)
            .font(.ui(.footnote))
            .foregroundStyle(color)
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .background(Color.track, in: Capsule())
    }

    // MARK: - Achieved

    private var memory: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 8) {
                Image(systemName: "checkmark.seal.fill")
                Text("Achieved")
                Spacer()
                if let achievedAt = goal.achievedAt {
                    Text(GoalDates.long(achievedAt))
                        .foregroundStyle(Color.inkSoft)
                }
            }
            .font(.ui(.subheadline))
            .foregroundStyle(Color.ink)

            if goal.memoryNote.isEmpty {
                Text("No memory note.")
                    .font(.ui(.body))
                    .foregroundStyle(Color.inkSoft)
                    .padding(.top, 12)
            } else {
                Text("“\(goal.memoryNote)”")
                    .font(.display(19))
                    .foregroundStyle(Color.ink)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 12)
            }

            Button {
                store.reopen(goal)
            } label: {
                Label("Move Back to Pending", systemImage: "arrow.uturn.backward")
            }
            .buttonStyle(SoftButtonStyle())
            .padding(.top, 16)
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .card(radius: 28)
    }

    // MARK: - Steps

    private var steps: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .firstTextBaseline) {
                Text("Steps")
                    .font(.display(20))
                    .foregroundStyle(Color.ink)
                Spacer()
                if !goal.steps.isEmpty {
                    Text(goal.stepsLabel)
                        .font(.ui(.subheadline))
                        .foregroundStyle(Color.inkSoft)
                        .contentTransition(.numericText())
                        .animation(Motion.swap, value: goal.doneCount)
                }
            }

            if goal.steps.isEmpty {
                Text("Break this goal into small steps you can tick off.")
                    .font(.ui(.subheadline))
                    .foregroundStyle(Color.inkSoft)
                    .padding(.top, 6)
            } else {
                ProgressBar(value: goal.progress, height: 5)
                    .padding(.top, 12)
                    .padding(.bottom, 4)

                VStack(spacing: 0) {
                    ForEach(Array(goal.steps.enumerated()), id: \.element.id) { index, step in
                        if index > 0 {
                            Rectangle().fill(Color.hairline).frame(height: 1).padding(.leading, 38)
                        }
                        stepRow(step, index: index)
                    }
                }
                .animation(Motion.swap, value: goal.steps.map(\.id))
            }

            addStepField
                .padding(.top, 12)
        }
        .padding(.horizontal, 18)
        .padding(.top, 18)
        .padding(.bottom, 16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .card(radius: 28)
    }

    @ViewBuilder
    private func stepRow(_ step: GoalStep, index: Int) -> some View {
        if renamingID == step.id {
            HStack(spacing: 12) {
                Tick(done: step.done)
                TextField("Step", text: $renameText)
                    .focused($focus, equals: .rename(step.id))
                    .submitLabel(.done)
                    .onSubmit { commitRename(step) }
                Button("Done") { commitRename(step) }
                    .font(.ui(.subheadline).weight(.medium))
                    .buttonStyle(.pressable(0.9))
            }
            .padding(.vertical, 12)
            .onChange(of: focus) { _, now in
                if now != .rename(step.id) { commitRename(step) }
            }
        } else {
            HStack(spacing: 8) {
                Button {
                    store.toggleStep(step.id, in: goal.id)
                } label: {
                    HStack(spacing: 12) {
                        Tick(done: step.done)
                        Text(step.title)
                            .font(.ui(.body))
                            .foregroundStyle(step.done ? Color.inkSoft : Color.ink)
                            .strikethrough(step.done, color: Color.inkSoft.opacity(0.6))
                            .multilineTextAlignment(.leading)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .animation(.easeOut(duration: 0.2), value: step.done)
                    }
                    .padding(.vertical, 12)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.pressable(0.98, dim: 0.8))
                .sensoryFeedback(.impact(weight: .light), trigger: step.done)
                .accessibilityLabel(step.title)
                .accessibilityValue(step.done ? "Done" : "Not done")
                .accessibilityHint("Double-tap to \(step.done ? "untick" : "tick") this step")

                Menu {
                    Button("Rename", systemImage: "pencil") { startRename(step) }
                    if index > 0 {
                        Button("Move Up", systemImage: "arrow.up") { store.moveStep(step.id, in: goal.id, by: -1) }
                    }
                    if index < goal.steps.count - 1 {
                        Button("Move Down", systemImage: "arrow.down") { store.moveStep(step.id, in: goal.id, by: 1) }
                    }
                    Button("Delete Step", systemImage: "trash", role: .destructive) {
                        store.deleteStep(step.id, in: goal.id)
                    }
                } label: {
                    Image(systemName: "ellipsis")
                        .font(.ui(.subheadline).weight(.semibold))
                        .foregroundStyle(Color.inkSoft)
                        .frame(width: 34, height: 34)
                        .contentShape(Circle())
                }
                .tint(Color.ink)
                .accessibilityLabel("Step options")
            }
            .transition(.opacity)
        }
    }

    private var addStepField: some View {
        HStack(spacing: 12) {
            Image(systemName: "plus")
                .font(.ui(.body))
                .foregroundStyle(Color.inkSoft)
                .frame(width: 26)
            TextField("Add a step", text: $newStep)
                .focused($focus, equals: .new)
                .submitLabel(.done)
                .onSubmit(addStep)
            if !newStep.trimmingCharacters(in: .whitespaces).isEmpty {
                Button("Add", action: addStep)
                    .buttonStyle(SoftButtonStyle())
                    .transition(.opacity)
            }
        }
        .padding(.leading, 12)
        .padding(.trailing, 8)
        .frame(minHeight: 50)
        .background(Color.track, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .animation(.easeOut(duration: 0.15), value: newStep.isEmpty)
        .onChange(of: newStep) { _, value in
            if value.count > GoalStep.titleLimit { newStep = String(value.prefix(GoalStep.titleLimit)) }
        }
    }

    private func addStep() {
        let title = newStep
        guard !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            focus = nil
            return
        }
        withAnimation(Motion.swap) {
            store.addStep(title, to: goal.id)
        }
        newStep = ""
        // Stay in the field, ready for the next step.
        focus = .new
    }

    private func startRename(_ step: GoalStep) {
        renameText = step.title
        renamingID = step.id
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(80))
            focus = .rename(step.id)
        }
    }

    private func commitRename(_ step: GoalStep) {
        guard renamingID == step.id else { return }
        if renameText.trimmingCharacters(in: .whitespacesAndNewlines) != step.title {
            store.renameStep(step.id, in: goal.id, to: renameText)
        }
        renamingID = nil
        if focus == .rename(step.id) { focus = nil }
    }
}
