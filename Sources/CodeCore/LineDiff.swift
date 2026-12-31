/// Two outputs aligned line by line: an extra line at the start doesn't make the others look wrong.
public struct LineDiff: Sendable, Hashable {
    /// The expected lines that didn't come, counted from zero.
    public let missing: Set<Int>
    /// The lines of the actual output with no counterpart in the expected one.
    public let extra: Set<Int>

    public init(expected: [String], got: [String]) {
        var missing: Set<Int> = [], extra: Set<Int> = []
        for change in got.difference(from: expected) {
            switch change {
            case .remove(let offset, _, _): missing.insert(offset)
            case .insert(let offset, _, _): extra.insert(offset)
            }
        }
        self.missing = missing
        self.extra = extra
    }
}
