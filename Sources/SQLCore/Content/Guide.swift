import Foundation
import LearnCore

/// The course guide, already split into blocks by tools/sql/extract.mjs.
public struct Guide: Decodable, Sendable {
    public struct Part: Decodable, Sendable, Hashable {
        public let roman: String
        public let title: String
        public let chapters: [String]
    }

    public let parts: [Part]
    public let chapters: [Chapter]

    public static func load(from directory: URL) throws -> Guide {
        try JSONDecoder().decode(Guide.self, from: Data(contentsOf: directory.appendingPathComponent("guide.json")))
    }

    /// The ids of the chapter exercises, in the order of `chapters`, without decoding the guide
    /// text: the Welcome screen counts the guide progress without opening the course.
    public static func exerciseIDs(from directory: URL) throws -> [String] {
        try JSONDecoder().decode(Outline.self, from: Data(contentsOf: directory.appendingPathComponent("guide.json")))
            .chapters.flatMap { $0.sections.flatMap { $0.blocks.flatMap(\.exerciseIDs) } }
    }

    private struct Outline: Decodable {
        struct Chapter: Decodable { let sections: [Section] }
        struct Section: Decodable { let blocks: [Block] }
        /// Only what leads to an exercise: the type, the id, and the blocks inside a callout.
        struct Block: Decodable {
            let type: String
            let id: String?
            let blocks: [Block]?

            var exerciseIDs: [String] {
                switch type {
                case "exercise": id.map { [$0] } ?? []
                case "callout": blocks?.flatMap(\.exerciseIDs) ?? []
                default: []
                }
            }
        }

        let chapters: [Chapter]
    }

    public func chapter(id: String) -> Chapter? { chapters.first { $0.id == id } }

    public func chapters(inPart index: Int) -> [Chapter] {
        parts[index].chapters.compactMap(chapter(id:))
    }

    /// Reading order (that of the parts).
    public var ordered: [Chapter] { parts.indices.flatMap(chapters(inPart:)) }

    public func section(id: String) -> (chapter: Chapter, section: Section)? {
        let chapterID = String(id.prefix { $0 != "-" })
        guard let ch = chapter(id: chapterID), let s = ch.sections.first(where: { $0.id == id }) else { return nil }
        return (ch, s)
    }
}

public struct Chapter: Decodable, Sendable, Identifiable, Hashable {
    public let id: String
    public let num: Int
    public let title: String
    public let lede: String
    public let part: Int
    public let sections: [Section]

    public var exercises: [GuideExercise] { sections.flatMap { $0.blocks.allExercises } }
    public var quizzes: [GuideQuiz] { sections.flatMap { $0.blocks.allQuizzes } }
    public var exampleCount: Int { sections.reduce(0) { $0 + $1.blocks.filter { if case .example = $0 { true } else { false } }.count } }
}

public struct Section: Decodable, Sendable, Identifiable, Hashable {
    public let id: String
    public let title: String
    public let blocks: [GuideBlock]
}

public struct GuideExample: Decodable, Sendable, Hashable, Identifiable {
    public let id: String
    public let title: String
    public let sql: String
    public let mode: RunMode
    public let autorun: Bool
    public let expectError: String?
    public let continueOnError: Bool

    /// An example that started out undone at the end stays that way after being edited: a COMMIT
    /// typed into it doesn't persist. One that already comes with BEGIN and COMMIT controls its own
    /// transaction.
    public var alwaysUndo: Bool { mode == .rollback && !SQLText.runsAsWritten(SQLText.split(sql)) }
}

/// A guide exercise. `forbid` lists the nodes the plan can't have or, in result, what the SQL of
/// the answer can't use. `check` says how to grade: result (compares with the solution), script
/// (state after `verify`), plan (EXPLAIN nodes of `target`), error (expected SQLSTATE) or none
/// (open, not graded). `expectOn` is a regular expression that the message or detail of the
/// expected error must contain: the SQLSTATE alone doesn't say which table or constraint
/// complained. `expectIn` are expressions that the failed command must contain, in any case: an
/// INSERT and an UPDATE give the same message.
public struct GuideExercise: Decodable, Sendable, Hashable, Identifiable {
    public enum Check: String, Decodable, Sendable { case result, script, plan, error, none }

    /// Another scenario in which the answer also has to match the solution: the store data doesn't
    /// exercise every rule of the statement. `verify` replaces the exercise's one (the `target`, in
    /// plan).
    public struct Case: Decodable, Sendable, Hashable {
        public let title: String
        public let setup: String
        public let verify: String?
        public let says: [Refusal]

        /// Many cases only drop indexes, reset parameters, or count commands with a trigger, and
        /// then the rows are the store's. The body of a function the case creates doesn't count: it
        /// doesn't run during setup.
        var changesRows: Bool {
            SQLText.split(setup).contains { statement in
                let first = SQLText.leadingWords(statement.text, count: 1)
                return ["INSERT", "UPDATE", "DELETE", "TRUNCATE", "MERGE", "COPY"].contains(first) || ["DO", "WITH"].contains(first)
                    && statement.text.range(of: #"\b(INSERT INTO|UPDATE \w|DELETE FROM|TRUNCATE|MERGE INTO)"#, options: [.regularExpression, .caseInsensitive]) != nil
            }
        }
    }

    /// What to say when the case rejects the answer, instead of the row comparison: the table of a
    /// case that measures the answer has columns the learner has never seen. `column` is the column
    /// of `verify` that differed (nil applies to any difference), and `{column_name}` in the text
    /// becomes its value.
    public struct Refusal: Decodable, Sendable, Hashable {
        public let column: String?
        public let text: String
    }

    public let id: String
    public let num: String
    public let title: String
    public let level: Int
    public let check: Check
    public let ordered: Bool
    public let names: Bool
    public let expect: [String]
    public let forbid: [String]
    public let expectError: String?
    public let expectOn: String?
    public let expectIn: [String]
    public let alsoResult: Bool
    public let cases: [Case]
    public let task: String
    public let starter: String
    public let hints: [String]
    public let solution: String
    public let verify: String
    public let target: String
    public let explain: [GuideBlock]

    /// The experiment depends on the COMMIT happening (measuring the WAL, for example): the script
    /// runs as is.
    public var controlsTransaction: Bool {
        check == .none && SQLText.split(solution).contains { SQLText.isTxControl($0.text) }
    }
}

public struct GuideQuiz: Decodable, Sendable, Hashable, Identifiable {
    public struct Option: Decodable, Sendable, Hashable {
        /// The letter of the choice in the source guide, which is what the progress stores. The
        /// extractor changes the order of the choices, so the letter shown comes from the position
        /// (`letter(at:)`).
        public let key: String
        public let html: String
        public let correct: Bool
    }

    public let id: String
    public let label: String
    public let question: String
    public let options: [Option]
    public let why: String

    /// Whether the choice with key `key` is the right one.
    public func isRight(_ key: String) -> Bool {
        options.contains { $0.key == key && $0.correct }
    }

    public static func letter(at index: Int) -> String {
        String(UnicodeScalar(UInt8(ascii: "A") + UInt8(index)))
    }
}

public struct GuideTable: Decodable, Sendable, Hashable {
    public let head: [String]
    public let rows: [[String]]
}

public struct GuideDefinition: Decodable, Sendable, Hashable {
    public let term: String
    public let html: String
}

public indirect enum GuideBlock: Decodable, Sendable, Hashable {
    case prose(String)
    case heading(level: Int, text: String, anchor: String)
    case quote(String)
    case definitions([GuideDefinition])
    case code(lang: String, caption: String?, text: String)
    case table(GuideTable)
    case figure(svg: String, label: String?, caption: String?)
    /// A figure the app draws; the `id` is that of a case of `SQLFigures`, in SQLUI.
    case drawing(id: String, title: String, caption: String)
    case callout(kind: String, label: String, title: String, blocks: [GuideBlock])
    case example(GuideExample)
    case exercise(GuideExercise)
    case quiz(GuideQuiz)
    case lab(id: String, title: String)

    private enum Key: String, CodingKey {
        case type, html, level, text, anchor, items, lang, caption, svg, label, kind, title, blocks, id
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: Key.self)
        let single = try decoder.singleValueContainer()
        switch try c.decode(String.self, forKey: .type) {
        case "prose": self = .prose(try c.decode(String.self, forKey: .html))
        case "heading":
            self = .heading(level: try c.decode(Int.self, forKey: .level), text: try c.decode(String.self, forKey: .text),
                            anchor: try c.decode(String.self, forKey: .anchor))
        case "quote": self = .quote(try c.decode(String.self, forKey: .html))
        case "definitions": self = .definitions(try c.decode([GuideDefinition].self, forKey: .items))
        case "code":
            self = .code(lang: try c.decode(String.self, forKey: .lang), caption: try c.decodeIfPresent(String.self, forKey: .caption),
                         text: try c.decode(String.self, forKey: .text))
        case "table": self = .table(try single.decode(GuideTable.self))
        case "figure":
            self = .figure(svg: try c.decode(String.self, forKey: .svg), label: try c.decodeIfPresent(String.self, forKey: .label),
                           caption: try c.decodeIfPresent(String.self, forKey: .caption))
        case "drawing":
            self = .drawing(id: try c.decode(String.self, forKey: .id), title: try c.decode(String.self, forKey: .title),
                            caption: try c.decode(String.self, forKey: .caption))
        case "callout":
            self = .callout(kind: try c.decode(String.self, forKey: .kind), label: try c.decode(String.self, forKey: .label),
                            title: try c.decode(String.self, forKey: .title), blocks: try c.decode([GuideBlock].self, forKey: .blocks))
        case "example": self = .example(try single.decode(GuideExample.self))
        case "exercise": self = .exercise(try single.decode(GuideExercise.self))
        case "quiz": self = .quiz(try single.decode(GuideQuiz.self))
        case "lab": self = .lab(id: try c.decode(String.self, forKey: .id), title: try c.decode(String.self, forKey: .title))
        case let other:
            throw DecodingError.dataCorruptedError(forKey: .type, in: c, debugDescription: "unknown block: \(other)")
        }
    }
}

extension [GuideBlock] {
    var allExercises: [GuideExercise] {
        flatMap { b -> [GuideExercise] in
            switch b {
            case .exercise(let e): [e]
            case .callout(_, _, _, let inner): inner.allExercises
            default: []
            }
        }
    }

    var allQuizzes: [GuideQuiz] {
        flatMap { b -> [GuideQuiz] in
            switch b {
            case .quiz(let q): [q]
            case .callout(_, _, _, let inner): inner.allQuizzes
            default: []
            }
        }
    }
}
