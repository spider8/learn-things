/// `SELECT … WHERE hour BETWEEN 9 AND 14 FOR UPDATE` on room 1, and another session that arrives
/// midway, in PostgreSQL and in InnoDB. PostgreSQL is checked in the server. InnoDB follows the
/// MySQL 8.4 manual ("InnoDB Locking" and "Locks Set by Different SQL Statements"): `REPEATABLE
/// READ` locks each row read and the gap before it, `READ COMMITTED` only the row.
public struct GapStory: Sendable {
    public enum Engine: String, CaseIterable, Sendable { case postgres, innodb }
    public enum Level: String, CaseIterable, Sendable { case readCommitted, repeatableRead }

    public static let booked = [9, 11, 14]
    /// The hours B can choose. The ends are left out: what InnoDB locks beyond them depends on the version.
    public static let hours = [10, 11, 12, 13]

    public let engine: Engine, level: Level, hour: Int
    public let script: LockScript

    public init(_ engine: Engine, _ level: Level, hour: Int) {
        self.engine = engine
        self.level = level
        self.hour = hour
        var mine = Self.booked.map { (object: "linha \($0)", mode: LockMode.row(.forUpdate)) }
        if Self.locksGaps(engine, level) { mine += Self.gaps.map { (object: "vão \($0.lowerBound)", mode: LockMode.table(.exclusive)) } }
        let taken = Self.booked.contains(hour)
        let wanted: (object: String, mode: LockMode) = taken ? ("linha \(hour)", .row(.forNoKeyUpdate))
            : ("vão \(Self.gaps.first { $0.contains(hour) }!.lowerBound)", .table(.share))
        let read = "SELECT … WHERE hour BETWEEN 9 AND 14 FOR UPDATE"
        script = LockScript(sessions: ["A", "B"], [
            .init("A", "BEGIN; " + read, .request(mine)),
            .init("B", taken ? "UPDATE bookings SET who = 'Davi' WHERE room = 1 AND hour = \(hour)" : "INSERT INTO bookings VALUES (1, \(hour), 'Davi')", .request([wanted], alone: true)),
            .init("A", read, .run),
            .init("A", "COMMIT", .end),
        ])
    }

    public static let gaps = [9..<11, 11..<14]
    public static func locksGaps(_ engine: Engine, _ level: Level) -> Bool { engine == .innodb && level == .repeatableRead }

    public var waits: Bool { script.moments[1].waiting["B"] != nil }
    /// The hours that exist in the table at the step.
    public func rows(at step: Int) -> [Int] {
        let entered = !Self.booked.contains(hour) && (step == 3 || step >= 1 && !waits)
        return (Self.booked + (entered ? [hour] : [])).sorted()
    }
    /// What A gets when repeating the read: in `REPEATABLE READ` PostgreSQL uses the snapshot of
    /// the first statement.
    public var secondRead: [Int] { engine == .postgres && level == .repeatableRead ? Self.booked : rows(at: 2) }
}
