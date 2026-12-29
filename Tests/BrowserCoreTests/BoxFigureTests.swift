import Foundation
import JavaScriptCore
import LearnCore
import PieceCore
import Testing
@testable import BrowserCore
@testable import BrowserUI

/// As figuras das caixas, das linhas, da pintura e dos endereços mostram o que o motor de referência calcula.
/// O que o motor do curso não faz é comparado com o que o WebKit deste Mac respondeu, escrito aqui.

func pageEngine<T: Decodable & Sendable>(_ script: String, as type: T.Type) async throws -> T {
    let output = await engine.pieces.perform { () -> String? in
        guard let ctx = JSContext(virtualMachine: JSVirtualMachine()) else { return nil }
        for (name, source) in [("fonts", sources.fonts), ("kernel", sources.kernel), ("pieces", sources.pieces), ("reference", sources.reference)] {
            guard let js = try? engine.pieces.compiled(PieceScript(name: name, source: source)) else { return nil }
            ctx.evaluateScript(js)
        }
        let value = ctx.evaluateScript("""
            const P = __reference;
            const page = (html, width) => render('<!DOCTYPE html>' + html, width, P);
            const blocks = (box, out = []) => { if (box.kind === 'block') out.push(box); box.children.forEach(b => blocks(b, out)); return out; };
            JSON.stringify((function () { \(script) })())
            """)
        return ctx.exception.map { "exception: \($0)" } ?? value?.toString()
    }
    return try JSONDecoder().decode(type, from: Data(try #require(output).utf8))
}

func jsJSON(_ value: some Encodable) throws -> String { String(decoding: try JSONEncoder().encode(value), as: UTF8.self) }

@Test func boxModelFigureAddsUpLikeTheEngine() async throws {
    let boxes = [80.0, 200, 300].flatMap { w in [0.0, 10, 24].flatMap { p in [0.0, 5, 12].map { BoxModelSketch(width: w, padding: p, border: $0, margin: 16) } } }
    let html = boxes.map { "<div style=\"width: \($0.width)px; padding: \($0.padding)px; border: \($0.border)px solid; margin: \($0.margin)px\"></div>" }
    let widths = try await pageEngine("return \(jsJSON(html)).map(h => blocks(page(h, 800).root).at(-1).width);", as: [Double].self)
    #expect(widths == boxes.map(\.outside))
    // `box-sizing` não existe no motor: no WebKit, 200 com 10 e 5 dá uma caixa de 200 e um conteúdo de 170.
    let inside = BoxModelSketch(borderBox: true)
    #expect(inside.outside == 200 && inside.content == 170)
}

@Test func boxTreeFigureEndsLikeTheEngine() async throws {
    for lang in AppLanguage.allCases {
        for example in [BoxTreeSketch.Example.mixed, .spaces] {
            let sketch = BoxTreeSketch(example, lang)
            let shown = try await pageEngine("""
                const out = [];
                const show = (box, depth) => {
                  const name = box.kind === 'text' ? `text ${JSON.stringify(box.text)}` : box.kind === 'anonymous' ? 'anonymous' : `${box.kind} ${box.node.tag}`;
                  out.push('  '.repeat(depth) + name);
                  box.children.forEach(b => show(b, depth + 1));
                };
                show(page(\(PieceRunner.jsString(sketch.html)), 800).root.children[0].children[0], 0);
                return out;
                """, as: [String].self)
            #expect(BoxTreeSketch.shown(sketch.stages.last!.boxes) == shown, "\(example) \(lang)")
        }
        // Fora do motor: no WebKit o `<a>` são duas linhas, com o bloco entre elas.
        let split = BoxTreeSketch(.split, lang).stages.last!.boxes
        #expect(split.filter { $0.depth == 1 }.map(\.kind) == [.anonymous, .block, .anonymous])
        #expect(split.filter { $0.label == "a" }.map(\.kind) == [.inline, .inline])
    }
}

@Test func widthEquationFigureClosesLikeTheEngine() async throws {
    let cases = WidthEquation.Rule.allCases.flatMap { rule in stride(from: 100.0, through: 1000, by: 60).map { WidthEquation(rule: rule, asked: $0) } }
        + [WidthEquation(rule: .centered, asked: 784), WidthEquation(rule: .centered, asked: 900)]
    let html = cases.map { "<div style=\"\($0.css)\"></div>" }
    let boxes = try await pageEngine("return \(jsJSON(html)).map(h => { const b = blocks(page(h, 800).root).at(-1); return [b.x, b.width]; });", as: [[Double]].self)
    for (equation, box) in zip(cases, boxes) {
        #expect([8 + equation.left, equation.width] == box, "\(equation.css)")
        #expect(equation.left + equation.width + equation.right == WidthEquation.container)
    }
}

@Test(arguments: AppLanguage.allCases)
func widthsDownFigureMatchesTheEngine(lang: AppLanguage) async throws {
    let text = MeasuredText.paragraph(lang)
    let windows = Array(stride(from: 420.0, through: 1000, by: 20))
    let html = "<section style=\"padding: 0 20px\"><div style=\"width: 50%\"><p style=\"margin: 0\">\(text.words.map(\.text).joined(separator: " "))</p></div></section>"
    let pages = try await pageEngine("""
        return \(jsJSON(windows)).map(w => blocks(page(\(PieceRunner.jsString(html)), w).root).map(b => [b.width, b.height]));
        """, as: [[[Double]]].self)
    for (window, boxes) in zip(windows, pages) {
        let sketch = WidthsDown(window: window, text: text)
        #expect(sketch.widths == boxes.map { $0[0] }, "\(window)")
        #expect(sketch.heights == boxes.map { $0[1] }, "\(window)")
    }
}

@Test func marginFigurePlacesBlocksLikeTheEngine() async throws {
    let steps = Array(stride(from: -30.0, through: 40, by: 10))
    let cases = steps.flatMap { bottom in steps.map { MarginSketch(bottom: bottom, top: $0) } }
        + stride(from: 0.0, through: 40, by: 10).flatMap { child in
            MarginSketch.Wall.allCases.filter { $0 != .flowRoot }.map { MarginSketch(scene: .parent, child: child, wall: $0) }
        }
        + stride(from: -30.0, through: 50, by: 10).map { MarginSketch(scene: .empty, hollow: $0) }
    let pages = try await pageEngine("return \(jsJSON(cases.map(\.markup))).map(h => blocks(page(h, 300).root).slice(1).map(b => [b.y, b.height]));", as: [[[Double]]].self)
    for (sketch, boxes) in zip(cases, pages) {
        let drawn = sketch.result.blocks.filter { $0.id != "text" }
        // Entre irmãos o `body` não é desenhado.
        #expect(drawn.map { [$0.y, $0.height] } == Array(sketch.scene == .parent ? boxes[...] : boxes[1...]), "\(sketch.markup)")
    }
    // `flow-root` não existe no motor. No WebKit, a `section` fica em 8, com 48 de altura, e o filho em 38.
    let open = MarginSketch(scene: .parent, wall: .flowRoot).result.blocks
    #expect(open.map(\.y) == [8, 8, 38] && open[1].height == 48)
}

/// Com o bloco vazio em −30, os dois nomes caíam um no outro, e a linha do vazio cortava o segundo.
@Test(arguments: [7.5, 10.5]) func marginFigureKeepsItsNamesApart(room: Double) throws {
    for hollow in stride(from: -30.0, through: 50, by: 1) {
        let sketch = MarginSketch(scene: .empty, hollow: hollow), centers = sketch.nameCenters(room: room)
        let first = try #require(centers["1"]), second = try #require(centers["2"]), empty = try #require(centers["0"])
        let line = try #require(sketch.result.blocks.first { $0.id == "0" }).y
        #expect(abs(second - empty) >= min(room, 9), "\(hollow)")
        #expect(abs(first - empty) >= room, "\(hollow)")
        #expect(abs(second - line) >= 4.5, "\(hollow): a linha corta o nome")
    }
    for gap in stride(from: -30.0, through: 0, by: 1) {
        let centers = MarginSketch(bottom: gap, top: 0).nameCenters(room: room)
        #expect(abs(centers["1"]! - centers["2"]!) >= room, "\(gap)")
    }
}

@Test(arguments: AppLanguage.allCases) func marginFigureHasNoMarginToLeaveAtZero(lang: AppLanguage) {
    let notes = [0.0, 10].map { MarginSketch(scene: .parent, child: $0).note(lang) }
    #expect(notes[0] != notes[1] && notes[0].contains(lang.t("has no margin", "sem margem")))
}

@Test(arguments: AppLanguage.allCases)
func measuredTextIsMeasuredByTheEngine(lang: AppLanguage) async throws {
    let text = MeasuredText.paragraph(lang)
    let words = text.words.enumerated().map { $1.text + ($0 < text.words.count - 1 ? " " : "") }
    let widths = try await pageEngine("return \(jsJSON(words)).map(w => measureText(w, { family: 'Times', size: 16, weight: 400, style: 'normal' }));", as: [Double].self)
    #expect(widths == text.words.map(\.width))
}

/// O fundo da tela é o do `html` ou, sem ele, o do `body` (CSS Backgrounds 3, §2.11): quem o pinta é quem
/// desenha a lista, e a peça `paint` não muda.
@Test func pageBackgroundGoesToTheWholeCanvas() async throws {
    let pages = ["<p>a", "<body style=\"background-color: pink\"><p>a", "<html style=\"background-color: gold\"><body style=\"background-color: pink\"><p>a"]
    let colors = try await pageEngine("return \(jsJSON(pages)).map(h => colorText(canvasColor(page(h, 300).root)));", as: [String].self)
    #expect(colors == ["rgb(255, 255, 255)", "rgb(255, 192, 203)", "rgb(255, 215, 0)"])
}
