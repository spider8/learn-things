import Foundation
import LearnCore

/// Um bloco de código de um capítulo, nas convenções do mdBook (o livro oficial do Rust usa as
/// mesmas): a linha de abertura diz o que fazer com ele, e linhas que começam com `# ` rodam mas
/// não aparecem.
public struct CodeExample: Sendable, Hashable {
    /// A diretiva acompanha o código ao abrir, editar e salvar o Rascunho.
    public static func usesTestHarness(_ code: String) -> Bool {
        code.split(omittingEmptySubsequences: false, whereSeparator: \.isNewline).first == "// rustc --test"
    }

    public enum Mode: Sendable, Hashable {
        /// Compila e roda.
        case run
        /// Compila e roda, mas o erro de compilação é o ponto do exemplo.
        case compileFail
        /// Só para ler: pedaço solto, saída de terminal, pseudocódigo.
        case display
    }

    public let mode: Mode
    /// A abertura inteira, como está no Markdown: `rust,compile_fail,E0382`.
    public let info: String
    /// O que aparece na página.
    public let display: String
    /// O que vai para o compilador: com as linhas escondidas e, sem `fn main`, dentro de uma.
    public let source: String
    public let language: String
    /// O exemplo termina em `panic!` de propósito (`rust,should_panic`).
    public let panics: Bool
    /// O exemplo existe para mostrar um aviso do compilador (`rust,aviso`).
    public let warns: Bool
    /// O primeiro erro que o exemplo precisa dar, quando a abertura o diz: `rust,compile_fail,E0382`.
    public let expectedError: String?

    /// `info` é o que vem depois das crases: `rust`, `rust,compile_fail`, `rust,should_panic`,
    /// `rust,aviso`, `rust,ignore`, `text`.
    public init(info: String, body: String) {
        self.info = info
        let tags = info.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces).lowercased() }
        language = tags.first ?? ""
        panics = tags.contains("should_panic")
        warns = tags.contains("aviso")
        expectedError = tags.first { $0.hasPrefix("e0") }?.uppercased()
        let isRust = language == "rust" || language.isEmpty && tags.contains("compile_fail")
        if !isRust || tags.contains("ignore") || tags.contains("no_run") {
            mode = .display
        } else if tags.contains("compile_fail") || tags.contains(where: { $0.hasPrefix("e0") }) {
            mode = .compileFail
        } else {
            mode = .run
        }

        let lines = body.components(separatedBy: "\n")
        guard isRust else {
            display = body
            source = body
            return
        }
        display = lines.filter { !Self.isHidden($0) }.joined(separator: "\n")
        let code = lines.map { line -> String in
            let trimmed = line.drop { $0 == " " }
            if trimmed == "#" { return "" }
            if trimmed.hasPrefix("# ") { return String(line.prefix(line.count - trimmed.count)) + trimmed.dropFirst(2) }
            return line
        }.joined(separator: "\n")
        source = Self.usesTestHarness(code) || code.contains("fn main") ? code + "\n" : "fn main() {\n" + code + "\n}\n"
    }

    public var runnable: Bool { mode != .display }

    /// `# use std::fmt;` e `#` sozinho são escondidos; `#[derive(Debug)]` e `#!` não.
    static func isHidden(_ line: String) -> Bool {
        let trimmed = line.drop { $0 == " " }
        return trimmed == "#" || trimmed.hasPrefix("# ")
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
