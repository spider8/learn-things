// O juiz do curso: abre páginas num WKWebView fora da tela e compara o que o WebKit fez com o que
// o motor de referência faz no JavaScriptCore, como no app. Compara a árvore do DOM, o estilo
// computado de cada elemento, as caixas dos blocos e dos elementos em linha, as linhas (onde cada
// palavra quebra e onde começa) e o elemento sob pontos sorteados.
//
//   swift tools/browser/conform.swift              300 páginas aleatórias
//   swift tools/browser/conform.swift 50 1000      50 páginas, a partir da semente 1000
//   swift tools/browser/conform.swift --page x.html  uma página, com todas as diferenças

import AppKit
import JavaScriptCore
import WebKit

let repo = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("../..").standardized
func source(_ path: String) -> String { try! String(contentsOf: repo.appendingPathComponent(path), encoding: .utf8) }

let args = Array(CommandLine.arguments.dropFirst())
let pageFile = args.firstIndex(of: "--page").map { args[$0 + 1] }
let numbers = args.filter { Int($0) != nil }.map { Int($0)! }
let count = pageFile == nil ? (numbers.first ?? 300) : 1
let start = numbers.count > 1 ? numbers[1] : 0
let viewport = 800.0

let ctx = JSContext()!
ctx.exceptionHandler = { _, e in print("JS:", e!.toString()!, e!.objectForKeyedSubscript("stack")!.toString()!); exit(1) }
ctx.evaluateScript("var self = this;")
ctx.evaluateScript(source("Resources/shared/js/sucrase.js"))
for file in ["fonts.ts", "kernel.ts", "pieces.ts", "reference.ts"] {
    let js = ctx.objectForKeyedSubscript("__tsStrip").call(withArguments: [source("Resources/browser/js/" + file)])!.toString()!
    ctx.evaluateScript(js, withSourceURL: URL(string: file))
}
ctx.evaluateScript(source("tools/browser/pages.js"))

// O que o WebKit fez, no mesmo formato das fotos do motor. Os elementos são nomeados pelo
// caminho de índices na árvore, que é o mesmo nos dois lados quando as árvores batem.
let truthJS = """
(() => {
  const path = el => { const out = []; for (let n = el; n && n.parentElement; n = n.parentElement) out.unshift([...n.parentElement.children].indexOf(n)); return out.join('.'); };
  const tree = (() => {
    const out = [];
    const walk = (node, depth) => {
      const pad = '| ' + '  '.repeat(depth);
      if (node.nodeType === 1) {
        const tag = node.tagName.toLowerCase();
        out.push(pad + '<' + tag + '>');
        for (const name of [...node.attributes].map(a => a.name).sort()) out.push(pad + '  ' + name + '="' + node.getAttribute(name) + '"');
        for (const c of node.childNodes) walk(c, depth + 1);
      } else if (node.nodeType === 3) out.push(pad + '"' + node.data + '"');
      else if (node.nodeType === 8) out.push(pad + '<!-- ' + node.data + ' -->');
    };
    for (const c of document.childNodes) if (c.nodeType !== 10) walk(c, 0);
    return out.join('\\n');
  })();
  const PROPS = ['display', 'font-size', 'font-weight', 'font-style', 'color', 'background-color', 'text-align',
    'padding-top', 'padding-right', 'padding-bottom', 'padding-left',
    'border-top-width', 'border-right-width', 'border-bottom-width', 'border-left-width',
    'border-top-color', 'border-left-color', 'line-height'];
  const elements = [...document.querySelectorAll('*')].map(el => {
    const cs = getComputedStyle(el); const r = el.getBoundingClientRect();
    const style = {}; for (const p of PROPS) style[p] = cs.getPropertyValue(p);
    return { path: path(el), tag: el.tagName.toLowerCase(), style, rect: [r.x, r.y, r.width, r.height], rendered: el.getClientRects().length > 0 };
  });
  const words = [];
  const walker = document.createTreeWalker(document.body || document.documentElement, NodeFilter.SHOW_TEXT);
  // Na mesma linha as palavras nunca se sobrepõem na horizontal; uma palavra que começa antes de
  // a anterior terminar está na linha de baixo, seja qual for o alinhamento ou a fonte.
  let lastRight = null, lastBlock = null;
  for (let n; (n = walker.nextNode());) {
    const parent = n.parentElement; if (!parent || getComputedStyle(parent).display === 'none') continue;
    let blk = parent; while (blk && getComputedStyle(blk).display !== 'block') blk = blk.parentElement;
    const re = /[^ \\t\\n\\f]+/g; let m;
    while ((m = re.exec(n.data))) {
      const r = document.createRange(); r.setStart(n, m.index); r.setEnd(n, m.index + m[0].length);
      const rc = r.getClientRects()[0]; if (!rc) continue;
      const nl = blk !== lastBlock || rc.x < lastRight - 0.01;
      words.push([m[0], nl, rc.x, rc.y]); lastRight = rc.x + rc.width; lastBlock = blk;
    }
  }
  // Os retângulos de um nó de texto inteiro são exatos, um por linha; os de um trecho no meio
  // do nó o WebKit arredonda, e por isso as palavras servem só para as quebras.
  const texts = [];
  const tw = document.createTreeWalker(document.body || document.documentElement, NodeFilter.SHOW_TEXT);
  for (let n; (n = tw.nextNode());) {
    const r = document.createRange(); r.selectNodeContents(n);
    const rects = [...r.getClientRects()].filter(q => q.width > 0).map(q => [q.x, q.y, q.width, q.height]);
    if (rects.length) texts.push(rects);
  }
  const hits = [];
  for (let k = 0; k < 40; k++) {
    const x = (k * 197) % 800, y = Math.floor((k * 131) % Math.max(50, document.documentElement.getBoundingClientRect().height));
    // O que o WebKit responde 0,03 px ao lado: num ponto em cima de uma borda a resposta muda,
    // e uma diferença ali não prova nada.
    const at = (px, py) => { const el = document.elementFromPoint(px, py); return el ? path(el) : null; };
    const near = [[0.03, 0], [-0.03, 0], [0, 0.03], [0, -0.03]].map(([dx, dy]) => at(x + dx, y + dy));
    hits.push([x, y, at(x, y), near]);
  }
  return JSON.stringify({ tree, elements, words, texts, hits });
})()
"""

ctx.evaluateScript("""
function compare(html, truthText, viewport) {
  const t = JSON.parse(truthText);
  const errs = [];
  const r = render(html, viewport, __reference);
  const tree = serializeTree(r.document);
  if (tree !== t.tree) {
    const a = tree.split('\\n'), b = t.tree.split('\\n');
    const k = a.findIndex((line, i) => line !== b[i]);
    errs.push(`tree differs at line ${k}: mine ${JSON.stringify(a[k])} webkit ${JSON.stringify(b[k])}`);
    return { errs, counts: {} };
  }
  const path = el => { const out = []; for (let n = el; n.parent && n.parent.kind === 'element'; n = n.parent) out.unshift(n.parent.children.filter(c => c.kind === 'element').indexOf(n)); return out.join('.'); };
  const byPath = new Map(elementsOf(r.document).map(el => [path(el), el]));
  const boxes = new Map();
  const inlineRects = new Map();
  const walk = box => {
    if (box.node && box.node.kind === 'element') boxes.set(box.node, box);
    for (const line of box.lines) for (const ir of line.inlines) {
      const list = inlineRects.get(ir.box.node) || []; list.push(ir); inlineRects.set(ir.box.node, list);
    }
    box.children.forEach(walk);
  };
  walk(r.root);
  const px = v => typeof v === 'number' ? v : 0;
  const near = (a, b, tol) => Math.abs(a - b) <= tol;
  let styles = 0, rects = 0, inl = 0;
  for (const w of t.elements) {
    const el = byPath.get(w.path);
    if (!el) { errs.push('no element at ' + w.path); continue; }
    const s = r.styles.get(el);
    const name = el.tag + '@' + w.path;
    const mine = {
      display: s.display, 'font-size': s['font-size'], 'font-weight': String(s['font-weight']), 'font-style': s['font-style'],
      color: colorText(s.color), 'background-color': colorText(s['background-color']), 'text-align': s['text-align'] === 'left' ? 'start' : s['text-align'],
    };
    for (const [k, v] of Object.entries(mine)) {
      const theirs = w.style[k];
      const ok = k === 'font-size' ? near(parseFloat(theirs), v, 0.01) : theirs === v || (k === 'text-align' && theirs === 'left' && v === 'start');
      if (!ok) errs.push(`style ${name} ${k}: mine ${v} webkit ${theirs}`);
      styles++;
    }
    for (const side of ['top', 'right', 'bottom', 'left']) {
      for (const p of ['padding-' + side, `border-${side}-width`]) {
        if (!near(parseFloat(w.style[p]), s[p], 0.01)) errs.push(`style ${name} ${p}: mine ${s[p]} webkit ${w.style[p]}`);
      }
    }
    // getComputedStyle mostra a conta sem o corte em 1/64 que o layout faz: daí a folga.
    if (w.style['line-height'] !== 'normal' && s.display !== 'none') {
      const mineLh = s['line-height'] === 'normal' ? 'normal' : lineHeightOf(s);
      if (mineLh === 'normal' || !near(parseFloat(w.style['line-height']), mineLh, 0.035)) errs.push(`style ${name} line-height: mine ${mineLh} webkit ${w.style['line-height']}`);
    } else if (s['line-height'] !== 'normal' && s.display !== 'none') {
      errs.push(`style ${name} line-height: mine ${JSON.stringify(s['line-height'])} webkit normal`);
    }
    const box = boxes.get(el);
    if (box && (box.kind === 'block')) {
      rects++;
      const mineR = [box.x, box.y, box.width, box.height];
      if (mineR.some((v, k) => !near(v, w.rect[k], 0.02))) errs.push(`box ${name}: mine ${mineR.map(v => +v.toFixed(3))} webkit ${w.rect.map(v => +v.toFixed(3))}`);
    } else if (inlineRects.has(el) && w.rendered) {
      inl++;
      const list = inlineRects.get(el);
      const x0 = Math.min(...list.map(i => i.x)), y0 = Math.min(...list.map(i => i.y));
      const x1 = Math.max(...list.map(i => i.x + i.width)), y1 = Math.max(...list.map(i => i.y + i.height));
      const mineR = [x0, y0, x1 - x0, y1 - y0];
      if (mineR.some((v, k) => !near(v, w.rect[k], 0.05))) errs.push(`inline ${name}: mine ${mineR.map(v => +v.toFixed(3))} webkit ${w.rect.map(v => +v.toFixed(3))}`);
    }
  }
  // As palavras servem para conferir as quebras: mesma sequência, e cada uma na linha certa. Uma
  // palavra é um trecho sem espaço de um mesmo nó de texto, como do lado do WebKit: os dois
  // pedaços de "yo-yo" quebrado no hífen são uma palavra só. No fim da linha o motor já tirou o
  // espaço pendurado, e só o hífen continua a palavra na linha de baixo.
  const words = [];
  let prev = null;
  const lineWalk = box => {
    box.lines.forEach(line => {
      for (const f of line.fragments) {
        const text = f.text.replace(/ $/, '');
        if (!text) { if (prev) prev.spaced = true; continue; }
        const glued = prev && prev.box === f.box && !prev.spaced && (prev.line === line || prev.text.endsWith('-'));
        if (glued) words[words.length - 1][0] += text;
        else words.push([text, !prev || prev.line !== line || prev.block !== box, f.x, f.baseline - fontMetrics(f.font).ascent]);
        prev = { box: f.box, spaced: f.text.endsWith(' '), line, block: box, text };
      }
    });
    box.children.forEach(child => { prev = null; lineWalk(child); });
  };
  lineWalk(r.root);
  if (words.length !== t.words.length) errs.push(`word count: mine ${words.length} webkit ${t.words.length}`);
  let breaks = 0;
  for (let i = 0; i < Math.min(words.length, t.words.length); i++) {
    const m = words[i], w = t.words[i];
    if (m[0] !== w[0]) { errs.push(`word ${i}: mine ${JSON.stringify(m[0])} webkit ${JSON.stringify(w[0])}`); break; }
    if (i > 0 && m[1] !== w[1] && breaks++ < 2) errs.push(`break before word ${i} ${JSON.stringify(w[0])}: mine ${m[1]} webkit ${w[1]}`);
  }
  // Os trechos de texto, nó por nó, na ordem do documento.
  const mineTexts = [];
  const textWalk = box => {
    if (box.kind === 'text') {
      const rects = [];
      const visit = b => {
        for (const line of b.lines) {
          let last = null;
          for (const f of line.fragments) if (f.box === box) {
            const m = fontMetrics(f.font);
            if (last && last.line === line) { last.rect[2] = f.x + f.width - last.rect[0]; continue; }
            last = { line, rect: [f.x, f.baseline - m.ascent, f.width, m.ascent + m.descent] };
            rects.push(last.rect);
          }
        }
        b.children.forEach(visit);
      };
      visit(r.root);
      if (rects.length) mineTexts.push(rects);
    }
    box.children.forEach(textWalk);
  };
  textWalk(r.root);
  let textErrs = 0;
  if (mineTexts.length !== t.texts.length) errs.push(`text nodes: mine ${mineTexts.length} webkit ${t.texts.length}`);
  // O WebKit às vezes parte a linha de um nó em vários retângulos encostados: junta.
  const joined = rects => rects.reduce((out, q) => {
    const p = out[out.length - 1];
    if (p && near(p[1], q[1], 0.02) && near(p[0] + p[2], q[0], 0.02)) p[2] = q[0] + q[2] - p[0];
    else out.push(q.slice());
    return out;
  }, []);
  for (let i = 0; i < Math.min(mineTexts.length, t.texts.length); i++) {
    const a = joined(mineTexts[i]), b = joined(t.texts[i]);
    const bad = a.length !== b.length || a.some((q, k) => q.some((v, j) => !near(v, b[k][j], 0.02)));
    if (bad && textErrs++ < 3) errs.push(`text ${i}: mine ${JSON.stringify(a.map(q => q.map(v => +v.toFixed(3))))} webkit ${JSON.stringify(b.map(q => q.map(v => +v.toFixed(3))))}`);
  }
  let hits = 0;
  let edges = 0;
  for (const [x, y, p, around] of t.hits) {
    const el = hitTest(r.root, x, y);
    const mine = el ? path(el) : null;
    hits++;
    if (mine !== p && around.includes(mine)) { edges++; continue; }
    const rectOf = q => { const w = t.elements.find(e => e.path === q); return w ? ' [' + w.rect.map(v => +v.toFixed(2)) + ']' : ''; };
    if (mine !== p) errs.push(`hit at ${x},${y}: mine ${mine === null ? 'null' : (el.tag + '@' + mine + rectOf(mine))} webkit ${p === null ? 'null' : (byPath.get(p)?.tag + '@' + p + rectOf(p))}`);
  }
  return { errs, counts: { styles, rects, inlines: inl, words: t.words.length, texts: t.texts.length, hits, 'hits on an edge': edges } };
}
""")

final class Judge: NSObject, WKNavigationDelegate {
    let web = WKWebView(frame: NSRect(x: 0, y: 0, width: viewport, height: 20000))
    var index = start
    var current = ""
    var clean = 0
    var totals: [String: Int] = [:]
    var failures: [String: Int] = [:]

    func next() {
        if index == start + count { finish() }
        current = pageFile.map { try! String(contentsOfFile: $0, encoding: .utf8) } ?? ctx.evaluateScript("Pages.make(\(index))").toString()
        web.loadHTMLString(current, baseURL: URL(string: "http://pocket.test/index.html"))
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        webView.evaluateJavaScript(truthJS) { result, error in
            if let error { print("WebKit:", error); exit(1) }
            ctx.setObject(self.current, forKeyedSubscript: "PAGE" as NSString)
            ctx.setObject(result as! String, forKeyedSubscript: "TRUTH" as NSString)
            let out = ctx.evaluateScript("JSON.stringify(compare(PAGE, TRUTH, \(viewport)))").toString()!
            let o = try! JSONSerialization.jsonObject(with: Data(out.utf8)) as! [String: Any]
            let errs = o["errs"] as! [String]
            for (k, v) in o["counts"] as! [String: Int] { self.totals[k, default: 0] += v }
            if errs.isEmpty {
                self.clean += 1
            } else {
                for e in errs { self.failures[String(e.split(separator: " ").first ?? ""), default: 0] += 1 }
                print("page \(self.index):\n  " + errs.prefix(pageFile == nil ? 6 : 200).joined(separator: "\n  "))
                let dir = repo.appendingPathComponent(".build/conform")
                try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
                try? self.current.write(to: dir.appendingPathComponent("page-\(self.index).html"), atomically: true, encoding: .utf8)
            }
            self.index += 1
            self.next()
        }
    }

    func finish() {
        let counts = totals.keys.sorted().map { "\($0) \(totals[$0]!)" }.joined(separator: ", ")
        print("\(count) pages, \(clean) match WebKit; compared \(counts)")
        if !failures.isEmpty { print("differences by kind:", failures.sorted { $0.value > $1.value }.map { "\($0.key) \($0.value)" }.joined(separator: ", ")) }
        exit(clean == count ? 0 : 1)
    }
}

let app = NSApplication.shared
let judge = Judge()
judge.web.navigationDelegate = judge
judge.next()
app.run()
