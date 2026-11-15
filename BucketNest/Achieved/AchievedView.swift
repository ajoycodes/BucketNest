import SwiftUI

/// The Achieved tab: every achieved goal with the date and the memory note.
struct AchievedView: View {
    @Environment(GoalStore.self) private var store
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let achieved = store.achieved
        NavigationStack {
            ScrollView {
                ZStack(alignment: .top) {
                    if store.isLoading {
                        ProgressView().padding(.top, 80)
                    } else if achieved.isEmpty {
                        MessageCard(symbol: "checkmark.seal",
                                    title: "Nothing achieved yet",
                                    message: "When you mark a goal as achieved, it moves here with the date and a note to remember it by.")
                            .transition(Motion.handoff(reduceMotion: reduceMotion))
                    } else {
                        LazyVStack(spacing: 12) {
                            Text(summary(achieved.count))
                                .font(.ui(.subheadline))
                                .foregroundStyle(Color.inkSoft)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(.horizontal, 4)
                                .contentTransition(.numericText())
                            ForEach(achieved) { goal in
                                NavigationLink(value: GoalRoute(id: goal.id)) {
                                    MemoryCard(goal: goal)
                                }
                                .buttonStyle(.pressable(0.98, dim: 0.9))
                                .contextMenu {
                                    Button("Move Back to Pending", systemImage: "arrow.uturn.backward") {
                                        store.reopen(goal)
                                    }
                                }
                                .transition(.opacity)
                            }
                        }
                        .transition(Motion.handoff(reduceMotion: reduceMotion))
                    }
                }
                .animation(Motion.swap, value: achieved.map(\.id))
                .padding(.horizontal, 16)
                .padding(.top, 6)
                .padding(.bottom, 24)
            }
            .pageBackground()
            .navigationTitle("Achieved")
            .navigationBarTitleDisplayMode(.inline)
            .accountToolbar()
            .navigationDestination(for: GoalRoute.self) { route in
                GoalDetailView(goalID: route.id)
            }
        }
    }

    private func summary(_ count: Int) -> String {
        "\(count) of \(store.goals.count) \(store.goals.count == 1 ? "goal" : "goals") achieved"
    }
}

/// An achieved goal as a centred card: its first photo, mark, title, the date and the
/// memory note. Centred, so the circle never sits against a corner it can't match.
private struct MemoryCard: View {
    let goal: Goal

    @Environment(GoalStore.self) private var store
    @State private var cover: GoalPhotos?

    private let radius: CGFloat = 30
    private let inset: CGFloat = 8

    var body: some View {
        let photo = cover?.photos.first
        VStack(spacing: 0) {
            if let photo {
                Color.track
                    .frame(height: 200)
                    .overlay { Image(uiImage: photo.thumbnail).resizable().scaledToFill() }
                    .clipShape(RoundedRectangle(cornerRadius: radius - inset, style: .continuous))
                    .padding(inset)
                    .transition(.opacity)
                    .accessibilityHidden(true)
            }
            details
                .padding(.top, photo == nil ? 24 : 12)
        }
        .frame(maxWidth: .infinity)
        .card(radius: radius)
        .contentShape(.contextMenuPreview, RoundedRectangle(cornerRadius: radius, style: .continuous))
        .animation(Motion.swap, value: photo?.id)
        .task(id: goal.id) {
            let photos = GoalPhotos(store: store, goalID: goal.id, limit: 1)
            cover = photos
            photos.start()
        }
        .onDisappear { cover?.stop() }
    }

    private var details: some View {
        VStack(spacing: 0) {
            CategoryMark(category: goal.category, size: 60)
            Text(goal.title)
                .font(.display(20))
                .foregroundStyle(Color.ink)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 14)
            if let achievedAt = goal.achievedAt {
                Text("Achieved \(GoalDates.long(achievedAt))")
                    .font(.ui(.footnote))
                    .foregroundStyle(Color.inkSoft)
                    .padding(.top, 4)
            }
            if !goal.memoryNote.isEmpty {
                Text("“\(goal.memoryNote)”")
                    .font(.ui(.body))
                    .foregroundStyle(Color.ink)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 14)
            }
        }
        .padding(.horizontal, 24)
        .padding(.bottom, 24)
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }
}
