import AppKit
import LearnCore
import SwiftUI

public extension EnvironmentValues {
    /// The words of the search that opened the screen (`SearchHit.terms`), highlighted in its text.
    /// The app sets them around the course while the open screen is the result's; empty, nothing is
    /// highlighted.
    @Entry var searchHighlight: [String] = []
}

public extension AttributedString {
    /// The text with the search words highlighted, like Find in Safari and Xcode: yellow background
    /// and black lettering, readable in light and dark.
    func highlighting(_ terms: [String]) -> AttributedString {
        guard !terms.isEmpty else { return self }
        // The glue that holds an expression on the line isn't in what is searched.
        let (text, places) = LineGlue.loosened(String(characters))
        let marks = SearchIndex.marks(terms, in: text)
        guard !marks.isEmpty else { return self }
        var out = self
        for mark in marks {
            let first = text.distance(from: text.startIndex, to: mark.lowerBound), last = first + text.distance(from: mark.lowerBound, to: mark.upperBound) - 1
            guard last >= first else { continue }
            let lower = out.characters.index(out.startIndex, offsetBy: places[first])
            let upper = out.characters.index(out.startIndex, offsetBy: places[last] + 1)
            out[lower..<upper].backgroundColor = Theme.searchMark
            out[lower..<upper].foregroundColor = .black
        }
        return out
    }
}

/// Plain text (a title, a summary) with the search words highlighted.
public struct HighlightedText: View {
    @Environment(\.searchHighlight) private var highlight
    let text: String

    public init(_ text: String) {
        self.text = text
    }

    public var body: some View {
        Text(AttributedString(text.keepingExpressionsWhole).highlighting(highlight))
    }
}

public extension Theme {
    static let searchMark = Color(nsColor: .findHighlightColor)
}
