/// `SELECT … WHERE hora BETWEEN 9 AND 14 FOR UPDATE` na sala 1, e outra sessão que chega no meio, no PostgreSQL e no InnoDB.
/// O PostgreSQL é conferido no servidor. O InnoDB segue o manual do MySQL 8.4 ("InnoDB Locking" e "Locks Set by
/// Different SQL Statements"): `REPEATABLE READ` trava cada linha lida e o vão antes dela, `READ COMMITTED` só a linha.
public struct GapStory: Sendable {
    public enum Engine: String, CaseIterable, Sendable { case postgres, innodb }
    public enum Level: String, CaseIterable, Sendable { case readCommitted, repeatableRead }

    public static let booked = [9, 11, 14]
    /// As horas que B pode escolher. As pontas ficam de fora: o que o InnoDB trava além delas depende da versão.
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
        let read = "SELECT … WHERE hora BETWEEN 9 AND 14 FOR UPDATE"
        script = LockScript(sessions: ["A", "B"], [
            .init("A", "BEGIN; " + read, .request(mine)),
            .init("B", taken ? "UPDATE reservas SET quem = 'Davi' WHERE sala = 1 AND hora = \(hour)" : "INSERT INTO reservas VALUES (1, \(hour), 'Davi')", .request([wanted], alone: true)),
            .init("A", read, .run),
            .init("A", "COMMIT", .end),
        ])
    }

    public static let gaps = [9..<11, 11..<14]
    public static func locksGaps(_ engine: Engine, _ level: Level) -> Bool { engine == .innodb && level == .repeatableRead }

    public var waits: Bool { script.moments[1].waiting["B"] != nil }
    /// As horas que existem na tabela no passo.
    public func rows(at step: Int) -> [Int] {
        let entered = !Self.booked.contains(hour) && (step == 3 || step >= 1 && !waits)
        return (Self.booked + (entered ? [hour] : [])).sorted()
    }
    /// O que A recebe ao repetir a leitura: em `REPEATABLE READ` o PostgreSQL usa o snapshot do primeiro comando.
    public var secondRead: [Int] { engine == .postgres && level == .repeatableRead ? Self.booked : rows(at: 2) }
}
