import Foundation

/// Dois instantes, um fuso, e as quatro respostas para "quantos dias entre eles". As do PostgreSQL são conferidas no
/// servidor; `DATEDIFF` e `TIMESTAMPDIFF` seguem a documentação do SQL Server e do MySQL.
package struct Midnights: Sendable {
    package enum Zone: String, CaseIterable, Sendable {
        case saoPaulo = "America/Sao_Paulo", utc = "UTC", tokyo = "Asia/Tokyo"
        /// Minutos à frente do UTC. Nenhum dos três muda de hora em novembro de 2025.
        package var offset: Int { switch self { case .saoPaulo: -180; case .utc: 0; case .tokyo: 540 } }
    }

    /// Minutos desde 2025-11-08 00:00 UTC. O pedido 215 foi feito às 21:55 de Brasília.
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
    /// As meias-noites do fuso, em minutos da mesma régua.
    package func midnights(in window: Range<Int>) -> [Int] { window.filter { ($0 + zone.offset) % 1440 == 0 } }
    package var crossed: Int { Self.day(end + zone.offset) - Self.day(start + zone.offset) }
    package var whole: Int { minutes / 1440 }

    /// A hora de parede: dia de novembro, hora e minuto.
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
