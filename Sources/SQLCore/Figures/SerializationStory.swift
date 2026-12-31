/// Duas transações em `SERIALIZABLE`, o que cada uma marcou ao ler e as setas do leitor para o escritor.
public struct SerializationStory: Sendable {
    public enum Case: String, CaseIterable, Sendable {
        /// Alice e Bob saem do mesmo plantão.
        case bothLeave
        /// A só consulta a escala; B sai.
        case onlyOne
        /// Cada um sai de um turno, o 1 e o 400.
        case otherShifts
    }

    /// Algo que se marca ao ler ou se escreve.
    public enum Item: Sendable, Hashable {
        case row(String)
        /// A tabela inteira, o que um Seq Scan marca.
        case relation
        case leaf(Int)

        /// Uma escrita na linha bate numa marca da linha ou da tabela.
        func covers(_ written: Item) -> Bool { self == written || self == .relation }
    }

    public struct Edge: Sendable, Hashable {
        public let reader: String
        public let writer: String

        public init(reader: String, writer: String) {
            self.reader = reader
            self.writer = writer
        }
    }

    public struct Step: Sendable {
        public let session: String
        public let sql: String
    }

    public struct Moment: Sendable {
        public var reads: [String: [Item]] = [:]
        public var writes: [String: [Item]] = [:]
        public var edges: Set<Edge> = []
        public var committed: Set<String> = []
        /// Marcada para cair: tem uma seta entrando e uma saindo, e a outra ponta confirmou.
        public var doomed: Set<String> = []
        public var failed: Set<String> = []
    }

    public let steps: [Step]
    public let moments: [Moment]

    /// - indexed: um índice em `turno`; só muda o terceiro caso.
    public init(_ story: Case, indexed: Bool) {
        let shifts = story == .otherShifts
        func read(_ session: String) -> (Step, [Item]) {
            let turn = session == "A" ? 1 : 400
            let sql = shifts ? "SELECT count(*) FROM turnos WHERE turno = \(turn) AND on_call" : "SELECT count(*) FROM on_call_shifts WHERE on_call"
            let items: [Item] = shifts && indexed ? [.row("Alice \(turn)"), .row("Bob \(turn)"), .leaf(session == "A" ? 1 : 2)] : [.relation]
            return (Step(session: session, sql: sql), items)
        }
        func leave(_ session: String) -> (Step, [Item]) {
            let name = session == "A" ? "Alice" : "Bob", turn = session == "A" ? 1 : 400
            return shifts
                ? (Step(session: session, sql: "UPDATE turnos SET on_call = false WHERE turno = \(turn) AND doctor = '\(name)'"), [.row("\(name) \(turn)")])
                : (Step(session: session, sql: "UPDATE on_call_shifts SET on_call = false WHERE doctor = '\(name)'"), [.row(name)])
        }
        var now = Moment(), steps: [Step] = [], moments: [Moment] = []
        func record(_ step: Step) {
            steps.append(step)
            moments.append(now)
        }
        for session in ["A", "B"] {
            let (step, items) = read(session)
            now.reads[session] = items
            record(step)
        }
        for session in story == .onlyOne ? ["B"] : ["A", "B"] {
            let (step, items) = leave(session)
            now.writes[session] = items
            let other = session == "A" ? "B" : "A"
            if (now.reads[other] ?? []).contains(where: { mark in items.contains { mark.covers($0) } }) { now.edges.insert(Edge(reader: other, writer: session)) }
            record(step)
        }
        for session in ["A", "B"] {
            if now.doomed.contains(session) {
                now.failed.insert(session)
            } else {
                now.committed.insert(session)
                let other = session == "A" ? "B" : "A"
                if !now.committed.contains(other), now.edges.contains(Edge(reader: other, writer: session)), now.edges.contains(Edge(reader: session, writer: other)) {
                    now.doomed.insert(other)
                }
            }
            record(Step(session: session, sql: "COMMIT"))
        }
        self.steps = steps
        self.moments = moments
    }
}
