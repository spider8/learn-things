import LearnCore

/// The algorithm Python's lexer uses to get INDENT and DEDENT out of the indentation (The Python
/// Language Reference, 2.1.8): a stack of indentation levels that starts at 0 and only grows.
public struct IndentStack: Sendable {
    public struct Line: Sendable, Hashable, Identifiable {
        public let id: Int
        public let text: String
        public var indent: Int

        public init(id: Int, text: String, indent: Int) {
            self.id = id
            self.text = text
            self.indent = indent
        }
    }

    public enum Mark: String, Sendable { case indent = "INDENT", dedent = "DEDENT" }

    public struct Reading: Sendable, Hashable {
        /// The tokens born before the line.
        public let marks: [Mark]
        /// The stack after the line.
        public let stack: [Int]
        /// The indentation is none of those on the stack.
        public let isError: Bool
    }

    public static let sample = [
        Line(id: 0, text: "if x:", indent: 0), Line(id: 1, text: "a", indent: 4),
        Line(id: 2, text: "if y:", indent: 4), Line(id: 3, text: "b", indent: 8), Line(id: 4, text: "c", indent: 0),
    ]

    /// One reading per line, up to the first one that fails.
    public let readings: [Reading]
    /// The DEDENTs the end of file emits, one per indentation still open.
    public let atEnd: Int

    public init(_ lines: [Line]) {
        var stack = [0]
        var readings: [Reading] = []
        for line in lines {
            var marks: [Mark] = []
            if line.indent > stack[stack.count - 1] {
                stack.append(line.indent)
                marks.append(.indent)
            }
            while line.indent < stack[stack.count - 1] {
                stack.removeLast()
                marks.append(.dedent)
            }
            let isError = line.indent != stack[stack.count - 1]
            readings.append(Reading(marks: marks, stack: stack, isError: isError))
            if isError { break }
        }
        self.readings = readings
        atEnd = readings.last?.isError == true ? 0 : stack.count - 1
    }
}
