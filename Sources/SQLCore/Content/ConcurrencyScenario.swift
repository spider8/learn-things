import Foundation

/// As duas sessões do laboratório de concorrência.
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

/// A linha (ou linhas) que o painel "Versões da linha" acompanha, e que o roteiro devolve ao
/// valor original quando termina.
public struct ConcurrencyWatch: Equatable, Sendable, Decodable {
    public enum Kind: String, Sendable, Decodable { case integer, boolean }

    public let table: String
    public let ids: [Int]
    public let column: String
    public let kind: Kind
    /// O valor de cada linha quando o roteiro começa, na ordem de `ids`: o texto cita os números, e o
    /// aluno pode ter gravado outros. Sem ele, o roteiro parte do que estiver no banco.
    public let start: [String]?

    public init(table: String, ids: [Int], column: String, kind: Kind = .integer, start: [String]? = nil) {
        self.table = table
        self.ids = ids
        self.column = column
        self.kind = kind
        self.start = start
    }
}

/// Um roteiro do laboratório de concorrência (`concurrency.json`): passos em ordem, cada um
/// numa das sessões. O SQL é o mesmo nos dois idiomas, porque roda no banco store; só o texto muda.
public struct ConcurrencyScenario: Decodable, Sendable, Hashable, Identifiable {
    public struct Step: Decodable, Sendable, Hashable {
        public let side: ConcurrencySide
        /// `{iso}` vira o nível escolhido; `:read` vira o valor que a própria sessão leu por último.
        public let sql: String
        public let note: String?
    }

    public let id: String
    public let title: String
    public let summary: String
    public let watch: ConcurrencyWatch
    public let steps: [Step]
    /// HTML curto, no estilo do guia.
    public let explanation: String
    public let outcomes: [IsolationLevel: String]
    /// O capítulo do guia que explica o roteiro.
    public let chapter: String

    /// A identidade é o id: o mesmo roteiro no outro idioma é o mesmo roteiro.
    public static func == (l: Self, r: Self) -> Bool { l.id == r.id }
    public func hash(into h: inout Hasher) { h.combine(id) }
}

/// O modo livre, em que o aluno escreve nas duas sessões: o mesmo papel do título, do resumo,
/// dos desfechos e da explicação de um roteiro.
public struct ConcurrencyFreeMode: Decodable, Sendable, Equatable {
    public let title: String
    public let summary: String
    public let outcomes: [IsolationLevel: String]
    /// HTML curto, no estilo do guia: como usar as duas sessões.
    public let help: String
}

/// O texto do laboratório de concorrência num idioma (`concurrency.json`).
public struct ConcurrencyContent: Decodable, Sendable {
    /// Na ordem do arquivo; `load` nunca a devolve vazia.
    public let scenarios: [ConcurrencyScenario]
    public let free: ConcurrencyFreeMode

    struct Empty: Error, CustomStringConvertible {
        var description: String { "concurrency.json has no scenarios" }
    }

    /// Um arquivo sem roteiros é conteúdo danificado, como um que falta.
    public static func load(from directory: URL) throws -> ConcurrencyContent {
        let content = try JSONDecoder().decode(
            ConcurrencyContent.self,
            from: Data(contentsOf: directory.appendingPathComponent("concurrency.json"))
        )
        guard !content.scenarios.isEmpty else { throw Empty() }
        return content
    }
}
