/// Os dois jeitos de atualizar a `mv_daily_sales` do capítulo de views, com alguém querendo ler no meio.
public struct RefreshStory: Sendable {
    public enum Mode: String, CaseIterable, Sendable { case swap, concurrently }

    /// Uma quantidade de vendas alteradas antes do refresh, e o que o modo concorrente fez com ela. Medido no servidor.
    public struct Change: Sendable, Hashable {
        public let sales: Int
        /// Linhas da MV que mudaram: cada uma é um `DELETE` e um `INSERT`.
        public let rows: Int
        /// O tamanho do arquivo depois do concorrente, em páginas.
        public let pages: Int
    }

    public static let rows = 7_300, pages = 64
    public static let changes = [Change(sales: 100, rows: 100, pages: 64), .init(sales: 2_000, rows: 2_000, pages: 77), .init(sales: 80_000, rows: 7_300, pages: 123)]

    public let script: LockScript

    /// - view: o nome do objeto no idioma da tela.
    public init(_ mode: Mode, view: String) {
        let read = "SELECT revenue FROM mv_daily_sales WHERE …"
        let lock = LockMode.table(mode == .swap ? .accessExclusive : .exclusive)
        var steps: [LockScript.Step] = [
            .init("A", "BEGIN; REFRESH MATERIALIZED VIEW\(mode == .swap ? "" : " CONCURRENTLY") mv_daily_sales", .request([(view, lock)])),
            .init("B", read, .request([(view, .table(.accessShare))], alone: true)),
            .init("A", "COMMIT", .end),
        ]
        if mode == .concurrently { steps.append(.init("B", read, .request([(view, .table(.accessShare))], alone: true))) }
        script = LockScript(sessions: ["A", "B"], steps)
    }

    /// Se o conteúdo que B lê já é o do refresh, no passo em que ela recebe a resposta.
    public func readsNew(at step: Int) -> Bool { step >= 2 }
}
