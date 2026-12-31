import Foundation

/// The frame of a window function, computed as the manual defines it: the rows already in order,
/// the unit of the offset, the two bounds, and what `EXCLUDE` removes afterwards.
package struct FrameSketch: Equatable, Sendable {
    package enum Unit: String, CaseIterable, Sendable { case rows = "ROWS", range = "RANGE", groups = "GROUPS" }

    package enum Bound: Hashable, Sendable {
        case unboundedPreceding, preceding(Int), currentRow, following(Int), unboundedFollowing
    }

    package enum Exclude: String, CaseIterable, Sendable {
        case noOthers = "NO OTHERS", currentRow = "CURRENT ROW", group = "GROUP", ties = "TIES"
    }

    package enum Function: String, CaseIterable, Sendable { case sum, avg, firstValue = "first_value", lastValue = "last_value" }

    /// The `ORDER BY` value of each row, ascending, and what the function adds up. Integers: days and cents.
    package let keys: [Int]
    package let values: [Int]
    package var unit: Unit
    package var start: Bound
    package var end: Bound
    package var exclude: Exclude

    package init(keys: [Int], values: [Int]? = nil, unit: Unit = .rows, start: Bound = .preceding(1), end: Bound = .currentRow, exclude: Exclude = .noOthers) {
        self.keys = keys
        self.values = values ?? keys
        self.unit = unit
        self.start = start
        self.end = end
        self.exclude = exclude
    }

    /// The peer group of each row, starting at 0.
    package var groups: [Int] {
        var group = -1
        return keys.indices.map { i in
            if i == 0 || keys[i] != keys[i - 1] { group += 1 }
            return group
        }
    }

    /// The two bounds of the frame on the unit's scale: row position, value, or group. Nil is unbounded.
    package func limits(of row: Int) -> (from: Int?, to: Int?) {
        let here = position(row)
        func place(_ bound: Bound) -> Int? {
            switch bound {
            case .unboundedPreceding, .unboundedFollowing: nil
            case .preceding(let n): here - n
            case .currentRow: here
            case .following(let n): here + n
            }
        }
        return (place(start), place(end))
    }

    /// Where the row is on the unit's scale.
    package func position(_ row: Int) -> Int {
        switch unit {
        case .rows: row
        case .range: keys[row]
        case .groups: groups[row]
        }
    }

    /// The rows within the bounds, before `EXCLUDE`.
    package func bounded(_ row: Int) -> [Int] {
        let (from, to) = limits(of: row)
        return keys.indices.filter { position($0) >= from ?? .min && position($0) <= to ?? .max }
    }

    /// The rows the function sees.
    package func frame(of row: Int) -> [Int] {
        bounded(row).filter { other in
            switch exclude {
            case .noOthers: true
            case .currentRow: other != row
            case .group: keys[other] != keys[row]
            case .ties: other == row || keys[other] != keys[row]
            }
        }
    }

    /// The result for the row; nil is `NULL`, from an empty frame.
    package func result(_ function: Function, of row: Int) -> Double? {
        let seen = frame(of: row).map { Double(values[$0]) }
        return switch function {
        case .sum: seen.isEmpty ? nil : seen.reduce(0, +)
        case .avg: seen.isEmpty ? nil : seen.reduce(0, +) / Double(seen.count)
        case .firstValue: seen.first
        case .lastValue: seen.last
        }
    }

    /// The frame in SQL. - offset: how to write an offset (`1`, `interval '6 days'`).
    package func clause(offset: (Int) -> String = { "\($0)" }) -> String {
        func text(_ bound: Bound) -> String {
            switch bound {
            case .unboundedPreceding: "UNBOUNDED PRECEDING"
            case .preceding(let n): "\(offset(n)) PRECEDING"
            case .currentRow: "CURRENT ROW"
            case .following(let n): "\(offset(n)) FOLLOWING"
            case .unboundedFollowing: "UNBOUNDED FOLLOWING"
            }
        }
        return "\(unit.rawValue) BETWEEN \(text(start)) AND \(text(end))" + (exclude == .noOthers ? "" : " EXCLUDE \(exclude.rawValue)")
    }

    // MARK: The two examples of chapter 8

    /// `x` of example c08-x13.
    package static let ties = [1, 2, 2, 3, 5]

    /// The sales from January 4 to 19 in `c08.daily_sales`: the day of the month and the revenue in cents.
    package static let sales: [(day: Int, cents: Int)] = [
        (4, 359_174), (5, 18_706), (7, 637_054), (10, 52_876), (12, 118_128), (13, 14_900), (17, 84_506), (18, 905_808), (19, 365_208),
    ]
}
