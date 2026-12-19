import Foundation

/// O papel de um trecho de código, para o editor e os blocos de código pintarem. É a soma dos
/// papéis que os realces dos sete cursos reconhecem; cada curso usa os que a linguagem dele tem.
public enum HighlightKind: Sendable, Hashable {
    case keyword, type, function, string, number, comment, punctuation, op
    /// Rust: `println!`, `'a`, `#[derive]`.
    case macro, lifetime, attribute
    /// Go e Shell: funções embutidas e constantes (`len`, `nil`, `echo`).
    case builtin, constant
    /// Shell: o nome do comando, `$variavel` e `-opcao`.
    case command, variable, option
    /// TypeScript: expressões regulares e chaves de objeto antes de `:`.
    case regex, key
    /// EBNF: o nome da regra, não terminais e terminais.
    case ruleName, nonterminal, terminal
    /// SQL: nomes de colunas e tabelas e parâmetros (`$1`).
    case identifier, parameter
}

public struct HighlightSpan: Sendable, Hashable {
    /// Em unidades UTF-16, como o `NSTextView` conta.
    public let range: NSRange
    public let kind: HighlightKind

    public init(range: NSRange, kind: HighlightKind) {
        self.range = range
        self.kind = kind
    }
}
