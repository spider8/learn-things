/// What a pipeline stage did with the lines it received.
public struct StageChange: Sendable, Hashable {
    public enum Kind: Sendable { case same, reordered, filtered, rewritten }

    public enum Row: Sendable, Hashable {
        case passed(String)
        case dropped(String)
        /// How many lines in a row were left out without showing.
        case gap(Int)
        /// How many passed and didn't fit.
        case more(Int)
    }

    public let kind: Kind
    public let entered: Int
    public let left: Int
    /// In a filter, the lines that passed among the ones that were dropped. Empty in the other
    /// cases, and when the lines are too long to fit in a stage.
    public let rows: [Row]

    private static let passedLimit = 8
    private static let droppedLimit = 2
    private static let byteLimit = 2_000

    public init(from input: String, to output: String) {
        let before = Self.lines(input), after = Self.lines(output)
        entered = before.count
        left = after.count
        if before == after {
            kind = .same
        } else if before.count == after.count, before.sorted() == after.sorted() {
            kind = .reordered
        } else if !after.isEmpty, let passed = Self.passed(before, after) {
            kind = .filtered
            rows = Self.rows(before, passed)
            return
        } else {
            kind = .rewritten
        }
        rows = []
    }

    private static func lines(_ text: String) -> [Substring] {
        var lines = text.split(separator: "\n", omittingEmptySubsequences: false)
        if lines.last?.isEmpty == true { lines.removeLast() }
        return lines
    }

    /// Which lines passed, if what came out is what went in with a few removed, in the same order.
    private static func passed(_ before: [Substring], _ after: [Substring]) -> [Bool]? {
        var next = 0
        let passed = before.map { line in
            guard next < after.count, line == after[next] else { return false }
            next += 1
            return true
        }
        return next == after.count ? passed : nil
    }

    private static func rows(_ before: [Substring], _ passed: [Bool]) -> [Row] {
        var rows: [Row] = [], shown = 0, bytes = 0, at = 0
        while at < before.count {
            if passed[at] {
                if shown == passedLimit { break }
                rows.append(.passed(String(before[at])))
                bytes += before[at].utf8.count
                shown += 1
                at += 1
            } else {
                let end = passed[at...].firstIndex(of: true) ?? before.count
                // Hiding a single line would take the same space as the line.
                let visible = end - at <= droppedLimit + 1 ? end : at + droppedLimit
                for line in before[at..<visible] {
                    rows.append(.dropped(String(line)))
                    bytes += line.utf8.count
                }
                if visible < end { rows.append(.gap(end - visible)) }
                at = end
            }
            if bytes > byteLimit { return [] }
        }
        let hidden = passed[at...].count { $0 }
        if hidden > 0 { rows.append(.more(hidden)) }
        return rows
    }
}
