import Foundation

struct SavingsGoal: Codable, Identifiable, Equatable {
    var id: String
    var name: String
    /// A cute emoji shown on the goal card. Nil for older goals.
    var emoji: String? = nil
    var targetMinor: Int
    var targetDate: Date?
    var ownerId: String
    var status: GoalStatus
    var createdAt: Date
    var updatedAt: Date
}

enum GoalEmoji {
    static var choices: [String] {
        CategoryEmoji.choices + ["🎯", "🛟", "🌴", "🏡", "💍", "🚗", "🎓", "🐷"]
    }

    static func emoji(for goal: SavingsGoal) -> String {
        if let emoji = goal.emoji, !emoji.isEmpty {
            return emoji
        }
        let lowered = goal.name.lowercased()
        if lowered.contains("emergency") || lowered.contains("safety") { return "🛟" }
        if lowered.contains("trip") || lowered.contains("vacation") || lowered.contains("travel") { return "🌴" }
        if lowered.contains("house") || lowered.contains("home") { return "🏡" }
        if lowered.contains("wedding") { return "💍" }
        if lowered.contains("car") { return "🚗" }
        if lowered.contains("educat") || lowered.contains("school") { return "🎓" }
        return "🎯"
    }
}

struct GoalContribution: Codable, Identifiable, Equatable {
    var id: String
    var goalId: String
    var amountMinor: Int
    var date: Date
    var note: String?
    var ownerId: String
    var createdAt: Date
}
