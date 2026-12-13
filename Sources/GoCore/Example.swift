import Foundation
import LearnCore

/// Um bloco de código de um capítulo. A linha de abertura diz o que fazer com ele, e linhas que
/// começam com `# ` rodam mas não aparecem (como no mdBook).
///
/// Um exemplo não precisa de `package` nem de `import`: o app acrescenta `package main` e os
/// pacotes da biblioteca padrão que o código usa, na mesma linha do começo, para os números de
/// linha dos erros baterem com os do bloco. Sem `func main`, os comandos vão dentro de uma.
public struct CodeExample: Sendable, Hashable {
    public enum Mode: Sendable, Hashable {
        /// Compila e roda.
        case run
        /// Compila, mas o erro de compilação é o ponto do exemplo.
        case compileFail
        /// Só para ler: pedaço solto, saída de terminal, pseudocódigo.
        case display
    }

    public let mode: Mode
    /// O que aparece na página.
    public let display: String
    /// O que vai para o compilador, num `main.go` completo.
    public let source: String
    /// O que o app pôs antes do código na primeira linha de `source`.
    let header: String
    /// Para cada linha de `source`, a linha de `display` de onde ela veio (contando do zero), ou
    /// nil para as linhas que o app escreveu e as escondidas com `# `.
    let shownLine: [Int?]
    /// O programa completo e formatado, para abrir no Rascunho.
    public let editable: String
    public let language: String
    /// O exemplo termina em pânico de propósito (`go,should_panic`).
    public let panics: Bool
    /// O exemplo existe para mostrar um aviso do `go vet` (`go,aviso`).
    public let warns: Bool
    /// Um trecho do primeiro erro que o exemplo precisa dar: `go,compile_fail,erro:declared and not used`.
    public let expectedError: String?

    /// `info` é o que vem depois das crases: `go`, `go,compile_fail`, `go,should_panic`,
    /// `go,aviso`, `go,ignore`, `text`.
    public init(info: String, body: String) {
        let tags = info.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }
        let lower = tags.map { $0.lowercased() }
        language = lower.first ?? ""
        panics = lower.contains("should_panic")
        warns = lower.contains("aviso")
        expectedError = tags.first { $0.lowercased().hasPrefix("erro:") }.map { String($0.dropFirst(5)) }
        let isGo = language == "go"
        if !isGo || lower.contains("ignore") || lower.contains("no_run") {
            mode = .display
        } else if lower.contains("compile_fail") || expectedError != nil {
            mode = .compileFail
        } else {
            mode = .run
        }

        let lines = body.components(separatedBy: "\n")
        guard isGo else {
            display = body
            source = body
            header = ""
            editable = body
            shownLine = []
            return
        }
        display = lines.filter { !Self.isHidden($0) }.joined(separator: "\n")
        let code = lines.map { line -> String in
            let trimmed = line.drop { $0 == " " || $0 == "\t" }
            if trimmed == "#" { return "" }
            if trimmed.hasPrefix("# ") { return String(line.prefix(line.count - trimmed.count)) + trimmed.dropFirst(2) }
            return line
        }.joined(separator: "\n")
        let assembled = Self.assemble(code)
        (source, header, editable) = (assembled.source, assembled.header, assembled.editable)
        var shown: [Int?] = []
        var visible = 0
        for line in lines {
            shown.append(Self.isHidden(line) ? nil : visible)
            if !Self.isHidden(line) { visible += 1 }
        }
        shownLine = assembled.origin.map { $0.flatMap { shown[$0] } }
    }

    public var runnable: Bool { mode != .display }

    static func isHidden(_ line: String) -> Bool {
        let trimmed = line.drop { $0 == " " || $0 == "\t" }
        return trimmed == "#" || trimmed.hasPrefix("# ")
    }

    /// Os pacotes que um exemplo pode usar sem `import`, pelo nome com que aparecem no código.
    static let knownPackages: [String: String] = [
        "fmt": "fmt", "strings": "strings", "strconv": "strconv", "errors": "errors", "time": "time",
        "sync": "sync", "os": "os", "sort": "sort", "slices": "slices", "maps": "maps", "math": "math",
        "unicode": "unicode", "utf8": "unicode/utf8", "unsafe": "unsafe", "rand": "math/rand/v2",
        "bytes": "bytes", "bufio": "bufio", "io": "io", "atomic": "sync/atomic", "context": "context",
        "reflect": "reflect", "cmp": "cmp", "iter": "iter",
    ]

    /// Um arquivo `package main` completo a partir do código de um bloco.
    public static func program(_ code: String) -> String { assemble(code).source }

    typealias Assembled = (source: String, header: String, editable: String, origin: [Int?])

    /// O programa de um bloco em duas formas. `source` vai para o compilador: o cabeçalho
    /// (`header`) fica na mesma linha do começo, para os números de linha dos erros baterem com
    /// os do bloco. `editable` é o mesmo programa escrito como uma pessoa escreveria, para o
    /// Rascunho.
    ///
    /// Sem `func main`, os comandos soltos vão dentro de uma, no lugar em que estão. Funções e
    /// tipos declarados no meio deles não podem ficar dentro do `main` (um método, por exemplo,
    /// só existe no nível do pacote): vão para depois dele, e só essas linhas mudam de número.
    /// `origin` diz, para cada linha de `source`, de que linha de `code` ela veio.
    static func assemble(_ code: String) -> Assembled {
        let code = code.trimmingSuffixNewline
        let blanked = withoutCommentsAndStrings(code)
        let lines = code.components(separatedBy: "\n")
        let same: [Int?] = Array(lines.indices)
        if blanked.range(of: #"(?m)^package\s"#, options: .regularExpression) != nil {
            return (code + "\n", "", code + "\n", same)
        }
        let imports = knownPackages.keys.filter { name in
            blanked.range(of: #"(?<![\w.])\#(name)\."#, options: .regularExpression) != nil
        }.map { knownPackages[$0]! }.sorted()
        var header = "package main; "
        if !imports.isEmpty { header += "import (" + imports.map { "\"\($0)\"" }.joined(separator: "; ") + "); " }
        var editableHeader = "package main\n\n"
        switch imports.count {
        case 0: break
        case 1: editableHeader += "import \"\(imports[0])\"\n\n"
        default: editableHeader += "import (\n" + imports.map { "\t\"\($0)\"\n" }.joined() + ")\n\n"
        }

        let plain = blanked.components(separatedBy: "\n")
        if plain.contains(where: { $0.range(of: #"^func\s+main\s*\("#, options: .regularExpression) != nil }) {
            return (header + code + "\n", header, editableHeader + code + "\n", same)
        }
        // Marca as linhas que pertencem a uma declaração de função, de tipo ou de constante. As
        // constantes saem do main junto com as funções, que podem usá-las (um enum com `String`).
        var declaration = [Bool](repeating: false, count: lines.count)
        var depth = 0
        for (i, line) in plain.enumerated() {
            let opens = depth > 0 || line.range(of: #"^(func|type|const)\s"#, options: .regularExpression) != nil
            guard opens else { continue }
            declaration[i] = true
            for c in line {
                if c == "{" || c == "(" { depth += 1 }
                if c == "}" || c == ")" { depth -= 1 }
            }
            depth = max(depth, 0)
        }
        let onlyDeclarations = plain.indices.allSatisfy {
            declaration[$0] || plain[$0].allSatisfy(\.isWhitespace)
                || plain[$0].range(of: #"^(var|const)\b|^\s|^[)}]"#, options: .regularExpression) != nil
        }
        if onlyDeclarations {
            // Só declarações: compila e roda um main vazio.
            return (header + code + "\nfunc main() {}\n", header, editableHeader + code + "\n\nfunc main() {}\n", same + [nil])
        }
        let body = lines.indices.map { declaration[$0] ? "" : lines[$0] }.joined(separator: "\n").trimmingSuffixNewline
        let moved = lines.indices.filter { declaration[$0] }.map { lines[$0] }.joined(separator: "\n")
        header += "func main() { "
        let source = header + body + "\n}\n" + (moved.isEmpty ? "" : moved + "\n")
        let origin = same + [nil] + lines.indices.filter { declaration[$0] }

        // No Rascunho: declarações primeiro, separadas por uma linha em branco, e o main recuado.
        var groups: [String] = []
        for i in lines.indices where declaration[i] {
            if i > 0, declaration[i - 1], !groups.isEmpty { groups[groups.count - 1] += "\n" + lines[i] } else { groups.append(lines[i]) }
        }
        let mainLines = lines.indices.filter { !declaration[$0] }.map { lines[$0] }
            .drop { $0.allSatisfy(\.isWhitespace) }
            .map { $0.isEmpty ? $0 : "\t" + $0 }
        let main = "func main() {\n" + mainLines.joined(separator: "\n").trimmingSuffixNewline + "\n}"
        return (source, header, editableHeader + (groups + [main]).joined(separator: "\n\n") + "\n", origin)
    }

    /// Os erros e o pânico de um exemplo vistos como estão no bloco: sem o cabeçalho que o app
    /// pôs na primeira linha, e com o trecho apontado tirado do código que aparece.
    public func localize(_ outcome: RunOutcome) -> RunOutcome {
        guard !shownLine.isEmpty else { return outcome }
        let width = header.utf8.count
        // A linha do bloco, e a coluna sem o cabeçalho, de uma linha:coluna de `main.go`.
        func shown(_ line: Int, _ column: Int?) -> (line: Int, column: Int?)? {
            guard line >= 1, line <= shownLine.count, let shown = shownLine[line - 1] else { return nil }
            return (shown + 1, line == 1 ? column.map { max($0 - width, 1) } : column)
        }
        let diagnostics = outcome.diagnostics.map { d -> Diagnostic in
            guard let line = d.line, d.file == "main.go", let place = shown(line, d.column) else { return d }
            return Diagnostic(id: d.id, level: d.level, source: d.source, message: d.message, file: d.file,
                              line: place.line, column: place.column,
                              rendered: Diagnostic.snippet(display, line: place.line, column: place.column) ?? d.rendered)
        }
        var panic = outcome.panic
        if let p = panic, let location = p.location, location.file == "main.go",
           let place = shown(location.line, location.column) {
            panic = RunOutcome.Panic(message: p.message,
                                     location: SourceLocation(file: location.file, line: place.line, column: place.column),
                                     fatal: p.fatal)
        }
        return RunOutcome(diagnostics: diagnostics, process: outcome.process, compileTime: outcome.compileTime,
                          panic: panic)
    }

    /// O código com comentários e textos trocados por espaços, mantendo as quebras de linha.
    static func withoutCommentsAndStrings(_ code: String) -> String {
        var units = Array(code.utf16)
        for span in Highlighter.go(code) where span.kind == .comment || span.kind == .string {
            for i in span.range.location..<min(units.count, NSMaxRange(span.range)) where units[i] != 0x0A {
                units[i] = 0x20
            }
        }
        return String(decoding: units, as: UTF16.self)
    }

    /// Os blocos cercados por crases de um texto em Markdown, na ordem.
    public static func all(in markdown: String) -> [CodeExample] {
        var out: [CodeExample] = []
        var open: (info: String, lines: [String])?
        for line in markdown.components(separatedBy: "\n") {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            if var block = open {
                if trimmed.hasPrefix("```") {
                    out.append(CodeExample(info: block.info, body: block.lines.joined(separator: "\n")))
                    open = nil
                } else {
                    block.lines.append(line)
                    open = block
                }
            } else if trimmed.hasPrefix("```") {
                open = (String(trimmed.dropFirst(3)).trimmingCharacters(in: .whitespaces), [])
            }
        }
        return out
    }
}

private extension String {
    var trimmingSuffixNewline: String { hasSuffix("\n") ? String(dropLast()) : self }
}
