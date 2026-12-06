import Foundation
import FirebaseFirestore

enum HouseholdError: LocalizedError {
    case missingUser
    case householdNotFound
    case householdFull
    case inviteInvalid
    case inviteEmailMismatch
    case malformedInvite
    case alreadyMember

    var errorDescription: String? {
        switch self {
        case .missingUser: return "Sign in before continuing."
        case .householdNotFound: return "This household could not be found."
        case .householdFull: return "This household already has two members."
        case .inviteInvalid: return "The invite code is invalid or has already been used."
        case .inviteEmailMismatch: return "This invite was issued for a different email address."
        case .malformedInvite: return "The household invite is malformed."
        case .alreadyMember: return "You already belong to this household."
        }
    }
}

@MainActor
final class HouseholdService {
    private let repository = FirestoreRepository()
    private let db = Firestore.firestore()

    func householdID(for uid: String) async throws -> String? {
        guard let index = try await repository.get(UserHouseholdIndex.self, at: FirestorePaths.user(uid)) else {
            return nil
        }
        return index.householdID
    }

    func createHousehold(
        uid: String,
        displayName: String,
        baseCurrency: CurrencyCode,
        displayCurrency: CurrencyCode
    ) async throws -> Household {
        let householdID = UUID().uuidString
        let now = Date()
        let household = Household(
            id: householdID,
            memberUids: [uid],
            baseCurrency: baseCurrency,
            createdBy: uid,
            createdAt: now,
            invite: nil,
            activityStartedAt: nil
        )
        let member = MemberProfile.new(
            id: uid,
            displayName: displayName,
            displayCurrency: displayCurrency,
            createdAt: now
        )

        try await repository.save(household, at: FirestorePaths.household(householdID))
        try await repository.save(member, at: FirestorePaths.member(householdID, uid: uid))
        let batch = db.batch()
        for category in Self.defaultCategories {
            try batch.setData(
                repository.encodedData(category),
                forDocument: FirestorePaths.category(householdID, id: category.id)
            )
        }
        try await commit(batch)
        try await repository.save(UserHouseholdIndex(householdID: householdID), at: FirestorePaths.user(uid))
        return household
    }

    func createInvite(
        householdID: String,
        createdBy: String,
        email: String
    ) async throws -> HouseholdInvite {
        let invite = HouseholdInvite(
            email: email.trimmingCharacters(in: .whitespacesAndNewlines).lowercased(),
            code: Self.makeInviteCode(),
            active: true,
            createdBy: createdBy,
            createdAt: Date()
        )
        try await FirestorePaths.household(householdID).updateData([
            "invite": try repository.encodedData(invite)
        ])
        return invite
    }

    func joinHousehold(
        uid: String,
        email: String,
        displayName: String,
        householdID: String,
        code: String,
        displayCurrency: CurrencyCode
    ) async throws -> Household {
        let householdRef = FirestorePaths.household(householdID)
        let household: Household? = try await repository.get(Household.self, at: householdRef)
        guard let household else { throw HouseholdError.householdNotFound }
        guard !household.memberUids.contains(uid) else { throw HouseholdError.alreadyMember }
        guard household.memberUids.count < 2 else { throw HouseholdError.householdFull }
        guard let invite = household.invite else { throw HouseholdError.inviteInvalid }
        guard invite.active, invite.code.caseInsensitiveCompare(code) == .orderedSame else {
            throw HouseholdError.inviteInvalid
        }
        guard invite.email.caseInsensitiveCompare(email) == .orderedSame else {
            throw HouseholdError.inviteEmailMismatch
        }

        let updated = Household(
            id: household.id,
            memberUids: household.memberUids + [uid],
            baseCurrency: household.baseCurrency,
            createdBy: household.createdBy,
            createdAt: household.createdAt,
            invite: HouseholdInvite(
                email: invite.email,
                code: invite.code,
                active: false,
                createdBy: invite.createdBy,
                createdAt: invite.createdAt
            ),
            activityStartedAt: household.activityStartedAt
        )
        let member = MemberProfile.new(
            id: uid,
            displayName: displayName,
            displayCurrency: displayCurrency
        )

        try await repository.save(updated, at: householdRef)
        try await repository.save(member, at: FirestorePaths.member(householdID, uid: uid))
        try await repository.save(UserHouseholdIndex(householdID: householdID), at: FirestorePaths.user(uid))
        return updated
    }

    func observeHousehold(
        _ householdID: String,
        onError: ((Error) -> Void)? = nil,
        onMetadata: ((SnapshotMetadata) -> Void)? = nil,
        onChange: @escaping (Household?) -> Void
    ) -> ListenerRegistration {
        repository.listener(
            Household.self,
            document: FirestorePaths.household(householdID),
            onError: onError,
            onMetadata: onMetadata,
            onChange: onChange
        )
    }

    func observeMembers(
        _ householdID: String,
        onError: ((Error) -> Void)? = nil,
        onMetadata: ((SnapshotMetadata) -> Void)? = nil,
        onChange: @escaping ([MemberProfile]) -> Void
    ) -> ListenerRegistration {
        repository.listen(
            MemberProfile.self,
            query: FirestorePaths.members(householdID),
            onError: onError,
            onMetadata: onMetadata,
            onChange: onChange
        )
    }

    private func commit(_ batch: WriteBatch) async throws {
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            batch.commit { error in
                if let error {
                    continuation.resume(throwing: error)
                } else {
                    continuation.resume()
                }
            }
        }
    }

    private static func makeInviteCode() -> String {
        let characters = "ABCDEFGHJKLMNPQRSTUVWXYZ23456789"
        return String((0..<8).map { _ in characters.randomElement()! })
    }

    static let defaultCategories: [Category] = [
        Category(id: "default-groceries", name: "Groceries", emoji: "🛒", type: .expense, isDefault: true, ownerId: nil, active: true),
        Category(id: "default-rent", name: "Rent", emoji: "🏠", type: .expense, isDefault: true, ownerId: nil, active: true),
        Category(id: "default-transport", name: "Transport", emoji: "🚗", type: .expense, isDefault: true, ownerId: nil, active: true),
        Category(id: "default-dining", name: "Dining", emoji: "🍰", type: .expense, isDefault: true, ownerId: nil, active: true),
        Category(id: "default-utilities", name: "Utilities", emoji: "💡", type: .expense, isDefault: true, ownerId: nil, active: true),
        Category(id: "default-shopping", name: "Shopping", emoji: "🛍️", type: .expense, isDefault: true, ownerId: nil, active: true),
        Category(id: "default-salary", name: "Salary", emoji: "💰", type: .income, isDefault: true, ownerId: nil, active: true),
        Category(id: "default-freelance", name: "Freelance", emoji: "💻", type: .income, isDefault: true, ownerId: nil, active: true)
    ]
}
