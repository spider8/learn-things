import Foundation

/// The messages up to the first byte of the response, in each way of opening the conversation. Time
/// moves in quarters of the round trip: ana and web are two quarters from each other, and r1, in
/// the middle, one.
public enum SecureStart: CaseIterable, Sendable {
    case plain, tls12, tls13, quic, quicZeroRTT

    public enum Node: Int, Sendable { case ana, r1, web }

    public struct Message: Hashable, Sendable {
        public let name: String
        /// Encrypted with a key r1 doesn't have: it sees that it went by and its size.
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

    /// TLS 1.3 is Figure 1 of RFC 9846; 1.2, that of RFC 5246; QUIC, RFC 9001, section 4.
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

    /// r1 answers in web's place. Without TLS, ana receives its page and has no way of knowing.
    /// With TLS, the key is agreed with r1, which then reads everything; but the certificate
    /// doesn't check out, and ana gives up.
    public var impostor: [Flight] {
        let tcp: [[Message]] = [[.open("SYN")], [.open("SYN, ACK")]]
        let proof: [Message] = [.open("ServerHello"), .open("EncryptedExtensions"), .open("Certificate"), .open("CertificateVerify"), .open("Finished")]
        let alert: [Message] = [.open("alert: unknown_ca")]
        let rows: [[Message]] = switch self {
        case .plain: tcp + [[.open("ACK"), .open("GET /")], [.open("200 OK")]]
        case .tls12: tcp + [[.open("ACK"), .open("ClientHello")], [.open("ServerHello"), .open("Certificate"), .open("ServerKeyExchange"), .open("ServerHelloDone")], alert]
        case .tls13: tcp + [[.open("ACK"), .open("ClientHello")], proof, alert]
        case .quic: [[.open("ClientHello")], proof, alert]
        // The early request goes with the key from the previous visit, which r1 doesn't have.
        case .quicZeroRTT: [[.open("ClientHello"), .sealed("GET /")], proof, alert]
        }
        return Self.alternate(rows, with: .r1)
    }

    /// One flight at a time, ana first, each leaving when the previous one arrives.
    private static func alternate(_ rows: [[Message]], with peer: Node) -> [Flight] {
        var now = 0
        return rows.enumerated().map { i, messages in
            let flight = Flight(from: i.isMultiple(of: 2) ? .ana : peer, to: i.isMultiple(of: 2) ? peer : .ana, departs: now, messages: messages)
            now = flight.arrives
            return flight
        }
    }

    /// How many round trips until the first byte of the response.
    public var roundTrips: Int { flights.last!.arrives / 4 }
    public func firstByte(rtt: Int) -> Int { roundTrips * rtt }
}

/// Diffie-Hellman with numbers you can do in your head: p = 23, g = 5.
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

    /// What each one sends in public.
    public var anaPublic: Int { Self.power(Self.g, ana) }
    public var webPublic: Int { Self.power(Self.g, web) }
    /// What each one computes with their own secret and the other's public value.
    public var anaKey: Int { Self.power(webPublic, ana) }
    public var webKey: Int { Self.power(anaPublic, web) }

    /// How many exponents r1 tries, starting at 1, until it finds one that gives ana's public value.
    public var guesses: Int { (1..<Self.p).first { Self.power(Self.g, $0) == anaPublic }! }
}
