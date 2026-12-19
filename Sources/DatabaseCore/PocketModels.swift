import Foundation
import LearnCore

/// O que um comando do laboratório devolveu, com o rastro do que ele fez nas páginas.
public struct CommandResult: Decodable, Sendable, Hashable {
    public let ok: Bool
    public let columns: [String]?
    /// No máximo as 200 primeiras linhas; `total` conta todas.
    public let rows: [[JSONValue]]?
    public let total: Int?
    public let message: String?
    /// Como a consulta foi feita, no formato do EXPLAIN QUERY PLAN.
    public let plan: String?
    public let error: String?
    /// Um erro do SQL (tabela que não existe, tipo errado), e não uma exceção de uma peça.
    public let sqlError: Bool?
    public let events: [TraceEvent]
    public let eventsDropped: Int
    /// Páginas lidas do disco e gravadas nele durante o comando.
    public let reads: Int
    public let writes: Int
}

/// Um passo do rastro: o pager achou a página no cache ou leu do disco, gravou, alocou, liberou,
/// dividiu uma página em duas.
public struct TraceEvent: Decodable, Sendable, Hashable {
    public let kind: String
    public let page: Int?
    /// Num split, as duas páginas que saíram dele.
    public let into: [Int]?
    /// O split foi na raiz, que guarda o número e manda as duas metades para páginas novas.
    public let root: Bool?
}

/// O arquivo inteiro numa olhada: o cabeçalho, o esquema e cada página.
public struct FileOverview: Decodable, Sendable, Hashable {
    public let pageCount: Int
    public let changeCounter: Int
    public let schemaCookie: Int
    public let freeCount: Int
    public let schema: [SchemaEntry]
    public let pages: [PageInfo]

    public static let empty = FileOverview(pageCount: 0, changeCounter: 0, schemaCookie: 0, freeCount: 0, schema: [], pages: [])
}

public struct SchemaEntry: Decodable, Sendable, Hashable, Identifiable {
    public let type: String
    public let name: String
    public let table: String
    public let root: Int
    public let sql: String

    public var id: String { name }
    public var isIndex: Bool { type == "index" }
}

/// O tipo de uma página, pelo primeiro byte do cabeçalho; 0 é uma página da lista de livres.
public enum PageKind: Int, Sendable, Hashable, CaseIterable {
    case free = 0
    case indexInterior = 2
    case tableInterior = 5
    case indexLeaf = 10
    case tableLeaf = 13
    /// Um byte que não é de página de árvore: o arquivo está estragado.
    case unknown = -1

    public var isLeaf: Bool { self == .tableLeaf || self == .indexLeaf }
    public var isIndex: Bool { self == .indexLeaf || self == .indexInterior }
}

public struct PageInfo: Decodable, Sendable, Hashable, Identifiable {
    public let n: Int
    let kind: Int
    /// A tabela ou o índice a que a página pertence; nil numa página livre.
    public let owner: String?
    public let cells: Int
    public let used: Int
    public let free: Int

    public var id: Int { n }
    public var pageKind: PageKind { PageKind(rawValue: kind) ?? .unknown }
}

/// Uma página por dentro.
public struct PageDetail: Decodable, Sendable, Hashable {
    public let n: Int
    let kind: Int
    /// Uma página livre que é tronco da lista, e não folha dela.
    public let trunk: Bool?
    /// Os 4.096 bytes, dois dígitos hexadecimais cada.
    public let hex: String
    /// 100 na página 1, onde o cabeçalho do arquivo vem antes; 0 nas outras.
    public let start: Int
    public let headerSize: Int
    public let cellCount: Int
    public let contentStart: Int
    public let free: Int
    public let rightChild: Int?
    public let cells: [CellInfo]

    public var pageKind: PageKind { PageKind(rawValue: kind) ?? .unknown }

    /// Onde terminam os ponteiros das células: o começo do espaço livre.
    public var pointersEnd: Int { start + headerSize + 2 * cellCount }

    public var bytes: [UInt8] {
        var out: [UInt8] = []
        out.reserveCapacity(hex.utf8.count / 2)
        var high: UInt8?
        for c in hex.utf8 {
            let v: UInt8 = c <= 57 ? c - 48 : c - 87
            if let h = high { out.append(h << 4 | v); high = nil } else { high = v }
        }
        return out
    }
}

public struct CellInfo: Decodable, Sendable, Hashable, Identifiable {
    public let i: Int
    public let offset: Int
    public let size: Int
    /// O filho à esquerda, numa célula de página interna.
    public let child: Int?
    /// A célula decodificada: "7: 'ana', 12.5" numa folha de tabela, "≤ 40" numa interna.
    public let text: String

    public var id: Int { i }
}

/// Uma árvore a partir da raiz, para desenhar.
public struct TreeNode: Decodable, Sendable, Hashable, Identifiable {
    public let page: Int
    let kind: Int
    public let cells: Int
    public let used: Int
    /// As chaves que cabem num rótulo: todas até 6, senão as três primeiras e as três últimas.
    public let keys: [String]
    public let elided: Bool
    public let children: [TreeNode]

    public var id: Int { page }
    public var pageKind: PageKind { PageKind(rawValue: kind) ?? .unknown }

    /// Os nós por profundidade, da raiz às folhas.
    public var levels: [[TreeNode]] {
        var out: [[TreeNode]] = []
        var level = [self]
        while !level.isEmpty {
            out.append(level)
            level = level.flatMap(\.children)
        }
        return out
    }
}
