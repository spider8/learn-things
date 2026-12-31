// The course judge: opens pages in an off-screen WKWebView and compares what WebKit did with what
// the reference engine does in JavaScriptCore, as in the app. Compares the DOM tree, the computed
// style of each element, the boxes of block and inline elements, the lines (where each word breaks
// and where it starts) and the element under random points.
//
//   swift tools/browser/conform.swift              300 random pages
//   swift tools/browser/conform.swift 50 1000      50 pages, starting from seed 1000
//   swift tools/browser/conform.swift --page x.html  one page, with every difference
//   swift tools/browser/conform.swift --site         the pocket site pages, in both languages
//   swift tools/browser/conform.swift --trees x.json a list of HTML snippets, only the tree
//   swift tools/browser/conform.swift --pages x.json a list of HTML snippets, with everything
//   swift tools/browser/conform.swift --write 12      saves the first 12 pages, with what
//                                                    WebKit did, in Resources/browser/js/webkitcases.ts

import AppKit
import JavaScriptCore
import WebKit

let repo = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("../..").standardized
func source(_ path: String) -> String { try! String(contentsOf: repo.appendingPathComponent(path), encoding: .utf8) }

let args = Array(CommandLine.arguments.dropFirst())
// The files from `--page` or `--site`, compared one by one with every difference.
let files: [String]? = args.contains("--site")
    ? ["en", "pt"].flatMap { lang in
        let folder = repo.appendingPathComponent("Resources/browser/site/\(lang)")
        return (try! FileManager.default.contentsOfDirectory(atPath: folder.path)).filter { $0.hasSuffix(".html") }.sorted()
            .map { folder.appendingPathComponent($0).path }
    }
    : args.firstIndex(of: "--page").map { [args[$0 + 1]] }
// The snippets from `--trees` or `--pages`: each one becomes a whole page; with `--trees`, only the
// tree is compared.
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

// What WebKit did, in the same format as the engine's snapshots: `webkitTruth`, from testkit.ts,
// running inside the WKWebView.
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

    /// The cases the repository tests use in place of WebKit: each page and what it did with it,
    /// one per line. Only writes if all of them matched.
    func record() {
        guard clean == count else { print("not written: some pages differ"); return }
        let lines = recorded.map { "  { html: \(json($0.page)), truth: \($0.truth) }," }
        let file = """
        /* Generated by tools/browser/conform.swift --write \(count). Do not edit by hand.
           Pages from the generator in tools/browser/pages.js and what WebKit did with each one: the
           tree, the computed styles, the boxes, the words, the runs of text and the element under 40
           points. The judge is webkitDifferences, in testkit.ts. */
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
