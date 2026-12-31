import Foundation

/// The chapters' Markdown (programming courses, TCP readings) the way the search reads it.
public enum SearchText {
    /// The `## ` sections of the text, without looking inside code blocks. The first, untitled, is
    /// what comes before the first `## `, and it comes even when empty: it is where the chapter
    /// title goes.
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

    /// Markdown as running text: without code fences, heading, list and quote marks, backticks,
    /// emphasis or link addresses. Code stays as written, in blocks and between backticks: it is
    /// what people search for in it, and `a | b` or `2 ** 3` would lose the symbols.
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
            // The empty quote (`>`) and the line that separates a table's header (`|---|---|`).
            if trimmed == ">" || (trimmed.contains("-") && trimmed.allSatisfy { "|-: ".contains($0) }) { continue }
            // A table's columns become separate words.
            if trimmed.hasPrefix("|") {
                trimmed = trimmed.replacingOccurrences(of: #"[ \t]*\|[ \t]*"#, with: " ", options: .regularExpression)
            }
            prose.append(trimmed)
        }
        flush()
        // Code indentation goes away: the search and a result's passage don't look at spaces.
        var text = pieces.joined(separator: "\n")
        text = text.replacingOccurrences(of: #"[ \t]{2,}"#, with: " ", options: .regularExpression)
        text = text.components(separatedBy: "\n").map { $0.trimmingCharacters(in: .whitespaces) }.joined(separator: "\n")
        text = text.replacingOccurrences(of: #"\n{3,}"#, with: "\n\n", options: .regularExpression)
        return text.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// The inline marks. What is between backticks steps out while they are removed.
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
