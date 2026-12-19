// O juiz do curso: abre páginas num WKWebView fora da tela e compara o que o WebKit fez com o que
// o motor de referência faz no JavaScriptCore, como no app. Compara a árvore do DOM, o estilo
// computado de cada elemento, as caixas dos blocos e dos elementos em linha, as linhas (onde cada
// palavra quebra e onde começa) e o elemento sob pontos sorteados.
//
//   swift tools/browser/conform.swift              300 páginas aleatórias
//   swift tools/browser/conform.swift 50 1000      50 páginas, a partir da semente 1000
//   swift tools/browser/conform.swift --page x.html  uma página, com todas as diferenças
//   swift tools/browser/conform.swift --trees x.json uma lista de trechos de HTML, só a árvore
//   swift tools/browser/conform.swift --write 12      grava as 12 primeiras páginas, com o que o
//                                                    WebKit fez, em Resources/browser/js/webkitcases.ts

import AppKit
import JavaScriptCore
import WebKit

let repo = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("../..").standardized
func source(_ path: String) -> String { try! String(contentsOf: repo.appendingPathComponent(path), encoding: .utf8) }

let args = Array(CommandLine.arguments.dropFirst())
let pageFile = args.firstIndex(of: "--page").map { args[$0 + 1] }
// Os trechos de `--trees`: cada um vira uma página inteira, e só a árvore é comparada.
let snippets = args.firstIndex(of: "--trees").map { args[$0 + 1] }.map {
    try! JSONSerialization.jsonObject(with: Data(contentsOf: URL(fileURLWithPath: $0))) as! [String]
}
let numbers = args.filter { Int($0) != nil }.map { Int($0)! }
let writing = args.contains("--write")
let count = snippets?.count ?? (pageFile == nil ? (numbers.first ?? 300) : 1)
let start = snippets == nil && !writing && numbers.count > 1 ? numbers[1] : 0
let viewport = 800.0

let ctx = JSContext()!
ctx.exceptionHandler = { _, e in print("JS:", e!.toString()!, e!.objectForKeyedSubscript("stack")!.toString()!); exit(1) }
ctx.evaluateScript("var self = this;")
ctx.evaluateScript(source("Resources/shared/js/sucrase.js"))
for file in ["fonts.ts", "kernel.ts", "pieces.ts", "testkit.ts", "reference.ts"] {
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
  // Cada elemento como [caminho, tag, valores na ordem de WEBKIT_PROPS, retângulo, renderizado].
  const PROPS = \(ctx.evaluateScript("JSON.stringify(WEBKIT_PROPS)")!.toString()!);
  const elements = [...document.querySelectorAll('*')].map(el => {
    const cs = getComputedStyle(el); const r = el.getBoundingClientRect();
    return [path(el), el.tagName.toLowerCase(), PROPS.map(p => cs.getPropertyValue(p)), [r.x, r.y, r.width, r.height], el.getClientRects().length > 0];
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


final class Judge: NSObject, WKNavigationDelegate {
    let web = WKWebView(frame: NSRect(x: 0, y: 0, width: viewport, height: 20000))
    var index = start
    var current = ""
    var clean = 0
    var totals: [String: Int] = [:]
    var failures: [String: Int] = [:]
    var recorded: [(page: String, truth: String)] = []

    func next() {
        if index == start + count { finish() }
        current = snippets?[index] ?? pageFile.map { try! String(contentsOfFile: $0, encoding: .utf8) } ?? ctx.evaluateScript("Pages.make(\(index))").toString()
        web.loadHTMLString(current, baseURL: URL(string: "http://pocket.test/index.html"))
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        webView.evaluateJavaScript(truthJS) { result, error in
            if let error { print("WebKit:", error); exit(1) }
            ctx.setObject(self.current, forKeyedSubscript: "PAGE" as NSString)
            ctx.setObject(result as! String, forKeyedSubscript: "TRUTH" as NSString)
            let out = ctx.evaluateScript("JSON.stringify(webkitDifferences(PAGE, JSON.parse(TRUTH), __reference, \(snippets != nil)))").toString()!
            let o = try! JSONSerialization.jsonObject(with: Data(out.utf8)) as! [String: Any]
            let errs = o["errs"] as! [String]
            for (k, v) in o["counts"] as! [String: Int] { self.totals[k, default: 0] += v }
            if errs.isEmpty {
                self.clean += 1
                if writing { self.recorded.append((self.current, result as! String)) }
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

    /// Os casos que os testes do repositório usam no lugar do WebKit: cada página e o que ele fez
    /// com ela, uma por linha. Só grava se todas bateram.
    func record() {
        guard clean == count else { print("not written: some pages differ"); return }
        let lines = recorded.map { "  { html: \(json($0.page)), truth: \($0.truth) }," }
        let file = """
        /* Gerado por tools/browser/conform.swift --write \(count). Não edite à mão.
           Páginas do gerador de tools/browser/pages.js e o que o WebKit fez com cada uma: a árvore,
           os estilos computados, as caixas, as palavras, os trechos de texto e o elemento sob 40
           pontos. O juiz é webkitDifferences, em testkit.ts. */
        const WEBKIT_CASES: { html: string; truth: any }[] = [
        \(lines.joined(separator: "\n"))
        ];

        """
        try! file.write(to: repo.appendingPathComponent("Resources/browser/js/webkitcases.ts"), atomically: true, encoding: .utf8)
        print("wrote \(recorded.count) pages to Resources/browser/js/webkitcases.ts")
    }

    func json(_ text: String) -> String {
        String(data: try! JSONSerialization.data(withJSONObject: text, options: [.fragmentsAllowed, .withoutEscapingSlashes]), encoding: .utf8)!
    }

    func finish() {
        if writing { record() }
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
