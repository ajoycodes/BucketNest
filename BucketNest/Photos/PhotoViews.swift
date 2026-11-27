import SwiftUI
import PhotosUI

/// Reads picked library items as their original image data.
private func originals(of items: [PhotosPickerItem]) async -> [Data] {
    var result: [Data] = []
    for item in items {
        if let data = try? await item.loadTransferable(type: Data.self) { result.append(data) }
    }
    return result
}

private struct OpenedPhoto: Identifiable {
    let id: String
}

// MARK: - Goal page

/// The Photos card on a goal's page: up to four photos in a grid, tap one to open it.
struct PhotosCard: View {
    let goal: Goal
    let photos: GoalPhotos

    @Environment(GoalStore.self) private var store
    @State private var items: [PhotosPickerItem] = []
    @State private var isAdding = false
    @State private var opened: OpenedPhoto?

    private let radius: CGFloat = 28
    private let inset: CGFloat = 12
    private var tileRadius: CGFloat { radius - inset }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .firstTextBaseline) {
                Text("Photos")
                    .font(.display(20))
                    .foregroundStyle(Color.ink)
                Spacer()
                if !photos.photos.isEmpty {
                    Text("\(photos.photos.count) of \(PhotoLimits.perGoal)")
                        .font(.ui(.subheadline))
                        .foregroundStyle(Color.inkSoft)
                        .contentTransition(.numericText())
                }
            }
            .padding(.horizontal, 20 - inset)
            .padding(.top, 20 - inset)
            .padding(.bottom, 14)

            if photos.photos.isEmpty && !isAdding {
                picker {
                    HStack(spacing: 12) {
                        Image(systemName: "photo.badge.plus")
                            .frame(width: 22)
                        Text("Add photos from the day")
                        Spacer(minLength: 0)
                    }
                    .font(.ui(.body))
                    .foregroundStyle(Color.inkSoft)
                    .padding(.horizontal, 16)
                    .frame(minHeight: 52)
                    .background(Color.track, in: RoundedRectangle(cornerRadius: tileRadius, style: .continuous))
                    .contentShape(RoundedRectangle(cornerRadius: tileRadius, style: .continuous))
                }
            } else {
                LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)], spacing: 8) {
                    ForEach(photos.photos) { photo in
                        Button { opened = OpenedPhoto(id: photo.id) } label: {
                            square { Image(uiImage: photo.thumbnail).resizable().scaledToFill() }
                        }
                        .buttonStyle(.pressable(0.97, dim: 0.85))
                        .accessibilityLabel("Photo \((photos.photos.firstIndex { $0.id == photo.id } ?? 0) + 1)")
                        .transition(.opacity)
                    }
                    if isAdding {
                        square { ProgressView() }
                    } else if photos.remaining > 0 {
                        picker {
                            square {
                                VStack(spacing: 6) {
                                    Image(systemName: "plus")
                                        .font(.system(size: 22, weight: .light))
                                    Text("Add Photo")
                                        .font(.ui(.footnote))
                                }
                                .foregroundStyle(Color.inkSoft)
                            }
                        }
                    }
                }
                .animation(Motion.swap, value: photos.photos.map(\.id))
            }
        }
        .padding(inset)
        .frame(maxWidth: .infinity, alignment: .leading)
        .card(radius: radius)
        .onChange(of: items) { _, picked in add(picked) }
        .fullScreenCover(item: $opened) { photo in
            PhotoViewer(photos: photos, start: photo.id)
        }
    }

    private func picker<Label: View>(@ViewBuilder _ label: () -> Label) -> some View {
        PhotosPicker(selection: $items, maxSelectionCount: max(1, photos.remaining),
                     selectionBehavior: .ordered, matching: .images) {
            label()
        }
        .buttonStyle(.pressable(0.97, dim: 0.85))
        .accessibilityLabel("Add photos")
    }

    /// A square tile with the card's concentric corner.
    private func square<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        Color.track
            .aspectRatio(1, contentMode: .fit)
            .overlay { content() }
            .clipShape(RoundedRectangle(cornerRadius: tileRadius, style: .continuous))
            .contentShape(RoundedRectangle(cornerRadius: tileRadius, style: .continuous))
    }

    private func add(_ picked: [PhotosPickerItem]) {
        guard !picked.isEmpty else { return }
        isAdding = true
        Task {
            let data = await originals(of: picked)
            items = []
            await store.addPhotos(Array(data.prefix(photos.remaining)), to: goal.id)
            isAdding = false
        }
    }
}

// MARK: - Full screen

/// Photos full screen on black, swiping between them, with Delete.
struct PhotoViewer: View {
    let photos: GoalPhotos

    @Environment(GoalStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var selection: String
    @State private var confirmingDelete = false

    init(photos: GoalPhotos, start: String) {
        self.photos = photos
        _selection = State(initialValue: start)
    }

    var body: some View {
        let ids = photos.photos.map(\.id)
        ZStack {
            Color.black.ignoresSafeArea()
            TabView(selection: $selection) {
                ForEach(photos.photos) { photo in
                    FullPhoto(photo: photo, goalID: photos.goalID)
                        .tag(photo.id)
                }
            }
            .tabViewStyle(.page(indexDisplayMode: ids.count > 1 ? .always : .never))
            .ignoresSafeArea()
        }
        .overlay(alignment: .top) {
            HStack {
                round("xmark", label: "Close") { dismiss() }
                Spacer()
                round("trash", label: "Delete Photo") { confirmingDelete = true }
            }
            .padding(.horizontal, 16)
            .padding(.top, 8)
        }
        .statusBarHidden()
        .environment(\.colorScheme, .dark)
        .confirmationDialog("Delete this photo?", isPresented: $confirmingDelete, titleVisibility: .visible) {
            Button("Delete Photo", role: .destructive) { store.deletePhoto(selection, in: photos.goalID) }
        } message: {
            Text("It will be removed for good.")
        }
        .onChange(of: ids) { old, new in
            if new.isEmpty {
                dismiss()
            } else if !new.contains(selection) {
                // Land on the photo that took the deleted one's place.
                let index = min(old.firstIndex(of: selection) ?? 0, new.count - 1)
                selection = new[index]
            }
        }
    }

    private func round(_ symbol: String, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(.white)
                .frame(width: 40, height: 40)
                .background(.ultraThinMaterial, in: Circle())
                .contentShape(Circle())
        }
        .buttonStyle(.pressable(0.9))
        .accessibilityLabel(label)
    }
}

/// One photo: the small copy at once, then the large copy when it has loaded.
private struct FullPhoto: View {
    let photo: GoalPhoto
    let goalID: String

    @Environment(GoalStore.self) private var store
    @State private var full: UIImage?

    var body: some View {
        Image(uiImage: full ?? photo.thumbnail)
            .resizable()
            .scaledToFit()
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .accessibilityLabel("Photo")
            .task(id: photo.id) {
                if full == nil { full = await store.fullPhoto(photo.id, in: goalID) }
            }
    }
}

// MARK: - Achieve sheet

/// A photo picked in the achieve sheet, before it is saved.
struct PickedPhoto: Identifiable {
    let id = UUID()
    let data: Data
    let preview: UIImage
}

/// Small squares for picked photos, and a + square to pick more.
struct PhotoPickRow: View {
    @Binding var picked: [PickedPhoto]
    let limit: Int

    @State private var items: [PhotosPickerItem] = []
    @State private var isLoading = false

    var body: some View {
        HStack(spacing: 8) {
            ForEach(picked) { photo in
                Image(uiImage: photo.preview)
                    .resizable()
                    .scaledToFill()
                    .frame(width: 64, height: 64)
                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                    .overlay(alignment: .topTrailing) {
                        Button { picked.removeAll { $0.id == photo.id } } label: {
                            Image(systemName: "xmark")
                                .font(.system(size: 9, weight: .bold))
                                .foregroundStyle(.white)
                                .frame(width: 20, height: 20)
                                .background(Color.black.opacity(0.55), in: Circle())
                                .padding(4)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.pressable(0.85))
                        .accessibilityLabel("Remove photo")
                    }
                    .transition(.scale(scale: 0.8).combined(with: .opacity))
            }
            if isLoading {
                tile { ProgressView() }
            } else if picked.count < limit {
                PhotosPicker(selection: $items, maxSelectionCount: limit - picked.count,
                             selectionBehavior: .ordered, matching: .images) {
                    tile {
                        Image(systemName: "plus")
                            .font(.system(size: 20, weight: .light))
                            .foregroundStyle(Color.inkSoft)
                    }
                }
                .buttonStyle(.pressable(0.95, dim: 0.85))
                .accessibilityLabel("Add photos")
            }
            if picked.isEmpty && !isLoading {
                Text(limit > 0 ? "Add up to \(limit) \(limit == 1 ? "photo" : "photos")"
                               : "This goal already has \(PhotoLimits.perGoal) photos.")
                    .font(.ui(.subheadline))
                    .foregroundStyle(Color.inkSoft)
                    .padding(.leading, limit > 0 ? 6 : 4)
            }
            Spacer(minLength: 0)
        }
        .frame(minHeight: 64)
        .animation(Motion.swap, value: picked.map(\.id))
        .onChange(of: items) { _, chosen in load(chosen) }
    }

    private func tile<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        RoundedRectangle(cornerRadius: 14, style: .continuous)
            .fill(Color.track)
            .frame(width: 64, height: 64)
            .overlay { content() }
    }

    private func load(_ chosen: [PhotosPickerItem]) {
        guard !chosen.isEmpty else { return }
        isLoading = true
        Task {
            for data in await originals(of: chosen) {
                let preview = await Task.detached(priority: .userInitiated) { PhotoEncoder.image(from: data, edge: 200) }.value
                if let preview, picked.count < limit { picked.append(PickedPhoto(data: data, preview: preview)) }
            }
            items = []
            isLoading = false
        }
    }
}
