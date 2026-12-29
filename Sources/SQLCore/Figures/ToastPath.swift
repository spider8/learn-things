/// O caminho de um valor de `docs.corpo` até o disco: fica como está, comprime e fica, ou vai para a tabela TOAST.
public struct ToastPath: Sendable, Equatable {
    public struct Document: Hashable, Sendable {
        public let id: Int
        /// Bytes do título e do corpo, sem os cabeçalhos.
        public let title: Int
        public let body: Int
        /// O corpo depois do `pglz`, com o cabeçalho; sem valor quando ele desiste por não ganhar 25%.
        public let compressed: Int?
    }

    public enum Strategy: String, CaseIterable, Sendable { case extended = "EXTENDED", external = "EXTERNAL", main = "MAIN" }
    public enum Ending: Sendable, Equatable { case untouched, compressed, outside, inline }

    public static let documents = [
        Document(id: 1, title: 5, body: 13, compressed: nil), Document(id: 2, title: 15, body: 3_000, compressed: 44),
        Document(id: 3, title: 16, body: 10_000, compressed: 135), Document(id: 4, title: 17, body: 1_920, compressed: nil),
        Document(id: 5, title: 15, body: 6_400, compressed: nil), Document(id: 6, title: 16, body: 64_000, compressed: nil),
    ]
    /// `TOAST_TUPLE_THRESHOLD`, e o alvo de `MAIN`, que é a página inteira.
    public static let threshold = 2_032
    public static let pageLimit = 8_160
    public static let chunk = 1_996
    public static let pointer = 18

    public let document: Document
    public let strategy: Strategy
    public let ending: Ending
    /// O tamanho da tupla antes e depois.
    public let raw: Int
    public let tuple: Int
    /// O que `pg_column_size` diz do corpo.
    public let stored: Int

    public init(_ document: Document, strategy: Strategy) {
        self.document = document
        self.strategy = strategy
        // Cabeçalho, `id` e o título com o cabeçalho curto de 1 byte.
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

    /// Um valor comprimido tem o cabeçalho de 4 bytes, por menor que seja.
    private static func tuple(_ front: Int, _ body: Int) -> Int { TupleLayout.aligned(front, to: 4) + body }

    public var chunks: Int { ending == .outside ? (document.body + Self.chunk - 1) / Self.chunk : 0 }

    public enum Query: CaseIterable, Sendable { case title, everything, start }

    /// Quantos pedaços a consulta lê. Um valor sem compressão pode ser lido só até onde interessa.
    public func chunksRead(by query: Query) -> Int {
        switch query {
        case .title: 0
        case .everything: chunks
        case .start: min(chunks, 1)
        }
    }
}
