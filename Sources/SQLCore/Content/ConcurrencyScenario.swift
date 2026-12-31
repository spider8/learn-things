import Foundation

/// The two sessions of the concurrency lab.
public enum ConcurrencySide: String, CaseIterable, Hashable, Sendable, Decodable {
    case a = "A", b = "B"

    public var other: ConcurrencySide { self == .a ? .b : .a }
}

public enum IsolationLevel: String, CaseIterable, Hashable, Sendable, Decodable, CodingKeyRepresentable {
    case readCommitted = "READ COMMITTED"
    case repeatableRead = "REPEATABLE READ"
    case serializable = "SERIALIZABLE"

    public static func parse(_ sql: String) -> IsolationLevel? {
        let s = sql.uppercased()
        if s.contains("SERIALIZABLE") { return .serializable }
        if s.contains("REPEATABLE READ") { return .repeatableRead }
        if s.contains("READ COMMITTED") || s.contains("READ UNCOMMITTED") { return .readCommitted }
        return nil
    }
}

/// The row (or rows) that the "Row versions" panel follows, and that the script restores to the
/// original value when it ends.
public struct ConcurrencyWatch: Equatable, Sendable, Decodable {
    public enum Kind: String, Sendable, Decodable { case integer, boolean }

    public let table: String
    public let ids: [Int]
    public let column: String
    public let kind: Kind
    /// The value of each row when the script starts, in the order of `ids`: the text quotes the
    /// numbers, and the learner may have written others. Without it, the script starts from
    /// whatever is in the database.
    public let start: [String]?

    public init(table: String, ids: [Int], column: String, kind: Kind = .integer, start: [String]? = nil) {
        self.table = table
        self.ids = ids
        self.column = column
        self.kind = kind
        self.start = start
    }
}

/// A script of the concurrency lab (`concurrency.json`): steps in order, each in one of the
/// sessions. The SQL is the same in both languages, because it runs against the store database;
/// only the text changes.
public struct ConcurrencyScenario: Decodable, Sendable, Hashable, Identifiable {
    public struct Step: Decodable, Sendable, Hashable {
        public let side: ConcurrencySide
        /// `{iso}` becomes the chosen level; `:read` becomes the value the session itself read last.
        public let sql: String
        public let note: String?
    }

    public let id: String
    public let title: String
    public let summary: String
    public let watch: ConcurrencyWatch
    public let steps: [Step]
    /// Short HTML, in the style of the guide.
    public let explanation: String
    public let outcomes: [IsolationLevel: String]
    /// The guide chapter that explains the script.
    public let chapter: String

    /// The identity is the id: the same script in the other language is the same script.
    public static func == (l: Self, r: Self) -> Bool { l.id == r.id }
    public func hash(into h: inout Hasher) { h.combine(id) }
}

/// The free mode, in which the learner writes in both sessions: the same role as the title,
/// summary, outcomes, and explanation of a script.
public struct ConcurrencyFreeMode: Decodable, Sendable, Equatable {
    public let title: String
    public let summary: String
    public let outcomes: [IsolationLevel: String]
    /// Short HTML, in the style of the guide: how to use the two sessions.
    public let help: String
}

/// The text of the concurrency lab in one language (`concurrency.json`).
public struct ConcurrencyContent: Decodable, Sendable {
    /// In file order; `load` never returns it empty.
    public let scenarios: [ConcurrencyScenario]
    public let free: ConcurrencyFreeMode

    struct Empty: Error, CustomStringConvertible {
        var description: String { "concurrency.json has no scenarios" }
    }

    /// A file with no scripts is damaged content, like a missing one.
    public static func load(from directory: URL) throws -> ConcurrencyContent {
        let content = try JSONDecoder().decode(
            ConcurrencyContent.self,
            from: Data(contentsOf: directory.appendingPathComponent("concurrency.json"))
        )
        guard !content.scenarios.isEmpty else { throw Empty() }
        return content
    }
}
