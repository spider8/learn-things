import Foundation
import LearnCore
import PieceCore

/// A part of the course, from the cable up: bits and bytes (a warm-up), the card's driver, the protocols
/// as bytes, the TCP/IP stack of CS 144, HTTP/1.1 on top of it, and the optional TCP arithmetic.
public enum Part: String, Sendable, CaseIterable {
    case bits, driver, wire, tcp, http, beyond

    /// The parts whose pieces count toward the course.
    public static let required = allCases.filter { !$0.isOptional }

    public var isOptional: Bool { self == .bits || self == .beyond }

    /// The heading of its chapters.
    public func chaptersTitle(_ language: AppLanguage) -> String {
        switch self {
        case .bits: language.t("Bits and Bytes (Optional)", "Bits e bytes (opcional)")
        case .driver: language.t("The Card and the Driver", "A placa e o driver")
        case .wire: language.t("Protocols in Bytes", "Protocolos em bytes")
        case .tcp: language.t("Fundamentals", "Fundamentos")
        case .http: language.t("HTTP from Scratch", "HTTP do zero")
        case .beyond: ""
        }
    }

    /// The heading of its pieces.
    public func piecesTitle(_ language: AppLanguage) -> String {
        switch self {
        case .bits: language.t("Practice Bits", "Pratique os bits")
        case .driver: language.t("Build the Driver", "Construa o driver")
        case .wire: language.t("Build the Packets", "Construa os pacotes")
        case .tcp: language.t("Build Your Stack", "Construa sua pilha")
        case .http: language.t("Build HTTP", "Construa o HTTP")
        case .beyond: language.t("Beyond CS 144 (Optional)", "Além do CS 144 (opcional)")
        }
    }

    /// The part in one word: the numbers start over in each one, and "3" alone does not say which.
    public func shortTitle(_ language: AppLanguage) -> String {
        switch self {
        case .bits: "Bits"
        case .driver: "Driver"
        case .wire: "Bytes"
        case .tcp: language.t("Stack", "Pilha")
        case .http: "HTTP"
        case .beyond: "Extra"
        }
    }

    /// Goes after a count of its pieces: "5 in the driver".
    public func belonging(_ count: Int, _ language: AppLanguage) -> String {
        switch self {
        case .bits: language.t("in the bits", "dos bits")
        case .driver: language.t("in the driver", "do driver")
        case .wire: language.t("in bytes", "dos bytes")
        case .tcp: language.t("in the stack", "da pilha")
        case .http: language.t("in HTTP", "do HTTP")
        case .beyond: language.t("optional", count == 1 ? "opcional" : "opcionais")
        }
    }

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
        case .bits: sources.bits
        case .driver: sources.driver
        case .wire: sources.wire
        case .tcp: sources.stack
        case .http: sources.http
        case .beyond: sources.beyond
        }
    }

    /// "Checkpoint 3" in the TCP part, "HTTP 3" in the HTTP part, "Extra 3" in the optional one.
    var badge: String {
        switch self {
        case .bits: "Bits"
        case .driver: "Driver"
        case .wire: "Bytes"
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
