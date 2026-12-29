import AppKit
import LearnCore
import SwiftUI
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
        #expect(MarkdownText.glueDollar("${nome##*.}") == "$\u{2060}{nome##*.}")
        #expect(MarkdownText.glueDollar("$1") == "$1")
        #expect(MarkdownText.glueDollar("echo ${nome}") == "echo ${nome}", "um comando se copia como está")
        #expect(MarkdownText.joined("go run main.go") == "go run main.go", "um comando se copia como está")
        #expect(MarkdownText.joined("let total = prices.iter().sum()") == "let total = prices.iter().sum()", "o longo quebra onde der")
        let text = MarkdownText.attributed("divide `a / 24` e **soma** `b + 1`", size: 13)
        #expect(String(text.characters) == "divide a\u{00A0}/\u{00A0}24 e soma b\u{00A0}+\u{00A0}1")
        #expect(!String(MarkdownText.attributed("`a / 24`", size: 13, joinsCode: false).characters).contains("\u{00A0}"))
        // Um prefixo de rede fica inteiro na linha; uma fração e um caminho seguem como estão.
        let prefix = MarkdownText.attributed("a /16 e a **/24**, em `/24`, 1/2 e /etc", size: 13)
        #expect(String(prefix.characters) == "a /\u{2060}16 e a /\u{2060}24, em /24, 1/2 e /etc")
    }

    /// O `${` do Shell quebrava entre o `$` e a chave na largura da janela mínima. O conserto tinha teste, mas do pedaço
    /// solto: o Shell desligava `joinsCode`, e o texto dele nunca passava por ali. Aqui é o parágrafo do capítulo, no
    /// layout do SwiftUI, em toda largura que a coluna pode ter.
    @Test @MainActor func aDollarStaysWithItsBrace() throws {
        for language in ["pt", "en"] {
            let url = LearnResources.root.appending(path: "shell/\(language)/chapters/expansoes.md")
            let paragraphs = try String(contentsOf: url, encoding: .utf8).split(separator: "\n").map(String.init)
                .filter { $0.contains("`${") && !$0.hasPrefix("|") && !$0.hasPrefix("#") }
            #expect(!paragraphs.isEmpty)
            var brokeWithoutGlue = 0
            for paragraph in paragraphs {
                let glued = MarkdownText.attributed(paragraph, size: 17, design: .serif, joinsCode: false)
                #expect(Self.widthsThatSplit(glued).isEmpty, "\(paragraph)")
                var loose = glued
                while let joiner = loose.range(of: "$\u{2060}") { loose.replaceSubrange(joiner, with: AttributedString("$", attributes: loose[joiner].runs.first!.attributes)) }
                brokeWithoutGlue += Self.widthsThatSplit(loose).count
            }
            #expect(brokeWithoutGlue > 0, "sem a cola algum tem de quebrar, ou o teste não vê nada")
        }
    }

    private struct Sign: TextAttribute { let brace: Bool; let index: Int }

    private struct LineProbe: TextRenderer {
        final class Lines: @unchecked Sendable { var dollar: [Int: Int] = [:], brace: [Int: Int] = [:] }
        let lines: Lines

        func draw(layout: Text.Layout, in context: inout GraphicsContext) {
            for (number, line) in layout.enumerated() {
                for run in line {
                    guard let sign = run[Sign.self] else { continue }
                    if sign.brace { lines.brace[sign.index] = lines.brace[sign.index] ?? number } else { lines.dollar[sign.index] = number }
                }
            }
        }
    }

    @MainActor private static func widthsThatSplit(_ paragraph: AttributedString) -> [Int] {
        var text = Text(verbatim: ""), index = 0
        for run in paragraph.runs {
            let piece = AttributedString(paragraph[run.range]), code = String(piece.characters)
            guard code.hasPrefix("${") || code.hasPrefix("$\u{2060}{") else { text = Text("\(text)\(Text(piece))"); continue }
            let cut = piece.characters.index(after: piece.startIndex)
            let dollar = Text(AttributedString(piece[..<cut])).customAttribute(Sign(brace: false, index: index))
            let rest = Text(AttributedString(piece[cut...])).customAttribute(Sign(brace: true, index: index))
            text = Text("\(text)\(dollar)\(rest)")
            index += 1
        }
        return stride(from: 300, through: 760, by: 4).filter { width in
            let lines = LineProbe.Lines()
            let host = NSHostingView(rootView: text.textRenderer(LineProbe(lines: lines)).frame(width: CGFloat(width), alignment: .leading).fixedSize(horizontal: false, vertical: true))
            host.frame = NSRect(origin: .zero, size: host.fittingSize)
            if let image = host.bitmapImageRepForCachingDisplay(in: host.bounds) { host.cacheDisplay(in: host.bounds, to: image) }
            #expect(lines.dollar.count == index, "o desenho não passou pela sonda")
            return lines.dollar.contains { lines.brace[$0.key] != $0.value }
        }
    }
}
