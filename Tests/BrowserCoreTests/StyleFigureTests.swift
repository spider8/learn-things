import Foundation
import JavaScriptCore
import LearnCore
import PieceCore
import Testing
@testable import BrowserCore
@testable import BrowserUI

/// As figuras do estilo mostram o que o motor de referência calcula.

private func evaluate<T: Decodable & Sendable>(_ script: String, as type: T.Type) async throws -> T {
    let output = await engine.pieces.perform { () -> String? in
        guard let ctx = JSContext(virtualMachine: JSVirtualMachine()) else { return nil }
        for (name, source) in [("fonts", sources.fonts), ("kernel", sources.kernel), ("pieces", sources.pieces), ("reference", sources.reference)] {
            guard let js = try? engine.pieces.compiled(PieceScript(name: name, source: source)) else { return nil }
            ctx.evaluateScript(js)
        }
        let value = ctx.evaluateScript("""
            const P = __reference;
            const find = (node, tag) => node.tag === tag ? node : (node.children || []).map(c => find(c, tag)).find(Boolean);
            JSON.stringify((function () { \(script) })())
            """)
        return ctx.exception.map { "exception: \($0)" } ?? value?.toString()
    }
    return try JSONDecoder().decode(type, from: Data(try #require(output).utf8))
}

/// Tirada a vencedora, vence a de cima na fila: assim cada lugar dela é conferido, e não só o último.
@Test(arguments: CascadeSketch.Question.allCases)
func cascadeFigureSortsLikeTheEngine(question: CascadeSketch.Question) async throws {
    func css(_ origin: CascadeSketch.Origin, _ rules: [CascadeSketch.Rule]) -> String {
        rules.filter { $0.origin == origin }
            .map { "\($0.selector) { \($0.declarations.map(\.text).joined(separator: "; ")) }" }.joined(separator: "\n")
    }
    let queue = CascadeSketch.candidates(question)
    var rules = CascadeSketch.rules
    for candidate in queue.reversed() {
        let style = rules.first { $0.origin == .inline }?.declarations.map(\.text).joined(separator: "; ") ?? ""
        let p = "<p class=\"note\" style=\"\(style)\">x</p>"
        let page = "<!DOCTYPE html>" + (question.inDiv ? "<div>\(p)</div>" : p)
        let winner = try await evaluate("""
            const el = find(P.buildTree(P.tokenize(\(PieceRunner.jsString(page)))), 'p');
            const sheets = [
              { origin: 'agent', rules: P.parseStylesheet(\(PieceRunner.jsString(css(.agent, rules)))) },
              { origin: 'author', rules: P.parseStylesheet(\(PieceRunner.jsString(css(.author, rules)))) },
            ];
            return [cssText(P.cascade(el, sheets, P)['\(question.property)'])];
            """, as: [String].self)
        #expect(winner == [candidate.declaration.value])
        rules.removeAll { rule in
            rule.origin == candidate.origin && rule.specificity == candidate.specificity
        }
    }
}

@Test func cascadeFigureCountsSpecificity() async throws {
    for rule in CascadeSketch.rules where rule.origin != .inline {
        let counts = try await evaluate("return P.parseSelectors(P.tokenizeCSS(\(PieceRunner.jsString(rule.selector))))[0].specificity;", as: [Int].self)
        #expect(counts == rule.specificity, "\(rule.selector)")
    }
    for (name, hex) in CascadeSketch.colors {
        let color = try await evaluate("return NAMED_COLORS['\(name)'];", as: String?.self)
        #expect(color.flatMap { UInt32($0, radix: 16) } == hex, "\(name)")
    }
}

@Test func valueStagesFigureMatchesTheEngine() async throws {
    struct Values: Decodable { let cascaded, computed, used: [String] }
    // Os 8px de margem do body deixam 784 dos 800px da janela.
    let values = try await evaluate("""
        const page = render('<!DOCTYPE html><p style="width: 50%; margin-left: 2em">x</p>', \(ValueStages.parentWidth + 16), P);
        const el = find(page.document, 'p');
        const names = \(ValueStages.properties);
        const boxOf = box => box.node === el ? box : box.children.map(boxOf).find(Boolean);
        const box = boxOf(page.root);
        const px = v => typeof v === 'number' ? v + 'px' : v;
        const declared = P.cascade(el, page.sheets, P);
        const style = page.styles.get(el);
        return {
          cascaded: names.map(n => declared[n] ? cssText(declared[n]) : '—'),
          computed: names.map(n => px(style[n])),
          used: [px(box.width), px(box.margin.left), px(box.style['font-size'])],
        };
        """, as: Values.self)
    #expect(values.cascaded == ValueStages.cascaded)
    #expect(values.computed == ValueStages.computed)
    #expect(values.used == ValueStages.used)
}

@Test func lineHeightFigureMatchesTheEngine() async throws {
    let heights = try await evaluate("""
        return ['150%', '1.5'].map(value => {
          const page = render('<!DOCTYPE html><div style="font-size: 10px; line-height: ' + value + '"><h1 style="font-size: 32px">x</h1></div>', 800, P);
          const h1 = find(page.document, 'h1');
          const boxOf = box => box.node === h1 ? box : box.children.map(boxOf).find(Boolean);
          return boxOf(page.root).height;
        });
        """, as: [Double].self)
    #expect(heights == [Double(InheritedLineHeight.fromPercent), Double(InheritedLineHeight.fromNumber)])
}
