import UIKit
import ImageIO
import Observation
import FirebaseFirestore

// Photos on a goal, kept in Firestore on the free plan (Cloud Storage would need the
// paid Blaze plan). Each photo is two documents written in one batch:
//
//   users/{uid}/goals/{goalId}/photos/{photoId}      small copy + size, for grids and cards
//   users/{uid}/goals/{goalId}/photoFiles/{photoId}  large copy, read only when opened
//
// so a list of cards never downloads the full-size pictures.

enum PhotoLimits {
    static let perGoal = 4
    /// Long edge of the copy shown in grids and on the Achieved cards.
    static let thumbnailEdge: CGFloat = 960
    /// Long edge of the copy shown full screen.
    static let fullEdge: CGFloat = 2048
    // Firestore documents hold at most 1 MiB; the rules check the same sizes.
    static let thumbnailBytes = 300_000
    static let fullBytes = 900_000
}

/// One photo as the app shows it.
struct GoalPhoto: Identifiable {
    let id: String
    let thumbnail: UIImage
    let width: Int
    let height: Int
}

/// The two JPEG copies of a picked photo, ready to save.
struct EncodedPhoto: Sendable {
    let thumbnail: Data
    let full: Data
    let width: Int
    let height: Int
}

enum PhotoEncoder {
    /// Shrinks a picked photo (HEIC, JPEG or PNG, any size) into the two copies.
    /// Upright, whatever the camera's orientation flag says.
    static func encode(_ original: Data) -> EncodedPhoto? {
        guard let full = jpeg(original, edge: PhotoLimits.fullEdge, limit: PhotoLimits.fullBytes),
              let thumbnail = jpeg(original, edge: PhotoLimits.thumbnailEdge, limit: PhotoLimits.thumbnailBytes)
        else { return nil }
        return EncodedPhoto(thumbnail: thumbnail.data, full: full.data, width: full.width, height: full.height)
    }

    /// A small decoded copy for previews, without decoding the whole picture.
    static func image(from data: Data, edge: CGFloat) -> UIImage? {
        guard let source = CGImageSourceCreateWithData(data as CFData, [kCGImageSourceShouldCache: false] as CFDictionary)
        else { return nil }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceShouldCacheImmediately: true,
            kCGImageSourceThumbnailMaxPixelSize: edge,
        ]
        guard let cgImage = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else { return nil }
        return UIImage(cgImage: cgImage)
    }

    /// The largest JPEG at or under `edge` that fits in `limit` bytes.
    private static func jpeg(_ data: Data, edge: CGFloat, limit: Int) -> (data: Data, width: Int, height: Int)? {
        var edge = edge
        // The small copy is seen at a few hundred points wide, so it can take more compression.
        let qualities: [CGFloat] = edge > PhotoLimits.thumbnailEdge ? [0.78, 0.66, 0.55] : [0.7, 0.6, 0.5]
        for _ in 0..<4 {
            guard let image = image(from: data, edge: edge) else { return nil }
            for quality in qualities {
                if let jpeg = image.jpegData(compressionQuality: quality), jpeg.count <= limit {
                    return (jpeg, Int(image.size.width), Int(image.size.height))
                }
            }
            edge *= 0.8
        }
        return nil
    }
}

/// A goal's photos, kept live. `limit` loads only the first few (the Achieved tab's
/// cards need one).
@MainActor
@Observable
final class GoalPhotos {
    private(set) var photos: [GoalPhoto] = []
    private(set) var isLoading = true

    @ObservationIgnored let goalID: String
    @ObservationIgnored private let query: Query
    @ObservationIgnored private var listener: ListenerRegistration?
    /// Decoded pictures by id, so a snapshot doesn't decode them all again.
    @ObservationIgnored private var decoded: [String: GoalPhoto] = [:]

    init(store: GoalStore, goalID: String, limit: Int? = nil) {
        self.goalID = goalID
        var query: Query = store.photoMeta(of: goalID).order(by: "createdAt")
        if let limit { query = query.limit(to: limit) }
        self.query = query
    }

    var remaining: Int { max(0, PhotoLimits.perGoal - photos.count) }

    func start() {
        guard listener == nil else { return }
        listener = query.addSnapshotListener { [weak self] snapshot, error in
            MainActor.assumeIsolated {
                guard let self else { return }
                if let snapshot {
                    self.photos = snapshot.documents.compactMap(self.photo(from:))
                } else {
                    print("Photo listener error:", error?.localizedDescription ?? "unknown")
                }
                self.isLoading = false
            }
        }
    }

    func stop() {
        listener?.remove()
        listener = nil
    }

    private func photo(from document: QueryDocumentSnapshot) -> GoalPhoto? {
        if let known = decoded[document.documentID] { return known }
        let data = document.data()
        guard let bytes = data["thumb"] as? Data, let image = UIImage(data: bytes) else { return nil }
        let photo = GoalPhoto(id: document.documentID,
                              thumbnail: image,
                              width: data["width"] as? Int ?? Int(image.size.width),
                              height: data["height"] as? Int ?? Int(image.size.height))
        decoded[document.documentID] = photo
        return photo
    }
}

// MARK: - Saving and deleting

extension GoalStore {
    func photoMeta(of goalID: String) -> CollectionReference {
        collection.document(goalID).collection("photos")
    }

    private func photoFiles(of goalID: String) -> CollectionReference {
        collection.document(goalID).collection("photoFiles")
    }

    /// Shrinks each picked photo and saves its two copies in one batch. Returns once
    /// they are shrunk; the upload finishes in the background, and the photo shows at
    /// once because Firestore applies local writes straight away.
    func addPhotos(_ originals: [Data], to goalID: String) async {
        for original in originals {
            let encoded = await Task.detached(priority: .userInitiated) { PhotoEncoder.encode(original) }.value
            guard let encoded else {
                writeError = "One of the photos couldn't be read. Try a different one."
                continue
            }
            let meta = photoMeta(of: goalID).document()
            let batch = Firestore.firestore().batch()
            batch.setData([
                "thumb": encoded.thumbnail,
                "width": encoded.width,
                "height": encoded.height,
                "createdAt": FieldValue.serverTimestamp(),
            ], forDocument: meta)
            batch.setData(["data": encoded.full], forDocument: photoFiles(of: goalID).document(meta.documentID))
            commitInBackground(batch, failure: "A photo couldn't be saved. Please try again.")
        }
    }

    /// The large copy, for full screen. Nil if it can't be loaded.
    func fullPhoto(_ photoID: String, in goalID: String) async -> UIImage? {
        guard let snapshot = try? await photoFiles(of: goalID).document(photoID).getDocument(),
              let bytes = snapshot.data()?["data"] as? Data else { return nil }
        return await Task.detached(priority: .userInitiated) { UIImage(data: bytes)?.preparingForDisplay() }.value
    }

    func deletePhoto(_ photoID: String, in goalID: String) {
        let batch = Firestore.firestore().batch()
        batch.deleteDocument(photoMeta(of: goalID).document(photoID))
        batch.deleteDocument(photoFiles(of: goalID).document(photoID))
        commitInBackground(batch, failure: "The photo couldn't be deleted. Please try again.")
    }

    /// Firestore doesn't delete a document's sub-collections with it, so a deleted
    /// goal's photos are removed here.
    func deletePhotos(of goalID: String) async {
        guard let metas = try? await photoMeta(of: goalID).getDocuments(), !metas.isEmpty else { return }
        let batch = Firestore.firestore().batch()
        for document in metas.documents {
            batch.deleteDocument(document.reference)
            batch.deleteDocument(photoFiles(of: goalID).document(document.documentID))
        }
        commitInBackground(batch, failure: "Some photos of the deleted goal couldn't be removed.")
    }

    /// Sends a batch without waiting for the server; a failure shows the error alert.
    private func commitInBackground(_ batch: WriteBatch, failure: String) {
        batch.commit { [weak self] error in self?.report(error, failure) }
    }
}
