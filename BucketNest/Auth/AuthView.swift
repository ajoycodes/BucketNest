import SwiftUI

/// Log in and register, on one card with a sliding switch between the two.
struct AuthView: View {
    enum Mode: Hashable {
        case logIn, register

        var button: String { self == .logIn ? "Log In" : "Create Account" }
    }

    @Environment(AuthStore.self) private var auth
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var mode: Mode = .logIn
    @State private var email = ""
    @State private var password = ""
    @State private var confirm = ""
    @State private var problem: AuthProblem?
    /// A good-news line, such as "reset link sent".
    @State private var notice: String?
    @State private var isBusy = false
    @State private var resetBusy = false
    @State private var googleBusy = false
    @FocusState private var focus: AuthField?

    private var isRegistering: Bool { mode == .register }

    var body: some View {
        GeometryReader { geo in
            ScrollView {
                content
                    // Centred in the window when it fits, scrolling when the keyboard is up.
                    .frame(maxWidth: .infinity, minHeight: geo.size.height)
            }
            .scrollDismissesKeyboard(.interactively)
            .scrollBounceBehavior(.basedOnSize)
        }
        .onChange(of: mode) {
            problem = nil
            notice = nil
            confirm = ""
        }
        // Editing the field an error is about clears the error.
        .onChange(of: email) {
            clearProblem(for: .email)
            notice = nil
        }
        .onChange(of: password) { clearProblem(for: .password) }
        .onChange(of: confirm) { clearProblem(for: .confirm) }
    }

    private func clearProblem(for field: AuthField) {
        if problem?.field == field || problem?.field == .general { problem = nil }
    }

    private var content: some View {
            VStack(spacing: 0) {
                Image("AppMark")
                    .resizable()
                    .interpolation(.high)
                    .frame(width: 78, height: 78)
                    .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(Color.rim, lineWidth: 1))
                    .shadow(color: .black.opacity(0.1), radius: 16, y: 8)
                    .accessibilityHidden(true)

                // The heading swaps as a hand-off: the old words leave before the new ones arrive.
                ZStack {
                    heading(for: mode)
                        .id(mode)
                        .transition(Motion.handoff(reduceMotion: reduceMotion))
                }
                .padding(.top, 24)

                form
                    .padding(.top, 30)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 32)
    }

    private func heading(for mode: Mode) -> some View {
        VStack(spacing: 6) {
            Text(mode == .logIn ? "Welcome back" : "Start your bucket list")
                .font(.display(30))
                .foregroundStyle(Color.ink)
            Text(mode == .logIn ? "Log in to see your goals." : "Your goals are saved to your account.")
                .font(.ui(.callout))
                .foregroundStyle(Color.inkSoft)
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity)
    }

    private var form: some View {
        VStack(alignment: .leading, spacing: 10) {
            Segmented(selection: $mode, options: [.logIn, .register]) { $0 == .logIn ? "Log In" : "Register" }
                .padding(.bottom, 8)

            TextField("Email", text: $email)
                .textContentType(.username)
                .keyboardType(.emailAddress)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .focused($focus, equals: .email)
                .submitLabel(.next)
                .onSubmit { focus = .password }
                .pearlField(icon: "envelope")
            errorLine(for: .email)

            SecureField("Password", text: $password)
                .textContentType(isRegistering ? .newPassword : .password)
                .focused($focus, equals: .password)
                .submitLabel(isRegistering ? .next : .go)
                .onSubmit { isRegistering ? (focus = .confirm) : submit() }
                .pearlField(icon: "lock")
            errorLine(for: .password)

            if !isRegistering {
                Button(action: sendReset) {
                    Text("Forgot password?")
                        .font(.ui(.footnote).weight(.medium))
                        .foregroundStyle(Color.inkSoft)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .contentShape(Rectangle())
                        .opacity(resetBusy ? 0.4 : 1)
                }
                .buttonStyle(.pressable(0.95))
                .disabled(resetBusy || isBusy || googleBusy)
                .frame(maxWidth: .infinity, alignment: .trailing)
                .accessibilityHint("Emails you a link to choose a new password.")
                .transition(Motion.handoff(reduceMotion: reduceMotion))
            }

            if isRegistering {
                VStack(alignment: .leading, spacing: 10) {
                    SecureField("Confirm password", text: $confirm)
                        .textContentType(.newPassword)
                        .focused($focus, equals: .confirm)
                        .submitLabel(.go)
                        .onSubmit(submit)
                        .pearlField(icon: "lock")
                    errorLine(for: .confirm)
                }
                // Leaves in a tenth of a second instead of sliding under the password field.
                .transition(Motion.handoff(reduceMotion: reduceMotion))
            }

            errorLine(for: .general)

            if let notice {
                Label(notice, systemImage: "checkmark.circle")
                    .font(.ui(.footnote))
                    .foregroundStyle(Color.ink)
                    .padding(.horizontal, 6)
                    .fixedSize(horizontal: false, vertical: true)
                    .transition(.opacity)
            }

            Button(action: submit) {
                ZStack {
                    // Both labels hold their place, so the button doesn't change size.
                    Text(mode.button).opacity(isBusy ? 0 : 1)
                    ProgressView().tint(Color.onInk).opacity(isBusy ? 1 : 0)
                }
            }
            .buttonStyle(InkButtonStyle())
            .disabled(isBusy || googleBusy)
            .padding(.top, 8)

            if AuthStore.googleAvailable {
                HStack(spacing: 12) {
                    rule
                    Text("or").font(.ui(.footnote)).foregroundStyle(Color.inkSoft)
                    rule
                }
                .padding(.vertical, 4)
                .accessibilityHidden(true)

                Button(action: continueWithGoogle) {
                    ZStack {
                        HStack(spacing: 10) {
                            Image("GoogleG").resizable().scaledToFit().frame(width: 18, height: 18)
                            Text("Continue with Google")
                        }
                        .opacity(googleBusy ? 0 : 1)
                        ProgressView().opacity(googleBusy ? 1 : 0)
                    }
                }
                .buttonStyle(LineButtonStyle())
                .disabled(isBusy || googleBusy)
                .accessibilityLabel("Continue with Google")
            }
        }
        .padding(18)
        .card(radius: 30)
        .animation(Motion.swap, value: mode)
        .animation(Motion.swap, value: problem)
        .animation(Motion.swap, value: notice)
    }

    /// Sends a reset link to the address in the email field.
    private func sendReset() {
        let cleanEmail = email.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanEmail.isEmpty else {
            notice = nil
            problem = AuthProblem(.email, "Enter your email, then tap Forgot password.")
            focus = .email
            return
        }
        focus = nil
        problem = nil
        notice = nil
        resetBusy = true
        Task {
            do {
                try await auth.sendPasswordReset(to: cleanEmail)
                // Firebase doesn't say whether the address has an account, so neither do we.
                notice = "If an account uses \(cleanEmail), a reset link is on its way. Check your inbox."
            } catch {
                problem = AuthProblem(error: error)
            }
            resetBusy = false
        }
    }

    private var rule: some View {
        Rectangle().fill(Color.hairline).frame(height: 1)
    }

    @ViewBuilder
    private func errorLine(for field: AuthField) -> some View {
        if let problem, problem.field == field {
            Label(problem.message, systemImage: "exclamationmark.circle")
                .font(.ui(.footnote))
                .foregroundStyle(Color.alert)
                .padding(.horizontal, 6)
                .fixedSize(horizontal: false, vertical: true)
                .transition(.opacity)
                .accessibilityLabel("Error: \(problem.message)")
        }
    }

    /// Google's account chooser works the same for a new or a returning user.
    private func continueWithGoogle() {
        focus = nil
        problem = nil
        googleBusy = true
        Task {
            do {
                try await auth.signInWithGoogle()
            } catch {
                problem = AuthProblem(error: error)
            }
            googleBusy = false
        }
    }

    private func submit() {
        let cleanEmail = email.trimmingCharacters(in: .whitespacesAndNewlines)
        if cleanEmail.isEmpty {
            problem = AuthProblem(.email, "Enter your email address.")
            return
        }
        if password.isEmpty {
            problem = AuthProblem(.password, "Enter your password.")
            return
        }
        // Password strength is left to Firebase, which answers with weakPassword.
        if isRegistering && password != confirm {
            problem = AuthProblem(.confirm, "The passwords don't match.")
            return
        }

        focus = nil
        problem = nil
        isBusy = true
        Task {
            do {
                if isRegistering {
                    try await auth.register(email: cleanEmail, password: password)
                } else {
                    try await auth.logIn(email: cleanEmail, password: password)
                }
                // AuthStore's listener switches to the app.
            } catch {
                problem = AuthProblem(error: error)
            }
            isBusy = false
        }
    }
}
