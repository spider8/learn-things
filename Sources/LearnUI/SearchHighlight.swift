import AppKit
import LearnCore
import SwiftUI

public extension EnvironmentValues {
    /// As palavras da busca que abriu a tela (`SearchHit.terms`), grifadas no texto dela. O app
    /// as põe em volta do curso enquanto a tela aberta é a do resultado; vazio, nada é grifado.
    @Entry var searchHighlight: [String] = []
}

public extension AttributedString {
    /// O texto com as palavras da busca grifadas, como o Buscar do Safari e do Xcode: fundo
    /// amarelo e letra preta, que se lê no claro e no escuro.
    func highlighting(_ terms: [String]) -> AttributedString {
        guard !terms.isEmpty else { return self }
        let text = String(characters)
        let marks = SearchIndex.marks(terms, in: text)
        guard !marks.isEmpty else { return self }
        var out = self
        for mark in marks {
            let lower = out.characters.index(out.startIndex, offsetBy: text.distance(from: text.startIndex, to: mark.lowerBound))
            let upper = out.characters.index(lower, offsetBy: text.distance(from: mark.lowerBound, to: mark.upperBound))
            out[lower..<upper].backgroundColor = Theme.searchMark
            out[lower..<upper].foregroundColor = .black
        }
        return out
    }
}

/// Um texto simples (um título, um resumo) com as palavras da busca grifadas.
public struct HighlightedText: View {
    @Environment(\.searchHighlight) private var highlight
    let text: String

    public init(_ text: String) {
        self.text = text
    }

    public var body: some View {
        // O `${` de uma expansão do shell não se parte no fim da linha. Com uma busca aberta o texto fica
        // como está, ou o termo buscado não seria achado nele.
        Text(AttributedString(highlight.isEmpty ? text.replacingOccurrences(of: "${", with: "$\u{2060}{") : text).highlighting(highlight))
    }
}

public extension Theme {
    static let searchMark = Color(nsColor: .findHighlightColor)
}
