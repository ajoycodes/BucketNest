import Foundation

enum StatusFilter: String, CaseIterable, Hashable {
    case all, pending, achieved

    var title: String { rawValue.capitalized }
}

/// The Goals tab's filters. Category, status and the title search all apply together.
struct GoalFilter: Equatable {
    var category: GoalCategory?
    var status: StatusFilter = .all
    var query = ""

    var trimmedQuery: String { query.trimmingCharacters(in: .whitespacesAndNewlines) }

    var isActive: Bool { category != nil || status != .all || !trimmedQuery.isEmpty }

    func matches(_ goal: Goal) -> Bool {
        if let category, goal.category != category { return false }
        switch status {
        case .all: break
        case .pending: if goal.isAchieved { return false }
        case .achieved: if !goal.isAchieved { return false }
        }
        let q = trimmedQuery
        return q.isEmpty || goal.title.localizedStandardContains(q)
    }

    /// How many of `goals` would show in `category` with the other filters as they are.
    func count(in category: GoalCategory, of goals: [Goal]) -> Int {
        var other = self
        other.category = category
        return goals.filter(other.matches).count
    }

    /// Says why nothing is showing: "No achieved goals in Food match “paris”."
    var emptyExplanation: String {
        var sentence = "No"
        switch status {
        case .all: sentence += " goals"
        case .pending: sentence += " pending goals"
        case .achieved: sentence += " achieved goals"
        }
        if let category { sentence += " in \(category.title)" }
        sentence += trimmedQuery.isEmpty ? " yet." : " match “\(trimmedQuery)”."
        return sentence
    }
}
