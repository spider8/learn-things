import Foundation
import LearnCore
import Testing
@testable import BrowserCore
@testable import BrowserUI

/// The values in the first part's figures, against what the reference engine does with the same pages.

private struct Outcome: Decodable, Sendable {
    let tokens: [String]
    let tree: [String]
    let rules: [String]
    let styles: [String: [String: String]]
    let boxes: [String]
    let display: [String]
    let places: [String: [Double]]
    let hits: [String]
}

private func outcome(_ html: String, clicks: [(x: Int, y: Int)] = []) async throws -> Outcome {
    try await reference("""
        const html = \(js(html)), page = render(html, 800, P), places = {};
        const walk = box => {
          if (box.kind === 'block') places[box.node.tag] = [box.x, box.y, box.width, box.height];
          for (const line of box.lines) {
            for (const f of line.fragments) places[JSON.stringify(f.text)] = [f.x, line.baseline, f.width];
            for (const i of line.inlines) places[i.box.node.tag] = [i.x, i.y, i.width, i.height];
          }
          box.children.forEach(walk);
        };
        walk(page.root);
        const shown = s => ({ color: colorText(s.color), display: s.display, 'font-weight': String(s['font-weight']),
          'font-size': s['font-size'] + 'px', 'margin-top': s['margin-top'] + 'px' });
        return {
          tokens: page.tokens.map(shownToken), tree: shownTree(page.document), rules: page.sheets.flatMap(s => shownRules(s.rules)),
          styles: Object.fromEntries([...page.styles].map(([el, s]) => [el.tag, shown(s)])),
          boxes: shownBoxes(P, html), display: paintedIn(P, html), places,
          hits: hitsIn(P, html, [\(clicks.map { "[\($0.x), \($0.y)]" }.joined(separator: ", "))]),
        };
        """)
}

/// Whether the lines of `part` appear in `whole` in this order and with the same relative
/// indentation. The figure shows only some nodes, and the full tree has others in between.
private func holds(_ whole: [String], _ part: [String]) -> Bool {
    whole.indices.contains { start in
        let pad = String(whole[start].prefix { $0 == " " })
        var rest = whole[start...]
        return part.allSatisfy { line in
            guard let i = rest.firstIndex(of: pad + line) else { return false }
            rest = rest[(i + 1)...]
            return true
        }
    }
}

@Test(arguments: HelloPiece.allCases)
func pipelineFigureFollowsThePieceTheEngineSees(piece: HelloPiece) async throws {
    let clicks = piece.click.map { [$0] } ?? []
    let page = try await outcome(HelloPage.html, clicks: clicks)
    let lines = { (stage: HelloStage) in piece.lines(at: stage, .en).map(\.text) }
    let tag = piece == .text ? "" : String(piece.source.dropFirst().dropLast())

    #expect(HelloPage.html.contains(piece.source) == (piece != .html))
    #expect(piece.exists(at: .bytes) == (piece != .html) && piece.exists(at: .characters) == (piece != .html))
    #expect(holds(page.tokens, lines(.tokens).filter { $0 != "…" }))
    #expect(page.tokens.contains(piece.name) == piece.exists(at: .tokens))
    #expect(holds(page.tree, lines(.tree)))

    if let selector = lines(.rules).first?.replacing(", …", with: ""), let declaration = lines(.rules).last?.trimmingCharacters(in: .whitespaces) {
        #expect(page.rules.contains { $0.hasPrefix(selector) && $0.contains(declaration) }, "\(selector) \(declaration)")
    }
    for line in lines(.style).dropFirst() {
        let parts = line.trimmingCharacters(in: .whitespaces).split(separator: ": ").map(String.init)
        #expect(page.styles[tag]?[parts[0]] == (parts[1] == "navy" ? "rgb(0, 0, 128)" : parts[1]), "\(line)")
    }
    #expect(holds(page.boxes, lines(.boxes)))
    let boxed = page.boxes.contains { $0.hasSuffix(" " + (piece == .text ? piece.name : tag)) }
    #expect(boxed == piece.exists(at: .boxes))

    let place = page.places[piece == .text ? piece.name : tag]
    #expect((place != nil) == piece.exists(at: .layout))
    if let place {
        let n = place.map { shortNumber($0, .en) }
        let expected = piece == .text ? ["x \(n[0])", "\(n[2]) px"] : ["x \(n[0])  y \(n[1])", "\(n[2]) × \(n[3]) px"]
        #expect(lines(.layout) == expected)
    }
    // Only text gets painted on this page: the piece's own, or the bold one.
    #expect(page.display.allSatisfy { $0.hasPrefix("text ") })
    let painted: String? = piece == .text ? piece.name : piece == .bold ? "\"world\"" : nil
    #expect((painted != nil) == piece.exists(at: .list) && (painted != nil) == piece.exists(at: .pixels))
    if let painted {
        let x = shortNumber(piece == .text ? HelloPage.helloX : HelloPage.worldX, .en)
        #expect(lines(.list)[0] == "draw " + painted && lines(.list)[1] == "x \(x)  y \(HelloPage.baseline)")
        let item = try #require(page.display.first { $0.hasPrefix("text " + painted) })
        #expect(item.contains(",\(HelloPage.baseline) ") && item.hasSuffix("rgb(0, 0, 128)") && item.contains(" 700 ") == (piece == .bold))
        let start = try #require(page.places[painted])
        #expect(start[0] == (piece == .text ? HelloPage.helloX : HelloPage.worldX) && start[1] == Double(HelloPage.baseline))
    }
    #expect(page.hits == clicks.map { "\($0.x),\($0.y) \(tag)" })
}

@Test func pipelineStopsAreInTheOrderOfTheStages() {
    for piece in HelloPiece.allCases {
        for lang in AppLanguage.allCases {
            let stages = piece.stops(lang).map(\.stage)
            #expect(stages.map(\.rawValue) == stages.map(\.rawValue).sorted() && Set(stages).count == stages.count)
            #expect(HelloStage.allCases.filter { piece.exists(at: $0) }.allSatisfy(stages.contains), "\(piece): uma etapa em que ele existe ficou sem parada")
        }
    }
}

@Test(arguments: AppLanguage.allCases)
func forgivingTreeFigureIsTheEnginesTree(language: AppLanguage) async throws {
    let page = ForgivenPage(language)
    #expect(try await outcome(page.html).tree == page.tree)
}

private func reading(_ part: String, _ name: String, _ language: AppLanguage) throws -> String {
    try String(contentsOf: resources.appending(path: "\(language.rawValue)/\(part)/readings/\(name).md"), encoding: .utf8)
}

/// The two pages in the figures are the ones the readings write.
@Test(arguments: AppLanguage.allCases)
func figurePagesAreTheOnesInTheReadings(language: AppLanguage) throws {
    #expect(try reading("markup", "url-to-pixel", language).contains("```html\n\(HelloPage.html)\n```"))
    #expect(try reading("markup", "why-html-never-fails", language).contains("`\(ForgivenPage(language).html)`"))
}

/// The numbers about the home page that the readings cite are the ones the engine counts in it.
@Test(arguments: AppLanguage.allCases)
func readingsCountTheHomePageRight(language: AppLanguage) async throws {
    struct Count: Decodable, Sendable { let tokens, elements, rules, selectors, boxes, pieces, lines, items, asked, matched: Int }
    let home = try String(contentsOf: resources.appending(path: "site/\(language.rawValue)/index.html"), encoding: .utf8)
    let count = try await reference("""
        const page = render(\(js(home)), 800, P), all = elementsOf(page.document);
        let boxes = 0, pieces = 0, lines = 0;
        const walk = box => { boxes++; lines += box.lines.length; box.lines.forEach(l => pieces += l.fragments.length); box.children.forEach(walk); };
        walk(page.root);
        const rules = page.sheets.flatMap(s => s.rules), selectors = rules.flatMap(r => P.parseSelectors(r.prelude) || []);
        const last = s => s.compounds[s.compounds.length - 1];
        const filed = (el, s) => {
          const c = last(s), attr = name => el.attrs[name] || '';
          return c.ids.length ? c.ids[0] === attr('id') : c.classes.length ? attr('class').split(/\\s+/).includes(c.classes[0]) : !c.tag || c.tag === '*' || c.tag === el.tag;
        };
        const pairs = all.flatMap(el => selectors.map(s => [el, s]));
        return { tokens: page.tokens.length, elements: all.length, rules: rules.length, selectors: selectors.length, boxes, pieces, lines,
          items: page.display.length, asked: pairs.filter(([el, s]) => filed(el, s)).length, matched: pairs.filter(([el, s]) => P.matches(el, s)).length };
        """, as: Count.self)
    let grouped = { (n: Int) in n < 1000 ? "\(n)" : "\(n / 1000)" + language.t(",", ".") + String(format: "%03d", n % 1000) }
    let characters = grouped(home.replacing("\r\n", with: "\n").unicodeScalars.count)
    let table = try reading("markup", "url-to-pixel", language)
    let rows = table.split(separator: "\n").filter { $0.hasPrefix("| ") }.joined(separator: "\n")
    for number in [characters, "\(count.tokens)", "\(count.elements)", "\(count.rules)", "\(count.selectors)", "\(count.boxes)", "\(count.pieces)", "\(count.lines)", "\(count.items)"] {
        #expect(rows.contains(number), "a tabela não tem \(number)")
    }
    let product = "\(count.elements) × \(count.selectors) = \(grouped(count.elements * count.selectors))"
    #expect(table.contains(product))
    let sheet = try reading("style", "reading-a-stylesheet", language)
    #expect(sheet.contains(product) && sheet.contains(" \(count.asked) ") && sheet.contains(" \(count.matched) "), "\(count.asked) \(count.matched)")

    // The figure's machine takes one step per character, and the steps that read nothing are reconsume steps.
    let steps = TokenizerSketch(home).steps.count - 1
    #expect(try reading("markup", "a-machine-for-tags", language).contains(grouped(steps)), "\(grouped(steps)) passos")
}
