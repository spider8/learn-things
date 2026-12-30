/// O que uma figura lê do que o aluno digita: até onde e, em algumas, que letras. O campo escreve isso ao lado.
///
/// Uma figura que cortava a entrada por conta própria dava o veredito de outro texto: a do GLR lia sete tokens e dizia
/// "aceita" para `1+2+3+4+`. Quem corta é o campo, com o teto à vista, e a figura lê tudo o que está nele.
public struct TypingLimit: Sendable {
    public enum Letters: Sendable {
        case any
        /// Só as minúsculas de `a` até esta. As maiúsculas entram como minúsculas.
        case upTo(Character)
    }

    private let characters: Int
    private let letters: Letters
    private let tokens: (most: Int, count: @Sendable (String) -> Int)?

    public static func characters(_ most: Int, letters: Letters = .any) -> TypingLimit { TypingLimit(characters: most, letters: letters, tokens: nil) }

    /// - characters: o teto de letras, para um token comprido não sair do desenho.
    public static func tokens(_ most: Int, characters: Int = 200, count: @escaping @Sendable (String) -> Int) -> TypingLimit {
        TypingLimit(characters: characters, letters: .any, tokens: (most, count))
    }

    private func fits(_ text: String) -> Bool { text.count <= characters && tokens.map { $0.count(text) <= $0.most } ?? true }

    /// O campo tem uma linha só: uma quebra colada não entra.
    private func takes(_ character: Character) -> Bool {
        guard case .upTo(let last) = letters else { return !character.isNewline }
        return character >= "a" && character <= last && character.isASCII
    }

    private func lowered(_ text: String) -> String { if case .upTo = letters { text.lowercased() } else { text } }

    /// O maior começo do texto que cabe no teto, sem as letras que a figura não conhece.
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

    /// Se há no texto uma letra que a figura não conhece.
    public func refuses(_ text: String) -> Bool {
        guard case .upTo = letters else { return false }
        return !lowered(text).allSatisfy(takes)
    }

    public func isReached(_ text: String) -> Bool { text.count >= characters || tokens.map { $0.count(text) >= $0.most } ?? false }

    /// Ao lado do campo: quanto já foi usado e, quando uma letra não entrou, por quê.
    /// - refused: o que se acabou de digitar tinha uma letra que a figura não conhece.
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
