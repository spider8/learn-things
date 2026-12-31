import AppKit

/// What keeps a short code span whole on one line: a non-breaking space between symbols, and
/// between other characters an invisible one (`U+2060`). Neither leaves the app: copied text comes
/// out without them (`CleanCopy`), and the code field strips them from pasted text
/// (`EditorTextView.paste`).
nonisolated enum LineGlue {
    private static let joiner = "\u{2060}"
    private static let space = "\u{00A0}"
    /// Fits in the narrowest column with the text at 150%. A longer piece just doesn't separate the
    /// `$` from what it opens.
    static let longest = 24

    /// Code in the middle of text. The line breaks at its spaces and nowhere else: `local n=$(ls)`
    /// doesn't end on `$`, nor `n[$1]++` on `+`. A path and a compound word can still split after
    /// the slash and the hyphen.
    static func code(_ code: String) -> String { tokens(closingEmptyPairs(code)) { _ in true } }

    /// A title or a concept, which don't mark what is code: `read -a no cabeçalho e "${!a[@]}"`.
    static func words(_ text: String) -> String {
        tokens(closingEmptyPairs(text)) { $0.contains("${") || $0.contains("$(") || $0.contains(space) }
    }

    /// The text without the glue, as it is searched, and the character of the original where each
    /// of its characters was.
    static func loosened(_ text: String) -> (text: String, places: [Int]) {
        var out = "", places: [Int] = []
        for (place, char) in text.enumerated() where String(char) != joiner {
            out.append(String(char) == space ? " " : char)
            places.append(place)
        }
        return (out, places)
    }

    /// What is on the pasteboard without the glue, in plain and formatted text. What came from a
    /// page (HTML) didn't go through here, and stays as it is.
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

    /// `$( )`, `$(( ))`, `[[ ]]`: the space there is where the missing part goes.
    private static func closingEmptyPairs(_ text: String) -> String { text.replacing(#/([(\[{]) (?=[)\]}])/#) { "\($0.1)\(space)" } }

    private static func tokens(_ text: String, where isWhole: (Substring) -> Bool) -> String {
        text.split(separator: " ", omittingEmptySubsequences: false).map { token in
            if token.count <= longest, isWhole(token) { whole(token) } else { String(token).replacing(#/\$(?=[{(])/#, with: "$" + joiner) }
        }.joined(separator: " ")
    }

    /// macOS only breaks after a symbol, and never after an opening one or before a closing one.
    /// Before a letter, only after some: `main.go` and `n=1` don't need glue.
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
    /// Text without backticks (a title, a concept) in which `"${!a[@]}"` and `$( )` don't split at
    /// the end of a line.
    nonisolated var keepingExpressionsWhole: String { LineGlue.words(self) }
}
