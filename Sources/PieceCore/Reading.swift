import Foundation
import LearnCore

/// A reading chapter: running text, no code to write.
public struct Reading: Hashable, Sendable, Identifiable {
    public let id: String
    public let title: String
    public let summary: String
    /// Markdown with `##`, lists with `- ` and code blocks.
    public let text: String

    /// The reading screen's route, the same one used by search, bookmarks and `-route`.
    public static func route(_ id: String) -> String { "reading:" + id }

    /// Reads `index.json` in `folder` and one `<id>.md` per entry, in index order.
    public static func load(folder: URL) throws -> [Reading] {
        let index = try JSONDecoder().decode([Entry].self, from: Data(contentsOf: folder.appendingPathComponent("index.json")))
        return try index.map { entry in
            let text = try String(contentsOf: folder.appendingPathComponent(entry.id + ".md"), encoding: .utf8)
            return Reading(id: entry.id, title: entry.title, summary: entry.summary, text: text)
        }
    }

    /// What global search looks through in the readings: one `##` section per document. A section's
    /// anchor is the heading text, which is what the reading screen looks for to scroll.
    public static func searchDocuments(_ readings: [Reading]) -> [SearchDocument] {
        readings.flatMap { reading in
            let route = route(reading.id)
            return SearchText.sections(reading.text).map { heading, text in
                heading.map {
                    SearchDocument(kind: .reading, title: SearchText.plain($0), place: reading.title, text: text,
                                   target: SearchTarget(route: route, anchor: $0))
                } ?? SearchDocument(kind: .reading, title: reading.title, text: [reading.summary, text].filter { !$0.isEmpty }.joined(separator: "\n\n"),
                                    target: SearchTarget(route: route))
            }
        }
    }

    private struct Entry: Decodable {
        let id: String
        let title: String
        let summary: String
    }
}
