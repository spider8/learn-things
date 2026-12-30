import CodeCore
import Foundation
import LearnCore

/// O curso de Go para o motor comum: arquivos `.go`, testes num `main_test.go`, o realce, o
/// glossário de erros e pânicos, e os exemplos de capítulo sem `package` nem `import`.
public struct GoLanguage: CodeLanguage {
    public init() {}

    public var format: CourseFormat {
        CourseFormat(course: .go, fileExtension: "go", testsFile: "main_test.go", testsAreCode: true, parseTests: Self.parseTests)
    }

    public var editing: EditingStyle {
        EditingStyle(indent: "\t", lineComment: "//", openers: ["{", "(", "["], splitsPairs: true, indentsByLevel: true)
    }

    public var codeTags: Set<String> { ["go"] }

    public func exampleFile(in language: AppLanguage) -> String { "main.go" }

    public func highlight(_ code: String) -> [HighlightSpan] { Highlighter.go(code) }

    public func kindLabel(_ kind: Exercise.Kind, in language: AppLanguage) -> String {
        switch kind {
        case .fix: language.t("Make it compile", "Faça compilar")
        case .write: language.t("Implement", "Implemente")
        case .predict: language.t("Predict", "Preveja")
        case .refactor: language.t("Refactor", "Refatore")
        }
    }

    /// O erro do compilador leva o lugar (`dobro.go:6`); o do `go vet`, o nome dele.
    public func heading(for diagnostic: Diagnostic, in language: AppLanguage) -> String {
        let place = diagnostic.line.map { "\(diagnostic.file ?? ""):\($0)" }
        switch (diagnostic.level, diagnostic.source) {
        case (.error, .checker): return "go vet" + (place.map { " · \($0)" } ?? "")
        case (.error, _): return place ?? language.t("error", "erro")
        default: return language.t("go vet warning", "aviso do go vet") + (diagnostic.line.map { language.t(" · line \($0)", " · linha \($0)") } ?? "")
        }
    }

    public func glossary(for diagnostic: Diagnostic, in language: AppLanguage) -> GlossaryEntry? {
        if diagnostic.readsWhile { return ErrorGlossary.entry(id: "sem-while", in: language) }
        return glossary(forPanic: diagnostic.message, in: language)
    }

    public func glossary(forPanic message: String, in language: AppLanguage) -> GlossaryEntry? {
        ErrorGlossary.match(message, in: language)
    }

    /// Os pânicos têm explicação própria; na saída de erro crua, só o relatório do `-race`.
    public func glossary(inOutput stderr: String, in language: AppLanguage) -> [GlossaryEntry] {
        stderr.contains("WARNING: DATA RACE") ? [ErrorGlossary.entry(id: "corrida", in: language)].compactMap(\.self) : []
    }

    public func testFile(for exercise: Exercise) -> String? { Self.testFileName(exercise) }

    /// `dobro_test.go`: o nome que o Go mostra quando um teste reclama.
    public static func testFileName(_ exercise: Exercise) -> String {
        String(exercise.fileName.dropLast(3)) + "_test.go"
    }

    /// Um go mais velho que o `go.mod` do app aceita conta como faltando.
    public func findToolchain() async -> ToolchainSearch {
        guard let found = await GoToolchain.locate() else { return .missing(outdated: nil) }
        return found.isSupported ? .found(found) : .missing(outdated: found)
    }

    // MARK: Testes

    /// Os `func TestX(t *testing.T)` do arquivo, na ordem, com o comentário logo acima como título.
    public static func parseTests(_ tests: String) -> [TestCase] {
        var out: [TestCase] = []
        var doc: [String] = []
        for raw in tests.split(separator: "\n", omittingEmptySubsequences: false) {
            let line = raw.trimmingCharacters(in: .whitespaces)
            if line.hasPrefix("//") {
                doc.append(line.dropFirst(2).trimmingCharacters(in: .whitespaces))
            } else if let match = line.firstMatch(of: /^func\s+(Test[A-Za-z0-9_]*)\s*\(\s*\w+\s+\*testing\.T\s*\)/) {
                let name = String(match.output.1)
                let title = doc.isEmpty ? String(name.dropFirst(4)) : doc.joined(separator: " ")
                out.append(TestCase(title: title, function: name))
                doc = []
            } else {
                doc = []
            }
        }
        return out
    }

    // MARK: Exemplos

    /// Um programa que começa com esta linha roda com o detector de corridas, como o
    /// `// rustc --test` do Rust: é o jeito de ligar o `-race` no Rascunho.
    static let raceMarker = "// go run -race"

    static func usesRaceDetector(_ code: String) -> Bool {
        code.prefix { !$0.isNewline }.trimmingCharacters(in: .whitespaces) == raceMarker
    }

    /// Um bloco de código de capítulo. `go` roda, `go,compile_fail` (ou `go,erro:<trecho>`)
    /// mostra o erro, `go,should_panic` espera um pânico, `go,aviso` um aviso do `go vet`,
    /// `go,corrida` roda com `-race` e espera uma corrida de dados, e `go,ignore` e as outras
    /// linguagens só aparecem. Linhas com `# ` na frente rodam, mas não aparecem.
    ///
    /// Um exemplo não precisa de `package` nem de `import`: o app acrescenta `package main` e os
    /// pacotes da biblioteca padrão que o código usa, na mesma linha do começo, para os números
    /// de linha dos erros baterem com os do bloco. Sem `func main`, os comandos vão dentro de uma.
    public func example(info: String, body: String) -> CodeExample {
        let tags = CodeExample.tags(info)
        let lower = tags.map { $0.lowercased() }
        let language = lower.first ?? ""
        let expectedError = tags.first { $0.lowercased().hasPrefix("erro:") }.map { String($0.dropFirst(5)) }
        guard language == "go" else { return .displayOnly(info: info, language: language, body: body) }
        let mode: CodeExample.Mode = if lower.contains("ignore") || lower.contains("no_run") {
            .display
        } else if lower.contains("compile_fail") || expectedError != nil {
            .compileFail
        } else {
            .run
        }
        let lines = body.components(separatedBy: "\n")
        let code = lines.map { line -> String in
            let trimmed = line.drop { $0 == " " || $0 == "\t" }
            if trimmed == "#" { return "" }
            if trimmed.hasPrefix("# ") { return String(line.prefix(line.count - trimmed.count)) + trimmed.dropFirst(2) }
            return line
        }.joined(separator: "\n")
        let assembled = Self.assemble(code)
        let shown = CodeExample.visibleLines(lines, hidden: Self.isHidden)
        let race = lower.contains("corrida")
        return CodeExample(
            mode: mode,
            info: info,
            language: language,
            display: lines.filter { !Self.isHidden($0) }.joined(separator: "\n"),
            source: assembled.source,
            editable: (race ? Self.raceMarker + "\n\n" : "") + assembled.editable,
            panics: lower.contains("should_panic"),
            warns: lower.contains("aviso"),
            fails: race,
            expectedError: expectedError,
            header: assembled.header,
            shownLine: assembled.origin.map { $0.flatMap { shown[$0] } }
        )
    }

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
        "reflect": "reflect", "cmp": "cmp", "iter": "iter", "json": "encoding/json",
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
        let blanked = GoLanguage().withoutCommentsAndStrings(code)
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
        let body = lines.indices.map { declaration[$0] ? "" : lines[$0] }.joined(separator: "\n")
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

}

extension CodeExample {
    /// Os erros e o pânico de um exemplo vistos como estão no bloco: sem o cabeçalho que o app
    /// pôs na primeira linha, e com o trecho apontado tirado do código que aparece.
    func localize(_ outcome: RunOutcome) -> RunOutcome {
        guard !shownLine.isEmpty else { return outcome }
        let width = header.utf8.count
        // A linha do bloco, e a coluna sem o cabeçalho, de uma linha:coluna de `main.go`.
        func shown(_ line: Int, _ column: Int?) -> (line: Int, column: Int?)? {
            guard line >= 1, line <= shownLine.count, let shown = shownLine[line - 1] else { return nil }
            return (shown + 1, line == 1 ? column.map { max($0 - width, 1) } : column)
        }
        // Uma mensagem pode citar outra linha: `./main.go:14:3: inner declaration of var total int`.
        func renumbered(_ message: String) -> String {
            message.replacing(/(?:\.\/)?main\.go:(\d+)(?::(\d+))?/) { match in
                guard let place = Int(match.output.1).flatMap({ shown($0, match.output.2.flatMap { Int($0) }) }) else { return "main.go" }
                return "main.go:\(place.line)" + (place.column.map { ":\($0)" } ?? "")
            }
        }
        let diagnostics = outcome.diagnostics.map { d -> Diagnostic in
            let d = Diagnostic(id: d.id, level: d.level, source: d.source, message: renumbered(d.message), file: d.file, line: d.line,
                               column: d.column, code: d.code, lint: d.lint, explanation: d.explanation, rendered: d.rendered)
            guard let line = d.line, d.file == "main.go", let place = shown(line, d.column) else { return d }
            return d.moved(line: place.line, column: place.column,
                           rendered: Diagnostic.snippet(display, line: place.line, column: place.column, counting: .bytes))
        }
        var panic = outcome.panic
        if let p = panic, let location = p.location, location.file == "main.go",
           let place = shown(location.line, location.column) {
            panic = RunOutcome.Panic(message: p.message,
                                     location: SourceLocation(file: location.file, line: place.line, column: place.column),
                                     fatal: p.fatal)
        }
        return RunOutcome(diagnostics: diagnostics, process: outcome.process, compileTime: outcome.compileTime,
                          panic: panic, finding: outcome.finding)
    }

}

private extension String {
    var trimmingSuffixNewline: String { hasSuffix("\n") ? String(dropLast()) : self }
}
