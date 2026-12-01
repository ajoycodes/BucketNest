import SwiftUI
import FirebaseAuth

/// What the account sheet shows about the signed-in user.
struct AccountInfo {
    let email: String
    let since: Date?
    let usesGoogle: Bool

    init(user: User?) {
        email = user?.email ?? ""
        since = user?.metadata.creationDate
        usesGoogle = user?.providerData.contains { $0.providerID == GoogleAuthProviderID } ?? false
    }

    var initial: String { email.first.map { String($0).uppercased() } ?? "?" }
    var sinceLine: String? {
        since.map { "Member since " + $0.formatted(.dateTime.month(.wide).year()) }
    }
}

/// The user's initial on a raised pearl circle.
struct AccountFace: View {
    let initial: String
    var size: CGFloat = 36

    var body: some View {
        let big = size > 50
        Text(initial)
            .font(.ui(size: size * 0.44, weight: .medium))
            .foregroundStyle(Color.ink)
            .frame(width: size, height: size)
            .background(Circle().fill(Color.surface))
            .overlay(Circle().strokeBorder(Color.rim, lineWidth: big ? 1.5 : 1))
            .shadow(color: .black.opacity(big ? 0.09 : 0.08), radius: big ? 16 : 8, y: big ? 7 : 3)
    }
}

/// The initial in the top right of every tab. Opens the account sheet.
struct AccountButton: View {
    @Environment(AuthStore.self) private var auth
    @State private var showing = false

    var body: some View {
        Button { showing = true } label: {
            AccountFace(initial: AccountInfo(user: auth.user).initial)
                .contentShape(Circle())
        }
        .buttonStyle(.pressable(0.92))
        .accessibilityLabel("Account")
        .sheet(isPresented: $showing) { AccountSheet() }
        #if DEBUG
        .task {
            try? await Task.sleep(for: .seconds(1.2))
            if DebugLaunch.takeFlag("-openAccount") { showing = true }
        }
        #endif
    }
}

/// Who is signed in, a few totals, Log Out and Delete Account.
struct AccountSheet: View {
    @Environment(AuthStore.self) private var auth
    @Environment(GoalStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var confirming = false
    @State private var deleting = false

    var body: some View {
        let info = AccountInfo(user: auth.user)
        VStack(alignment: .leading, spacing: 0) {
            SheetHeader(title: "Account")

            HStack(spacing: 14) {
                AccountFace(initial: info.initial, size: 60)
                VStack(alignment: .leading, spacing: 4) {
                    Text(info.email)
                        .font(.ui(.body))
                        .foregroundStyle(Color.ink)
                        .lineLimit(1)
                        .truncationMode(.middle)
                    HStack(spacing: 6) {
                        if info.usesGoogle {
                            Image("GoogleG").resizable().scaledToFit().frame(width: 13, height: 13)
                        } else {
                            Image(systemName: "envelope")
                        }
                        Text(info.usesGoogle ? "Signed in with Google" : "Signed in with email")
                    }
                    .font(.ui(.footnote))
                    .foregroundStyle(Color.inkSoft)
                }
                Spacer(minLength: 0)
            }
            .padding(.top, 24)
            .accessibilityElement(children: .combine)

            HStack(spacing: 0) {
                total(store.goals.count, store.goals.count == 1 ? "goal" : "goals")
                rule
                total(store.achieved.count, "achieved")
                rule
                total(store.goals.reduce(0) { $0 + $1.doneCount }, "steps done")
            }
            .padding(.vertical, 16)
            .background(Color.track, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
            .padding(.top, 24)

            if let since = info.sinceLine {
                Text(since)
                    .font(.ui(.footnote))
                    .foregroundStyle(Color.inkSoft)
                    .padding(.top, 12)
                    .padding(.leading, 4)
            }

            Spacer(minLength: 24)

            Button { confirming = true } label: {
                Label("Log Out", systemImage: "rectangle.portrait.and.arrow.right")
                    .foregroundStyle(Color.alert)
            }
            .buttonStyle(LineButtonStyle())
            // On the button, so the confirmation points at it.
            .confirmationDialog("Log out of BucketNest?", isPresented: $confirming, titleVisibility: .visible) {
                Button("Log Out", role: .destructive) {
                    // Close the sheet first: it would otherwise stay up over the log-in screen.
                    dismiss()
                    auth.signOut()
                }
            } message: {
                Text("Your goals stay saved to your account.")
            }

            Button { deleting = true } label: {
                Text("Delete Account")
                    .font(.ui(.subheadline).weight(.medium))
                    .foregroundStyle(Color.alert)
                    .frame(maxWidth: .infinity, minHeight: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.pressable(0.96))
            .padding(.top, 4)
            .sheet(isPresented: $deleting) {
                DeleteAccountSheet(goalCount: store.goals.count) {
                    // Closes this sheet too, before the switch to the log-in screen.
                    dismiss()
                }
            }
        }
        .padding(.horizontal, 22)
        .padding(.top, 26)
        .padding(.bottom, 12)
        .presentationDetents([.height(408)])
        .presentationDragIndicator(.visible)
        .presentationBackground(Color.sheet)
        .presentationCornerRadius(38)
    }

    private func total(_ value: Int, _ label: String) -> some View {
        VStack(spacing: 2) {
            Text("\(value)")
                .font(.display(24))
                .monospacedDigit()
                .foregroundStyle(Color.ink)
                .contentTransition(.numericText())
            Text(label)
                .font(.ui(.footnote))
                .foregroundStyle(Color.inkSoft)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }

    private var rule: some View {
        Rectangle().fill(Color.hairline).frame(width: 1, height: 34)
    }
}

/// Deletes the account and all its goals, after the user proves it's them:
/// their password, or Google's chooser for a Google account.
struct DeleteAccountSheet: View {
    let goalCount: Int
    /// Called once everything is deleted, to close the sheets underneath.
    let onDeleted: () -> Void

    @Environment(AuthStore.self) private var auth
    @Environment(\.dismiss) private var dismiss
    @State private var password = ""
    @State private var problem: AuthProblem?
    @State private var isBusy = false
    @FocusState private var focused: Bool

    var body: some View {
        let usesPassword = auth.usesPassword
        VStack(alignment: .leading, spacing: 0) {
            SheetHeader(title: "Delete account", disabled: isBusy)

            Text(summary)
                .font(.ui(.callout))
                .foregroundStyle(Color.inkSoft)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 14)

            VStack(alignment: .leading, spacing: 10) {
                if usesPassword {
                    SecureField("Your password", text: $password)
                        .textContentType(.password)
                        .focused($focused)
                        .submitLabel(.done)
                        .onSubmit(delete)
                        .pearlField(icon: "lock")
                    errorLine(for: .password)
                } else {
                    HStack(spacing: 10) {
                        Image("GoogleG").resizable().scaledToFit().frame(width: 16, height: 16)
                        Text("You'll confirm with your Google account.")
                    }
                    .font(.ui(.footnote))
                    .foregroundStyle(Color.inkSoft)
                    .padding(.horizontal, 4)
                    .accessibilityElement(children: .combine)
                }
                errorLine(for: .general)
            }
            .padding(.top, 20)

            Spacer(minLength: 20)

            Button(action: delete) {
                ZStack {
                    Text("Delete Account").opacity(isBusy ? 0 : 1)
                    ProgressView().tint(Color.onInk).opacity(isBusy ? 1 : 0)
                }
            }
            .buttonStyle(InkButtonStyle(fill: .alert))
            .disabled(isBusy || (usesPassword && password.isEmpty))
        }
        .padding(.horizontal, 22)
        .padding(.top, 26)
        .padding(.bottom, 12)
        .presentationDetents([.height(usesPassword ? 326 : 282)])
        .presentationDragIndicator(.visible)
        .presentationBackground(Color.sheet)
        .presentationCornerRadius(38)
        .interactiveDismissDisabled(isBusy)
        .animation(Motion.swap, value: problem)
        .onChange(of: password) { problem = nil }
        .onAppear { if usesPassword { focused = true } }
    }

    private var summary: String {
        let goals = switch goalCount {
        case 0: "Your account"
        case 1: "Your account and your 1 goal, with its steps and photos,"
        default: "Your account and all \(goalCount) goals, with their steps and photos,"
        }
        return goals + " will be deleted for good. This can't be undone."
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

    private func delete() {
        guard !isBusy else { return }
        let typed = auth.usesPassword ? password : nil
        if typed?.isEmpty == true { return }
        focused = false
        problem = nil
        isBusy = true
        Task {
            do {
                if try await auth.deleteAccount(password: typed) {
                    onDeleted()
                    return
                }
            } catch {
                var found = AuthProblem(error: error)
                // With a password typed, a bad credential can only mean the password.
                if found.field == .password { found.message = "That password isn't right. Try again." }
                problem = found
            }
            isBusy = false
        }
    }
}
