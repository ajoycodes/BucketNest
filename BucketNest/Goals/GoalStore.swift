import Foundation
import Observation
import FirebaseFirestore

/// Create, read, update and delete for one user's goals in Cloud Firestore,
/// kept live with a snapshot listener.
@MainActor
@Observable
final class GoalStore {
    private(set) var goals: [Goal] = []
    private(set) var isLoading = true
    private(set) var loadError: String?
    /// Set when a quick write (a tick, a new step, an idea) fails. Shown as an alert.
    var writeError: String?

    @ObservationIgnored let uid: String
    @ObservationIgnored private var listener: ListenerRegistration?

    init(uid: String) {
        self.uid = uid
    }

    var collection: CollectionReference {
        Firestore.firestore().collection("users").document(uid).collection("goals")
    }

    // MARK: Read

    /// Keeps `goals` in sync with Firestore. Local writes show up at once, before the
    /// server confirms them.
    func startListening() {
        guard listener == nil else { return }
        listener = collection
            .order(by: "createdAt", descending: true)
            .addSnapshotListener { [weak self] snapshot, error in
                MainActor.assumeIsolated {
                    guard let self else { return }
                    if let snapshot {
                        self.goals = snapshot.documents.map(Goal.init(document:))
                        self.loadError = nil
                    } else {
                        self.loadError = "Couldn't load your goals. Check your connection and open the app again."
                        print("Goal listener error:", error?.localizedDescription ?? "unknown")
                    }
                    self.isLoading = false
                }
            }
    }

    func stopListening() {
        listener?.remove()
        listener = nil
    }

    func goal(id: String) -> Goal? {
        goals.first { $0.id == id }
    }

    /// Pending goals: nearest target date first, undated ones last, then by priority.
    var pending: [Goal] {
        goals.filter { !$0.isAchieved }.sorted { a, b in
            switch (a.targetDate, b.targetDate) {
            case let (x?, y?) where x != y: return x < y
            case (.some, nil): return true
            case (nil, .some): return false
            default: break
            }
            if a.priority != b.priority { return a.priority.rank > b.priority.rank }
            return (a.createdAt ?? .distantFuture) > (b.createdAt ?? .distantFuture)
        }
    }

    /// Achieved goals, most recent first.
    var achieved: [Goal] {
        goals.filter(\.isAchieved).sorted { ($0.achievedAt ?? .distantPast) > ($1.achievedAt ?? .distantPast) }
    }

    /// Lowercased titles, to mark ideas that are already on the list.
    var titleKeys: Set<String> {
        Set(goals.map { Self.key($0.title) })
    }

    static func key(_ title: String) -> String {
        title.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
    }

    // MARK: Create

    private func fields(for draft: GoalDraft) -> [String: Any] {
        [
            "title": draft.cleanTitle,
            "description": draft.cleanDescription,
            "category": draft.category.rawValue,
            "priority": draft.priority.rawValue,
            "targetDate": draft.targetDate.map { Timestamp(date: $0) } ?? NSNull(),
        ]
    }

    private func newGoalFields(for draft: GoalDraft) -> [String: Any] {
        fields(for: draft).merging([
            "status": GoalStatus.pending.rawValue,
            "steps": [[String: Any]](),
            "achievedAt": NSNull(),
            "memoryNote": "",
            "createdAt": FieldValue.serverTimestamp(),
            "updatedAt": FieldValue.serverTimestamp(),
        ]) { $1 }
    }

    /// Adds a goal and waits until the server has it.
    func add(_ draft: GoalDraft) async throws {
        try await collection.document().setData(newGoalFields(for: draft))
    }

    /// "Add to my list" on an idea: one tap, no waiting. The list updates at once.
    func add(idea: Idea) {
        collection.document().setData(newGoalFields(for: GoalDraft(idea: idea))) { [weak self] error in
            self?.report(error, "Couldn't add “\(idea.title)”. Please try again.")
        }
    }

    // MARK: Update

    func update(_ goal: Goal, with draft: GoalDraft) async throws {
        var changes = fields(for: draft)
        changes["updatedAt"] = FieldValue.serverTimestamp()
        try await collection.document(goal.id).updateData(changes)
    }

    func achieve(_ goal: Goal, on date: Date, note: String) async throws {
        try await collection.document(goal.id).updateData([
            "status": GoalStatus.achieved.rawValue,
            "achievedAt": Timestamp(date: date),
            "memoryNote": note.trimmingCharacters(in: .whitespacesAndNewlines),
            "updatedAt": FieldValue.serverTimestamp(),
        ])
    }

    /// Moves an achieved goal back to pending. The memory note stays, so achieving it
    /// again starts from what was written before.
    func reopen(_ goal: Goal) {
        write(goal.id, [
            "status": GoalStatus.pending.rawValue,
            "achievedAt": NSNull(),
        ], failure: "Couldn't move the goal back to pending.")
    }

    // MARK: Steps
    // Every change writes the whole `steps` array, built from the latest copy of the goal.

    private func editSteps(of goalID: String, failure: String, _ change: (inout [GoalStep]) -> Void) {
        guard var steps = goal(id: goalID)?.steps else { return }
        change(&steps)
        write(goalID, ["steps": steps.map(\.data)], failure: failure)
    }

    func addStep(_ title: String, to goalID: String) {
        let clean = String(title.trimmingCharacters(in: .whitespacesAndNewlines).prefix(GoalStep.titleLimit))
        guard !clean.isEmpty else { return }
        editSteps(of: goalID, failure: "Couldn't add the step.") { steps in
            guard steps.count < Goal.stepLimit else { return }
            steps.append(GoalStep(title: clean))
        }
    }

    func toggleStep(_ stepID: String, in goalID: String) {
        editSteps(of: goalID, failure: "Couldn't update the step.") { steps in
            if let i = steps.firstIndex(where: { $0.id == stepID }) { steps[i].done.toggle() }
        }
    }

    func renameStep(_ stepID: String, in goalID: String, to title: String) {
        let clean = String(title.trimmingCharacters(in: .whitespacesAndNewlines).prefix(GoalStep.titleLimit))
        guard !clean.isEmpty else { return }
        editSteps(of: goalID, failure: "Couldn't rename the step.") { steps in
            if let i = steps.firstIndex(where: { $0.id == stepID }) { steps[i].title = clean }
        }
    }

    func moveStep(_ stepID: String, in goalID: String, by offset: Int) {
        editSteps(of: goalID, failure: "Couldn't move the step.") { steps in
            guard let i = steps.firstIndex(where: { $0.id == stepID }), steps.indices.contains(i + offset) else { return }
            steps.swapAt(i, i + offset)
        }
    }

    func deleteStep(_ stepID: String, in goalID: String) {
        editSteps(of: goalID, failure: "Couldn't delete the step.") { steps in
            steps.removeAll { $0.id == stepID }
        }
    }

    // MARK: Delete

    func delete(_ goal: Goal) {
        collection.document(goal.id).delete { [weak self] error in
            self?.report(error, "Couldn't delete “\(goal.title)”. Please try again.")
        }
        Task { await deletePhotos(of: goal.id) }
    }

    // MARK: Helpers

    /// A write that doesn't hold up the screen: Firestore shows it at once and the
    /// listener corrects it if the server says no.
    private func write(_ goalID: String, _ fields: [String: Any], failure: String) {
        var changes = fields
        changes["updatedAt"] = FieldValue.serverTimestamp()
        collection.document(goalID).updateData(changes) { [weak self] error in
            self?.report(error, failure)
        }
    }

    nonisolated func report(_ error: Error?, _ message: String) {
        guard let error else { return }
        print("Firestore write failed:", error.localizedDescription)
        Task { @MainActor [weak self] in self?.writeError = message }
    }
}
