/// A tree of contexts, with the deadline each one asked for and when someone canceled it. Time
/// moves in tenths of a second.
package struct ContextSketch: Equatable, Sendable {
    package enum Node: Int, CaseIterable, Sendable { case background, request, database, query, cache, log }
    package enum Reason: Equatable, Sendable { case canceled, deadline }

    package static let end = 30

    package private(set) var canceledAt: [Node: Int] = [:]
    /// The cancellations in click order: with the clock stopped, two land at the same instant.
    private var clicks: [Node] = []

    package init() {}

    package static func parent(_ node: Node) -> Node? {
        switch node {
        case .background: nil
        case .request: .background
        case .database, .cache, .log: .request
        case .query: .database
        }
    }

    /// The deadline asked for in `WithTimeout`; nil in a `WithCancel`.
    package static func asked(_ node: Node) -> Int? {
        switch node {
        case .request: 20
        case .database: 100
        case .cache: 5
        case .background, .query, .log: nil
        }
    }

    /// The deadline that applies: the smallest among its own and those above.
    package static func deadline(_ node: Node) -> Int? { chain(node).compactMap(asked).min() }

    /// The logging goroutine never reads the `Done` channel.
    package static func listens(_ node: Node) -> Bool { node != .log }

    package static func chain(_ node: Node) -> [Node] { [node] + (parent(node).map(chain) ?? []) }

    package mutating func cancel(_ node: Node, at time: Int) {
        guard node != .background, reason(node, at: time) == nil else { return }
        canceledAt[node] = time
        clicks.removeAll { $0 == node }
        clicks.append(node)
    }

    /// The context's `ctx.Err()` at that instant: its first event or that of whoever is above.
    package func reason(_ node: Node, at time: Int) -> Reason? {
        let events = Self.chain(node).flatMap { node -> [(Int, Reason)] in
            [canceledAt[node].map { ($0, .canceled) }, Self.asked(node).map { ($0, .deadline) }].compactMap { $0 }
        }
        return events.filter { $0.0 <= time }.min { $0.0 < $1.0 }?.1
    }

    /// What the caption tells.
    package enum Story: Hashable, Sendable {
        case nothingYet
        case requestDeadline, requestCanceled
        case cacheDeadline
        /// `tookQuery`: the query was still running, and stopped because of the database.
        case databaseCanceled(tookQuery: Bool)
        /// It was told, but doesn't look at `Done`: it keeps running.
        case logTold
        /// A context with nobody below.
        case leafCanceled(Node)
    }

    /// The most recent event up to that instant. The stopped request explains all those below.
    package func story(at time: Int) -> Story {
        if let reason = reason(.request, at: time) { return reason == .deadline ? .requestDeadline : .requestCanceled }
        let last = clicks.enumerated().filter { canceledAt[$0.element]! <= time }
            .max { (canceledAt[$0.element]!, $0.offset) < (canceledAt[$1.element]!, $1.offset) }?.element
        if reason(.cache, at: time) == .deadline, last.map({ canceledAt[$0]! < Self.asked(.cache)! }) ?? true { return .cacheDeadline }
        return switch last {
        case nil, .background, .request: .nothingYet
        case .database: .databaseCanceled(tookQuery: canceledAt[.query].map { $0 > canceledAt[.database]! } ?? true)
        case .log: .logTold
        case .query, .cache: .leafCanceled(last!)
        }
    }
}
