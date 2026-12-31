import Foundation
import LearnCore

/// A program and the `go build` stage at which it stops.
package enum BuildPipeline: CaseIterable, Sendable {
    case right, brace, unused, extraImport

    /// How many stages it passes: syntax, names and types, machine code, linking.
    package var passed: Int {
        switch self {
        case .right: 4
        case .brace: 0
        case .unused, .extraImport: 1
        }
    }

    package var message: String? {
        switch self {
        case .right: nil
        case .brace: "syntax error: unexpected semicolon or newline before {"
        case .unused: "declared and not used: total"
        case .extraImport: "\"os\" imported and not used"
        }
    }

    /// The line the compiler complains about.
    package var line: Int? {
        switch self {
        case .right: nil
        case .brace, .unused: 6
        case .extraImport: 5
        }
    }

    package func program(_ lang: AppLanguage) -> CheckedProgram {
        let hello = lang.t("Hello!", "Olá!")
        let code = switch self {
        case .right: "package main\n\nimport \"fmt\"\n\nfunc main() {\n\tfmt.Println(\"\(hello)\")\n}"
        case .brace: "package main\n\nimport \"fmt\"\n\nfunc main()\n{\n\tfmt.Println(\"\(hello)\")\n}"
        case .unused: "package main\n\nimport \"fmt\"\n\nfunc main() {\n\ttotal := 10\n\tfmt.Println(\"\(hello)\")\n}"
        case .extraImport: "package main\n\nimport (\n\t\"fmt\"\n\t\"os\"\n)\n\nfunc main() {\n\tfmt.Println(\"\(hello)\")\n}"
        }
        return CheckedProgram(code, output: self == .right ? hello : "", failure: message)
    }

    /// What the correct program's executable holds, in bytes, measured with `go tool nm -size` on
    /// Go 1.27 for Mac with Apple silicon. `main` is 112 bytes.
    package static let mine = 112
    package static let runtime = 470_656
    package static let packages = 162_528
    package static let symbols = 2_429_746 - 1_587_714
    package static let total = 2_429_746
    package static let tables = total - symbols - mine - runtime - packages
}

/// A snippet with the semicolons Go inserts on its own.
package enum SemicolonSketch: CaseIterable, Sendable {
    case brace, elseBelow, comma

    package func program(fixed: Bool, _ lang: AppLanguage) -> CheckedProgram {
        let yes = lang.t("yes", "sim"), no = lang.t("no", "não")
        switch self {
        case .brace:
            return CheckedProgram(fixed ? "func main() {\n\tfmt.Println(\"\(yes)\")\n}" : "func main()\n{\n\tfmt.Println(\"\(yes)\")\n}",
                                 setup: "package main\n\nimport \"fmt\"\n", output: fixed ? yes : "", failure: fixed ? nil : "unexpected semicolon or newline before {")
        case .elseBelow:
            return CheckedProgram("if n > 0 {\n\tfmt.Println(\"\(yes)\")\n}\(fixed ? " " : "\n")else {\n\tfmt.Println(\"\(no)\")\n}",
                                 setup: "n := 1", output: fixed ? yes : "", failure: fixed ? nil : "unexpected keyword else")
        case .comma:
            return CheckedProgram("fmt.Println(\n\t\"\(yes)\",\n\t\"\(no)\"\(fixed ? "," : "")\n)", output: fixed ? "\(yes) \(no)" : "", failure: fixed ? nil : "unexpected newline in argument list")
        }
    }

    /// The line, counting from 1, whose semicolon breaks the program.
    package var broken: Int {
        switch self {
        case .brace: 1
        case .elseBelow, .comma: 3
        }
    }

    /// Each line's last symbol, when it calls for a semicolon; nil when it doesn't.
    package static func triggers(in code: String) -> [String?] { code.components(separatedBy: "\n").map(trigger) }

    /// The rule of the Go specification, in *Semicolons*, applied to a line without a comment.
    static func trigger(_ line: String) -> String? {
        let line = line.trimmingCharacters(in: .whitespaces)
        if let word = line.firstMatch(of: /[A-Za-z_][A-Za-z_0-9]*$/) {
            let word = String(word.0)
            return !keywords.contains(word) || enders.contains(word) ? word : nil
        }
        if let literal = line.firstMatch(of: /("[^"]*"|'[^']*'|[0-9][0-9.]*)$/) { return String(literal.0) }
        return ["++", "--", ")", "]", "}"].first(where: line.hasSuffix)
    }

    private static let enders: Set = ["break", "continue", "fallthrough", "return"]
    private static let keywords: Set = [
        "break", "case", "chan", "const", "continue", "default", "defer", "else", "fallthrough", "for", "func", "go", "goto",
        "if", "import", "interface", "map", "package", "range", "return", "select", "struct", "switch", "type", "var",
    ]
}
