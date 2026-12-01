import UIKit
import Observation
import FirebaseCore
import FirebaseAuth
import FirebaseFirestore
import GoogleSignIn

/// Keeps track of the signed-in user and wraps Firebase email/password and Google auth.
/// Firebase keeps the session in the keychain, so a signed-in user stays signed in
/// after the app is closed and opened again.
@MainActor
@Observable
final class AuthStore {
    private(set) var user: User?
    private(set) var isChecking = true

    @ObservationIgnored private var handle: AuthStateDidChangeListenerHandle?

    init() {
        // Fires right away with the saved session (if any), then on every log-in and log-out.
        handle = Auth.auth().addStateDidChangeListener { [weak self] _, user in
            MainActor.assumeIsolated {
                self?.user = user
                self?.isChecking = false
            }
        }
    }

    func logIn(email: String, password: String) async throws {
        try await Auth.auth().signIn(withEmail: email, password: password)
    }

    func register(email: String, password: String) async throws {
        try await Auth.auth().createUser(withEmail: email, password: password)
    }

    /// Emails a link for choosing a new password. Firebase answers the same way whether
    /// or not an account uses the address, so the app can't be used to find out who has one.
    func sendPasswordReset(to email: String) async throws {
        try await Auth.auth().sendPasswordReset(withEmail: email)
    }

    /// Shows Google's account chooser, then signs in to Firebase with that Google account.
    /// Returns false when the user closes the chooser without picking an account.
    @discardableResult
    func signInWithGoogle() async throws -> Bool {
        guard let credential = try await googleCredential() else { return false }
        try await Auth.auth().signIn(with: credential)
        return true
    }

    /// A Firebase credential for a Google account picked in Google's chooser.
    /// Nil when the user closes the chooser without picking one.
    private func googleCredential() async throws -> AuthCredential? {
        #if DEBUG
        if FirebaseSetup.usesEmulators {
            // The emulator can't reach Google, but it accepts a made-up Google identity.
            return DebugLaunch.emulatorGoogleCredential()
        }
        #endif
        guard let clientID = FirebaseApp.app()?.options.clientID, Self.googleAvailable else {
            throw GoogleProblem.notSetUp
        }
        guard let presenter = UIApplication.shared.topViewController else { throw GoogleProblem.noWindow }
        GIDSignIn.sharedInstance.configuration = GIDConfiguration(clientID: clientID)
        do {
            let result = try await GIDSignIn.sharedInstance.signIn(withPresenting: presenter)
            guard let idToken = result.user.idToken?.tokenString else { throw GoogleProblem.noToken }
            return GoogleAuthProvider.credential(withIDToken: idToken,
                                                 accessToken: result.user.accessToken.tokenString)
        } catch let error as NSError
                    where error.domain == kGIDSignInErrorDomain && error.code == GIDSignInError.canceled.rawValue {
            return nil
        }
    }

    func signOut() {
        GIDSignIn.sharedInstance.signOut()
        try? Auth.auth().signOut()
    }

    // MARK: Deleting the account

    /// True when the account has a password, so deleting it asks for that password.
    /// Otherwise it was made with Google, and Google's chooser confirms it.
    var usesPassword: Bool {
        user?.providerData.contains { $0.providerID == EmailAuthProviderID } ?? false
    }

    /// Deletes the account and everything saved under it. In order, so a failure
    /// never leaves a signed-in account with half its goals gone:
    /// 1. signs in again (Firebase only deletes an account after a recent sign-in),
    /// 2. deletes every goal with its photos,
    /// 3. deletes the account, which signs out.
    /// Returns false when a Google user closes the chooser, having deleted nothing.
    func deleteAccount(password: String?) async throws -> Bool {
        guard let user, let email = user.email else { throw DeleteProblem.notSignedIn }

        let credential: AuthCredential
        if let password {
            credential = EmailAuthProvider.credential(withEmail: email, password: password)
        } else {
            guard let google = try await googleCredential() else { return false }
            credential = google
        }
        try await user.reauthenticate(with: credential)

        try await AccountData.deleteAll(uid: user.uid)

        try await user.delete()
        GIDSignIn.sharedInstance.signOut()
        return true
    }

    /// True when this build can sign in with Google: the Firebase config has a Google
    /// client and the app registers that client's URL scheme (Google Sign-In crashes
    /// without it). With the emulators a test Google identity stands in.
    static var googleAvailable: Bool {
        if FirebaseSetup.usesEmulators { return true }
        guard let clientID = FirebaseApp.app()?.options.clientID else { return false }
        // "123-abc.apps.googleusercontent.com" -> "com.googleusercontent.apps.123-abc"
        let scheme = clientID.split(separator: ".").reversed().joined(separator: ".")
        let types = Bundle.main.object(forInfoDictionaryKey: "CFBundleURLTypes") as? [[String: Any]] ?? []
        return types.contains { ($0["CFBundleURLSchemes"] as? [String] ?? []).contains(scheme) }
    }
}

enum GoogleProblem: Error {
    case notSetUp, noWindow, noToken
}

enum DeleteProblem: Error {
    case notSignedIn
}

/// Everything saved under one user in Firestore.
enum AccountData {
    /// Deletes every goal and, since Firestore keeps sub-collections when their
    /// document goes, each goal's photos. Reads from the server, so offline it fails
    /// before deleting anything instead of working from a stale list.
    static func deleteAll(uid: String) async throws {
        let goals = Firestore.firestore().collection("users").document(uid).collection("goals")
        var doomed: [DocumentReference] = []
        for goal in try await goals.getDocuments(source: .server).documents {
            for name in ["photos", "photoFiles"] {
                let photos = try await goal.reference.collection(name).getDocuments(source: .server)
                doomed += photos.documents.map(\.reference)
            }
            doomed.append(goal.reference)
        }
        // A batch holds at most 500 writes. Photos come before their goal, so an
        // interrupted run never strands photos under a goal that's already gone.
        for start in stride(from: 0, to: doomed.count, by: 450) {
            let batch = Firestore.firestore().batch()
            doomed[start..<min(start + 450, doomed.count)].forEach { batch.deleteDocument($0) }
            try await batch.commit()
        }
    }
}

extension UIApplication {
    /// The screen on top, for presenting Google's account chooser from.
    var topViewController: UIViewController? {
        let scenes = connectedScenes.compactMap { $0 as? UIWindowScene }
        let scene = scenes.first { $0.activationState == .foregroundActive } ?? scenes.first
        var top = scene?.keyWindow?.rootViewController
        while let presented = top?.presentedViewController { top = presented }
        return top
    }
}

/// Which field an auth error belongs under, so it shows next to the thing to fix.
enum AuthField: Hashable {
    case email, password, confirm, general
}

struct AuthProblem: Equatable {
    var field: AuthField
    var message: String

    /// Turns a Firebase Auth error into a sentence under the right field.
    init(error: Error) {
        if let google = error as? GoogleProblem {
            switch google {
            case .notSetUp: self.init(.general, "Google sign-in isn't set up for this build.")
            case .noWindow, .noToken: self.init(.general, "Google sign-in didn't finish. Please try again.")
            }
            return
        }
        let nsError = error as NSError
        if nsError.domain == FirestoreErrorDomain {
            self.init(.general, "Couldn't delete your goals. Check your connection and try again.")
            return
        }
        if nsError.domain == kGIDSignInErrorDomain {
            self.init(.general, "Google sign-in didn't finish. Please try again.")
            return
        }
        guard nsError.domain == AuthErrorDomain, let code = AuthErrorCode(rawValue: nsError.code) else {
            self.init(.general, "Something went wrong. Please try again.")
            return
        }
        switch code {
        case .invalidEmail:
            self.init(.email, "That email address doesn't look right.")
        case .emailAlreadyInUse:
            self.init(.email, "An account already uses this email. Log in instead.")
        case .userNotFound:
            self.init(.email, "No account uses this email. Register first.")
        case .weakPassword:
            self.init(.password, "Use at least 6 characters for your password.")
        case .wrongPassword:
            self.init(.password, "That password isn't right. Try again.")
        case .invalidCredential:
            self.init(.password, "Email or password is incorrect.")
        case .tooManyRequests:
            self.init(.general, "Too many attempts. Wait a few minutes and try again.")
        case .networkError:
            self.init(.general, "Can't reach the server. Check your connection.")
        case .operationNotAllowed:
            self.init(.general, "This sign-in method is turned off in the Firebase console.")
        case .accountExistsWithDifferentCredential:
            self.init(.general, "This email already has a BucketNest account. Log in with your password.")
        case .userMismatch:
            self.init(.general, "That's a different Google account. Choose the one you signed in with.")
        case .requiresRecentLogin:
            self.init(.general, "For your safety, log out and back in, then try again.")
        default:
            self.init(.general, "Something went wrong. Please try again.")
        }
    }

    init(_ field: AuthField, _ message: String) {
        self.field = field
        self.message = message
    }
}
