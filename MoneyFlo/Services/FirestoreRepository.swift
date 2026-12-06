import Foundation
import FirebaseFirestore

struct UserHouseholdIndex: Codable {
    var householdID: String
}

enum FirestorePaths {
    static func user(_ uid: String) -> DocumentReference {
        Firestore.firestore().collection("users").document(uid)
    }

    static func household(_ householdID: String) -> DocumentReference {
        Firestore.firestore().collection("households").document(householdID)
    }

    static func members(_ householdID: String) -> CollectionReference {
        household(householdID).collection("members")
    }

    static func member(_ householdID: String, uid: String) -> DocumentReference {
        members(householdID).document(uid)
    }

    static func memberChat(_ householdID: String, uid: String) -> CollectionReference {
        household(householdID)
            .collection("memberChats")
            .document(uid)
            .collection("messages")
    }

    static func memberChatMessage(
        _ householdID: String,
        uid: String,
        id: String
    ) -> DocumentReference {
        memberChat(householdID, uid: uid).document(id)
    }

    static func accounts(_ householdID: String) -> CollectionReference {
        household(householdID).collection("accounts")
    }

    static func account(_ householdID: String, id: String) -> DocumentReference {
        accounts(householdID).document(id)
    }

    static func categories(_ householdID: String) -> CollectionReference {
        household(householdID).collection("categories")
    }

    static func category(_ householdID: String, id: String) -> DocumentReference {
        categories(householdID).document(id)
    }

    static func transactions(_ householdID: String) -> CollectionReference {
        household(householdID).collection("transactions")
    }

    static func transaction(_ householdID: String, id: String) -> DocumentReference {
        transactions(householdID).document(id)
    }

    static func transfers(_ householdID: String) -> CollectionReference {
        household(householdID).collection("transfers")
    }

    static func budgets(_ householdID: String) -> CollectionReference {
        household(householdID).collection("budgets")
    }

    static func budget(_ householdID: String, id: String) -> DocumentReference {
        budgets(householdID).document(id)
    }

    static func goals(_ householdID: String) -> CollectionReference {
        household(householdID).collection("savingsGoals")
    }

    static func goal(_ householdID: String, id: String) -> DocumentReference {
        goals(householdID).document(id)
    }

    static func goalContributions(_ householdID: String) -> CollectionReference {
        household(householdID).collection("goalContributions")
    }

    static func loans(_ householdID: String) -> CollectionReference {
        household(householdID).collection("loans")
    }

    static func loan(_ householdID: String, id: String) -> DocumentReference {
        loans(householdID).document(id)
    }

    static func loanPayments(_ householdID: String) -> CollectionReference {
        household(householdID).collection("loanPayments")
    }

    static func bills(_ householdID: String) -> CollectionReference {
        household(householdID).collection("bills")
    }

    static func bill(_ householdID: String, id: String) -> DocumentReference {
        bills(householdID).document(id)
    }

    static func billPayments(_ householdID: String) -> CollectionReference {
        household(householdID).collection("billPayments")
    }

    static func receivables(_ householdID: String) -> CollectionReference {
        household(householdID).collection("receivables")
    }

    static func receivable(_ householdID: String, id: String) -> DocumentReference {
        receivables(householdID).document(id)
    }

    static func receivablePayments(_ householdID: String) -> CollectionReference {
        household(householdID).collection("receivablePayments")
    }

    static func accountAdjustments(_ householdID: String) -> CollectionReference {
        household(householdID).collection("accountAdjustments")
    }
}

final class FirestoreRepository {
    private let encoder = Firestore.Encoder()
    private let decoder = Firestore.Decoder()

    func encodedData<T: Encodable>(_ value: T) throws -> [String: Any] {
        try encoder.encode(value)
    }

    func save<T: Encodable>(_ value: T, at reference: DocumentReference, merge: Bool = false) async throws {
        let data = try encoder.encode(value)
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            reference.setData(data, merge: merge) { error in
                if let error {
                    continuation.resume(throwing: error)
                } else {
                    continuation.resume()
                }
            }
        }
    }

    func delete(at reference: DocumentReference) async throws {
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            reference.delete { error in
                if let error {
                    continuation.resume(throwing: error)
                } else {
                    continuation.resume()
                }
            }
        }
    }

    func get<T: Decodable>(_ type: T.Type, at reference: DocumentReference) async throws -> T? {
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<T?, Error>) in
            reference.getDocument { snapshot, error in
                if let error {
                    continuation.resume(throwing: error)
                    return
                }
                guard let snapshot, snapshot.exists, let data = snapshot.data() else {
                    continuation.resume(returning: nil)
                    return
                }
                do {
                    continuation.resume(returning: try self.decoder.decode(type, from: data))
                } catch {
                    continuation.resume(throwing: error)
                }
            }
        }
    }

    func fetch<T: Decodable>(_ type: T.Type, query: Query) async throws -> [T] {
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<[T], Error>) in
            query.getDocuments { snapshot, error in
                if let error {
                    continuation.resume(throwing: error)
                    return
                }
                guard let documents = snapshot?.documents else {
                    continuation.resume(returning: [])
                    return
                }
                do {
                    let values = try documents.map { try self.decoder.decode(type, from: $0.data()) }
                    continuation.resume(returning: values)
                } catch {
                    continuation.resume(throwing: error)
                }
            }
        }
    }

    func listen<T: Decodable>(
        _ type: T.Type,
        query: Query,
        onError: ((Error) -> Void)? = nil,
        onMetadata: ((SnapshotMetadata) -> Void)? = nil,
        onChange: @escaping ([T]) -> Void
    ) -> ListenerRegistration {
        query.addSnapshotListener { snapshot, error in
            if let error {
                onError?(error)
            }
            guard let snapshot else { return }
            onMetadata?(snapshot.metadata)
            let values = snapshot.documents.compactMap { document in
                try? self.decoder.decode(type, from: document.data())
            }
            onChange(values)
        }
    }

    func listener<T: Decodable>(
        _ type: T.Type,
        document: DocumentReference,
        onError: ((Error) -> Void)? = nil,
        onMetadata: ((SnapshotMetadata) -> Void)? = nil,
        onChange: @escaping (T?) -> Void
    ) -> ListenerRegistration {
        document.addSnapshotListener { snapshot, error in
            if let error {
                onError?(error)
            }
            guard let snapshot else { return }
            onMetadata?(snapshot.metadata)
            guard snapshot.exists, let data = snapshot.data() else {
                onChange(nil)
                return
            }
            onChange(try? self.decoder.decode(type, from: data))
        }
    }
}
