import Foundation

/// Uma página, a cópia que o navegador guardou e o servidor, com um relógio que só anda quando o
/// aluno manda. Os tamanhos são os dos textos que passariam no fio.
public struct CacheWalk: Equatable, Sendable {
    public enum Outcome: Equatable, Sendable {
        /// A cópia ainda vale: nada saiu do computador.
        case fresh
        /// Venceu, o navegador perguntou, e ela continua igual.
        case notModified
        /// Não havia cópia, ou ela mudou: veio inteira.
        case downloaded
    }

    public struct Copy: Equatable, Sendable {
        public let version: Int
        /// Em que segundo ela foi guardada ou confirmada pela última vez.
        public var since: Int
    }

    public static let maxAge = 60
    public static let bodySize = 48_000

    public private(set) var clock = 0
    public private(set) var version = 1
    public private(set) var copy: Copy?
    public private(set) var last: Outcome?
    /// A versão que o último pedido citou no `If-None-Match`; nula se ele não levou nenhuma.
    public private(set) var cited: Int?

    public init() {}

    public var age: Int? { copy.map { clock - $0.since } }
    /// Fresca é a que tem idade menor que o prazo (RFC 9111, seção 4.2).
    public var isFresh: Bool { age.map { $0 < Self.maxAge } ?? false }

    public mutating func wait(_ seconds: Int) { clock += seconds }
    public mutating func publish() { version += 1 }

    public mutating func ask() {
        cited = isFresh ? nil : copy?.version
        if isFresh {
            last = .fresh
        } else if let copy, copy.version == version {
            self.copy?.since = clock
            last = .notModified
        } else {
            copy = Copy(version: version, since: clock)
            last = .downloaded
        }
    }

    /// - known: a versão que o navegador já tem; com ela o pedido é condicional.
    public static func request(known: Int?) -> String {
        "GET /app.css HTTP/1.1\r\nHost: web\r\n" + (known.map { "If-None-Match: \"v\($0)\"\r\n" } ?? "") + "\r\n"
    }

    /// Os cabeçalhos da resposta; o corpo de um 200 vem depois deles.
    public static func response(_ outcome: Outcome, version: Int) -> String {
        let shared = "ETag: \"v\(version)\"\r\nCache-Control: max-age=\(maxAge)\r\n"
        return outcome == .notModified
            ? "HTTP/1.1 304 Not Modified\r\n\(shared)\r\n"
            : "HTTP/1.1 200 OK\r\n\(shared)Content-Type: text/css\r\nContent-Length: \(bodySize)\r\n\r\n"
    }

    /// Quantos bytes voltaram do servidor na última pergunta.
    public var received: Int {
        switch last {
        case .none, .fresh: 0
        case .notModified: Self.response(.notModified, version: version).utf8.count
        case .downloaded: Self.response(.downloaded, version: copy?.version ?? version).utf8.count + Self.bodySize
        }
    }
}
