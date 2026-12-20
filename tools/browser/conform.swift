// O juiz do curso: abre páginas num WKWebView fora da tela e compara o que o WebKit fez com o que
// o motor de referência faz no JavaScriptCore, como no app. Compara a árvore do DOM, o estilo
// computado de cada elemento, as caixas dos blocos e dos elementos em linha, as linhas (onde cada
// palavra quebra e onde começa) e o elemento sob pontos sorteados.
//
//   swift tools/browser/conform.swift              300 páginas aleatórias
//   swift tools/browser/conform.swift 50 1000      50 páginas, a partir da semente 1000
//   swift tools/browser/conform.swift --page x.html  uma página, com todas as diferenças
//   swift tools/browser/conform.swift --site         as páginas do site de bolso, nos dois idiomas
//   swift tools/browser/conform.swift --trees x.json uma lista de trechos de HTML, só a árvore
//   swift tools/browser/conform.swift --pages x.json uma lista de trechos de HTML, com tudo
//   swift tools/browser/conform.swift --write 12      grava as 12 primeiras páginas, com o que o
//                                                    WebKit fez, em Resources/browser/js/webkitcases.ts

import AppKit
import JavaScriptCore
import WebKit

let repo = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("../..").standardized
func source(_ path: String) -> String { try! String(contentsOf: repo.appendingPathComponent(path), encoding: .utf8) }

let args = Array(CommandLine.arguments.dropFirst())
// Os arquivos de `--page` ou de `--site`, comparados um por um com todas as diferenças.
let files: [String]? = args.contains("--site")
    ? ["en", "pt"].flatMap { lang in
        let folder = repo.appendingPathComponent("Resources/browser/site/\(lang)")
        return (try! FileManager.default.contentsOfDirectory(atPath: folder.path)).filter { $0.hasSuffix(".html") }.sorted()
            .map { folder.appendingPathComponent($0).path }
    }
    : args.firstIndex(of: "--page").map { [args[$0 + 1]] }
// Os trechos de `--trees` ou `--pages`: cada um vira uma página inteira; com `--trees`, só a
// árvore é comparada.
let treeOnly = args.contains("--trees")
let snippets = (args.firstIndex(of: "--trees") ?? args.firstIndex(of: "--pages")).map { args[$0 + 1] }.map {
    try! JSONSerialization.jsonObject(with: Data(contentsOf: URL(fileURLWithPath: $0))) as! [String]
}
let numbers = args.filter { Int($0) != nil }.map { Int($0)! }
let writing = args.contains("--write")
let count = snippets?.count ?? files?.count ?? (numbers.first ?? 300)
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

// O que o WebKit fez, no mesmo formato das fotos do motor: `webkitTruth`, de testkit.ts, rodando
// dentro do WKWebView.
let truthSource = ctx.evaluateScript("webkitTruth.toString()")!.toString()!
let props = ctx.evaluateScript("JSON.stringify(WEBKIT_PROPS)")!.toString()!
func truthJS(width: Double) -> String { "JSON.stringify((\(truthSource))(document, window, \(width), \(props)))" }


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
        current = snippets?[index] ?? files.map { try! String(contentsOfFile: $0[index], encoding: .utf8) } ?? ctx.evaluateScript("Pages.make(\(index))").toString()
        web.loadHTMLString(current, baseURL: URL(string: "http://pocket.test/index.html"))
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        webView.evaluateJavaScript(truthJS(width: viewport)) { result, error in
            if let error { print("WebKit:", error); exit(1) }
            ctx.setObject(self.current, forKeyedSubscript: "PAGE" as NSString)
            ctx.setObject(result as! String, forKeyedSubscript: "TRUTH" as NSString)
            let out = ctx.evaluateScript("JSON.stringify(webkitDifferences(PAGE, JSON.parse(TRUTH), __reference, \(treeOnly)))").toString()!
            let o = try! JSONSerialization.jsonObject(with: Data(out.utf8)) as! [String: Any]
            let errs = o["errs"] as! [String]
            for (k, v) in o["counts"] as! [String: Int] { self.totals[k, default: 0] += v }
            if errs.isEmpty {
                self.clean += 1
                if writing { self.recorded.append((self.current, result as! String)) }
            } else {
                for e in errs { self.failures[String(e.split(separator: " ").first ?? ""), default: 0] += 1 }
                let name = files.map { URL(fileURLWithPath: $0[self.index]).pathComponents.suffix(2).joined(separator: "/") } ?? "page \(self.index)"
                print("\(name):\n  " + errs.prefix(files == nil ? 6 : 200).joined(separator: "\n  "))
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
