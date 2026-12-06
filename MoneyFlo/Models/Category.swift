import Foundation

struct Category: Codable, Identifiable, Equatable {
    var id: String
    var name: String
    /// A cute emoji shown next to the category. Nil for older categories.
    var emoji: String? = nil
    var type: EntryType
    var isDefault: Bool
    var ownerId: String?
    var active: Bool

    var isEditableByAnyone: Bool { !isDefault }
}

/// Playful display names for categories, so the app feels fun without
/// changing the stored data.
enum CategoryVibes {
    static func name(for category: Category) -> String {
        name(forName: category.name, id: category.id)
    }

    static func name(forName name: String, id: String = "") -> String {
        if Theme.isNeon {
            switch id {
            case "default-groceries", "cat-groceries": return "Groceries"
            case "default-rent", "cat-rent": return "Rent"
            case "default-transport", "cat-transport": return "Transport"
            case "default-dining", "cat-dining": return "Dining"
            case "default-utilities", "cat-utilities": return "Utilities"
            case "default-salary", "cat-salary": return "Salary"
            case "default-freelance", "cat-freelance": return "Side Hustle"
            case "default-shopping", "cat-shopping": return "Shopping"
            default: break
            }
            switch name.lowercased() {
            case "groceries": return "Groceries"
            case "rent": return "Rent"
            case "transport": return "Transport"
            case "dining": return "Dining"
            case "utilities": return "Utilities"
            case "salary": return "Salary"
            case "freelance": return "Side Hustle"
            case "shopping": return "Shopping"
            default: return name
            }
        }

        switch id {
        case "default-groceries", "cat-groceries": return "Grocery Haul"
        case "default-rent", "cat-rent": return "Rent, Bestie"
        case "default-transport", "cat-transport": return "Vroom Vroom"
        case "default-dining", "cat-dining": return "Treat Yourself"
        case "default-utilities", "cat-utilities": return "Adulting Bills"
        case "default-salary", "cat-salary": return "Payday Princess"
        case "default-freelance", "cat-freelance": return "Side Hustle"
        case "default-shopping", "cat-shopping": return "Retail Therapy"
        default: break
        }
        switch name.lowercased() {
        case "groceries": return "Grocery Haul"
        case "rent": return "Rent, Bestie"
        case "transport": return "Vroom Vroom"
        case "dining": return "Treat Yourself"
        case "utilities": return "Adulting Bills"
        case "salary": return "Payday Princess"
        case "freelance": return "Side Hustle"
        case "shopping": return "Retail Therapy"
        default: return name
        }
    }
}

enum CategoryEmoji {
    static var choices: [String] {
        if Theme.isNeon {
            return [
                "🛒", "🍔", "🚗", "🏠", "💡", "💰", "💻", "🛍️",
                "🏦", "📈", "💳", "✈️", "🎁", "⭐️", "🏋️", "🪙",
                "📱", "🎧", "🍕", "☕️", "🐶", "🏝️", "🚀", "🔒"
            ]
        }
        return [
            "🛒", "🍰", "🚗", "🏠", "💡", "💰", "💻", "🎀",
            "🌸", "☕️", "🍕", "🧸", "👗", "💅", "🐱", "🐶",
            "✈️", "🏝️", "🎁", "💕", "✨", "🩷", "🍓", "🧁"
        ]
    }

    static func emoji(for category: Category) -> String {
        if let emoji = category.emoji, !emoji.isEmpty {
            return emoji
        }
        return emoji(forName: category.name, type: category.type, id: category.id)
    }

    static func emoji(
        forName name: String,
        type: EntryType = .expense,
        id: String = ""
    ) -> String {
        let lowered = name.lowercased()
        switch id {
        case "default-groceries": return "🛒"
        case "default-rent": return "🏠"
        case "default-transport": return "🚗"
        case "default-dining": return "🍰"
        case "default-utilities": return "💡"
        case "default-salary": return "💰"
        case "default-freelance": return "💻"
        case "default-shopping": return "🛍️"
        default: break
        }
        if lowered.contains("grocer") { return "🛒" }
        if lowered.contains("rent") || lowered.contains("housing") || lowered.contains("home") { return "🏠" }
        if lowered.contains("transport") || lowered.contains("fuel") || lowered.contains("gas") || lowered.contains("transit") { return "🚗" }
        if lowered.contains("din") || lowered.contains("food") || lowered.contains("restaurant") || lowered.contains("snack") { return "🍰" }
        if lowered.contains("util") || lowered.contains("electric") || lowered.contains("water") || lowered.contains("bill") { return "💡" }
        if lowered.contains("salary") || lowered.contains("paycheck") || lowered.contains("income") { return "💰" }
        if lowered.contains("freelance") || lowered.contains("side") || lowered.contains("work") { return "💻" }
        if lowered.contains("shop") || lowered.contains("retail") { return "🛍️" }
        if lowered.contains("coffee") { return "☕️" }
        if lowered.contains("gift") { return "🎁" }
        if lowered.contains("travel") || lowered.contains("trip") || lowered.contains("vacation") { return "✈️" }
        if lowered.contains("pet") || lowered.contains("cat") || lowered.contains("dog") { return "🐱" }
        if lowered.contains("cloth") || lowered.contains("shopping") || lowered.contains("beauty") { return "👗" }
        if lowered.contains("health") || lowered.contains("medical") { return "🩷" }
        if lowered.contains("saving") || lowered.contains("invest") { return "✨" }
        return type == .income ? "💰" : "🏷️"
    }
}
