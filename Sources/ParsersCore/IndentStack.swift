import LearnCore

/// O algoritmo com que o lexer do Python tira INDENT e DEDENT dos recuos (The Python Language
/// Reference, 2.1.8): uma pilha de recuos que começa em 0 e só cresce.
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
        /// As fichas que nascem antes da linha.
        public let marks: [Mark]
        /// A pilha depois da linha.
        public let stack: [Int]
        /// O recuo não é nenhum dos que estão na pilha.
        public let isError: Bool
    }

    public static let sample = [
        Line(id: 0, text: "if x:", indent: 0), Line(id: 1, text: "a", indent: 4),
        Line(id: 2, text: "if y:", indent: 4), Line(id: 3, text: "b", indent: 8), Line(id: 4, text: "c", indent: 0),
    ]

    /// Uma leitura por linha, até a primeira que dá erro.
    public let readings: [Reading]
    /// Os DEDENT que o fim do arquivo emite, um por recuo ainda aberto.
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
