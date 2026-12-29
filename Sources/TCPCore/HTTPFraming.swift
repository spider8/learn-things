import Foundation
import LearnCore

// O que as figuras do HTTP mostram sobre bytes: onde cada parte começa e acaba. Os testes conferem
// cada conta contra as peças de referência em http.ts ou contra o HTTPMessage.

/// O pedido de `GET /` da rede de bolso, entregue em pedaços ao molde de todas as peças: chegou,
/// a peça tenta, e diz quantos bytes usou.
public enum RequestFeed {
    public static let request = "GET / HTTP/1.1\r\nHost: 192.168.7.10\r\nUser-Agent: ana/1.0\r\nAccept: */*\r\n\r\n"

    /// As linhas do pedido, cada uma com o CRLF dela, em posições de byte.
    public static let lines: [Range<Int>] = {
        var ranges: [Range<Int>] = [], start = 0
        let bytes = Array(request.utf8)
        for i in bytes.indices where bytes[i] == 10 {
            ranges.append(start..<i + 1)
            start = i + 1
        }
        return ranges
    }()

    public struct Step: Equatable, Sendable {
        /// Quantos bytes já chegaram, desde o começo do pedido.
        public let arrived: Int
        /// Quantos já foram usados, contando este passo.
        public let consumed: Int
        /// O que a chamada deste passo usou; nulo quando o passo é só a chegada de um pedaço.
        public let used: Int?
        /// Quantos bytes o pedaço que acabou de chegar trouxe.
        public let brought: Int
    }

    /// - cuts: posições em que a rede corta o fluxo, entre 1 e o tamanho menos 1.
    /// - merged: a chegada e a primeira chamada num passo só, para o caso de um byte por vez.
    public static func steps(cuts: Set<Int>, merged: Bool = false) -> [Step] {
        let total = request.utf8.count
        var steps: [Step] = [], arrived = 0, consumed = 0
        for edge in cuts.filter({ (1..<total).contains($0) }).sorted() + [total] {
            let brought = edge - arrived
            arrived = edge
            if !merged { steps.append(Step(arrived: arrived, consumed: consumed, used: nil, brought: brought)) }
            var first = true
            while consumed < total {
                let line = lines.first { $0.lowerBound == consumed }!
                let used = line.upperBound <= arrived ? line.count : 0
                // Buffer vazio: não há por que chamar a peça de novo.
                if used == 0, consumed == arrived { break }
                consumed += used
                steps.append(Step(arrived: arrived, consumed: consumed, used: used, brought: first && merged ? brought : 0))
                first = false
                if used == 0 { break }
            }
        }
        return steps
    }
}

/// Os três `send` da comparação entre TCP e UDP, e o que cada `recv` devolve.
public enum SocketReads {
    public static let sends = ["AAA", "BB", "CCCCCC"]

    public enum Mishap: CaseIterable, Sendable { case none, lost, swapped }

    public struct Read: Equatable, Sendable {
        public let bytes: String
        /// O que o `recv` pequeno demais jogou fora (só no UDP).
        public let cut: String
    }

    /// O TCP retransmite e reordena antes de entregar: o acidente não muda nada.
    public static func tcp(size: Int) -> [Read] {
        let all = Array(sends.joined())
        return stride(from: 0, to: all.count, by: size).map { Read(bytes: String(all[$0..<min($0 + size, all.count)]), cut: "") }
    }

    /// Cada `recv` tira um datagrama inteiro da fila; o que não couber nele se perde.
    public static func udp(size: Int, _ mishap: Mishap) -> [Read] {
        let arrived = switch mishap {
        case .none: sends
        case .lost: [sends[0], sends[2]]
        case .swapped: [sends[0], sends[2], sends[1]]
        }
        return arrived.map { Read(bytes: String($0.prefix(size)), cut: String($0.dropFirst(size))) }
    }
}

/// Onde o corpo acaba, pela ordem da RFC 9112, seção 6.3.
public struct BodyLength: Hashable, Sendable {
    public enum Length: CaseIterable, Sendable { case none, five, conflicting, malformed }
    public enum Answer: CaseIterable, Sendable { case ok, noContent, notModified, toHead }

    public enum Question: Int, CaseIterable, Sendable { case neverHasBody, chunked, length, validLength, response }
    public enum Verdict: Equatable, Sendable { case noBody, untilZeroChunk, bytes(Int), untilClose, refuse, broken }

    public var isResponse = false
    public var answer = Answer.ok
    public var chunked = false
    public var length = Length.none

    public init(isResponse: Bool = false, answer: Answer = .ok, chunked: Bool = false, length: Length = .none) {
        self.isResponse = isResponse
        self.answer = answer
        self.chunked = chunked
        self.length = length
    }

    /// As perguntas feitas, na ordem, com a resposta de cada uma, e onde elas levam.
    public var path: (asked: [(question: Question, yes: Bool)], verdict: Verdict) {
        var asked: [(Question, Bool)] = []
        func ask(_ question: Question, _ yes: Bool) -> Bool {
            asked.append((question, yes))
            return yes
        }
        // Só uma resposta pode ser das que nunca têm corpo.
        if ask(.neverHasBody, isResponse && answer != .ok) { return (asked, .noBody) }
        if ask(.chunked, chunked) {
            // Num pedido, os dois juntos são recusados; numa resposta, vale o Transfer-Encoding.
            return (asked, !isResponse && length != .none ? .refuse : .untilZeroChunk)
        }
        if ask(.length, length != .none) {
            let valid = ask(.validLength, length == .five)
            return (asked, valid ? .bytes(5) : isResponse ? .broken : .refuse)
        }
        let endsByClosing = ask(.response, isResponse)
        return (asked, endsByClosing ? .untilClose : .noBody)
    }

    /// As linhas de campo que o aluno ligou, como elas vão no fio.
    public var fields: [String] {
        let lengths = switch length {
        case .none: [String]()
        case .five: ["Content-Length: 5"]
        case .conflicting: ["Content-Length: 5", "Content-Length: 6"]
        case .malformed: ["Content-Length: 5x"]
        }
        return (chunked ? ["Transfer-Encoding: chunked"] : []) + lengths
    }
}

/// Os bytes de um pedido contrabandeado na conexão entre o proxy e o servidor, com o pedido seguinte
/// atrás, e o que cada leitor entende deles.
public struct Smuggling: Hashable, Sendable {
    public enum Attack: CaseIterable, Sendable {
        /// `Content-Length` e `Transfer-Encoding` juntos.
        case bothFields
        /// Um espaço antes dos dois-pontos: `Content-Length : 24`.
        case spaceBeforeColon
    }

    /// De que campo o leitor tira o tamanho do corpo; com o espaço, se ele aceita ou ignora o campo.
    public enum Reader: CaseIterable, Sendable { case contentLength, other }

    public enum Role: Equatable, Sendable { case head, body, smuggled, next, refused }

    /// Um trecho do fluxo numa leitura: de que pedido é e que papel tem.
    public struct Span: Equatable, Sendable {
        public let role: Role
        public let range: Range<Int>
    }

    public let attack: Attack

    public init(_ attack: Attack) { self.attack = attack }

    /// As linhas do fluxo. A última do ataque não tem CRLF: o pedido seguinte cola nela.
    public var lines: [String] {
        let smuggled = ["GET /admin HTTP/1.1\r\n", "X: "]
        let head = switch attack {
        case .bothFields: ["POST / HTTP/1.1\r\n", "Host: web\r\n", "Content-Length: 29\r\n", "Transfer-Encoding: chunked\r\n", "\r\n", "0\r\n", "\r\n"]
        case .spaceBeforeColon: ["POST / HTTP/1.1\r\n", "Host: web\r\n", "Content-Length : 24\r\n", "\r\n"]
        }
        return head + smuggled + Self.next
    }

    /// O pedido de bia, que o proxy manda em seguida pela mesma conexão.
    public static let next = ["GET / HTTP/1.1\r\n", "Host: web\r\n", "\r\n"]

    public var stream: String { lines.joined() }
    private var headEnd: Int { lines[...lines.firstIndex(of: "\r\n")!].joined().utf8.count }
    private var attackEnd: Int { stream.utf8.count - Self.next.joined().utf8.count }

    /// Onde o corpo do primeiro pedido acaba para este leitor.
    public func bodyEnd(_ reader: Reader) -> Int {
        switch (attack, reader) {
        case (.bothFields, .contentLength): headEnd + 29
        case (.bothFields, .other): headEnd + "0\r\n\r\n".utf8.count
        case (.spaceBeforeColon, .contentLength): headEnd + 24
        case (.spaceBeforeColon, .other): headEnd
        }
    }

    public func spans(_ reader: Reader, strict: Bool) -> [Span] {
        let total = stream.utf8.count
        // Quem recusa o ambíguo responde 400 e fecha: nada depois dos cabeçalhos é lido.
        if strict { return [Span(role: .head, range: 0..<headEnd), Span(role: .refused, range: headEnd..<total)] }
        let end = bodyEnd(reader)
        let body = end > headEnd ? [Span(role: .body, range: headEnd..<end)] : []
        let rest = end == attackEnd ? Role.next : .smuggled
        return [Span(role: .head, range: 0..<headEnd)] + body + [Span(role: rest, range: end..<total)]
    }
}

/// O mesmo corpo de 12 bytes mandado dos três jeitos, e o que o cliente conclui quando a conexão cai.
public enum ResponseTape: CaseIterable, Sendable {
    case contentLength, chunked, untilClose

    public static let body = "hello, world"

    public enum Verdict: Equatable, Sendable {
        case complete
        /// Faltam bytes, e o cliente sabe quantos.
        case short(got: Int, of: Int)
        /// Falta o pedaço zero; quantos bytes, o cliente não sabe.
        case unfinished
        /// O cliente dá por completa uma resposta que não chegou inteira.
        case deceived(got: Int)
    }

    public var fields: String {
        switch self {
        case .contentLength: "Content-Length: 12"
        case .chunked: "Transfer-Encoding: chunked"
        case .untilClose: "Connection: close"
        }
    }

    /// Os bytes depois da linha vazia, em trechos: os do corpo e os que só marcam tamanho.
    public var parts: [(bytes: String, isBody: Bool)] {
        switch self {
        case .contentLength, .untilClose: [(Self.body, true)]
        case .chunked: [("5\r\n", false), ("hello", true), ("\r\n7\r\n", false), (", world", true), ("\r\n0\r\n\r\n", false)]
        }
    }

    public var wire: String { parts.map(\.bytes).joined() }

    /// Quantos bytes do fio tinham chegado quando o corpo ia em `got` bytes; com `whole`, todos.
    public func arrived(got: Int, whole: Bool) -> Int {
        if whole { return wire.utf8.count }
        var wire = 0, body = 0
        for part in parts {
            let count = part.bytes.utf8.count
            if part.isBody {
                if body + count >= got { return wire + got - body }
                body += count
            } else if body == got {
                return wire
            }
            wire += count
        }
        return wire
    }

    public func verdict(got: Int, whole: Bool) -> Verdict {
        if whole { return .complete }
        switch self {
        case .contentLength: return got == Self.body.utf8.count ? .complete : .short(got: got, of: Self.body.utf8.count)
        case .chunked: return .unfinished
        case .untilClose: return got == Self.body.utf8.count ? .complete : .deceived(got: got)
        }
    }
}

/// O que um corpo em chunked põe no fio para cada pedaço que a aplicação escreve.
public struct ChunkTape: Equatable, Sendable {
    public struct Chunk: Equatable, Identifiable, Sendable {
        public let id: Int
        public let size: Int
        /// O cliente já tinha parado de ler: um pedaço de tamanho zero veio antes.
        public let orphan: Bool

        public var hex: String { String(size, radix: 16) }
        /// Tamanho, CRLF, dados e CRLF.
        public var wire: Int { hex.utf8.count + 2 + size + 2 }
    }

    public let chunks: [Chunk]
    public let ended: Bool

    /// - ended: a aplicação chamou `end()`, que escreve o pedaço zero e a linha vazia.
    public init(_ sizes: [Int], ended: Bool) {
        let zero = sizes.firstIndex(of: 0)
        chunks = sizes.enumerated().map { i, size in Chunk(id: i, size: size, orphan: zero.map { i > $0 } ?? false) }
        self.ended = ended
    }

    /// Quantos bytes de corpo o cliente recebeu, e se ele já deu a resposta por completa.
    public var received: Int { chunks.filter { !$0.orphan }.reduce(0) { $0 + $1.size } }
    public var clientDone: Bool { ended || chunks.contains { $0.size == 0 } }
    public var wire: Int { chunks.reduce(0) { $0 + $1.wire } + (ended ? 5 : 0) }
}

/// Dois pedidos pequenos no mesmo fluxo, cortado num ponto: o que sai do buffer em cada pedaço.
public enum PersistentFeed {
    public static let requests = ["/a", "/b"].map { "GET \($0) HTTP/1.1\r\nHost: web\r\n\r\n" }
    public static let stream = requests.joined()

    /// Onde cada pedido acaba no fluxo.
    public static var ends: [Int] {
        var total = 0
        return requests.map { total += $0.utf8.count; return total }
    }

    public struct Step: Equatable, Sendable {
        public let arrived: Int
        /// Até onde o buffer já foi cortado.
        public let consumed: Int
        /// Quantos pedidos já foram respondidos.
        public let answered: Int
        /// Este passo é uma chegada; senão, é um pedido que sai do buffer.
        public let isArrival: Bool
    }

    public static func steps(cut: Int) -> [Step] {
        var steps: [Step] = [], consumed = 0, answered = 0
        for arrived in Set([cut, stream.utf8.count]).sorted() {
            steps.append(Step(arrived: arrived, consumed: consumed, answered: answered, isArrival: true))
            for end in ends where end > consumed && end <= arrived {
                consumed = end
                answered += 1
                steps.append(Step(arrived: arrived, consumed: consumed, answered: answered, isArrival: false))
            }
        }
        return steps
    }
}
