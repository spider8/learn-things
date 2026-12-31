/// The two ways of refreshing the `mv_daily_sales` of the views chapter, with someone wanting to
/// read in the middle.
public struct RefreshStory: Sendable {
    public enum Mode: String, CaseIterable, Sendable { case swap, concurrently }

    /// A number of sales changed before the refresh, and what the concurrent mode did with it.
    /// Measured in the server.
    public struct Change: Sendable, Hashable {
        public let sales: Int
        /// MV rows that changed: each one is a `DELETE` and an `INSERT`.
        public let rows: Int
        /// The file size after the concurrent one, in pages.
        public let pages: Int
    }

    public static let rows = 7_300, pages = 64
    public static let changes = [Change(sales: 100, rows: 100, pages: 64), .init(sales: 2_000, rows: 2_000, pages: 77), .init(sales: 80_000, rows: 7_300, pages: 123)]

    public let script: LockScript

    /// - view: the name of the object in the interface language.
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

    /// Whether the content B reads is already that of the refresh, at the step where it receives the answer.
    public func readsNew(at step: Int) -> Bool { step >= 2 }
}
