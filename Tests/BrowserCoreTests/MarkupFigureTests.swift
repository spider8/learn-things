import Foundation
import JavaScriptCore
import LearnCore
import PieceCore
import Testing
@testable import BrowserCore
@testable import BrowserUI

/// Os valores das figuras da primeira parte, contra o que o motor de referência faz com as mesmas páginas.

private struct Outcome: Decodable {
    let tokens: [String]
    let tree: [String]
    let rules: [String]
    let bold: [String]
    let boxes: [String]
    let display: [String]
    let positions: [Double]
    let hit: [String]
}

private func outcome(_ html: String) async throws -> Outcome {
    let point = HelloPage.click
    let output = await engine.pieces.perform { () -> String? in
        guard let ctx = JSContext() else { return nil }
        let scripts = [("fonts", sources.fonts), ("kernel", sources.kernel), ("pieces", sources.pieces),
                       ("webkitcases", sources.webkitCases), ("html5lib", sources.html5lib), ("urlcases", sources.urlCases),
                       ("testkit", sources.testkit), ("reference", sources.reference)]
        for (name, source) in scripts {
            guard let js = try? engine.pieces.compiled(PieceScript(name: name, source: source)) else { return nil }
            ctx.evaluateScript(js)
        }
        return ctx.evaluateScript("""
            (function () {
              const P = __reference, html = \(PieceRunner.jsString(html));
              const page = render(html, 800, P);
              const bold = [...page.styles].filter(([el]) => el.tag === 'b').map(([, s]) => [colorText(s.color), String(s['font-weight'])]);
              return JSON.stringify({
                tokens: page.tokens.map(shownToken), tree: shownTree(page.document), rules: shownRules(page.sheets.slice(1).flatMap(s => s.rules)),
                bold: bold.flat(), boxes: shownBoxes(P, html), display: paintedIn(P, html), positions: page.display.flatMap(d => [d.x, d.y]),
                hit: hitsIn(P, html, [[\(point.x), \(point.y)]]),
              });
            })()
            """)?.toString()
    }
    return try JSONDecoder().decode(Outcome.self, from: Data(try #require(output).utf8))
}

/// Se `part`, sem o recuo comum, aparece em linhas seguidas de `whole`.
private func holds(_ whole: [String], _ part: [String]) -> Bool {
    whole.indices.contains { start in
        let pad = String(whole[start].prefix { $0 == " " })
        return whole[start...].prefix(part.count).elementsEqual(part.map { pad + $0 })
    }
}

@Test func pipelineFigureShowsWhatTheEngineProduces() async throws {
    let page = try await outcome(HelloPage.html)
    #expect(holds(page.tokens, HelloPage.tokens))
    #expect(holds(page.tree, HelloPage.tree))
    #expect(page.rules == [HelloPage.css])
    #expect(page.bold == ["rgb(0, 0, 128)", "700"])
    #expect(holds(page.boxes, HelloPage.boxes))
    #expect(Array(page.positions.prefix(4)) == [HelloPage.helloX, Double(HelloPage.baseline), HelloPage.worldX, Double(HelloPage.baseline)])
    #expect(page.display[1].hasPrefix("text \"world\"") && page.display[1].contains(" 700 "))
    #expect(page.hit == ["\(HelloPage.click.x),\(HelloPage.click.y) b"])
}

@Test(arguments: AppLanguage.allCases)
func forgivingTreeFigureIsTheEnginesTree(language: AppLanguage) async throws {
    let page = ForgivenPage(language)
    #expect(try await outcome(page.html).tree == page.tree)
}

/// As duas páginas das figuras são as que as leituras escrevem.
@Test(arguments: AppLanguage.allCases)
func figurePagesAreTheOnesInTheReadings(language: AppLanguage) throws {
    let readings = resources.appending(path: "\(language.rawValue)/markup/readings")
    let pipeline = try String(contentsOf: readings.appending(path: "url-to-pixel.md"), encoding: .utf8)
    let forgiving = try String(contentsOf: readings.appending(path: "why-html-never-fails.md"), encoding: .utf8)
    #expect(pipeline.contains("```html\n\(HelloPage.html)\n```"))
    #expect(forgiving.contains("`\(ForgivenPage(language).html)`"))
}
