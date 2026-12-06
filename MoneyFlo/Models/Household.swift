import Foundation

struct Household: Codable, Identifiable, Equatable {
    var id: String
    var memberUids: [String]
    var baseCurrency: CurrencyCode
    var createdBy: String
    var createdAt: Date
    var invite: HouseholdInvite?
    var activityStartedAt: Date?

    static let maximumMembers = 2

    var hasAvailableMemberSlot: Bool {
        memberUids.count < Self.maximumMembers
    }
}

struct HouseholdInvite: Codable, Equatable {
    var email: String
    var code: String
    var active: Bool
    var createdBy: String
    var createdAt: Date
}

struct ManualRateOverride: Codable, Equatable {
    var rate: String
    var updatedAt: Date
}

struct MemberProfile: Codable, Identifiable, Equatable {
    var id: String
    var displayName: String
    var avatarColor: String?
    var remindersEnabled: Bool
    var manualRateOverrides: [String: ManualRateOverride]
    /// The member's personal currency for viewing household amounts.
    /// Nil (older profiles) means the household base currency is used.
    var displayCurrency: CurrencyCode?
    /// The member's preferred visual theme. Nil or unknown means Blush.
    var themeID: String? = nil
    var createdAt: Date

    static func new(
        id: String,
        displayName: String,
        displayCurrency: CurrencyCode? = nil,
        themeID: ThemeID? = nil,
        createdAt: Date = Date()
    ) -> MemberProfile {
        MemberProfile(
            id: id,
            displayName: displayName,
            avatarColor: nil,
            remindersEnabled: true,
            manualRateOverrides: [:],
            displayCurrency: displayCurrency,
            themeID: themeID?.rawValue,
            createdAt: createdAt
        )
    }
}
