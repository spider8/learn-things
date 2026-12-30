import AppKit

/// O que mantém um código curto inteiro na linha: um espaço que não quebra entre símbolos, e entre os outros
/// caracteres um que não aparece (`U+2060`). Ninguém os leva do app: o que se copia sai sem eles (`CleanCopy`), e o
/// campo de código tira os do texto colado (`EditorTextView.paste`).
nonisolated enum LineGlue {
    private static let joiner = "\u{2060}"
    private static let space = "\u{00A0}"
    /// Cabe na coluna mais estreita com a letra a 150%. Um pedaço maior só não separa o `$` do que ele abre.
    static let longest = 24

    /// Um código no meio do texto. A linha quebra nos espaços dele, e em mais lugar nenhum: `local n=$(ls)` não acaba
    /// em `$`, nem `n[$1]++` em `+`. Um caminho e uma palavra composta ainda se partem depois da barra e do hífen.
    static func code(_ code: String) -> String { tokens(closingEmptyPairs(code)) { _ in true } }

    /// Um título ou um conceito, que não marcam o que é código: `read -a no cabeçalho e "${!a[@]}"`.
    static func words(_ text: String) -> String {
        tokens(closingEmptyPairs(text)) { $0.contains("${") || $0.contains("$(") || $0.contains(space) }
    }

    /// O texto sem a cola, como ele se busca, e em que caractere do original cada um dos dele estava.
    static func loosened(_ text: String) -> (text: String, places: [Int]) {
        var out = "", places: [Int] = []
        for (place, char) in text.enumerated() where String(char) != joiner {
            out.append(String(char) == space ? " " : char)
            places.append(place)
        }
        return (out, places)
    }

    /// O que está na área de transferência sem a cola, no texto puro e no formatado. O que veio de uma página (HTML) não
    /// passou por aqui, e fica como está.
    static func loosen(_ pasteboard: NSPasteboard) {
        guard pasteboard.availableType(from: [.html]) == nil, let text = pasteboard.string(forType: .string), text.contains(joiner) || text.contains(space) else { return }
        let rich = pasteboard.data(forType: .rtf).flatMap { NSMutableAttributedString(rtf: $0, documentAttributes: nil) }
        pasteboard.clearContents()
        pasteboard.setString(loosened(text).text, forType: .string)
        guard let rich else { return }
        for (glue, plain) in [(joiner, ""), (space, " ")] {
            rich.mutableString.replaceOccurrences(of: glue, with: plain, range: NSRange(location: 0, length: rich.length))
        }
        pasteboard.setData(rich.rtf(from: NSRange(location: 0, length: rich.length)), forType: .rtf)
    }

    /// `$( )`, `$(( ))`, `[[ ]]`: o espaço ali é o lugar do que falta.
    private static func closingEmptyPairs(_ text: String) -> String { text.replacing(#/([(\[{]) (?=[)\]}])/#) { "\($0.1)\(space)" } }

    private static func tokens(_ text: String, where isWhole: (Substring) -> Bool) -> String {
        text.split(separator: " ", omittingEmptySubsequences: false).map { token in
            if token.count <= longest, isWhole(token) { whole(token) } else { String(token).replacing(#/\$(?=[{(])/#, with: "$" + joiner) }
        }.joined(separator: " ")
    }

    /// O macOS só quebra depois de um símbolo, e nunca depois de abrir nem antes de fechar. Antes de uma letra, só depois
    /// de alguns: `main.go` e `n=1` não precisam de cola.
    private static func whole(_ token: Substring) -> String {
        func isWord(_ char: Character?) -> Bool { char.map { $0.isLetter || $0.isNumber } ?? false }
        let isPlain = !token.contains { "([{$".contains($0) }
        var out = "", last: Character?
        for (char, next) in zip(token, token.dropFirst().map(Optional.some) + [nil]) {
            out.append(char)
            defer { last = char }
            guard let next, !isWord(char), !"([{\"'".contains(char), !")]}\"'".contains(next), String(char) != space else { continue }
            if isWord(next), !"$+\\!?|/-)]}".contains(char) { continue }
            if isPlain, char == "/" || char == "-", isWord(last), isWord(next) { continue }
            out += joiner
        }
        return out
    }
}

public extension String {
    /// Um texto sem crases (um título, um conceito) em que `"${!a[@]}"` e `$( )` não se partem no fim da linha.
    nonisolated var keepingExpressionsWhole: String { LineGlue.words(self) }
}
