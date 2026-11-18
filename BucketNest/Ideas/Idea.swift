import Foundation

/// A bucket list idea from the bundled `ideas.json`.
struct Idea: Codable, Identifiable, Hashable {
    let id: String
    let title: String
    let description: String
    let category: GoalCategory
}

/// The ideas that ship with the app.
///
/// This is the app's JSON parsing: `ideas.json` is read from the app bundle and decoded
/// with `JSONDecoder` into `[Idea]`, using `Codable` (`GoalCategory` decodes from its
/// raw value, so an unknown category fails loudly instead of being guessed).
enum IdeaLibrary {
    /// The file's shape: `{ "version": 1, "ideas": [ { id, title, description, category } ] }`.
    private struct File: Decodable {
        let version: Int
        let ideas: [Idea]
    }

    static let all: [Idea] = load()

    static func load(from bundle: Bundle = .main) -> [Idea] {
        guard let url = bundle.url(forResource: "ideas", withExtension: "json") else {
            assertionFailure("ideas.json is missing from the app bundle")
            return []
        }
        do {
            let data = try Data(contentsOf: url)
            return try JSONDecoder().decode(File.self, from: data).ideas
        } catch {
            assertionFailure("ideas.json couldn't be decoded: \(error)")
            return []
        }
    }
}
