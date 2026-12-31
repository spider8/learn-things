import Foundation

/// A `traceroute` probe along a path of routers to the destination, with the TTL on each link.
package struct RouteProbe: Hashable, Sendable {
    package struct Node: Hashable, Sendable {
        package let name: String
        package let ip: String
        /// The delay of the link that arrives at it, one way, in ms.
        package let delay: Int
    }

    package struct Hop: Hashable, Sendable {
        package let from: Int
        package let to: Int
        package let sent: Int
        package let arrival: Int
        /// The TTL the datagram travels with on this link; `nil` on the way back.
        package let ttl: Int?
    }

    package static let path = [
        Node(name: "ana", ip: "10.0.0.2", delay: 0), Node(name: "r1", ip: "10.0.0.1", delay: 1),
        Node(name: "r2", ip: "203.0.113.1", delay: 20), Node(name: "www", ip: "198.51.100.10", delay: 10),
    ]

    package private(set) var hops: [Hop] = []
    /// Who answered, by position in the path.
    package private(set) var answerer = 0
    package var expired: Bool { answerer < Self.path.count - 1 }
    package var roundTrip: Int { hops.last!.arrival }

    package init(ttl: Int) {
        let end = Self.path.count - 1
        var now = 0, at = 0, left = ttl
        func cross(to next: Int, ttl: Int?) {
            let arrival = now + Self.path[max(at, next)].delay
            hops.append(Hop(from: at, to: next, sent: now, arrival: arrival, ttl: ttl))
            (at, now) = (next, arrival)
        }
        repeat {
            cross(to: at + 1, ttl: left)
            // A router that receives with TTL 1 doesn't forward; the destination subtracts nothing.
            if at == end || left <= 1 { break }
            left -= 1
        } while true
        answerer = at
        while at > 0 { cross(to: at - 1, ttl: nil) }
    }
}
