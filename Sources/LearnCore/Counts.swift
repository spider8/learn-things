import Foundation

/// Os números das telas e das figuras: um jeito só de escrever uma quantidade nos dez cursos.
public extension AppLanguage {
    /// Um número com o separador de milhar do idioma: "1,500" e "1.500".
    func number(_ n: Int) -> String { n.formatted(.number.locale(locale)) }

    /// O número que alguém digitou, com ou sem o separador de milhar do idioma: em português, "16.383",
    /// "50.000,5" e "16383". Sem os grupos de três inteiros, a vírgula e o ponto são decimais nos dois
    /// idiomas: "1.5" vale um e meio. Nulo, se não é um número.
    func typedNumber(_ text: String) -> Double? {
        let typed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        let grouped = self == .pt ? /[-+]?[1-9]\d{0,2}(\.\d{3})+(,\d*)?/ : /[-+]?[1-9]\d{0,2}(,\d{3})+(\.\d*)?/
        if typed.wholeMatch(of: grouped) != nil {
            return Double(typed.replacing(self == .pt ? "." : ",", with: "").replacing(",", with: "."))
        }
        guard typed.wholeMatch(of: /[-+]?(\d+([.,]\d*)?|[.,]\d+)([eE][-+]?\d+)?/) != nil else { return nil }
        return Double(typed.replacing(",", with: "."))
    }

    /// A quantidade com o nome no número certo: "1 linha", "1.500 linhas".
    func many(_ n: Int, _ en: String, _ enMany: String, _ pt: String, _ ptMany: String) -> String {
        number(n) + " " + noun(n, en, enMany, pt, ptMany)
    }

    /// Só o nome (ou o verbo, ou o artigo), para quando o número está noutro lugar da frase.
    func noun(_ n: Int, _ en: String, _ enMany: String, _ pt: String, _ ptMany: String) -> String {
        n == 1 ? t(en, pt) : t(enMany, ptMany)
    }
}

/// Para um `TextField(value:format:)` de números inteiros: mostra sem separador e lê com ou sem ele.
public struct TypedIntegerFormat: ParseableFormatStyle {
    public struct Strategy: ParseStrategy {
        let language: AppLanguage

        public func parse(_ text: String) throws -> Int {
            guard let number = language.typedNumber(text), let whole = Int(exactly: number) else { throw CocoaError(.formatting) }
            return whole
        }
    }

    let language: AppLanguage

    public init(_ language: AppLanguage) { self.language = language }

    public var parseStrategy: Strategy { Strategy(language: language) }

    public func format(_ value: Int) -> String { String(value) }
}
