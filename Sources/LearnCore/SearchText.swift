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
    /// ênfase nem o endereço dos links. O código dos blocos fica: é o que se procura nele.
    public static func plain(_ markdown: String) -> String {
        var lines: [String] = []
        var inCode = false
        for line in markdown.components(separatedBy: "\n") {
            var trimmed = line.trimmingCharacters(in: .whitespaces)
            if trimmed.hasPrefix("```") {
                inCode.toggle()
                continue
            }
            if inCode {
                lines.append(line)
                continue
            }
            for marker in ["### ", "## ", "# ", "> ", "- ", "* "] where trimmed.hasPrefix(marker) {
                trimmed = String(trimmed.dropFirst(marker.count))
                break
            }
            // A nota vazia (`>`) e a linha que separa o cabeçalho de uma tabela (`|---|---|`).
            if trimmed == ">" || (trimmed.contains("-") && trimmed.allSatisfy { "|-: ".contains($0) }) { continue }
            lines.append(trimmed)
        }
        var text = lines.joined(separator: "\n")
        text = text.replacingOccurrences(of: #"\[([^\]]*)\]\([^)]*\)"#, with: "$1", options: .regularExpression)
        text = text.replacingOccurrences(of: #"\*\*|__|`"#, with: "", options: .regularExpression)
        text = text.replacingOccurrences(of: #"(?<![\w*])\*(?=\S)([^*\n]+?)\*(?![\w*])"#, with: "$1", options: .regularExpression)
        // As colunas de uma tabela viram palavras separadas, e a indentação do código some: a busca
        // e o trecho de um resultado não olham espaços.
        text = text.replacingOccurrences(of: #"[ \t]*\|[ \t]*|[ \t]{2,}"#, with: " ", options: .regularExpression)
        text = text.components(separatedBy: "\n").map { $0.trimmingCharacters(in: .whitespaces) }.joined(separator: "\n")
        text = text.replacingOccurrences(of: #"\n{3,}"#, with: "\n\n", options: .regularExpression)
        return text.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
