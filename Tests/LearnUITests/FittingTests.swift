import Foundation
import Testing
@testable import LearnUI

/// O que cabe numa linha: o caminho na barra de ferramentas e o código curto no meio do texto.
struct FittingTests {
    @Test func theCounterLeavesBeforeTheSectionAndTheTitleStaysWhole() {
        func fit(_ limit: CGFloat) -> PathFit { PathFit(sections: ["Capítulo 9"], title: "Canais e select", counter: "9 de 13", limit: limit) }
        #expect(fit(600) == .whole)
        #expect(fit(80) == .titleOnly)
        let order = stride(from: 600, through: 80, by: -2).map { fit(CGFloat($0)) }
        var steps: [PathFit] = []
        for step in order where steps.last != step { steps.append(step) }
        #expect(steps == [.whole, .withoutCounter, .titleOnly])
    }

    @Test @MainActor func shortCodeWithAnOperatorDoesNotBreak() {
        #expect(MarkdownText.joined("a / 24") == "a\u{00A0}/\u{00A0}24")
        #expect(MarkdownText.joined("(x, y)") == "(x,\u{00A0}y)")
        #expect(MarkdownText.joined("${nome##*.}") == "$\u{2060}{nome##*.}")
        #expect(MarkdownText.joined("$1") == "$1")
        #expect(MarkdownText.joined("echo ${nome}") == "echo ${nome}", "um comando se copia como está")
        #expect(MarkdownText.joined("go run main.go") == "go run main.go", "um comando se copia como está")
        #expect(MarkdownText.joined("let total = prices.iter().sum()") == "let total = prices.iter().sum()", "o longo quebra onde der")
        let text = MarkdownText.attributed("divide `a / 24` e **soma** `b + 1`", size: 13)
        #expect(String(text.characters) == "divide a\u{00A0}/\u{00A0}24 e soma b\u{00A0}+\u{00A0}1")
        #expect(!String(MarkdownText.attributed("`a / 24`", size: 13, joinsCode: false).characters).contains("\u{00A0}"))
        // Um prefixo de rede fica inteiro na linha; uma fração e um caminho seguem como estão.
        let prefix = MarkdownText.attributed("a /16 e a **/24**, em `/24`, 1/2 e /etc", size: 13)
        #expect(String(prefix.characters) == "a /\u{2060}16 e a /\u{2060}24, em /24, 1/2 e /etc")
    }
}
