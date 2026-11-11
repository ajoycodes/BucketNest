import SwiftUI

/// Shows the log-in screen or the app, depending on who is signed in.
struct RootView: View {
    @State private var auth = AuthStore()
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack {
            if auth.isChecking {
                ProgressView()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .transition(.opacity.animation(.easeIn(duration: 0.1)))
            } else if let user = auth.user {
                SignedInView(uid: user.uid)
                    .id(user.uid)
                    .transition(Motion.handoff(reduceMotion: reduceMotion))
            } else {
                AuthView()
                    .transition(Motion.handoff(reduceMotion: reduceMotion))
            }
        }
        .pageBackground()
        .animation(Motion.swap, value: auth.user?.uid)
        .animation(Motion.swap, value: auth.isChecking)
        .environment(auth)
        #if DEBUG
        .task { await DebugLaunch.signInIfAsked(auth) }
        #endif
    }
}

/// The signed-in app. Owns the user's goal store, so signing out drops it.
private struct SignedInView: View {
    @State private var store: GoalStore

    init(uid: String) {
        _store = State(initialValue: GoalStore(uid: uid))
    }

    var body: some View {
        MainTabView()
            .environment(store)
            .onAppear { store.startListening() }
            .onDisappear { store.stopListening() }
    }
}

/// Shown when GoogleService-Info.plist hasn't been added to the project yet.
struct SetupNeededView: View {
    var body: some View {
        VStack {
            Spacer()
            MessageCard(
                symbol: "flame",
                title: "Connect Firebase",
                message: "Add GoogleService-Info.plist to the BucketNest folder, then build and run again. The README explains where to get it.")
            Spacer()
        }
        .padding(.horizontal, 16)
        .pageBackground()
    }
}
