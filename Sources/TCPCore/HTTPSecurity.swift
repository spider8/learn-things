import Foundation

/// As mensagens até o primeiro byte da resposta, em cada jeito de abrir a conversa. O tempo anda em
/// quartos da ida e volta: ana e web ficam a dois quartos um do outro, e r1, no meio, a um.
public enum SecureStart: CaseIterable, Sendable {
    case plain, tls12, tls13, quic, quicZeroRTT

    public enum Node: Int, Sendable { case ana, r1, web }

    public struct Message: Hashable, Sendable {
        public let name: String
        /// Cifrada com uma chave que r1 não tem: ele vê que ela passou e o tamanho.
        public let sealed: Bool

        static func open(_ name: String) -> Message { Message(name: name, sealed: false) }
        static func sealed(_ name: String) -> Message { Message(name: name, sealed: true) }
    }

    public struct Flight: Hashable, Sendable {
        public let from: Node
        public let to: Node
        public let departs: Int
        public let messages: [Message]
        public var arrives: Int { departs + abs(from.rawValue - to.rawValue) }
    }

    /// O TLS 1.3 é a Figura 1 da RFC 9846; o 1.2, a da RFC 5246; o QUIC, a RFC 9001, seção 4.
    public var flights: [Flight] {
        let tcp: [[Message]] = [[.open("SYN")], [.open("SYN, ACK")]]
        let proof: [Message] = [.sealed("EncryptedExtensions"), .sealed("Certificate"), .sealed("CertificateVerify"), .sealed("Finished")]
        let rows: [[Message]] = switch self {
        case .plain: tcp + [[.open("ACK"), .open("GET /")], [.open("200 OK")]]
        case .tls13: tcp + [[.open("ACK"), .open("ClientHello")], [.open("ServerHello")] + proof, [.sealed("Finished"), .sealed("GET /")], [.sealed("200 OK")]]
        case .tls12: tcp + [
            [.open("ACK"), .open("ClientHello")],
            [.open("ServerHello"), .open("Certificate"), .open("ServerKeyExchange"), .open("ServerHelloDone")],
            [.open("ClientKeyExchange"), .open("ChangeCipherSpec"), .sealed("Finished")],
            [.open("ChangeCipherSpec"), .sealed("Finished")],
            [.sealed("GET /")], [.sealed("200 OK")],
        ]
        case .quic: [[.open("ClientHello")], [.open("ServerHello")] + proof, [.sealed("Finished"), .sealed("GET /")], [.sealed("200 OK")]]
        case .quicZeroRTT: [[.open("ClientHello"), .sealed("GET /")], [.open("ServerHello")] + proof + [.sealed("200 OK")]]
        }
        return Self.alternate(rows, with: .web)
    }

    /// r1 responde no lugar de web. Sem TLS, ana recebe a página dele e não tem como saber. Com TLS, a
    /// chave é combinada com r1, que então lê tudo; mas o certificado não fecha, e ana desiste.
    public var impostor: [Flight] {
        let tcp: [[Message]] = [[.open("SYN")], [.open("SYN, ACK")]]
        let proof: [Message] = [.open("ServerHello"), .open("EncryptedExtensions"), .open("Certificate"), .open("CertificateVerify"), .open("Finished")]
        let alert: [Message] = [.open("alert: unknown_ca")]
        let rows: [[Message]] = switch self {
        case .plain: tcp + [[.open("ACK"), .open("GET /")], [.open("200 OK")]]
        case .tls12: tcp + [[.open("ACK"), .open("ClientHello")], [.open("ServerHello"), .open("Certificate"), .open("ServerKeyExchange"), .open("ServerHelloDone")], alert]
        case .tls13: tcp + [[.open("ACK"), .open("ClientHello")], proof, alert]
        case .quic: [[.open("ClientHello")], proof, alert]
        // O pedido adiantado vai com a chave da visita anterior, que r1 não tem.
        case .quicZeroRTT: [[.open("ClientHello"), .sealed("GET /")], proof, alert]
        }
        return Self.alternate(rows, with: .r1)
    }

    /// Um voo de cada vez, ana primeiro, cada um saindo quando o anterior chega.
    private static func alternate(_ rows: [[Message]], with peer: Node) -> [Flight] {
        var now = 0
        return rows.enumerated().map { i, messages in
            let flight = Flight(from: i.isMultiple(of: 2) ? .ana : peer, to: i.isMultiple(of: 2) ? peer : .ana, departs: now, messages: messages)
            now = flight.arrives
            return flight
        }
    }

    /// Quantas idas e voltas até o primeiro byte da resposta.
    public var roundTrips: Int { flights.last!.arrives / 4 }
    public func firstByte(rtt: Int) -> Int { roundTrips * rtt }
}

/// O Diffie-Hellman com números que cabem na cabeça: p = 23, g = 5.
public struct KeyAgreement: Equatable, Sendable {
    public static let p = 23
    public static let g = 5

    public var ana: Int
    public var web: Int

    public init(ana: Int = 6, web: Int = 15) {
        self.ana = ana
        self.web = web
    }

    public static func power(_ base: Int, _ exponent: Int) -> Int {
        (0..<exponent).reduce(1) { value, _ in value * base % p }
    }

    /// O que cada um manda em público.
    public var anaPublic: Int { Self.power(Self.g, ana) }
    public var webPublic: Int { Self.power(Self.g, web) }
    /// O que cada um calcula com o segredo dele e o público do outro.
    public var anaKey: Int { Self.power(webPublic, ana) }
    public var webKey: Int { Self.power(anaPublic, web) }

    /// Quantos expoentes r1 testa, a partir do 1, até achar um que dê o público de ana.
    public var guesses: Int { (1..<Self.p).first { Self.power(Self.g, $0) == anaPublic }! }
}
