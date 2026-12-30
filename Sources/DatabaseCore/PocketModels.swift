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
    /// Como a consulta foi feita, uma linha por tabela, no formato do EXPLAIN QUERY PLAN.
    public let plan: [String]?
    /// As colunas que o SQLite mostra como real: 3 numa coluna REAL sai 3.0.
    public let reals: [Bool]?
    public let error: String?
    /// O `message` ou o `error` no outro idioma: o histórico fica na tela quando ele muda.
    public let translated: String?
    /// Um erro do SQL (tabela que não existe, tipo errado), e não uma exceção de uma peça.
    public let sqlError: Bool?
    /// Os primeiros passos do rastro; `eventsDropped` diz quantos ficaram de fora. As contas do
    /// comando inteiro são `splits` e `touched`.
    public let events: [TraceEvent]
    public let eventsDropped: Int
    public let splits: Int
    public let touched: [Int]
    /// Páginas lidas do disco e gravadas nele durante o comando, no banco e no WAL.
    public let reads: Int
    public let writes: Int
    /// A conexão que rodou o comando, e o estado do banco depois dele.
    public let connection: String?
    public let mode: JournalMode?
    public let openA: Bool?
    public let openB: Bool?
    public let frames: Int?

    /// Alguma conexão ficou no meio de um BEGIN … COMMIT.
    public var transactionOpen: Bool { openA == true || openB == true }
}

/// Sem log, como as partes 1 e 2 gravam, ou com o WAL ligado por `PRAGMA journal_mode = WAL`.
public enum JournalMode: String, Decodable, Sendable, Hashable {
    case off, wal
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
    /// Num sync, qual arquivo: "db" ou "wal".
    public let file: String?
    /// Numa leitura do WAL, o quadro.
    public let frame: Int?
    /// Numa gravação do WAL, onde ela começa no arquivo e quantos bytes tem.
    public let offset: Int?
    public let size: Int?

    /// O quadro que uma gravação do WAL escreveu; nil no cabeçalho.
    public var writtenFrame: Int? {
        guard kind == "wal-write", let offset, offset >= 32 else { return nil }
        return (offset - 32) / 4120 + 1
    }
}

/// O arquivo inteiro numa olhada: o cabeçalho, o esquema e cada página.
public struct FileOverview: Decodable, Sendable, Hashable {
    public let pageCount: Int
    public let changeCounter: Int
    public let schemaCookie: Int
    public let freeCount: Int
    public let schema: [SchemaEntry]
    public let pages: [PageInfo]
    public let mode: JournalMode?
    public let frames: Int?
    public let openA: Bool?
    public let openB: Bool?

    public var isWAL: Bool { mode == .wal }
    /// Alguma conexão está no meio de um BEGIN … COMMIT.
    public var transactionOpen: Bool { openA == true || openB == true }

    public static let empty = FileOverview(pageCount: 0, changeCounter: 0, schemaCookie: 0, freeCount: 0, schema: [], pages: [],
                                           mode: .off, frames: 0, openA: false, openB: false)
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
    /// A versão mais nova da página está num quadro do WAL, e não no arquivo do banco.
    public let inWal: Bool?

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
    /// O quadro do WAL de onde a página veio; 0 quando veio do arquivo do banco.
    public let frame: Int?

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

/// O arquivo -wal quadro a quadro.
public struct WalOverview: Decodable, Sendable, Hashable {
    public let mode: JournalMode
    public let size: Int
    public let magic: Int?
    public let checkpointSeq: Int?
    public let salt1: Int?
    public let salt2: Int?
    /// O último quadro do último commit inteiro.
    public let committed: Int?
    /// Até que quadro o conteúdo já voltou para o arquivo do banco.
    public let backfilled: Int?
    public let dbSize: Int?
    /// A marca de cada leitor aberto, e a do escritor.
    public let readers: [Int]?
    public let writer: Int?
    public let frames: [WalFrame]

    public static let empty = WalOverview(mode: .off, size: 0, magic: nil, checkpointSeq: nil, salt1: nil, salt2: nil,
                                          committed: 0, backfilled: 0, dbSize: 0, readers: [], writer: nil, frames: [])

    public var bigEndian: Bool { magic == 0x377f_0683 }
}

public struct WalFrame: Decodable, Sendable, Hashable, Identifiable {
    public let k: Int
    public let page: Int
    /// O tamanho do banco depois do commit, no último quadro de uma transação; 0 nos outros.
    public let commit: Int
    public let sum1: Int
    public let sum2: Int
    /// Tem os sais do cabeçalho e é de um commit inteiro.
    public let current: Bool
    /// É a versão mais nova da página.
    public let latest: Bool
    /// Já foi copiado de volta para o arquivo do banco.
    public let copied: Bool

    public var id: Int { k }
    public var isCommit: Bool { commit != 0 }
}

// MARK: Queda de energia

public enum CrashScenario: String, CaseIterable, Sendable, Hashable, Identifiable {
    case transfer, inserts, checkpoint
    public var id: String { rawValue }
}

/// Um roteiro gravado: cada operação de disco que ele fez, em ordem, e onde cada transação foi
/// confirmada.
public struct CrashRecording: Decodable, Sendable, Hashable {
    public let scenario: String
    public let mode: JournalMode
    public let error: String?
    public let script: [String]
    public let commits: [CrashCommit]
    public let ops: [DiskOp]

    public static let empty = CrashRecording(scenario: "", mode: .off, error: nil, script: [], commits: [], ops: [])
}

public struct CrashCommit: Decodable, Sendable, Hashable {
    /// Depois de quantas operações o commit voltou para quem pediu.
    public let after: Int
    public let statement: Int
}

public struct DiskOp: Decodable, Sendable, Hashable, Identifiable {
    public let i: Int
    /// "db" ou "wal".
    public let file: String
    /// "write", "sync" ou "truncate".
    public let kind: String
    /// O comando do roteiro que fez a operação.
    public let statement: Int
    public let page: Int?
    public let frame: Int?
    public let header: Bool?
    /// A página que o quadro guarda.
    public let walPage: Int?

    public var id: Int { i }
    public var isWAL: Bool { file == "wal" }
    public var isSync: Bool { kind == "sync" }
}

/// O que sobrou depois de um corte de energia.
public struct CrashVerdict: Decodable, Sendable, Hashable {
    public let survived: Bool
    /// "confirmed": o estado da última transação confirmada; "inFlight": o da que estava a caminho,
    /// inteira; "broken": nenhum dos dois.
    public let outcome: String
    public let problem: String?
    /// Quantas transações tinham sido confirmadas antes do corte.
    public let confirmed: Int
    /// As linhas da consulta de conferência, em JSON.
    public let state: String?
    public let expected: String
    public let inFlight: String?

    /// O que um corte deixou diferente da última transação confirmada: uma linha da conferência por
    /// `id`, com o valor esperado e o encontrado (nil quando a linha não existe daquele lado).
    public struct Damage: Sendable, Hashable {
        public struct Row: Sendable, Hashable {
            public let id: Int
            public let expected: JSONValue?
            public let found: JSONValue?
        }

        public let rows: [Row]
        /// A soma dos valores de cada lado, quando todos são números.
        public let expectedSum: Int?
        public let foundSum: Int?
    }

    /// Só num banco que não sobreviveu e cuja consulta ainda rodou.
    public var damage: Damage? {
        guard !survived, let state, let found = Self.values(state), let wanted = Self.values(expected) else { return nil }
        let rows = Set(found.keys).union(wanted.keys).sorted()
            .map { Damage.Row(id: $0, expected: wanted[$0], found: found[$0]) }
            .filter { $0.expected != $0.found }
        guard !rows.isEmpty else { return nil }
        return Damage(rows: rows, expectedSum: Self.sum(wanted), foundSum: Self.sum(found))
    }

    private static func values(_ json: String) -> [Int: JSONValue]? {
        guard let rows = try? JSONDecoder().decode([[JSONValue]].self, from: Data(json.utf8)) else { return nil }
        let pairs = rows.compactMap { row in row.count == 2 ? row[0].int.map { ($0, row[1]) } : nil }
        return Dictionary(pairs, uniquingKeysWith: { first, _ in first })
    }

    private static func sum(_ values: [Int: JSONValue]) -> Int? {
        let numbers = values.values.compactMap(\.int)
        return numbers.count == values.count ? numbers.reduce(0, +) : nil
    }
}

public struct CrashSummary: Decodable, Sendable, Hashable {
    /// Quantos pontos de corte o roteiro tem.
    public let points: Int
    /// Os cortes feitos: três por ponto, um para cada destino do cache.
    public private(set) var total: Int
    public private(set) var survived: Int
    public private(set) var firstFailure: CrashFailure?

    /// Os cortes do roteiro inteiro.
    public var expected: Int { points * 3 }

    mutating func add(_ next: CrashSummary) {
        total += next.total
        survived += next.survived
        firstFailure = firstFailure ?? next.firstFailure
    }
}

public struct CrashFailure: Decodable, Sendable, Hashable {
    public let point: Int
    public let lose: Bool
    public let torn: Bool
    public let problem: String?
}

// MARK: Desafios

public enum ChallengeID: String, CaseIterable, Sendable, Hashable, Identifiable {
    case row, name, cover, first, join, range, crash
    public var id: String { rawValue }

    /// As peças de referência, que seguem as regras do checkpoint 12, não passam: pede estatísticas.
    public var beyondTheCourse: Bool { self == .range }
}

public struct ChallengeResult: Decodable, Sendable, Hashable {
    public let id: String
    public let sql: String?
    /// Páginas lidas; no desafio da queda, quantos cortes não sobreviveram.
    public let reads: Int
    public let budget: Int
    /// O resultado bate com o da referência.
    public let correct: Bool
    public let passed: Bool
    public let plan: [String]?
    public let error: String?
    public let rows: Int?
    public let expectedRows: Int?
    /// Só no desafio da queda: quantos cortes, e quantos sobreviveram.
    public let total: Int?
    public let survived: Int?
    /// A mesma pergunta por outro caminho, com a referência.
    public let other: Other?

    public struct Other: Decodable, Sendable, Hashable {
        public let sql: String
        public let reads: Int
        public let plan: [String]
    }
}
