import Foundation
import FirebaseAuth
import Observation

@MainActor
@Observable
final class AuthService {
    var currentUser: FirebaseAuth.User?
    var isRestoringSession = true
    var errorMessage: String?
    var onAuthStateChanged: ((FirebaseAuth.User?) -> Void)?

    private var listenerHandle: AuthStateDidChangeListenerHandle?

    init() {
        listenerHandle = Auth.auth().addStateDidChangeListener { [weak self] _, user in
            Task { @MainActor in
                self?.currentUser = user
                self?.isRestoringSession = false
                self?.onAuthStateChanged?(user)
            }
        }
    }

    var uid: String? { currentUser?.uid }
    var email: String? { currentUser?.email }

    func signIn(email: String, password: String) async throws {
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            Auth.auth().signIn(withEmail: email, password: password) { _, error in
                if let error {
                    continuation.resume(throwing: error)
                } else {
                    continuation.resume()
                }
            }
        }
    }

    func signUp(email: String, password: String) async throws {
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            Auth.auth().createUser(withEmail: email, password: password) { _, error in
                if let error {
                    continuation.resume(throwing: error)
                } else {
                    continuation.resume()
                }
            }
        }
    }

    func signOut() throws {
        try Auth.auth().signOut()
    }
}
