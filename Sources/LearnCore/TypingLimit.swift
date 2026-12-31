/// What a figure reads of what the learner types: up to where and, in some, which letters. The
/// field writes that beside it.
///
/// A figure that cut the input on its own gave the verdict of another text: the GLR one read seven
/// tokens and said "aceita" for `1+2+3+4+`. The field is what cuts, with the ceiling in sight, and
/// the figure reads everything that is in it.
public struct TypingLimit: Sendable {
    public enum Letters: Sendable {
        case any
        /// Only the lowercase letters from `a` up to this one. Uppercase ones go in as lowercase.
        case upTo(Character)
    }

    private let characters: Int
    private let letters: Letters
    private let tokens: (most: Int, count: @Sendable (String) -> Int)?

    public static func characters(_ most: Int, letters: Letters = .any) -> TypingLimit { TypingLimit(characters: most, letters: letters, tokens: nil) }

    /// - characters: the letter ceiling, so a long token doesn't overflow the drawing.
    public static func tokens(_ most: Int, characters: Int = 200, count: @escaping @Sendable (String) -> Int) -> TypingLimit {
        TypingLimit(characters: characters, letters: .any, tokens: (most, count))
    }

    private func fits(_ text: String) -> Bool { text.count <= characters && tokens.map { $0.count(text) <= $0.most } ?? true }

    /// The field has a single line: a pasted line break doesn't go in.
    private func takes(_ character: Character) -> Bool {
        guard case .upTo(let last) = letters else { return !character.isNewline }
        return character >= "a" && character <= last && character.isASCII
    }

    private func lowered(_ text: String) -> String { if case .upTo = letters { text.lowercased() } else { text } }

    /// The longest start of the text that fits under the ceiling, without the letters the figure
    /// doesn't know.
    public func kept(_ text: String) -> String {
        let known = lowered(text).filter(takes)
        if fits(known) { return known }
        var kept = ""
        for character in known.prefix(characters) {
            guard fits(kept + String(character)) else { break }
            kept.append(character)
        }
        return kept
    }

    /// Whether the text has a letter the figure doesn't know.
    public func refuses(_ text: String) -> Bool {
        guard case .upTo = letters else { return false }
        return !lowered(text).allSatisfy(takes)
    }

    public func isReached(_ text: String) -> Bool { text.count >= characters || tokens.map { $0.count(text) >= $0.most } ?? false }

    /// Beside the field: how much has been used and, when a letter didn't go in, why.
    /// - refused: what was just typed had a letter the figure doesn't know.
    public func note(_ text: String, refused: Bool = false, _ language: AppLanguage) -> String {
        if refused, case .upTo(let last) = letters {
            return last == "b" ? language.t("only a and b", "só a e b") : language.t("only a to \(last)", "só de a a \(last)")
        }
        guard let tokens else {
            return isReached(text) ? language.t("up to \(characters) characters", "até \(characters) caracteres") : "\(text.count)/\(characters)"
        }
        let count = tokens.count(text)
        if count >= tokens.most { return language.t("up to \(tokens.most) tokens", "até \(tokens.most) tokens") }
        return text.count >= characters ? language.t("up to \(characters) characters", "até \(characters) caracteres") : "\(count)/\(tokens.most) tokens"
    }
}
