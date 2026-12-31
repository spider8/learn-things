import Foundation

/// A page, the copy the browser stored and the server, with a clock that only moves when the
/// learner says so. The sizes are those of the texts that would go on the wire.
public struct CacheWalk: Equatable, Sendable {
    public enum Outcome: Equatable, Sendable {
        /// The copy is still valid: nothing left the computer.
        case fresh
        /// It expired, the browser asked, and it is still the same.
        case notModified
        /// There was no copy, or it changed: it came whole.
        case downloaded
    }

    public struct Copy: Equatable, Sendable {
        public let version: Int
        /// At which second it was last stored or confirmed.
        public var since: Int
    }

    public static let maxAge = 60
    public static let bodySize = 48_000

    public private(set) var clock = 0
    public private(set) var version = 1
    public private(set) var copy: Copy?
    public private(set) var last: Outcome?
    /// The version the last request cited in `If-None-Match`; nil if it carried none.
    public private(set) var cited: Int?

    public init() {}

    public var age: Int? { copy.map { clock - $0.since } }
    /// Fresh means its age is less than the lifetime (RFC 9111, section 4.2).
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

    /// - known: the version the browser already has; with it the request is conditional.
    public static func request(known: Int?) -> String {
        "GET /app.css HTTP/1.1\r\nHost: web\r\n" + (known.map { "If-None-Match: \"v\($0)\"\r\n" } ?? "") + "\r\n"
    }

    /// The response headers; the body of a 200 comes after them.
    public static func response(_ outcome: Outcome, version: Int) -> String {
        let shared = "ETag: \"v\(version)\"\r\nCache-Control: max-age=\(maxAge)\r\n"
        return outcome == .notModified
            ? "HTTP/1.1 304 Not Modified\r\n\(shared)\r\n"
            : "HTTP/1.1 200 OK\r\n\(shared)Content-Type: text/css\r\nContent-Length: \(bodySize)\r\n\r\n"
    }

    /// How many bytes came back from the server on the last request.
    public var received: Int {
        switch last {
        case .none, .fresh: 0
        case .notModified: Self.response(.notModified, version: version).utf8.count
        case .downloaded: Self.response(.downloaded, version: copy?.version ?? version).utf8.count + Self.bodySize
        }
    }
}
