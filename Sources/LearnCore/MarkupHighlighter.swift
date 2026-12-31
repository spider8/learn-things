import Foundation

/// The highlighting of HTML, SVG and CSS in the readings' examples: lexical and simple.
public enum MarkupHighlighter {
    /// `<tag atributo="valor">`, comments, and the CSS inside a `<style>`.
    public static func markup(_ text: String) -> [HighlightSpan] {
        var spans: [HighlightSpan] = []
        let whole = text as NSString
        for match in matches(#"<!--[\s\S]*?(?:-->|$)|</?[!A-Za-z][^>]*>?"#, in: text) {
            let tag = whole.substring(with: match.range)
            guard !tag.hasPrefix("<!--") else {
                spans.append(HighlightSpan(range: match.range, kind: .comment))
                continue
            }
            for part in matches(#"^(</?!?)([\w-]+)|("[^"]*"?|'[^']*'?)|([\w:-]+)|(=)|(/?>)$"#, in: tag) {
                let roles: [HighlightKind] = [.punctuation, .keyword, .string, .key, .op, .punctuation]
                for (group, kind) in roles.enumerated() where part.range(at: group + 1).location != NSNotFound {
                    spans.append(HighlightSpan(range: shifted(part.range(at: group + 1), by: match.range.location), kind: kind))
                }
            }
        }
        for style in matches(#"<style[^>]*>([\s\S]*?)(?:</style>|$)"#, in: text) {
            let body = style.range(at: 1)
            spans += css(whole.substring(with: body)).map {
                HighlightSpan(range: shifted($0.range, by: body.location), kind: $0.kind)
            }
        }
        return spans
    }

    /// The selector, the property before `:` and the values.
    public static func css(_ text: String) -> [HighlightSpan] {
        let roles: [HighlightKind] = [.comment, .string, .key, .number, .keyword, .punctuation]
        let pattern = #"(/\*[\s\S]*?(?:\*/|$))|("[^"]*"?|'[^']*'?)|([\w-]+)(?=\s*:[^{}]*(?:[;}]|$))|(#[0-9a-fA-F]{3,8}\b(?=[^{}]*\})|-?\d*\.?\d+(?:%|[a-z]+)?)|([.#]?[A-Za-z][\w-]*)(?=[^{}]*\{)|([{}:;,])"#
        return matches(pattern, in: text).compactMap { match in
            roles.indices.first { match.range(at: $0 + 1).location != NSNotFound }
                .map { HighlightSpan(range: match.range(at: $0 + 1), kind: roles[$0]) }
        }
    }

    private static func shifted(_ range: NSRange, by offset: Int) -> NSRange {
        NSRange(location: range.location + offset, length: range.length)
    }

    private static func matches(_ pattern: String, in text: String) -> [NSTextCheckingResult] {
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return [] }
        return regex.matches(in: text, range: NSRange(location: 0, length: (text as NSString).length))
    }
}
