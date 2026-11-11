import SwiftUI

enum AppTab: Hashable {
    case goals, ideas, achieved, dashboard
}

/// Which tab is showing, so a button on one tab can open another.
@MainActor
@Observable
final class AppState {
    var tab: AppTab = .goals
}

/// Four tabs: Goals, Ideas, Achieved, Dashboard.
struct MainTabView: View {
    @State private var app = AppState()
    @Environment(GoalStore.self) private var store

    var body: some View {
        @Bindable var store = store
        TabView(selection: $app.tab) {
            GoalsView()
                .tabItem { Label("Goals", systemImage: "flag") }
                .tag(AppTab.goals)
            IdeasView()
                .tabItem { Label("Ideas", systemImage: "lightbulb") }
                .tag(AppTab.ideas)
            AchievedView()
                .tabItem { Label("Achieved", systemImage: "checkmark.seal") }
                .tag(AppTab.achieved)
            DashboardView()
                .tabItem { Label("Dashboard", systemImage: "chart.bar") }
                .tag(AppTab.dashboard)
        }
        .environment(app)
        .alert(
            "Something went wrong",
            isPresented: Binding(get: { store.writeError != nil }, set: { if !$0 { store.writeError = nil } }),
            presenting: store.writeError
        ) { _ in
            Button("OK") {}
        } message: { message in
            Text(message)
        }
        #if DEBUG
        .task { DebugLaunch.apply(app: app, store: store) }
        #endif
    }
}

extension View {
    /// Puts the account button in the top right. On iOS 26 the toolbar's own glass is
    /// hidden, so the button is the same Pearl circle on every version.
    @ViewBuilder
    func accountToolbar() -> some View {
        if #available(iOS 26.0, *) {
            toolbar {
                ToolbarItem(placement: .topBarTrailing) { AccountButton() }
                    .sharedBackgroundVisibility(.hidden)
            }
        } else {
            toolbar {
                ToolbarItem(placement: .topBarTrailing) { AccountButton() }
            }
        }
    }
}
