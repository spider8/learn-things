import Foundation
import LearnCore

extension CodeSegment {
    init(_ text: String, _ kind: HighlightKind?) {
        self.text = text
        self.kind = kind
    }
}

extension CodeSnippet {
    /// Highlights a handwritten grammar like the guide's `hlGram`: quoted strings are terminals, `→
    /// | ε` are metasymbols, `num` and `id` are tokens and the rest is nonterminal. The classes
    /// follow the same map that tools/extract-guide.mjs uses in grammar blocks.
    public init(guideGrammar source: String) {
        let pattern = /("[^"&<>]*")|(→|\||ε)|\b(num|id)\b|([A-Za-z_]\w*'?)/
        var segments: [CodeSegment] = []
        var rest = source[...]
        for match in source.matches(of: pattern) {
            if rest.startIndex < match.range.lowerBound {
                segments.append(CodeSegment(String(source[rest.startIndex..<match.range.lowerBound]), nil))
            }
            let kind: HighlightKind =
                match.output.1 != nil ? .terminal
                : match.output.2 != nil ? .punctuation
                : match.output.3 != nil ? .number
                : .nonterminal
            segments.append(CodeSegment(String(match.output.0), kind))
            rest = source[match.range.upperBound...]
        }
        if !rest.isEmpty { segments.append(CodeSegment(String(rest), nil)) }
        self.init(segments: segments, grammar: true)
    }
}
