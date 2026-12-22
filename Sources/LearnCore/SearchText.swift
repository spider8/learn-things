import Foundation

/// O Markdown dos capítulos (cursos de programação, leituras do TCP) do jeito que a busca o lê.
public enum SearchText {
    /// As seções `## ` do texto, sem olhar dentro dos blocos de código. A primeira, sem título, é
    /// o que vem antes do primeiro `## `, e vem mesmo vazia: é onde o título do capítulo entra.
    public static func sections(_ markdown: String) -> [(heading: String?, text: String)] {
        var sections: [(heading: String?, lines: [String])] = [(nil, [])]
        var inCode = false
        for line in markdown.components(separatedBy: "\n") {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            if trimmed.hasPrefix("```") { inCode.toggle() }
            if !inCode, trimmed.hasPrefix("## ") {
                sections.append((String(trimmed.dropFirst(3)).trimmingCharacters(in: .whitespaces), []))
            } else {
                sections[sections.count - 1].lines.append(line)
            }
        }
        return sections.map { ($0.heading, plain($0.lines.joined(separator: "\n"))) }
    }

    /// Markdown em texto corrido: sem cercas de código, marcas de título, lista e nota, crases,
    /// ênfase nem o endereço dos links. O código fica como foi escrito, nos blocos e entre crases:
    /// é o que se procura nele, e `a | b` ou `2 ** 3` perderiam os símbolos.
    public static func plain(_ markdown: String) -> String {
        var pieces: [String] = []
        var prose: [String] = []
        var inCode = false
        func flush() {
            if !prose.isEmpty { pieces.append(inline(prose.joined(separator: "\n"))) }
            prose = []
        }
        for line in markdown.components(separatedBy: "\n") {
            var trimmed = line.trimmingCharacters(in: .whitespaces)
            if trimmed.hasPrefix("```") {
                inCode.toggle()
                continue
            }
            if inCode {
                flush()
                pieces.append(line)
                continue
            }
            for marker in ["### ", "## ", "# ", "> ", "- ", "* "] where trimmed.hasPrefix(marker) {
                trimmed = String(trimmed.dropFirst(marker.count))
                break
            }
            // A nota vazia (`>`) e a linha que separa o cabeçalho de uma tabela (`|---|---|`).
            if trimmed == ">" || (trimmed.contains("-") && trimmed.allSatisfy { "|-: ".contains($0) }) { continue }
            // As colunas de uma tabela viram palavras separadas.
            if trimmed.hasPrefix("|") {
                trimmed = trimmed.replacingOccurrences(of: #"[ \t]*\|[ \t]*"#, with: " ", options: .regularExpression)
            }
            prose.append(trimmed)
        }
        flush()
        // A indentação do código some: a busca e o trecho de um resultado não olham espaços.
        var text = pieces.joined(separator: "\n")
        text = text.replacingOccurrences(of: #"[ \t]{2,}"#, with: " ", options: .regularExpression)
        text = text.components(separatedBy: "\n").map { $0.trimmingCharacters(in: .whitespaces) }.joined(separator: "\n")
        text = text.replacingOccurrences(of: #"\n{3,}"#, with: "\n\n", options: .regularExpression)
        return text.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// As marcas do meio do texto. O que está entre crases sai de cena enquanto elas são tiradas.
    private static func inline(_ prose: String) -> String {
        var spans: [String] = []
        var text = ""
        var rest = Substring(prose)
        while let open = rest.firstIndex(of: "`") {
            let ticks = rest[open...].prefix { $0 == "`" }
            guard let close = rest.range(of: ticks, range: ticks.endIndex..<rest.endIndex) else { break }
            text += rest[..<open] + "\u{FFFC}"
            spans.append(String(rest[ticks.endIndex..<close.lowerBound]))
            rest = rest[close.upperBound...]
        }
        text += rest
        text = text.replacingOccurrences(of: #"\[([^\]]*)\]\([^)]*\)"#, with: "$1", options: .regularExpression)
        text = text.replacingOccurrences(of: #"\*\*|__|`"#, with: "", options: .regularExpression)
        text = text.replacingOccurrences(of: #"(?<![\w*])\*(?=\S)([^*\n]+?)\*(?![\w*])"#, with: "$1", options: .regularExpression)
        let parts = text.components(separatedBy: "\u{FFFC}")
        return zip(parts, spans + [""]).map(+).joined()
    }
}
