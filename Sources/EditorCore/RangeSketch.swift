/// `d` with a motion, from the `i` of `dois`: the figure of the three kinds of range.
public struct RangeExample: Equatable, Sendable {
    public enum Kind: String, Sendable { case exclusive, inclusive, linewise }

    public let motion: String
    public let kind: Kind
    public let edit: EditExample

    public var backward: Bool {
        guard case .chars(let start, let end) = edit.taken else { return false }
        return start.col < edit.cursor.col && end.col <= edit.cursor.col + 1
    }

    /// Whether the character under the cursor goes along.
    public var takesCursor: Bool { edit.taken?.contains(row: edit.cursor.row, col: edit.cursor.col) ?? false }

    private static let text = ["um dois tres", "mais uma"]

    private init(_ motion: String, _ kind: Kind, _ taken: Range<Int>, leaves after: String, landing: Int, register: String) {
        self.motion = motion
        self.kind = kind
        edit = EditExample("d" + motion, Self.text, .init(0, 5), to: [after, Self.text[1]], .init(0, landing),
                           taken: .chars(.init(0, taken.lowerBound), .init(0, taken.upperBound)), register: register)
    }

    private init(lines motion: String) {
        self.motion = motion
        kind = .linewise
        edit = EditExample("d" + motion, Self.text, .init(0, 5), to: [""], .init(0, 0), taken: .lines(0, 1), register: "um dois tres\nmais uma\n")
    }

    public static let all: [RangeExample] = [
        RangeExample("w", .exclusive, 5..<8, leaves: "um dotres", landing: 5, register: "is "),
        RangeExample("e", .inclusive, 5..<7, leaves: "um do tres", landing: 5, register: "is"),
        RangeExample("$", .inclusive, 5..<12, leaves: "um do", landing: 4, register: "is tres"),
        RangeExample("fr", .inclusive, 5..<10, leaves: "um does", landing: 5, register: "is tr"),
        RangeExample("b", .exclusive, 3..<5, leaves: "um is tres", landing: 3, register: "do"),
        RangeExample("ge", .inclusive, 1..<6, leaves: "us tres", landing: 1, register: "m doi"),
        RangeExample("Fu", .exclusive, 0..<5, leaves: "is tres", landing: 0, register: "um do"),
        RangeExample(lines: "j"),
    ]
}

/// A Vim exception, with the range the pure rule would give before it.
public struct RangeException: Equatable, Sendable {
    public let edit: EditExample
    /// Nil when the pure rule finds nothing.
    public let plain: TextSpan?

    public static let all: [RangeException] = [
        RangeException(edit: .cw, plain: .chars(.init(0, 3), .init(0, 8))),
        RangeException(edit: .dwAtLineEnd, plain: .chars(.init(0, 3), .init(1, 0))),
        RangeException(edit: .dbAtLineStart, plain: .chars(.init(0, 3), .init(1, 0))),
        RangeException(edit: .d3w, plain: .chars(.init(0, 2), .init(1, 4))),
        RangeException(edit: .dh, plain: nil),
        RangeException(edit: .dl, plain: nil),
    ]
}
