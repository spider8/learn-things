import Foundation
import LearnCore

/// A checkpoint: a piece for the learner to write, with a statement, starter code and tests. Each
/// one lives in its own folder inside the `checkpoints` folder of a course part.
public struct Checkpoint: Identifiable, Hashable, Sendable {
    /// The folder name, which also names the learner's file: `reassembler` → `reassembler.ts`.
    /// Unique among the course parts.
    public let id: String
    /// The course part the checkpoint belongs to, as the course calls it ("tcp", "http").
    public let part: String
    /// The checkpoint's order in the part, which is also the number of the marker in the reference file.
    public let number: Int
    /// "Checkpoint 3", "HTTP 3": the number with the name the part gives its pieces.
    public let badge: String
    public let title: String
    public let concept: String
    /// The piece's role in a few words, on the Overview map.
    public let role: String?
    /// The reading that explains the piece.
    public let chapter: String?
    /// The names that the learner's file defines and that replace the reference.
    public let pieces: [String]
    /// The statement in Markdown: paragraphs separated by a blank line, only code and bold.
    public let summary: String
    public let hints: [String]
    /// The panel's reading: why the piece exists, before the contract.
    public let reading: Reading?
    /// The course's own drawing above a test's steps (the Reassembler's tape is `"tape"`); without
    /// it, only the steps.
    public let view: String?
    public let starter: String
    /// The tests in TypeScript, in the harness format.
    public let tests: String
    /// The reference piece: the checkpoint's section in the part's reference file.
    public let solution: String

    public struct Reading: Hashable, Sendable, Decodable {
        public let title: String
        /// Markdown, like the statement.
        public let text: String
        /// The piece's golden rules, one sentence each.
        public let rules: [String]
    }

    public var fileName: String { id + ".ts" }

    /// The checkpoint screen's route, the same one used by search, bookmarks and `-route`.
    public static func route(_ id: String) -> String { "checkpoint:" + id }
}

/// A part's checkpoints, in order.
public struct CheckpointBook: Sendable {
    public let checkpoints: [Checkpoint]

    public init(checkpoints: [Checkpoint]) {
        self.checkpoints = checkpoints
    }

    public func checkpoint(id: String) -> Checkpoint? { checkpoints.first { $0.id == id } }

    public func next(after id: String) -> Checkpoint? {
        guard let i = checkpoints.firstIndex(where: { $0.id == id }), i + 1 < checkpoints.count else { return nil }
        return checkpoints[i + 1]
    }

    public func previous(before id: String) -> Checkpoint? {
        guard let i = checkpoints.firstIndex(where: { $0.id == id }), i > 0 else { return nil }
        return checkpoints[i - 1]
    }

    /// Reads the checkpoints in `folder`, one folder per checkpoint with `checkpoint.json`,
    /// `starter.ts` and `tests.ts`. Each one's solution is its section in `reference`, cut by the
    /// `Checkpoint N` markers; `badge` is the name the part gives its pieces ("Checkpoint",
    /// "HTTP").
    public static func load(folder: URL, part: String, badge: String, reference: String, language: AppLanguage) throws -> CheckpointBook {
        let checkpoints = try ids(in: folder).map { id in
            let dir = folder.appendingPathComponent(id)
            let meta = try JSONDecoder().decode(Meta.self, from: Data(contentsOf: dir.appendingPathComponent("checkpoint.json")))
            return Checkpoint(
                id: id,
                part: part,
                number: meta.number,
                badge: badge + " " + String(meta.number),
                title: meta.title,
                concept: meta.concept,
                role: meta.role,
                chapter: meta.chapter,
                pieces: meta.pieces,
                summary: meta.summary,
                hints: meta.hints,
                reading: meta.reading,
                view: meta.view,
                starter: try String(contentsOf: dir.appendingPathComponent("starter.ts"), encoding: .utf8),
                tests: try String(contentsOf: dir.appendingPathComponent("tests.ts"), encoding: .utf8),
                solution: try section(of: reference, checkpoint: meta.number, language: language)
            )
        }
        return CheckpointBook(checkpoints: checkpoints.sorted { $0.number < $1.number })
    }

    /// A folder's checkpoints in order, with only the id and title: reads each one's
    /// `checkpoint.json` and nothing else, without the reference file or sucrase.
    public static func items(in folder: URL) throws -> [CourseItem] {
        let headings = try ids(in: folder).map { id in
            let heading = try JSONDecoder().decode(Heading.self, from: Data(contentsOf: folder.appendingPathComponent(id).appendingPathComponent("checkpoint.json")))
            return (number: heading.number, item: CourseItem(id: id, title: heading.title))
        }
        return headings.sorted { $0.number < $1.number }.map(\.item)
    }

    /// What global search looks through in a checkpoint: the title, the concept, the statement and
    /// the panel reading. Hints, tests and the reference piece are left out.
    public static func searchDocuments(in folder: URL) throws -> [SearchDocument] {
        let briefs = try ids(in: folder).map { id in
            (id, try JSONDecoder().decode(Brief.self, from: Data(contentsOf: folder.appendingPathComponent(id).appendingPathComponent("checkpoint.json"))))
        }
        return briefs.sorted { $0.1.number < $1.1.number }.map { id, brief in
            let text = [brief.concept, brief.summary, brief.reading?.title, brief.reading?.text].compactMap { $0 }.joined(separator: "\n\n")
            return SearchDocument(kind: .checkpoint, title: brief.title, place: nil, text: SearchText.plain(text),
                                  target: SearchTarget(route: Checkpoint.route(id)))
        }
    }

    private struct Brief: Decodable {
        struct Reading: Decodable {
            let title: String
            let text: String
        }

        let number: Int
        let title: String
        let concept: String
        let summary: String
        let reading: Reading?
    }

    /// The folders with a `checkpoint.json`; the folder name is the id.
    private static func ids(in folder: URL) throws -> [String] {
        try FileManager.default.contentsOfDirectory(atPath: folder.path)
            .filter { FileManager.default.fileExists(atPath: folder.appendingPathComponent($0).appendingPathComponent("checkpoint.json").path) }
    }

    /// The section between `/* ---------- Checkpoint N ---------- */` and the next marker, with the
    /// comments in the requested language: the `// en:` or `// pt:` line stays, without the tag.
    static func section(of reference: String, checkpoint number: Int, language: AppLanguage) throws -> String {
        let marker = /\/\* -+ Checkpoint (\d+) -+ \*\/\n/
        let marks = reference.matches(of: marker)
        guard let i = marks.firstIndex(where: { Int($0.output.1) == number }) else {
            throw LoadError.missingSection(number)
        }
        let end = i + 1 < marks.count ? marks[i + 1].range.lowerBound : reference.endIndex
        let tagged = /^(\s*)\/\/ (en|pt): (.*)$/
        let lines = reference[marks[i].range.upperBound..<end].split(separator: "\n", omittingEmptySubsequences: false).compactMap { line -> String? in
            guard let match = line.wholeMatch(of: tagged) else { return String(line) }
            return match.output.2 == language.rawValue ? "\(match.output.1)// \(match.output.3)" : nil
        }
        return lines.joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines) + "\n"
    }

    public enum LoadError: Error {
        case missingSection(Int)
    }

    private struct Heading: Decodable {
        let number: Int
        let title: String
    }

    private struct Meta: Decodable {
        let number: Int
        let title: String
        let concept: String
        let role: String?
        let chapter: String?
        let pieces: [String]
        let summary: String
        let hints: [String]
        let reading: Checkpoint.Reading?
        let view: String?
    }
}
