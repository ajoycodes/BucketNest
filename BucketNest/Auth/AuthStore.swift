import UIKit
import Observation
import FirebaseCore
import FirebaseAuth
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

    /// Shows Google's account chooser, then signs in to Firebase with that Google account.
    /// Returns false when the user closes the chooser without picking an account.
    @discardableResult
    func signInWithGoogle() async throws -> Bool {
        #if DEBUG
        if FirebaseSetup.usesEmulators {
            // The emulator can't reach Google, but it accepts a made-up Google identity.
            try await Auth.auth().signIn(with: DebugLaunch.emulatorGoogleCredential())
            return true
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
            let credential = GoogleAuthProvider.credential(withIDToken: idToken,
                                                           accessToken: result.user.accessToken.tokenString)
            try await Auth.auth().signIn(with: credential)
            return true
        } catch let error as NSError
                    where error.domain == kGIDSignInErrorDomain && error.code == GIDSignInError.canceled.rawValue {
            return false
        }
    }

    func signOut() {
        GIDSignIn.sharedInstance.signOut()
        try? Auth.auth().signOut()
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
        default:
            self.init(.general, "Something went wrong. Please try again.")
        }
    }

    init(_ field: AuthField, _ message: String) {
        self.field = field
        self.message = message
    }
}
