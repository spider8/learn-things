import Foundation

/// Two instants, a time zone, and the four answers to "how many days between them". PostgreSQL's
/// are checked in the server; `DATEDIFF` and `TIMESTAMPDIFF` follow the SQL Server and MySQL
/// documentation.
package struct Midnights: Sendable {
    package enum Zone: String, CaseIterable, Sendable {
        case saoPaulo = "America/Sao_Paulo", utc = "UTC", tokyo = "Asia/Tokyo"
        /// Minutes ahead of UTC. None of the three changes its clocks in November 2025.
        package var offset: Int { switch self { case .saoPaulo: -180; case .utc: 0; case .tokyo: 540 } }
    }

    /// Minutes since 2025-11-08 00:00 UTC. Order 215 was placed at 21:55 Brasília time.
    package static let order = 24 * 60 + 55
    package static let span = 130

    package let start: Int, minutes: Int, zone: Zone
    package init(start: Int = order, minutes: Int = span, zone: Zone) {
        self.start = start
        self.minutes = minutes
        self.zone = zone
    }

    private static func day(_ minute: Int) -> Int { Int((Double(minute) / 1440).rounded(.down)) }
    package var end: Int { start + minutes }
    /// The midnights of the time zone, in minutes on the same scale.
    package func midnights(in window: Range<Int>) -> [Int] { window.filter { ($0 + zone.offset) % 1440 == 0 } }
    package var crossed: Int { Self.day(end + zone.offset) - Self.day(start + zone.offset) }
    package var whole: Int { minutes / 1440 }

    /// The wall-clock time: day of November, hour, and minute.
    package func wall(_ minute: Int) -> (day: Int, clock: String) {
        let local = minute + zone.offset, day = Self.day(local), rest = local - day * 1440
        return (8 + day, String(format: "%02d:%02d", rest / 60, rest % 60))
    }
    package var interval: String {
        let rest = minutes % 1440, clock = String(format: "%02d:%02d:00", rest / 60, rest % 60)
        let days = whole == 1 ? "1 day" : "\(whole) days"
        return whole == 0 ? clock : rest == 0 ? days : "\(days) \(clock)"
    }
}
