import Foundation

/// The numbers on screens and in figures: a single way to write a quantity across the ten courses.
public extension AppLanguage {
    /// A number with the language's thousands separator: "1,500" and "1.500".
    func number(_ n: Int) -> String { n.formatted(.number.locale(locale)) }

    /// The number someone typed, with or without the language's thousands separator: in Portuguese,
    /// "16.383", "50.000,5" and "16383". Without the whole groups of three, the comma and the
    /// period are decimal in both languages: "1.5" is one and a half. Nil if it isn't a number.
    func typedNumber(_ text: String) -> Double? {
        let typed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        let grouped = self == .pt ? /[-+]?[1-9]\d{0,2}(\.\d{3})+(,\d*)?/ : /[-+]?[1-9]\d{0,2}(,\d{3})+(\.\d*)?/
        if typed.wholeMatch(of: grouped) != nil {
            return Double(typed.replacing(self == .pt ? "." : ",", with: "").replacing(",", with: "."))
        }
        guard typed.wholeMatch(of: /[-+]?(\d+([.,]\d*)?|[.,]\d+)([eE][-+]?\d+)?/) != nil else { return nil }
        return Double(typed.replacing(",", with: "."))
    }

    /// The quantity with the noun in the right number: "1 row", "1.500 linhas".
    func many(_ n: Int, _ en: String, _ enMany: String, _ pt: String, _ ptMany: String) -> String {
        number(n) + " " + noun(n, en, enMany, pt, ptMany)
    }

    /// Just the noun (or the verb, or the article), for when the number is elsewhere in the sentence.
    func noun(_ n: Int, _ en: String, _ enMany: String, _ pt: String, _ ptMany: String) -> String {
        n == 1 ? t(en, pt) : t(enMany, ptMany)
    }
}

/// For a `TextField(value:format:)` of integers: shows without a separator and reads with or without it.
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
