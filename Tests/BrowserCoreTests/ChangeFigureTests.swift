import Foundation
import LearnCore
import Testing
@testable import BrowserCore
@testable import BrowserUI

/// What differs from the engine at each stage when one thing changes on the WorldWideWeb page, at
/// 800 px. The indices are those of the page before the change; `drawn` has every painted line and
/// rectangle, with the index of the line from before (from 100 up, a new line) and, at the end, 1
/// if the line comes out in another ink.
private let changeScript = """
    const run = html => {
      const r = render(html, 800, P), id = new Map(), styles = [], boxes = [], lines = [], shape = new Map();
      const name = (n, p) => { id.set(n, p); (n.children ?? []).forEach((c, k) => name(c, p + '/' + k)); };
      name(r.document, '');
      for (const [el, s] of r.styles) styles.push([id.get(el), JSON.stringify(s)]);
      const add = (box, ...v) => shape.set(box, (shape.get(box) ?? '') + v + ';');
      const walk = (b, p) => {
        const me = b.node ? id.get(b.node) : p + '?';
        boxes.push([b.kind + me, b]);
        if (b.kind === 'block' || b.kind === 'anonymous') add(b, b.x, b.y, b.width, b.height);
        b.lines.forEach((l, i) => {
          lines.push([me + '#' + i, JSON.stringify([l.y, l.height, l.fragments.map(f => [f.text, f.x])]), [l.x, l.y, l.width, l.height], JSON.stringify([l.y, l.fragments.map(f => [f.text, f.x, f.color])])]);
          l.fragments.forEach(f => add(f.box, f.text, f.x, f.baseline));
          l.inlines.forEach(i => add(i.box, i.x, i.y, i.width, i.height));
        });
        b.children.forEach((c, i) => walk(c, me + '.' + i));
      };
      walk(r.root, '');
      return { styles, boxes: boxes.map(([k, b]) => [k, shape.get(b) ?? '']), lines,
        items: r.display.map(d => JSON.stringify(d)), rects: r.display.filter(d => d.type === 'rect').map(d => [d.x, d.y, d.width, d.height]) };
    };
    const base = run(html), whole = v => v.map(x => Math.round(x));
    const differ = (a, b) => { const now = new Map(b); return a.flatMap(([k, v], i) => now.get(k) === v ? [] : [i]); };
    const out = { styles: base.styles.length, boxes: base.boxes.length, lines: base.lines.length, items: base.items.length };
    out.changes = changes.map(([from, to]) => {
      if (!html.includes(from)) throw new Error(from);
      const now = run(html.replace(from, to)), left = new Map();
      now.items.forEach(i => left.set(i, (left.get(i) ?? 0) + 1));
      let extra = 100;
      return { styles: differ(base.styles, now.styles), boxes: differ(base.boxes, now.boxes), lines: differ(base.lines, now.lines),
        items: base.items.flatMap((item, i) => { const n = left.get(item) ?? 0; left.set(item, n - 1); return n > 0 ? [] : [i]; }),
        rects: now.rects.map(whole),
        drawn: now.lines.map(([k, , r, ink]) => { const i = base.lines.findIndex(l => l[0] === k); return [i < 0 ? extra++ : i, ...whole(r), i >= 0 && base.lines[i][3] === ink ? 0 : 1]; }) };
    });
    return out;
    """

/// What changes in the page's CSS or HTML in each case of the figure.
private let changeEdits: [(ChangeSketch.Change, String, String)] = [
    (.base, "", ""),
    (.width, ".page { margin", ".page { width: 500px; margin"),
    (.hidden, ".lead {", ".lead { display: none;"),
    (.text, "</h1>", " 2</h1>"),
    (.color, "line-height: 1.5; color: #222", "line-height: 1.5; color: #333"),
]

private struct EngineChanges: Decodable, Sendable {
    struct Change: Decodable, Sendable { let styles, boxes, lines, items: [Int]; let rects, drawn: [[Int]] }
    let styles, boxes, lines, items: Int
    let changes: [Change]
}

@Test(arguments: AppLanguage.allCases)
func changeCostFigureCountsWhatTheEngineChanges(lang: AppLanguage) async throws {
    let html = try #require(try BrowserSources.site(from: resources, language: lang)["worldwideweb.html"])
    let real = try await pageEngine("const html = \(jsJSON(html)), changes = \(jsJSON(changeEdits.map { [$0.1, $0.2] }));" + changeScript, as: EngineChanges.self)
    let sketch = ChangeSketch.data(lang)
    #expect(sketch.styles == real.styles && sketch.boxes == real.boxes && sketch.lines == real.lines && sketch.items == real.items)
    for (edit, change) in zip(changeEdits, real.changes) {
        let drawn = sketch.result(edit.0)
        let lit: [[Int]] = [drawn.styles, drawn.boxes, drawn.lines, drawn.items].map { $0.flatMap { Array($0) } }
        #expect(lit == [change.styles, change.boxes, change.lines, change.items], "\(edit.0)")
        #expect(drawn.rects == change.rects && drawn.drawn == change.drawn, "\(edit.0)")
    }
}

@Test func forcedLayoutCountsOneLayoutPerRead() {
    let mixed = ForcedLayout(apart: false), apart = ForcedLayout(apart: true)
    #expect(mixed.layouts == ForcedLayout.paragraphs && apart.layouts == 1)
    #expect(mixed.steps.first?.layout == false && apart.steps.last?.layout == true)
}
