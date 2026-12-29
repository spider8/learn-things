/// Uma árvore de contextos, com o prazo que cada um pediu e quando alguém o cancelou. O tempo anda em
/// décimos de segundo.
package struct ContextSketch: Equatable, Sendable {
    package enum Node: Int, CaseIterable, Sendable { case background, request, database, query, cache, log }
    package enum Reason: Equatable, Sendable { case canceled, deadline }

    package static let end = 30

    package private(set) var canceledAt: [Node: Int] = [:]
    /// Os cancelamentos na ordem dos cliques: com o relógio parado, dois caem no mesmo instante.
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

    /// O prazo pedido no `WithTimeout`; nulo num `WithCancel`.
    package static func asked(_ node: Node) -> Int? {
        switch node {
        case .request: 20
        case .database: 100
        case .cache: 5
        case .background, .query, .log: nil
        }
    }

    /// O prazo que vale: o menor entre o próprio e os de cima.
    package static func deadline(_ node: Node) -> Int? { chain(node).compactMap(asked).min() }

    /// A goroutine do registro nunca lê o canal de `Done`.
    package static func listens(_ node: Node) -> Bool { node != .log }

    package static func chain(_ node: Node) -> [Node] { [node] + (parent(node).map(chain) ?? []) }

    package mutating func cancel(_ node: Node, at time: Int) {
        guard node != .background, reason(node, at: time) == nil else { return }
        canceledAt[node] = time
        clicks.removeAll { $0 == node }
        clicks.append(node)
    }

    /// O `ctx.Err()` do contexto naquele instante: o primeiro acontecimento dele ou de quem está acima.
    package func reason(_ node: Node, at time: Int) -> Reason? {
        let events = Self.chain(node).flatMap { node -> [(Int, Reason)] in
            [canceledAt[node].map { ($0, .canceled) }, Self.asked(node).map { ($0, .deadline) }].compactMap { $0 }
        }
        return events.filter { $0.0 <= time }.min { $0.0 < $1.0 }?.1
    }

    /// O que a legenda conta.
    package enum Story: Hashable, Sendable {
        case nothingYet
        case requestDeadline, requestCanceled
        case cacheDeadline
        /// `tookQuery`: a consulta ainda rodava, e parou por causa do banco.
        case databaseCanceled(tookQuery: Bool)
        /// Foi avisado, mas não olha o `Done`: segue rodando.
        case logTold
        /// Um contexto sem ninguém embaixo.
        case leafCanceled(Node)
    }

    /// O acontecimento mais recente até aquele instante. O pedido parado explica todos os de baixo.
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
