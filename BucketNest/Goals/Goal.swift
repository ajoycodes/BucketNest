import SwiftUI
import FirebaseFirestore

// MARK: - Category, priority, status

enum GoalCategory: String, CaseIterable, Identifiable, Codable, Hashable {
    case travel, adventure, learning, food, personal

    var id: String { rawValue }
    var title: String { rawValue.capitalized }

    var symbol: String {
        switch self {
        case .travel: "airplane"
        case .adventure: "mountain.2.fill"
        case .learning: "book.fill"
        case .food: "fork.knife"
        case .personal: "heart.fill"
        }
    }

    /// The category's one colour. Marks use flat soft tints of it, never a gradient.
    private var hue: UInt32 {
        switch self {
        case .travel: 0x3F8AD6
        case .adventure: 0x3C9A68
        case .learning: 0x8366D4
        case .food: 0xE0852F
        case .personal: 0xD95C7C
        }
    }

    /// The circle behind the symbol: pale on light pages, deep on dark ones.
    var disc: Color { .dynamic(light: Hex.mix(hue, 0xFFFFFF, 0.8), dark: Hex.mix(hue, 0x1F1F21, 0.62)) }
    /// The symbol inside the circle.
    var glyph: Color { .dynamic(light: Hex.mix(hue, 0x000000, 0.12), dark: Hex.mix(hue, 0xFFFFFF, 0.3)) }
}

enum GoalPriority: String, CaseIterable, Identifiable, Hashable {
    case low, medium, high

    var id: String { rawValue }
    var title: String { rawValue.capitalized }

    /// Higher first when sorting.
    var rank: Int {
        switch self {
        case .low: 0
        case .medium: 1
        case .high: 2
        }
    }
}

enum GoalStatus: String, Hashable {
    case pending, achieved
}

// MARK: - Step

/// One checklist step inside a goal. Stored as `{id, title, done}` in the goal's `steps` array.
struct GoalStep: Identifiable, Hashable {
    static let titleLimit = 120

    var id: String
    var title: String
    var done: Bool

    init(id: String = UUID().uuidString, title: String, done: Bool = false) {
        self.id = id
        self.title = title
        self.done = done
    }

    init?(data: [String: Any]) {
        guard let id = data["id"] as? String, let title = data["title"] as? String else { return nil }
        self.init(id: id, title: title, done: data["done"] as? Bool ?? false)
    }

    var data: [String: Any] { ["id": id, "title": title, "done": done] }
}

// MARK: - Goal

/// One bucket list goal, stored at users/{uid}/goals/{goalId}.
struct Goal: Identifiable, Hashable {
    static let titleLimit = 100
    static let descriptionLimit = 1000
    static let noteLimit = 500
    static let stepLimit = 50

    let id: String
    var title: String
    var description: String
    var category: GoalCategory
    var priority: GoalPriority
    var targetDate: Date?
    var status: GoalStatus
    var steps: [GoalStep]
    var achievedAt: Date?
    var memoryNote: String
    var createdAt: Date?
    var updatedAt: Date?

    init(document: QueryDocumentSnapshot) {
        // .estimate fills in a local time while a server timestamp is still on its way.
        let data = document.data(with: .estimate)
        id = document.documentID
        title = data["title"] as? String ?? ""
        description = data["description"] as? String ?? ""
        category = GoalCategory(rawValue: data["category"] as? String ?? "") ?? .personal
        priority = GoalPriority(rawValue: data["priority"] as? String ?? "") ?? .medium
        targetDate = (data["targetDate"] as? Timestamp)?.dateValue()
        status = GoalStatus(rawValue: data["status"] as? String ?? "") ?? .pending
        steps = (data["steps"] as? [[String: Any]] ?? []).compactMap(GoalStep.init(data:))
        achievedAt = (data["achievedAt"] as? Timestamp)?.dateValue()
        memoryNote = data["memoryNote"] as? String ?? ""
        createdAt = (data["createdAt"] as? Timestamp)?.dateValue()
        updatedAt = (data["updatedAt"] as? Timestamp)?.dateValue()
    }
}

extension Goal {
    var isAchieved: Bool { status == .achieved }

    var doneCount: Int { steps.filter(\.done).count }

    /// 0...1, the share of steps ticked. 0 when there are no steps.
    var progress: Double {
        steps.isEmpty ? 0 : Double(doneCount) / Double(steps.count)
    }

    /// "3 of 5 steps".
    var stepsLabel: String {
        "\(doneCount) of \(steps.count) \(steps.count == 1 ? "step" : "steps")"
    }

    /// "Travel · High priority".
    var metaLine: String { "\(category.title) · \(priority.title) priority" }

    /// The first step that isn't ticked yet.
    var nextStep: GoalStep? { steps.first { !$0.done } }

    /// Whole days from today to the target date: 0 today, negative when it has passed.
    func daysLeft(from now: Date = .now) -> Int? {
        guard let targetDate else { return nil }
        let calendar = Calendar.current
        return calendar.dateComponents([.day], from: calendar.startOfDay(for: now),
                                       to: calendar.startOfDay(for: targetDate)).day
    }

    func isOverdue(now: Date = .now) -> Bool {
        !isAchieved && (daysLeft(from: now) ?? 0) < 0
    }

    /// "Due in 12 days", "Due tomorrow", "3 days overdue", or "Someday" without a date.
    func dueLabel(now: Date = .now) -> String {
        guard let days = daysLeft(from: now) else { return "Someday" }
        switch days {
        case ..<(-1): return "\(-days) days overdue"
        case -1: return "1 day overdue"
        case 0: return "Due today"
        case 1: return "Due tomorrow"
        case 2..<45: return "Due in \(days) days"
        default:
            let months = Int((Double(days) / 30.4).rounded())
            return months < 18 ? "Due in \(months) months" : "Due in \(Int((Double(days) / 365).rounded())) years"
        }
    }

    /// "Achieved 2 Mar", with the year when it isn't this year.
    var achievedLabel: String {
        guard let achievedAt else { return "Achieved" }
        return "Achieved \(GoalDates.short(achievedAt))"
    }
}

enum GoalDates {
    /// "2 Mar", or "2 Mar 2025" outside this year.
    static func short(_ date: Date) -> String {
        let sameYear = Calendar.current.isDate(date, equalTo: .now, toGranularity: .year)
        return sameYear
            ? date.formatted(.dateTime.day().month(.abbreviated))
            : date.formatted(.dateTime.day().month(.abbreviated).year())
    }

    /// "2 March 2026".
    static func long(_ date: Date) -> String {
        date.formatted(.dateTime.day().month(.wide).year())
    }

    /// "Fri 21 Nov".
    static func weekday(_ date: Date) -> String {
        let sameYear = Calendar.current.isDate(date, equalTo: .now, toGranularity: .year)
        return sameYear
            ? date.formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated))
            : date.formatted(.dateTime.day().month(.abbreviated).year())
    }
}

// MARK: - Draft

/// The fields the goal editor changes.
struct GoalDraft: Equatable {
    var title = ""
    var description = ""
    var category: GoalCategory = .travel
    var priority: GoalPriority = .medium
    var targetDate: Date? = GoalDraft.suggestedDate

    /// Three months from today: a first guess the user can change or remove.
    static var suggestedDate: Date {
        Calendar.current.date(byAdding: .month, value: 3, to: Calendar.current.startOfDay(for: .now)) ?? .now
    }

    init() {}

    init(goal: Goal) {
        title = goal.title
        description = goal.description
        category = goal.category
        priority = goal.priority
        targetDate = goal.targetDate
    }

    init(idea: Idea) {
        title = idea.title
        description = idea.description
        category = idea.category
        priority = .medium
        targetDate = nil
    }

    var cleanTitle: String { title.trimmingCharacters(in: .whitespacesAndNewlines) }
    var cleanDescription: String { description.trimmingCharacters(in: .whitespacesAndNewlines) }
}

/// Opens a goal's page from any tab.
struct GoalRoute: Hashable {
    let id: String
}
