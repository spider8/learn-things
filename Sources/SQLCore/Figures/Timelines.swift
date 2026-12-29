import Foundation

/// Dias contados desde 1º de janeiro de 2025, a data em que os históricos do capítulo 12 começam.
public enum CourseDay {
    public static func date(_ day: Int) -> Date { Date(timeIntervalSince1970: 1_735_689_600 + Double(day) * 86_400) }

    public static func iso(_ day: Int) -> String {
        date(day).formatted(Date.ISO8601FormatStyle(timeZone: .gmt).year().month().day())
    }
}

/// Um intervalo semiaberto de dias, sem fim quando `end` é nulo.
public struct DaySpan: Equatable, Hashable, Sendable {
    public let start: Double
    public let end: Double?

    public init(_ start: Double, _ end: Double? = nil) { (self.start, self.end) = (start, end) }

    public func contains(_ day: Double) -> Bool { day >= start && day < end ?? .infinity }

    public func overlap(_ other: DaySpan) -> DaySpan? {
        let from = max(start, other.start), to = min(end ?? .infinity, other.end ?? .infinity)
        return from < to ? DaySpan(from, to.isInfinite ? nil : to) : nil
    }
}

/// O salário do funcionário 8 nas duas dimensões de tempo (`salarios_bitemporal`).
public struct SalaryVersion: Identifiable, Equatable, Sendable {
    public let id: Int
    public let salary: Int
    /// Quando o salário vale, e quando o banco acreditou nisso.
    public let valid, known: DaySpan

    /// A correção chegou em 10 de março, às 9h, e vale desde 1º de fevereiro.
    public static let correction = 68 + 9.0 / 24
    private static let hired = 4 + 10.0 / 24

    public static let before = [SalaryVersion(id: 1, salary: 12_500, valid: DaySpan(0), known: DaySpan(hired))]
    public static let after = [
        SalaryVersion(id: 1, salary: 12_500, valid: DaySpan(0), known: DaySpan(hired, correction)),
        SalaryVersion(id: 2, salary: 12_500, valid: DaySpan(0, 31), known: DaySpan(correction)),
        SalaryVersion(id: 3, salary: 13_200, valid: DaySpan(31), known: DaySpan(correction)),
    ]
    /// A mesma correção numa tabela que só guarda a validade.
    public static let overwritten = [
        SalaryVersion(id: 2, salary: 12_500, valid: DaySpan(0, 31), known: DaySpan(-1000)),
        SalaryVersion(id: 3, salary: 13_200, valid: DaySpan(31), known: DaySpan(-1000)),
    ]

    public static func answer(_ rows: [SalaryVersion], on day: Double, asOf known: Double) -> SalaryVersion? {
        rows.first { $0.valid.contains(day) && $0.known.contains(known) }
    }
}

/// As vigências de preço de um produto (`precos_hist`), e o que as duas restrições temporais respondem.
public struct PriceHistory: Sendable {
    public struct Price: Equatable, Sendable { public let cents: Int, span: DaySpan }

    public let product: Int
    public let prices: [Price]

    public static let all = [
        PriceHistory(product: 1, prices: [Price(cents: 949_900, span: DaySpan(0, 90)), Price(cents: 919_900, span: DaySpan(90, 226)), Price(cents: 899_900, span: DaySpan(226))]),
        PriceHistory(product: 4, prices: [Price(cents: 13_990, span: DaySpan(0, 120)), Price(cents: 11_990, span: DaySpan(120, 151)), Price(cents: 12_990, span: DaySpan(151))]),
    ]

    public func price(on day: Double) -> Price? { prices.first { $0.span.contains(day) } }

    /// Os pedaços em que um preço novo valeria ao mesmo tempo que um já guardado: com algum, `23P01`.
    public func conflicts(_ span: DaySpan) -> [DaySpan] { prices.compactMap { $0.span.overlap(span) } }

    /// O pedaço do período que nenhuma vigência cobre: com algum, a FK temporal responde `23503`. As vigências são
    /// contíguas, e o buraco só pode estar antes da primeira.
    public func uncovered(_ span: DaySpan) -> DaySpan? { DaySpan(span.start, span.end).overlap(DaySpan(-10_000, prices[0].span.start)) }
}
