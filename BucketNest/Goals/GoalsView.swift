import SwiftUI

/// The Goals tab: search, status and category filters, pending and achieved goals,
/// and the floating Surprise me and New Goal buttons.
struct GoalsView: View {
    @Environment(GoalStore.self) private var store
    @Environment(AppState.self) private var app
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var filter = GoalFilter()
    @State private var path: [GoalRoute] = []
    @State private var editing: EditorTarget?
    @State private var achieving: Goal?
    @State private var deleting: Goal?
    @State private var showsSurprise = false
    @FocusState private var searchFocused: Bool

    var body: some View {
        NavigationStack(path: $path) {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    if !store.goals.isEmpty {
                        controls
                    }
                    content
                        .padding(.top, store.goals.isEmpty ? 0 : 8)
                }
                .padding(.horizontal, 16)
                .padding(.top, 6)
                .padding(.bottom, 24)
            }
            .scrollDismissesKeyboard(.interactively)
            .pageBackground()
            .navigationTitle("Goals")
            .navigationBarTitleDisplayMode(.inline)
            .accountToolbar()
            .navigationDestination(for: GoalRoute.self) { route in
                GoalDetailView(goalID: route.id)
            }
            .safeAreaInset(edge: .bottom) {
                // Hidden while typing a search, and on the empty list, whose card has the same buttons.
                if !searchFocused && !store.goals.isEmpty {
                    actionBar
                        .transition(.opacity.combined(with: .move(edge: .bottom)))
                }
            }
            .animation(Motion.swap, value: searchFocused)
            .animation(Motion.swap, value: store.goals.isEmpty)
        }
        .sheet(item: $editing) { target in
            GoalEditorView(target: target)
        }
        .sheet(item: $achieving) { goal in
            AchieveSheet(goal: goal)
        }
        .sheet(isPresented: $showsSurprise) {
            SurpriseSheet(
                onOpen: { id in
                    showsSurprise = false
                    path.append(GoalRoute(id: id))
                },
                onNewGoal: {
                    showsSurprise = false
                    editing = .new
                },
                onIdeas: {
                    showsSurprise = false
                    app.tab = .ideas
                })
        }
        .confirmationDialog(
            "Delete this goal?",
            isPresented: Binding(get: { deleting != nil }, set: { if !$0 { deleting = nil } }),
            titleVisibility: .visible,
            presenting: deleting
        ) { goal in
            Button("Delete Goal", role: .destructive) { store.delete(goal) }
        } message: { goal in
            Text("“\(goal.title)” and its steps will be removed for good.")
        }
        #if DEBUG
        .task(id: store.goals.count) {
            guard !store.goals.isEmpty else { return }
            if let goal = DebugLaunch.goalToOpen(in: store.goals) {
                path = [GoalRoute(id: goal.id)]
            }
            if DebugLaunch.takeFlag("-surprise") { showsSurprise = true }
            if DebugLaunch.takeFlag("-newGoal") { editing = .new }
            if DebugLaunch.takeFlag("-category"), let raw = DebugLaunch.value(after: "-category") {
                filter.category = GoalCategory(rawValue: raw)
            }
        }
        #endif
    }

    // MARK: - Controls

    private var controls: some View {
        VStack(alignment: .leading, spacing: 12) {
            searchField
            Segmented(selection: $filter.status, options: StatusFilter.allCases) { $0.title }
            CategoryFilter(selection: $filter.category) { filter.count(in: $0, of: store.goals) }
        }
    }

    private var searchField: some View {
        HStack(spacing: 10) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(Color.inkSoft)
            TextField("Search by title", text: $filter.query)
                .focused($searchFocused)
                .submitLabel(.search)
                .autocorrectionDisabled()
                .textInputAutocapitalization(.never)
            if !filter.query.isEmpty {
                Button {
                    filter.query = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(Color.inkSoft.opacity(0.7))
                }
                .buttonStyle(.pressable(0.85))
                .accessibilityLabel("Clear search")
            }
        }
        .padding(.horizontal, 16)
        .frame(minHeight: 46)
        .background(Color.track, in: Capsule())
    }

    private var actionBar: some View {
        HStack(spacing: 10) {
            Button {
                showsSurprise = true
            } label: {
                Label("Surprise me", systemImage: "dice")
            }
            .buttonStyle(LineButtonStyle(size: .regular))

            Button {
                editing = .new
            } label: {
                Label("New Goal", systemImage: "plus")
            }
            .buttonStyle(InkButtonStyle(size: .regular))
            .shadow(color: .black.opacity(0.18), radius: 14, y: 8)
        }
        .padding(.bottom, 10)
    }

    // MARK: - Content

    private enum ListState: Equatable {
        case loading, failed, empty, noMatch, list
    }

    private var state: ListState {
        if store.isLoading { return .loading }
        if store.goals.isEmpty { return store.loadError == nil ? .empty : .failed }
        if !store.goals.contains(where: filter.matches) { return .noMatch }
        return .list
    }

    private var content: some View {
        ZStack(alignment: .top) {
            switch state {
            case .loading:
                ProgressView()
                    .frame(maxWidth: .infinity)
                    .padding(.top, 80)
                    .transition(.opacity)
            case .failed:
                MessageCard(symbol: "exclamationmark.icloud", title: "Can't load goals",
                            message: store.loadError ?? "")
                    .transition(Motion.handoff(reduceMotion: reduceMotion))
            case .empty:
                emptyList
                    .transition(Motion.handoff(reduceMotion: reduceMotion))
            case .noMatch:
                noMatch
                    .transition(Motion.handoff(reduceMotion: reduceMotion))
            case .list:
                sections
                    .transition(Motion.handoff(reduceMotion: reduceMotion))
            }
        }
        .animation(Motion.swap, value: state)
    }

    private var emptyList: some View {
        MessageCard(symbol: "flag",
                    title: "Start your bucket list",
                    message: "Add something you want to do one day, or pick a ready-made idea to begin.") {
            HStack(spacing: 10) {
                Button("Browse Ideas") { app.tab = .ideas }
                    .buttonStyle(LineButtonStyle(size: .small))
                Button("New Goal") { editing = .new }
                    .buttonStyle(InkButtonStyle(size: .small))
            }
        }
    }

    private var noMatch: some View {
        MessageCard(symbol: "line.3.horizontal.decrease",
                    title: "Nothing matches",
                    message: filter.emptyExplanation + " Try another filter, or clear them to see every goal.") {
            Button("Clear Filters") {
                searchFocused = false
                withAnimation(Motion.select) { filter = GoalFilter() }
            }
            .buttonStyle(InkButtonStyle(size: .small))
        }
    }

    private var sections: some View {
        let pending = store.pending.filter(filter.matches)
        let achieved = store.achieved.filter(filter.matches)
        let showsTitles = filter.status == .all
        return VStack(alignment: .leading, spacing: 12) {
            if !pending.isEmpty {
                if showsTitles { SectionTitle(title: "Pending", detail: "\(pending.count)") }
                rows(pending)
            }
            if !achieved.isEmpty {
                if showsTitles {
                    SectionTitle(title: "Achieved", detail: "\(achieved.count)")
                        .padding(.top, pending.isEmpty ? 0 : 14)
                }
                rows(achieved)
            }
        }
        .animation(Motion.swap, value: pending.map(\.id))
        .animation(Motion.swap, value: achieved.map(\.id))
    }

    private func rows(_ goals: [Goal]) -> some View {
        ForEach(goals) { goal in
            NavigationLink(value: GoalRoute(id: goal.id)) {
                GoalRow(goal: goal)
            }
            .buttonStyle(.pressable(0.97, dim: 0.9))
            .contextMenu {
                Button("Edit", systemImage: "pencil") { editing = .edit(goal) }
                if goal.isAchieved {
                    Button("Move Back to Pending", systemImage: "arrow.uturn.backward") { store.reopen(goal) }
                } else {
                    Button("Mark as Achieved", systemImage: "checkmark.seal") { achieving = goal }
                }
                Button("Delete", systemImage: "trash", role: .destructive) { deleting = goal }
            }
            .transition(.opacity)
        }
    }
}
