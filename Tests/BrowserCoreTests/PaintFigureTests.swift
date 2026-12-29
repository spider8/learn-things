import Foundation
import LearnCore
import Testing
@testable import BrowserUI

/// Uma linha por pedaço, com os textos vizinhos do mesmo elemento juntos, como a figura os mostra.
private let paintedPieces = """
    const pieces = html => {
      const { root, display } = page(html, 300), out = [], tag = n => n.kind === 'element' ? [n.tag, ...tag(n.parent)] : [];
      const all = blocks(root);
      for (const item of display.filter(i => i.type === 'rect')) {
        const box = all.find(b => b.x === item.x && b.y === item.y && b.height === item.height && b.style['background-color'][3] > 0);
        out.push({ text: item.color.slice(0, 3).map(v => v.toString(16).padStart(2, '0')).join(''), rect: [item.x, item.y, item.width, item.height], path: tag(box.node) });
      }
      const texts = [];
      for (const box of all) for (const line of box.lines) for (const f of line.fragments) {
        const m = fontMetrics(f.font), path = tag(f.box.node.parent), last = texts.at(-1);
        if (last && last.rect[1] === f.baseline - m.ascent && last.rect[0] + last.rect[2] === f.x && last.path.join() === path.join()) { last.text += f.text; last.rect[2] += f.width; }
        else texts.push({ text: f.text, rect: [f.x, f.baseline - m.ascent, f.width, m.ascent + m.descent], path });
      }
      const drawn = display.filter(i => i.type === 'text').map(i => i.text).join('');
      if (drawn !== texts.map(t => t.text).join('')) throw new Error('ordem');
      return [...out, ...texts];
    };
    """

private struct EnginePiece: Decodable, Equatable, Sendable {
    let text: String
    let rect: [Double]
    let path: [String]
}

private extension PaintedPiece {
    var enginePiece: EnginePiece {
        let text = switch paint {
        case .background(let color): String(format: "%06x", color)
        case .text(let text, _, _): text
        case .nothing: ""
        }
        return EnginePiece(text: text, rect: [rect.minX, rect.minY, rect.width, rect.height], path: path)
    }
}

@Test(arguments: AppLanguage.allCases)
func paintedPagesMatchTheEngine(lang: AppLanguage) async throws {
    for page in [PaintedPage.overflow(lang), .link(lang)] {
        let real = try await pageEngine(paintedPieces + "return pieces(\(jsJSON(page.html)));", as: [EnginePiece].self)
        #expect(page.pieces.filter { $0.paint != .nothing }.map(\.enginePiece) == real)
    }
    // Um bloco de cada vez põe o fundo do segundo depois do texto que transborda, e só esse texto fica embaixo dele.
    let pieces = PaintedPage.overflow(lang).pieces, order = PaintedPage.blockByBlock
    #expect(order.sorted() == pieces.map(\.id))
    let yellow = order.firstIndex(of: 1)!
    #expect(order[..<yellow].filter { id in id > 1 && pieces[id].rect.intersects(pieces[1].rect) } == [3])
}

/// O clique da figura em cada pixel da página, contra `hitTest`.
@Test(arguments: AppLanguage.allCases)
func hitTestFigureAnswersLikeTheEngine(lang: AppLanguage) async throws {
    let page = PaintedPage.link(lang)
    let real = try await pageEngine("""
        const root = page(\(jsJSON(page.html)), 300).root, tag = n => n && n.kind === 'element' ? [n.tag, ...tag(n.parent)] : [], out = [];
        for (let y = 0; y < 52; y++) for (let x = 0; x < 300; x++) { const el = P.hitTest(root, x, y); out.push(tag(el).join(' ') + ' ' + P.linkAt(el)); }
        return out;
        """, as: [String].self)
    for y in 0..<52 {
        for x in 0..<300 {
            let path = page.pieces[page.hit(x, y)].path
            #expect(path.joined(separator: " ") + (path.contains("a") ? " b.html" : " null") == real[y * 300 + x], "\(x), \(y)")
        }
    }
}

/// De cima para baixo no ponto que as três cobrem, na resposta de `document.elementsFromPoint` do WebKit para as 60
/// combinações: A em `auto`, 0, 1, 2 e 3, B de 0 a 3 e C em `auto`, 1 e 9999, nessa ordem.
@Test func stackingFigureMatchesWebKit() {
    let webKit = """
        BCA CBA CBA BCA BCA CBA BCA BCA CBA BCA BCA CBA
        BCA BCA BCA BCA BCA BCA BCA BCA BCA BCA BCA BCA
        CAB CAB CAB BCA BCA BCA BCA BCA BCA BCA BCA BCA
        CAB CAB CAB CAB CAB CAB BCA BCA BCA BCA BCA BCA
        CAB CAB CAB CAB CAB CAB CAB CAB CAB BCA BCA BCA
        """.split(whereSeparator: \.isWhitespace).map(String.init)
    let sketches = [nil, 0, 1, 2, 3].flatMap { a in (0...3).flatMap { b in [nil, 1, 9999].map { StackingSketch(a: a, b: b, c: $0) } } }
    #expect(sketches.map { $0.order.reversed().map(\.rawValue).joined() } == webKit)
}
