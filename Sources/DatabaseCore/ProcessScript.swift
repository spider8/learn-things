import Foundation
import LearnCore

/// Quem roda um passo do laboratório Dois processos: este banco, com as peças em uso, ou o
/// `/usr/bin/sqlite3`.
public enum ProcessActor: String, Codable, Sendable, Hashable, CaseIterable {
    case engine, sqlite3
}

/// Um comando de um dos dois processos, com o que a tela explica dele e o que ele deve imprimir.
/// O `expect` é conferido contra o sqlite3 de verdade pelos testes.
public struct ProcessStep: Codable, Sendable, Hashable {
    public let who: ProcessActor
    public let sql: String
    public let note: String
    public let expect: [String]?

    public init(who: ProcessActor, sql: String, note: String = "", expect: [String]? = nil) {
        self.who = who
        self.sql = sql
        self.note = note
        self.expect = expect
    }
}

public struct ProcessScenario: Codable, Sendable, Hashable, Identifiable {
    public let id: String
    public let title: String
    public let summary: String
    public let steps: [ProcessStep]
}

/// Os roteiros do laboratório, em `<idioma>/closer/processes.json`: o banco que todos começam
/// tendo e os passos de cada um. O SQL e as saídas são os mesmos nos dois idiomas.
public struct ProcessScript: Codable, Sendable, Hashable {
    /// Os comandos que este banco roda sozinho, na memória, antes de gravar o arquivo e abrir os
    /// dois processos. O último liga o WAL.
    public let setup: [String]
    public let scenarios: [ProcessScenario]

    public static func load(from resources: URL, language: AppLanguage) throws -> ProcessScript {
        let url = DatabasePart.closer.folder("processes.json", in: resources, language: language)
        return try JSONDecoder().decode(ProcessScript.self, from: Data(contentsOf: url))
    }
}

/// O que um passo imprimiu: as linhas, como o sqlite3 as imprime no modo de lista, e o erro.
public struct ProcessOutput: Codable, Sendable, Hashable {
    public let ok: Bool
    public let lines: [String]
    public let message: String?
    public let error: String?

    public init(ok: Bool, lines: [String], message: String? = nil, error: String? = nil) {
        self.ok = ok
        self.lines = lines
        self.message = message
        self.error = error
    }

    /// O que a tela mostra e o teste compara: as linhas, ou o erro numa linha só.
    public var shown: [String] { error.map { lines + [$0] } ?? lines }
}

/// Uma das oito travas do `-shm` (bytes 120 a 127) ou a do "há alguém aqui" (128), com quem a
/// segura: este processo, o outro, ou os dois.
public struct ShmLockState: Sendable, Hashable, Identifiable {
    public let byte: Int
    public let ours: ByteLock?
    public let theirs: ByteLock?

    public var id: Int { byte }

    /// O nome que o SQLite dá: WRITE, CKPT, RECOVER, READ 0 a READ 4, DMS.
    public var name: String {
        switch byte - SharedFiles.shmLocks {
        case 0: "WRITE"
        case 1: "CKPT"
        case 2: "RECOVER"
        case 3...7: "READ \(byte - SharedFiles.shmLocks - 3)"
        default: "DMS"
        }
    }
}

/// O `-shm` e o `-wal` depois de um passo, lidos dos bytes.
public struct SharedState: Decodable, Sendable, Hashable {
    public struct Copy: Decodable, Sendable, Hashable {
        public let change: Int
        public let frames: Int
        public let pages: Int
        public let salt1: UInt32
        public let salt2: UInt32
        public let bigEndian: Bool
        public let valid: Bool
    }

    public struct Frame: Decodable, Sendable, Hashable, Identifiable {
        public let frame: Int
        public let page: Int
        /// O tamanho do banco num quadro de commit; 0 nos outros.
        public let commit: Int
        /// O sal e a soma batem, contando do começo do arquivo.
        public let valid: Bool
        /// A vaga da tabela de hash que aponta para este quadro, quando o índice o tem.
        public let slot: Int?

        public var id: Int { frame }
    }

    public struct Log: Decodable, Sendable, Hashable {
        /// "big" ou "little", a ordem das somas; nil num -wal vazio ou sem cabeçalho válido.
        public let magic: String?
        public let salt1: UInt32
        public let salt2: UInt32
        public let sequence: Int
        public let frames: [Frame]
        /// Quadros que existem depois dos que a lista mostra.
        public let more: Int
    }

    public struct Engine: Decodable, Sendable, Hashable {
        /// A marca de leitor cuja trava este banco segura, ou -1.
        public let slot: Int
        public let writing: Bool
        /// Até que quadro o snapshot dele vê, dentro de uma transação.
        public let frames: Int?
        public let transaction: Bool
    }

    public let copies: [Copy]
    public let backfill: Int
    public let attempted: Int
    /// As cinco marcas de leitor; nil é uma marca que ninguém usa (0xffffffff).
    public let marks: [Int?]
    public let log: Log
    public let engine: Engine
    public var locks: [ShmLockState] = []

    enum CodingKeys: String, CodingKey { case copies, backfill, attempted, marks, log, engine }

    /// O cabeçalho que vale: as duas cópias iguais e com a soma certa.
    public var header: Copy? {
        copies.count == 2 && copies[0] == copies[1] && copies[0].valid ? copies[0] : nil
    }
}

/// Um passo depois de rodar: o que ele imprimiu e como ficaram os arquivos.
public struct ProcessRecord: Sendable, Hashable {
    public let step: ProcessStep
    public let output: ProcessOutput
    public let state: SharedState?
}
