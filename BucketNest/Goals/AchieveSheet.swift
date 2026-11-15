import SwiftUI

/// "Mark as achieved": a completion date (today unless changed), a short memory note
/// and up to four photos.
struct AchieveSheet: View {
    let goal: Goal

    @Environment(GoalStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var date = Date.now
    @State private var note: String
    @State private var isSaving = false
    @State private var errorMessage: String?
    @State private var picked: [PickedPhoto] = []
    @State private var existing: GoalPhotos?
    @FocusState private var noteFocused: Bool

    init(goal: Goal) {
        self.goal = goal
        _note = State(initialValue: goal.memoryNote)
    }

    private var endOfToday: Date {
        Calendar.current.date(byAdding: .day, value: 1, to: Calendar.current.startOfDay(for: .now))?
            .addingTimeInterval(-1) ?? .now
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            SheetHeader(title: "Mark as achieved", disabled: isSaving)
            HStack(spacing: 10) {
                CategoryMark(category: goal.category, size: 28)
                Text(goal.title)
                    .font(.ui(.subheadline))
                    .foregroundStyle(Color.inkSoft)
                    .lineLimit(2)
            }
            .padding(.top, 10)

            FieldLabel("Completed on")
                .padding(.top, 24)
                .padding(.bottom, 8)
            HStack(spacing: 12) {
                Image(systemName: "calendar")
                    .foregroundStyle(Color.inkSoft)
                    .frame(width: 22)
                DatePicker("Date", selection: $date, in: ...endOfToday, displayedComponents: .date)
            }
            .padding(.leading, 16)
            .padding(.trailing, 10)
            .frame(minHeight: 52)
            .background(Color.track, in: RoundedRectangle(cornerRadius: 16, style: .continuous))

            FieldLabel("Memory note")
                .padding(.top, 20)
                .padding(.bottom, 8)
            TextField("What do you want to remember about it?", text: $note, axis: .vertical)
                .focused($noteFocused)
                .lineLimit(3...5)
                .pearlField(icon: "quote.opening", multiline: true)

            FieldLabel("Photos")
                .padding(.top, 20)
                .padding(.bottom, 8)
            PhotoPickRow(picked: $picked, limit: existing?.remaining ?? PhotoLimits.perGoal)

            if let errorMessage {
                Label(errorMessage, systemImage: "exclamationmark.circle")
                    .font(.ui(.footnote))
                    .foregroundStyle(Color.alert)
                    .padding(.top, 12)
                    .padding(.leading, 4)
            }

            Spacer(minLength: 20)

            Button(action: save) {
                ZStack {
                    Label("Mark as Achieved", systemImage: "checkmark").opacity(isSaving ? 0 : 1)
                    ProgressView().tint(Color.onInk).opacity(isSaving ? 1 : 0)
                }
            }
            .buttonStyle(InkButtonStyle())
            .disabled(isSaving)
        }
        .padding(.horizontal, 22)
        .padding(.top, 26)
        .padding(.bottom, 12)
        .presentationDetents([.height(548), .large])
        .presentationDragIndicator(.visible)
        .presentationBackground(Color.sheet)
        .presentationCornerRadius(38)
        .interactiveDismissDisabled(isSaving)
        .task {
            // Photos already on the goal (from an earlier achievement) count towards the four.
            let photos = GoalPhotos(store: store, goalID: goal.id)
            existing = photos
            photos.start()
        }
        .onDisappear { existing?.stop() }
        .onChange(of: note) { _, value in
            if value.count > Goal.noteLimit { note = String(value.prefix(Goal.noteLimit)) }
        }
    }

    private func save() {
        noteFocused = false
        isSaving = true
        errorMessage = nil
        Task {
            do {
                try await store.achieve(goal, on: date, note: note)
                if !picked.isEmpty {
                    await store.addPhotos(picked.map(\.data), to: goal.id)
                }
                dismiss()
            } catch {
                print("Achieve failed:", error.localizedDescription)
                errorMessage = "Couldn't save. Please try again."
                isSaving = false
            }
        }
    }
}
