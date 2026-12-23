import Foundation
import LearnCore

/// Um ponto do código: arquivo, linha e, quando se sabe, coluna.
public struct SourceLocation: Sendable, Hashable {
    public let file: String
    public let line: Int
    public let column: Int?

    public init(file: String, line: Int, column: Int? = nil) {
        self.file = file
        self.line = line
        self.column = column
    }
}

/// Uma mensagem sobre o código do aluno: um erro do compilador ou da sintaxe, um aviso de um
/// verificador (`go vet`, ShellCheck, Clippy) ou uma reclamação do programa ao rodar.
public struct Diagnostic: Sendable, Hashable, Identifiable {
    public enum Level: String, Sendable, Hashable {
        /// Não compila, ou o bash não aceita o script.
        case error
        /// Compila e roda, mas algo parece errado.
        case warning
        case note, help
        /// O que o compilador escreve sem nível conhecido.
        case other
    }

    public enum Source: String, Sendable, Hashable {
        /// O compilador (`rustc`, `go build`).
        case compiler
        /// Um verificador que roda junto: `go vet`, ShellCheck.
        case checker
        /// A leitura da sintaxe antes de rodar (`bash -n`): o programa nem começa.
        case syntax
        /// O programa reclamou no meio da execução e pode ter continuado.
        case runtime
        /// O compilador, no arquivo de testes: o código do aluno compila, mas os testes não
        /// conseguem usá-lo (falta um nome, ou um tipo é outro).
        case tests
    }

    public let id: Int
    public let level: Level
    public let source: Source
    /// A mensagem como a ferramenta escreveu.
    public let message: String
    public let file: String?
    public let line: Int?
    public let column: Int?
    /// O código do erro ou do aviso: `E0382`, `SC2086`.
    public let code: String?
    /// O nome de um lint do Rust (`unused_variables`), que não é código de erro.
    public let lint: String?
    /// A explicação longa que a própria ferramenta dá (`rustc --explain`), em inglês.
    public let explanation: String?
    /// O texto como o terminal mostraria, com o trecho de código e a marca na coluna.
    public let rendered: String

    public init(id: Int, level: Level, source: Source = .compiler, message: String, file: String? = nil, line: Int? = nil,
                column: Int? = nil, code: String? = nil, lint: String? = nil, explanation: String? = nil, rendered: String? = nil) {
        self.id = id
        self.level = level
        self.source = source
        self.message = message
        self.file = file
        self.line = line
        self.column = column
        self.code = code
        self.lint = lint
        self.explanation = explanation
        self.rendered = rendered ?? message
    }

    /// O mesmo diagnóstico apontando para outro lugar, com outro trecho desenhado.
    public func moved(line: Int?, column: Int?, rendered: String?) -> Diagnostic {
        Diagnostic(id: id, level: level, source: source, message: message, file: file, line: line, column: column,
                   code: code, lint: lint, explanation: explanation, rendered: rendered ?? self.rendered)
    }

    /// As mensagens de um exercício sem o ruído do arquivo de testes, que o aluno não escreveu. Os
    /// avisos de lá somem. Os erros de lá também, enquanto o arquivo do aluno não compila: quase
    /// sempre são consequência. Quando só eles sobram, viram `.tests`.
    public static func ofExercise(_ diagnostics: [Diagnostic], testFiles: Set<String>) -> [Diagnostic] {
        func inTests(_ d: Diagnostic) -> Bool { d.file.map(testFiles.contains) ?? false }
        let own = diagnostics.filter { !inTests($0) }
        if own.contains(where: { $0.level == .error }) { return own }
        return own + diagnostics.filter { inTests($0) && $0.level == .error }.map { d in
            Diagnostic(id: d.id, level: d.level, source: .tests, message: d.message, file: d.file, line: d.line, column: d.column,
                       code: d.code, lint: d.lint, explanation: d.explanation, rendered: d.rendered)
        }
    }

    /// O mesmo diagnóstico sem as linhas que `code` não tem. Um bloco sem fechar só é percebido no
    /// fim do arquivo: na linha de testes que o app acrescenta ao Rust, ou na linha vazia depois da
    /// última. O erro passa a apontar o fim da última linha escrita, e o desenho para nela.
    public func within(_ code: String, file: String) -> Diagnostic {
        let lines = code.split(omittingEmptySubsequences: false, whereSeparator: \.isNewline)
        guard let line = line(in: file), let last = lines.lastIndex(where: { !$0.allSatisfy(\.isWhitespace) }) else { return self }
        let end = (line: last + 1, column: lines[last].count + 1)
        let place = try! Regex("(\(NSRegularExpression.escapedPattern(for: file))):(\\d+)(?::\\d+)?\\b", as: (Substring, Substring, Substring).self)
        let drawing = Self.drawing(rendered, upTo: end.line, text: String(lines[last]).replacingOccurrences(of: "\t", with: "    "))
            .replacing(place) { (Int($0.output.2) ?? 0) > end.line ? "\(file):\(end.line):\(end.column)" : String($0.output.0) }
        return line > end.line ? moved(line: end.line, column: end.column, rendered: drawing)
            : moved(line: line, column: column, rendered: drawing)
    }

    /// O trecho desenhado, sem as linhas numeradas depois de `last`, cujo texto é `text`. Uma marca
    /// que ficava nelas passa para o fim da última.
    private static func drawing(_ rendered: String, upTo last: Int, text: String) -> String {
        var drawn: [String] = []
        var drewLast = false
        var skipping = false
        for row in rendered.components(separatedBy: "\n") {
            if let m = row.firstMatch(of: /^( *)(\d+) ([|│])/), let number = Int(m.output.2) {
                skipping = number > last
                drewLast = drewLast || number == last
                if skipping, !drewLast {
                    let width = m.output.1.count + m.output.2.count
                    let shown = String(last)
                    drawn.append(String(repeating: " ", count: max(0, width - shown.count)) + "\(shown) \(m.output.3) \(text)")
                    drawn.append(String(repeating: " ", count: width) + " \(m.output.3) " + String(repeating: " ", count: text.count) + "^")
                    drewLast = true
                }
            } else if skipping, let m = row.firstMatch(of: /^( *\| \|)_+\^(.*)$/), drawn.last?.hasSuffix("^") != true {
                // O fecho de uma marca de várias linhas (um comentário que não termina).
                drawn.append(m.output.1 + String(repeating: "_", count: text.count + 1) + "^" + m.output.2)
            } else if skipping, let m = row.firstMatch(of: /^( *) ([|│]) .*\^/), drawn.last?.hasPrefix("\(last) \(m.output.2) ") == true {
                drawn.append("\(m.output.1) \(m.output.2) " + String(repeating: " ", count: text.count) + "^")
            } else if skipping, row.firstMatch(of: /^ *[|│]/) == nil {
                skipping = false
            }
            if !skipping { drawn.append(row) }
        }
        return drawn.joined(separator: "\n")
    }

    /// Uma falha do app, e não do código do aluno: sem arquivo nem linha.
    public static func appError(_ message: String) -> Diagnostic {
        Diagnostic(id: 0, level: .error, message: message)
    }

    /// A linha, se a mensagem cai no arquivo indicado.
    public func line(in file: String) -> Int? {
        guard let own = self.file, Self.matches(own, file: file) else { return nil }
        return line
    }

    /// O Cargo escreve `src/main.rs` onde o rustc sozinho escreveria `main.rs`: os dois valem.
    public static func matches(_ spanFile: String, file: String) -> Bool {
        spanFile == file || spanFile == "src/\(file)" || (file.hasPrefix("src/") && spanFile == String(file.dropFirst(4)))
    }

    /// `  6 │ 	x := 3` e, embaixo, um `^` na coluna. Tabulações viram quatro espaços nas duas
    /// linhas, para a marca cair no lugar certo. `column` conta como a ferramenta conta: em
    /// bytes (o Go) ou em colunas de terminal, com a tabulação valendo até 8 (o ShellCheck).
    public static func snippet(_ source: String?, line: Int, column: Int?, counting: ColumnUnit = .characters) -> String? {
        guard let source else { return nil }
        let lines = source.components(separatedBy: "\n")
        guard line >= 1, line <= lines.count else { return nil }
        let text = lines[line - 1]
        let number = String(line)
        let gutter = String(repeating: " ", count: number.count)
        var out = "\(number) │ \(text.replacingOccurrences(of: "\t", with: "    "))"
        if let column, column >= 1 {
            let offset: Int
            switch counting {
            case .characters:
                offset = text.prefix(column - 1).reduce(0) { $0 + ($1 == "\t" ? 4 : 1) }
            case .bytes:
                let prefix = String(decoding: Array(text.utf8).prefix(column - 1), as: UTF8.self)
                offset = prefix.reduce(0) { $0 + ($1 == "\t" ? 4 : 1) }
            case .terminal:
                var shown = 0
                var counted = 1
                for c in text {
                    if counted >= column { break }
                    counted += c == "\t" ? 8 - ((counted - 1) % 8) : 1
                    shown += c == "\t" ? 4 : 1
                }
                offset = shown
            }
            out += "\n\(gutter) │ " + String(repeating: " ", count: offset) + "^"
        }
        return out
    }

    public enum ColumnUnit: Sendable {
        case characters
        /// O Go conta a coluna em bytes.
        case bytes
        /// O ShellCheck conta a tabulação como até 8 colunas.
        case terminal
    }
}
