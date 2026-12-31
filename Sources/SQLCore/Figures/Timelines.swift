import Foundation

/// Days counted since January 1, 2025, the date the histories of chapter 12 start.
public enum CourseDay {
    public static func date(_ day: Int) -> Date { Date(timeIntervalSince1970: 1_735_689_600 + Double(day) * 86_400) }

    public static func iso(_ day: Int) -> String {
        date(day).formatted(Date.ISO8601FormatStyle(timeZone: .gmt).year().month().day())
    }
}

/// A half-open interval of days, with no end when `end` is nil.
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

/// Employee 8's salary in the two time dimensions (`salaries_bitemporal`).
public struct SalaryVersion: Identifiable, Equatable, Sendable {
    public let id: Int
    public let salary: Int
    /// When the salary applies, and when the database believed it.
    public let valid, known: DaySpan

    /// The correction arrived on March 10, at 9 a.m., and applies since February 1.
    public static let correction = 68 + 9.0 / 24
    private static let hired = 4 + 10.0 / 24

    public static let before = [SalaryVersion(id: 1, salary: 12_500, valid: DaySpan(0), known: DaySpan(hired))]
    public static let after = [
        SalaryVersion(id: 1, salary: 12_500, valid: DaySpan(0), known: DaySpan(hired, correction)),
        SalaryVersion(id: 2, salary: 12_500, valid: DaySpan(0, 31), known: DaySpan(correction)),
        SalaryVersion(id: 3, salary: 13_200, valid: DaySpan(31), known: DaySpan(correction)),
    ]
    /// The same correction in a table that only keeps validity.
    public static let overwritten = [
        SalaryVersion(id: 2, salary: 12_500, valid: DaySpan(0, 31), known: DaySpan(-1000)),
        SalaryVersion(id: 3, salary: 13_200, valid: DaySpan(31), known: DaySpan(-1000)),
    ]

    public static func answer(_ rows: [SalaryVersion], on day: Double, asOf known: Double) -> SalaryVersion? {
        rows.first { $0.valid.contains(day) && $0.known.contains(known) }
    }
}

/// The price validity periods of a product (`price_hist`), and what the two temporal constraints answer.
public struct PriceHistory: Sendable {
    public struct Price: Equatable, Sendable { public let cents: Int, span: DaySpan }

    public let product: Int
    public let prices: [Price]

    public static let all = [
        PriceHistory(product: 1, prices: [Price(cents: 949_900, span: DaySpan(0, 90)), Price(cents: 919_900, span: DaySpan(90, 226)), Price(cents: 899_900, span: DaySpan(226))]),
        PriceHistory(product: 4, prices: [Price(cents: 13_990, span: DaySpan(0, 120)), Price(cents: 11_990, span: DaySpan(120, 151)), Price(cents: 12_990, span: DaySpan(151))]),
    ]

    public func price(on day: Double) -> Price? { prices.first { $0.span.contains(day) } }

    /// The parts where a new price would apply at the same time as one already stored: with any, `23P01`.
    public func conflicts(_ span: DaySpan) -> [DaySpan] { prices.compactMap { $0.span.overlap(span) } }

    /// The part of the period that no validity period covers: with any, the temporal FK answers
    /// `23503`. The periods are contiguous, and the gap can only be before the first.
    public func uncovered(_ span: DaySpan) -> DaySpan? { DaySpan(span.start, span.end).overlap(DaySpan(-10_000, prices[0].span.start)) }
}
