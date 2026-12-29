import CodeCore
import Foundation
import LearnCore

/// Os erros do compilador que mais aparecem para quem começa, explicados em poucas linhas, em
/// inglês e em português. A explicação completa, em inglês, vem do próprio rustc
/// (`Diagnostic.explanation`). As explicações ficam em `Resources/rust/<idioma>/glossary.json`,
/// com o código do erro como id. Os erros de sintaxe quase nunca têm código: esses são escolhidos
/// pelo texto da mensagem, com `patterns`.
public enum ErrorGlossary {
    public static func entry(_ code: String?, in language: AppLanguage) -> GlossaryEntry? {
        code.flatMap { table(language)[$0] }
    }

    /// A explicação de um erro de sintaxe, pela mensagem do rustc.
    public static func entry(forSyntax message: String, in language: AppLanguage) -> GlossaryEntry? {
        (language == .pt ? portugueseSyntax : englishSyntax).match(message)
    }

    public static func all(in language: AppLanguage) -> [GlossaryEntry] {
        table(language).values.sorted { $0.id < $1.id }
    }

    /// Os trechos de cada explicação, pelo id. Em ordem: as mensagens mais específicas antes da geral,
    /// que é a última. `RustSyntaxGlossaryTests` provoca cada uma no rustc instalado.
    static let patterns: KeyValuePairs<String, [String]> = [
        "falta-ponto-e-virgula": ["expected `;`", "expected one of `.`, `;`, `?`"],
        "falta-fechar": ["unclosed delimiter"],
        "fecho-trocado": ["mismatched closing delimiter"],
        "fecho-sobrando": ["unexpected closing delimiter"],
        "aspas-simples": ["character literal may only contain one codepoint", "empty character literal", "or `{` after a label"],
        "aspas-curvas": [#"unknown start of token: \u{201"#],
        "campos-com-virgula": ["struct fields are separated by `,`"],
        "for-de-outra-linguagem": ["missing `in` in `for` loop", "expected one of `)`, `,`, `@`, `if`"],
        "falta-virgula": ["expected `,`", "expected one of `,`", "expected one of `)`, `,`", "expected one of `!`, `(`, `)`, `+`, `,`"],
        "parametro-sem-tipo": ["expected one of `:`, `@`, or `|`"],
        "seta-do-retorno": ["return types are denoted using `->`"],
        "seta-do-match": ["`=>`, `if`, or `|`, found `->`"],
        "palavra-de-outra-linguagem": ["expected one of `!` or `::`"],
        "fora-de-funcao": ["expected item, found"],
        "variavel-sem-let": ["invalid variable declaration"],
        "let-incompleto": ["expected one of `:`, `;`, `=`, `@`", "expected one of `!`, `(`, `+`, `::`, `;`, `<`, or `=`"],
        "nome-invalido": ["expected identifier, found"],
        "falta-valor": ["expected expression, found"],
        "falta-abrir-chave": ["expected `{`"],
        "sem-incremento": ["fix increment operator", "fix decrement operator"],
        "operadores-logicos": ["is not a logical operator", "` after identifier"],
        "operador-inexistente": ["invalid comparison operator"],
        "sem-ternario": ["no ternary operator"],
        "comparacao-em-cadeia": ["comparison operators cannot be chained"],
        "const-sem-tipo": ["missing type for `const`", "missing type for `static`"],
        "println-sem-modelo": ["format argument must be a string literal"],
        "println-contagem": [" in format string, but ", "argument never used", "multiple unused formatting arguments"],
        "println-chaves": ["invalid format string"],
        "esperava-outra-coisa": ["expected one of "],
    ]

    private static let portugueseSyntax = MessageGlossary(.rust, .pt, patterns: patterns)
    private static let englishSyntax = MessageGlossary(.rust, .en, patterns: patterns)

    static func table(_ language: AppLanguage) -> [String: GlossaryEntry] {
        language == .pt ? portuguese : english
    }

    static let portuguese = load(.pt)
    static let english = load(.en)

    static func load(_ language: AppLanguage) -> [String: GlossaryEntry] {
        let entries = GlossaryEntry.load(from: GlossaryEntry.file(.rust, language))
        return Dictionary(entries.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
    }
}
