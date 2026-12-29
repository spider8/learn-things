/// Uma migração que chega a uma tabela em uso, e três pedidos da aplicação atrás dela.
public struct LockQueueStory: Sendable {
    public enum Migration: String, CaseIterable, Sendable {
        case addColumn, createIndex, concurrently, validate

        public var sql: String {
            switch self {
            case .addColumn: "ALTER TABLE pedidos ADD COLUMN canal text"
            case .createIndex: "CREATE INDEX ON pedidos (status)"
            case .concurrently: "CREATE INDEX CONCURRENTLY ON pedidos (status)"
            case .validate: "ALTER TABLE pedidos VALIDATE CONSTRAINT canal_nn"
            }
        }

        public var mode: TableLock {
            switch self {
            case .addColumn: .accessExclusive
            case .createIndex: .share
            case .concurrently, .validate: .shareUpdateExclusive
            }
        }

        /// Quanto o comando leva depois de ter a trava, em segundos: um valor de exemplo.
        public var work: Double {
            switch self {
            case .addColumn: 0.005
            case .createIndex, .validate: 300
            case .concurrently: 480
            }
        }
    }

    public enum Opened: String, CaseIterable, Sendable {
        case report, update

        public var sql: String {
            switch self {
            case .report: "BEGIN; SELECT count(*) FROM pedidos"
            case .update: "BEGIN; UPDATE pedidos SET canal = 'app' WHERE id = 1"
            }
        }

        public var mode: TableLock { self == .report ? .accessShare : .rowExclusive }
    }

    /// Quando A termina, contado do pedido da migração.
    public static let ends = 1_200.0
    public static let timeout = 2.0
    /// Os três pedidos da aplicação.
    public static let app = ["C", "D", "E"]

    public let script: LockScript
    /// A hora de cada passo, em segundos desde o pedido da migração.
    public let seconds: [Double]

    /// - table, transaction: os nomes dos dois objetos no idioma da tela.
    public init(_ migration: Migration, opened: Opened, limited: Bool, table: String, transaction: String) {
        // O CONCURRENTLY pega a trava da tabela na hora e depois espera, no lock manager, as transações
        // que estavam escrevendo nela.
        let waitsForWriter = migration == .concurrently && opened == .update
        var first: [(object: String, mode: LockMode)] = [(table, .table(opened.mode))]
        var asked: [(object: String, mode: LockMode)] = [(table, .table(migration.mode))]
        if waitsForWriter {
            first.append((transaction, .table(.exclusive)))
            asked.append((transaction, .table(.share)))
        }
        var steps: [LockScript.Step] = [
            .init("A", opened.sql, .request(first)),
            .init("B", migration.sql, .request(asked)),
            .init("C", "SELECT * FROM pedidos WHERE id = 7", .request([(table, .table(.accessShare))], alone: true)),
            .init("D", "UPDATE pedidos SET status = 'pago' WHERE id = 7", .request([(table, .table(.rowExclusive))], alone: true)),
            .init("E", "SELECT * FROM pedidos WHERE id = 8", .request([(table, .table(.accessShare))], alone: true)),
        ]
        var seconds = [-600, 0, 0.5, 1, 1.5]
        let waits = LockScript(sessions: ["A", "B", "C", "D", "E"], steps).moments[1].waiting["B"] != nil
        if waits, limited {
            steps.append(.init("B", migration.sql, .fail("55P03", aborts: true)))
            seconds.append(Self.timeout)
        } else {
            if waits {
                steps.append(.init("A", "COMMIT", .end))
                seconds.append(Self.ends)
            }
            steps.append(.init("B", migration.sql, .end))
            seconds.append((waits ? Self.ends : 0) + migration.work)
        }
        script = LockScript(sessions: ["A", "B", "C", "D", "E"], steps)
        self.seconds = seconds
    }

    /// Há quanto tempo a aplicação tem alguém parado, no passo: do primeiro que esperou até agora, ou até
    /// o último entrar.
    public func stalled(at step: Int) -> Double {
        guard let first = (0...step).first(where: { !stuck(at: $0).isEmpty }) else { return 0 }
        let last = (first...step).first { stuck(at: $0).isEmpty } ?? step
        return seconds[last] - seconds[first]
    }

    /// Quais pedidos da aplicação esperam no passo.
    public func stuck(at step: Int) -> [String] { Self.app.filter { script.moments[step].waiting[$0] != nil } }
}
