import Foundation
import LearnCore
import PieceCore

/// A parte do curso: a pilha TCP/IP do CS 144, o HTTP/1.1 construído em cima dela, e as contas do TCP
/// que o CS 144 deixa de fora, opcionais.
public enum Part: String, Sendable, CaseIterable {
    case tcp, http, beyond

    /// Where the part's `checkpoints/` and `readings/` live inside `<lang>/`.
    func directory(in languageDirectory: URL) -> URL {
        self == .tcp ? languageDirectory : languageDirectory.appendingPathComponent(rawValue)
    }

    /// As peças de `beyond` são dos capítulos do TCP: a parte não tem os seus.
    var hasReadings: Bool { self != .beyond }

    func folder(_ name: String, in resources: URL, language: AppLanguage) -> URL {
        directory(in: resources.appendingPathComponent(language.rawValue)).appendingPathComponent(name)
    }

    /// The TypeScript file with the part's reference pieces, split by `Checkpoint N` markers.
    func reference(in sources: StackSources) -> String {
        switch self {
        case .tcp: sources.stack
        case .http: sources.http
        case .beyond: sources.beyond
        }
    }

    /// "Checkpoint 3" in the TCP part, "HTTP 3" in the HTTP part, "Extra 3" in the optional one.
    var badge: String {
        switch self {
        case .tcp: "Checkpoint"
        case .http: "HTTP"
        case .beyond: "Extra"
        }
    }
}

public extension CheckpointBook {
    /// Os checkpoints de uma parte, de `<lang>/checkpoints` ou `<lang>/http/checkpoints`.
    static func load(from resources: URL, sources: StackSources, part: Part = .tcp, language: AppLanguage = .en) throws -> CheckpointBook {
        try load(folder: part.folder("checkpoints", in: resources, language: language), part: part.rawValue, badge: part.badge,
                 reference: part.reference(in: sources), language: language)
    }

    static func items(from resources: URL, part: Part = .tcp, language: AppLanguage = .en) throws -> [CourseItem] {
        try items(in: part.folder("checkpoints", in: resources, language: language))
    }
}

public extension Reading {
    /// Reads `<lang>/readings/index.json` (or `<lang>/http/readings/`) and one `<id>.md` per entry, in index order.
    static func loadAll(from resources: URL, part: Part = .tcp, language: AppLanguage = .en) throws -> [Reading] {
        guard part.hasReadings else { return [] }
        return try load(folder: part.folder("readings", in: resources, language: language))
    }
}

/// O Reassembler depois de um `insert`: a chamada e o que saiu dela.
public struct TapeSnapshot: Hashable, Sendable {
    public let first: Int
    public let data: String
    public let last: Bool
    /// Tudo o que já foi escrito no ByteStream de saída.
    public let written: String
    public let pending: Int
    public let closed: Bool
    /// O primeiro índice que ainda não cabe: o que já foi lido mais a capacidade.
    public let capacity: Int
    /// Os índices guardados à espera. Só a referência deixa ver; a peça do aluno manda nil.
    public let cells: [Int]?

    /// A foto de um passo, se tem a forma da fita.
    init?(_ json: JSONValue) {
        guard let first = json["first"]?.int, let data = json["data"]?.string, let last = json["last"]?.bool,
              let written = json["written"]?.string, let pending = json["pending"]?.int, let closed = json["closed"]?.bool,
              let capacity = json["capacity"]?.int else { return nil }
        self.first = first
        self.data = data
        self.last = last
        self.written = written
        self.pending = pending
        self.closed = closed
        self.capacity = capacity
        cells = json["cells"]?.array?.compactMap(\.int)
    }
}

public extension TestStep {
    /// A fita depois do passo, com a peça do aluno (só no Reassembler).
    var tape: TapeSnapshot? { snap.flatMap(TapeSnapshot.init) }
    /// A mesma fita com a peça de referência.
    var referenceTape: TapeSnapshot? { ref.flatMap(TapeSnapshot.init) }
}

public extension Checkpoint {
    /// O Reassembler mostra a fita de bytes acima dos passos.
    var showsTape: Bool { view == "tape" }
}
