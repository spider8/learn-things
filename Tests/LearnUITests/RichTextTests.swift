import AppKit
import LearnCore
@testable import LearnUI
import SwiftUI
import Testing

@MainActor struct RichTextScriptTests {
    private func drawn(_ html: String) -> AttributedString {
        guard case .paragraph(let runs)? = RichText.parse(html).first else { return AttributedString() }
        return RichTextView.attributed(runs, size: 17, bold: .semibold)
    }

    private func height(_ html: String) -> CGFloat {
        NSHostingView(rootView: Text(drawn(html)).lineSpacing(7).fixedSize(horizontal: false, vertical: true).frame(width: 300)).fittingSize.height
    }

    /// The text on screen is what gets copied from it and what VoiceOver reads.
    @Test func whatIsCopiedIsThePlainText() {
        for html in ["9,2 × 10<sup>18</sup>", "p ≈ (1 − e<sup>−kn/m</sup>)<sup>k</sup>", "σ<sub>preco &gt; 2000</sub>(R)"] {
            #expect(String(drawn(html).characters) == RichText.plain(html))
        }
    }

    /// The SQL guides are HTML and have their own drawing: the code glue has to get here too.
    @Test func aPathInAGuideStaysWhole() {
        #expect(String(drawn("(o <code>/promo</code> não aparece)").characters) == "(o /\u{2060}promo não aparece)")
        #expect(String(drawn("<code>COPY tabela FROM '/caminho'</code>").characters) == "COPY tabela FROM '/\u{2060}caminho'")
    }

    @Test func onlyTheScriptLeavesTheBaseline() {
        let raised = drawn("e<sup>−kn/m</sup> e σ<sub>cond</sub>").runs.compactMap(\.baselineOffset)
        #expect(raised.count == 2 && raised[0] > 0 && raised[1] < 0)
    }

    @Test func linesKeepTheirHeight() {
        let words = "uma linha com texto que ocupa bem mais que uma linha da coluna, e depois "
        for script in ["10<sup>18</sup>", "e<sup>−kn/m</sup>", "σ<sub>cond</sub>", "<code>e<sup>−kn/m</sup></code>"] {
            let base = script.replacing(/<su[pb]>.*?<\/su[pb]>/, with: "")
            #expect(height(words + script + " " + words) == height(words + base + " " + words), "\(script)")
        }
    }
}
