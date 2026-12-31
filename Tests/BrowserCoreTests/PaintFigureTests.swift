import Foundation
import LearnCore
import Testing
@testable import BrowserUI

/// One line per piece, with neighboring text from the same element joined, as the figure shows them.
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
    // One block at a time puts the second block's background after the overflowing text, and only
    // that text ends up under it.
    let pieces = PaintedPage.overflow(lang).pieces, order = PaintedPage.blockByBlock
    #expect(order.sorted() == pieces.map(\.id))
    let yellow = order.firstIndex(of: 1)!
    #expect(order[..<yellow].filter { id in id > 1 && pieces[id].rect.intersects(pieces[1].rect) } == [3])
}

/// The figure's click at every pixel of the page, against `hitTest`.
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

/// From top to bottom at the point all three cover, as answered by WebKit's
/// `document.elementsFromPoint` for the 60 combinations: A at `auto`, 0, 1, 2 and 3, B from 0 to 3
/// and C at `auto`, 1 and 9999, in that order.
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
