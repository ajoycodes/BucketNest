import SwiftUI

/// What the editor sheet is for: a new goal or an existing one.
enum EditorTarget: Identifiable {
    case new
    case edit(Goal)

    var id: String {
        switch self {
        case .new: "new"
        case .edit(let goal): goal.id
        }
    }
}

/// Title, description, category, priority and target date, for adding and editing.
struct GoalEditorView: View {
    let target: EditorTarget

    @Environment(GoalStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var draft: GoalDraft
    @State private var isSaving = false
    @State private var errorMessage: String?
    @FocusState private var focus: Field?

    private enum Field {
        case title, description
    }

    init(target: EditorTarget) {
        self.target = target
        if case .edit(let goal) = target {
            _draft = State(initialValue: GoalDraft(goal: goal))
        } else {
            _draft = State(initialValue: GoalDraft())
        }
    }

    private var isNew: Bool {
        if case .new = target { return true }
        return false
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                SheetHeader(title: isNew ? "New goal" : "Edit goal", disabled: isSaving)

                label("Title")
                TextField("What do you want to do?", text: $draft.title)
                    .focused($focus, equals: .title)
                    .submitLabel(.next)
                    .onSubmit { focus = .description }
                    .pearlField(icon: "flag")

                label("Description")
                TextField("Why it matters, where, with whom (optional)", text: $draft.description, axis: .vertical)
                    .focused($focus, equals: .description)
                    .lineLimit(3...6)
                    .pearlField(icon: "text.alignleft", multiline: true)

                label("Category")
                CategoryPicker(selection: $draft.category)

                label("Priority")
                Segmented(selection: $draft.priority, options: GoalPriority.allCases) { $0.title }

                label("Target date")
                TargetDateField(date: $draft.targetDate)

                if let errorMessage {
                    Label(errorMessage, systemImage: "exclamationmark.circle")
                        .font(.ui(.footnote))
                        .foregroundStyle(Color.alert)
                        .padding(.top, 14)
                        .padding(.leading, 4)
                }

                Button(action: save) {
                    ZStack {
                        Text(isNew ? "Add Goal" : "Save Changes").opacity(isSaving ? 0 : 1)
                        ProgressView().tint(Color.onInk).opacity(isSaving ? 1 : 0)
                    }
                }
                .buttonStyle(InkButtonStyle())
                .disabled(draft.cleanTitle.isEmpty || isSaving)
                .padding(.top, 26)
            }
            .padding(.horizontal, 22)
            .padding(.top, 26)
            .padding(.bottom, 16)
        }
        .scrollBounceBehavior(.basedOnSize)
        .scrollDismissesKeyboard(.interactively)
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
        .presentationBackground(Color.sheet)
        .presentationCornerRadius(38)
        .interactiveDismissDisabled(isSaving)
        .onChange(of: draft.title) { _, value in
            if value.count > Goal.titleLimit { draft.title = String(value.prefix(Goal.titleLimit)) }
        }
        .onChange(of: draft.description) { _, value in
            if value.count > Goal.descriptionLimit { draft.description = String(value.prefix(Goal.descriptionLimit)) }
        }
    }

    private func label(_ text: String) -> some View {
        FieldLabel(text)
            .padding(.top, 20)
            .padding(.bottom, 8)
    }

    private func save() {
        focus = nil
        isSaving = true
        errorMessage = nil
        Task {
            do {
                switch target {
                case .new: try await store.add(draft)
                case .edit(let goal): try await store.update(goal, with: draft)
                }
                dismiss()
            } catch {
                print("Save failed:", error.localizedDescription)
                errorMessage = "Couldn't save the goal. Please try again."
                isSaving = false
            }
        }
    }
}

/// The target date in a grey well: a date picker with a remove button, or "No target date"
/// with an Add button.
private struct TargetDateField: View {
    @Binding var date: Date?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "calendar")
                .font(.ui(.body))
                .foregroundStyle(Color.inkSoft)
                .frame(width: 22)
            ZStack(alignment: .leading) {
                if let current = date {
                    HStack(spacing: 8) {
                        DatePicker("Target date",
                                   selection: Binding(get: { current }, set: { date = $0 }),
                                   displayedComponents: .date)
                        Button {
                            withAnimation(Motion.swap) { date = nil }
                        } label: {
                            Image(systemName: "xmark.circle.fill")
                                .font(.system(size: 18))
                                .foregroundStyle(Color.inkSoft.opacity(0.6))
                        }
                        .buttonStyle(.pressable(0.85))
                        .accessibilityLabel("Remove target date")
                    }
                    .transition(Motion.handoff(reduceMotion: reduceMotion))
                } else {
                    HStack {
                        Text("No target date")
                            .foregroundStyle(Color.inkSoft)
                        Spacer()
                        Button("Add Date") {
                            withAnimation(Motion.swap) { date = GoalDraft.suggestedDate }
                        }
                        .buttonStyle(SoftButtonStyle())
                    }
                    .transition(Motion.handoff(reduceMotion: reduceMotion))
                }
            }
        }
        .padding(.leading, 16)
        .padding(.trailing, 10)
        .frame(minHeight: 52)
        .background(Color.track, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }
}
