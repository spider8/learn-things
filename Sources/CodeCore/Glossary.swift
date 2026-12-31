import Foundation
import LearnCore
import os

/// A short explanation of a known error or panic, in the app's language. The text is in
/// `Resources/<curso>/<idioma>/glossary.json`; the course chooses the explanation for each message
/// (Rust by the error code, Go and Shell by the text, with `MessageGlossary`).
public struct GlossaryEntry: Sendable, Hashable, Identifiable, Decodable {
    /// The error code (`E0382`) or a name that identifies the message.
    public let id: String
    public let title: String
    /// Short Markdown: what happened and the most common fix.
    public let text: String

    public init(id: String, title: String, text: String) {
        self.id = id
        self.title = title
        self.text = text
    }

    public static func file(_ course: CourseID, _ language: AppLanguage) -> URL {
        LearnResources.content(course, language).appendingPathComponent("glossary.json")
    }

    /// The file's explanations, in its order. Without the file, the course opens just the same: the
    /// errors only get no explanation.
    public static func load(from url: URL) -> [GlossaryEntry] {
        do {
            return try JSONDecoder().decode([GlossaryEntry].self, from: Data(contentsOf: url))
        } catch {
            glossaryLog.error("glossário ilegível em \(url.path, privacy: .public): \(error, privacy: .public)")
            return []
        }
    }
}

/// A glossary in which the explanation is chosen by the message text, because Go and bash don't
/// number errors the way rustc does. The snippets are the same in both languages (the message
/// always comes out in English) and live in the course's Swift, in order: the more specific before
/// the more general, because the first explanation that matches wins.
public struct MessageGlossary: Sendable {
    private let entries: [(entry: GlossaryEntry, patterns: [String])]

    /// An explanation with no snippets, or a snippet with no explanation in the file, is left out.
    public init(_ course: CourseID, _ language: AppLanguage, patterns: KeyValuePairs<String, [String]>) {
        self.init(file: GlossaryEntry.file(course, language), patterns: patterns)
    }

    public init(file: URL, patterns: KeyValuePairs<String, [String]>) {
        let texts = Dictionary(GlossaryEntry.load(from: file).map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        entries = patterns.compactMap { id, patterns in texts[id].map { ($0, patterns) } }
    }

    public var all: [GlossaryEntry] { entries.map(\.entry) }

    public func entry(id: String) -> GlossaryEntry? {
        entries.first { $0.entry.id == id }?.entry
    }

    /// The first explanation whose snippet shows up in the message.
    public func match(_ message: String) -> GlossaryEntry? {
        entries.first { $0.patterns.contains { message.contains($0) } }?.entry
    }

    /// The explanations for the lines of a standard error output, without repeats.
    public func matches(inOutput output: String) -> [GlossaryEntry] {
        var seen: Set<String> = []
        return output.components(separatedBy: "\n").compactMap(match).filter { seen.insert($0.id).inserted }
    }
}

private let glossaryLog = Logger(subsystem: "local.learn.learn-things", category: "glossary")
