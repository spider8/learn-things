import Foundation

/// O que mantém uma expressão curta inteira na linha: um espaço que não quebra entre símbolos, e entre os outros
/// caracteres um que não aparece (`U+2060`). O campo de código tira os dois ao colar (`EditorTextView.paste`).
nonisolated enum LineGlue {
    private static let joiner = "\u{2060}"
    private static let space = "\u{00A0}"
    /// Cabe na coluna mais estreita com a letra a 150%. Uma expressão maior só não separa o `$` do que ele abre.
    static let longest = 24

    /// Um código no meio do texto. Um comando se copia para o Terminal como está, e só quebra onde o macOS quebrar.
    static func code(_ code: String, joinsCode: Bool) -> String {
        let pairs = closingEmptyPairs(code)
        if pairs.contains(" "), pairs.firstMatch(of: #/^"?\$[{(]/#) == nil { return pairs == code || pairs.contains(where: \.isLetter) ? code : pairs }
        return tokens(pairs) { isExpansion($0) || joinsCode && $0.contains(where: "([{".contains) }
    }

    /// Um título ou um conceito, que não marcam o que é código: `read -a no cabeçalho e "${!a[@]}"`.
    static func words(_ text: String) -> String { tokens(closingEmptyPairs(text), where: isExpansion) }

    /// O texto sem a cola, como ele se busca, e em que caractere do original cada um dos dele estava.
    static func loosened(_ text: String) -> (text: String, places: [Int]) {
        var out = "", places: [Int] = []
        for (place, char) in text.enumerated() where String(char) != joiner {
            out.append(String(char) == space ? " " : char)
            places.append(place)
        }
        return (out, places)
    }

    /// `$( )`, `$(( ))`, `[[ ]]`: o espaço ali é o lugar do que falta.
    private static func closingEmptyPairs(_ text: String) -> String { text.replacing(#/([(\[{]) (?=[)\]}])/#) { "\($0.1)\(space)" } }

    private static func isExpansion(_ token: some StringProtocol) -> Bool {
        token.contains("${") || token.contains("$(") || token.contains(space)
    }

    private static func tokens(_ text: String, where isWhole: (Substring) -> Bool) -> String {
        text.split(separator: " ", omittingEmptySubsequences: false).map { token in
            if token.count <= longest, isWhole(token) { whole(token) } else { String(token).replacing(#/\$(?=[{(])/#, with: "$" + joiner) }
        }.joined(separator: " ")
    }

    /// O macOS só quebra depois de um símbolo, e nunca depois de abrir nem antes de fechar.
    private static func whole(_ token: Substring) -> String {
        var out = ""
        for (char, next) in zip(token, token.dropFirst().map(Optional.some) + [nil]) {
            out.append(char)
            guard let next, !char.isLetter, !char.isNumber, !"([{\"' ".contains(char), !")]}\"'".contains(next), String(char) != space, String(next) != space else { continue }
            out += joiner
        }
        return out
    }
}

public extension String {
    /// Um texto sem crases (um título, um conceito) em que `"${!a[@]}"` e `$( )` não se partem no fim da linha.
    nonisolated var keepingExpressionsWhole: String { LineGlue.words(self) }
}
