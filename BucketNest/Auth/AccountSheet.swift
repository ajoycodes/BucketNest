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

/// Who is signed in, a few totals, and Log Out.
struct AccountSheet: View {
    @Environment(AuthStore.self) private var auth
    @Environment(GoalStore.self) private var store
    @State private var confirming = false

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
                Button("Log Out", role: .destructive) { auth.signOut() }
            } message: {
                Text("Your goals stay saved to your account.")
            }
        }
        .padding(.horizontal, 22)
        .padding(.top, 26)
        .padding(.bottom, 12)
        .presentationDetents([.height(372)])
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
