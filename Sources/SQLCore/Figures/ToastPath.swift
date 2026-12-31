/// The path of a `docs.body` value to disk: it stays as is, is compressed and stays, or goes to the
/// TOAST table.
public struct ToastPath: Sendable, Equatable {
    public struct Document: Hashable, Sendable {
        public let id: Int
        /// Bytes of the title and body, without the headers.
        public let title: Int
        public let body: Int
        /// The body after `pglz`, with the header; no value when it gives up for not gaining 25%.
        public let compressed: Int?
    }

    public enum Strategy: String, CaseIterable, Sendable { case extended = "EXTENDED", external = "EXTERNAL", main = "MAIN" }
    public enum Ending: Sendable, Equatable { case untouched, compressed, outside, inline }

    public static let documents = [
        Document(id: 1, title: 5, body: 13, compressed: nil), Document(id: 2, title: 15, body: 3_000, compressed: 44),
        Document(id: 3, title: 16, body: 10_000, compressed: 135), Document(id: 4, title: 17, body: 1_920, compressed: nil),
        Document(id: 5, title: 15, body: 6_400, compressed: nil), Document(id: 6, title: 16, body: 64_000, compressed: nil),
    ]
    /// `TOAST_TUPLE_THRESHOLD`, and the `MAIN` target, which is the whole page.
    public static let threshold = 2_032
    public static let pageLimit = 8_160
    public static let chunk = 1_996
    public static let pointer = 18

    public let document: Document
    public let strategy: Strategy
    public let ending: Ending
    /// The size of the tuple before and after.
    public let raw: Int
    public let tuple: Int
    /// What `pg_column_size` says about the body.
    public let stored: Int

    public init(_ document: Document, strategy: Strategy) {
        self.document = document
        self.strategy = strategy
        // Header, `id`, and the title with the short 1-byte header.
        let front = 24 + 4 + 1 + document.title
        let whole = document.body <= 126 ? document.body + 1 : document.body + 4
        raw = document.body <= 126 ? front + whole : Self.tuple(front, whole)
        guard raw > Self.threshold else {
            (ending, stored) = (.untouched, whole)
            self.tuple = raw
            return
        }
        if strategy != .external, let small = document.compressed, Self.tuple(front, small) <= Self.threshold {
            (ending, stored) = (.compressed, small)
            self.tuple = Self.tuple(front, small)
        } else if strategy == .main, raw <= Self.pageLimit {
            (ending, stored) = (.inline, whole)
            self.tuple = raw
        } else {
            (ending, stored) = (.outside, document.body)
            self.tuple = front + Self.pointer
        }
    }

    /// A compressed value has the 4-byte header, however small it is.
    private static func tuple(_ front: Int, _ body: Int) -> Int { TupleLayout.aligned(front, to: 4) + body }

    public var chunks: Int { ending == .outside ? (document.body + Self.chunk - 1) / Self.chunk : 0 }

    public enum Query: CaseIterable, Sendable { case title, everything, start }

    /// How many chunks the query reads. An uncompressed value can be read only as far as needed.
    public func chunksRead(by query: Query) -> Int {
        switch query {
        case .title: 0
        case .everything: chunks
        case .start: min(chunks, 1)
        }
    }
}
