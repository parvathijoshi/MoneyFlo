import Foundation

struct MonthlyBudget: Codable, Identifiable, Equatable {
    var id: String
    var ownerId: String
    var categoryId: String
    var month: String
    var limitMinor: Int
    var createdAt: Date
    var updatedAt: Date

    static func documentID(ownerId: String, categoryId: String, month: String) -> String {
        "\(ownerId)_\(categoryId)_\(month)"
    }
}
