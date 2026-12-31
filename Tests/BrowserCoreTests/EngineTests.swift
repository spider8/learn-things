import Foundation
import JavaScriptCore
import LearnCore
import PieceCore
import Testing
@testable import BrowserCore

/// The reference engine, in the app's JavaScriptCore: the pages recorded from WebKit come out the
/// same, the filtered html5lib and WPT suites pass, and the judge flags a piece that gets things
/// wrong.

private struct Report: Decodable {
    let pages: Int
    let compared: [String: Int]
    let differences: [String]
}

/// Runs `script` in a context with all the course sources and returns the text it produces.
private func run(_ script: String) async throws -> String {
    let output = await engine.pieces.perform { () -> String? in
        guard let ctx = JSContext(virtualMachine: JSVirtualMachine()) else { return nil }
        let scripts = [("fonts", sources.fonts), ("kernel", sources.kernel), ("pieces", sources.pieces),
                       ("webkitcases", sources.webkitCases), ("html5lib", sources.html5lib), ("urlcases", sources.urlCases),
                       ("testkit", sources.testkit), ("reference", sources.reference)]
        for (name, source) in scripts {
            guard let js = try? engine.pieces.compiled(PieceScript(name: name, source: source)) else { return "cannot compile \(name)" }
            ctx.evaluateScript(js)
        }
        let value = ctx.evaluateScript(script)
        if let e = ctx.exception { return "exception: \(e)" }
        return value?.toString()
    }
    return try #require(output)
}

/// Swaps whatever `patch` says in the reference and judges every recorded page.
private func judge(patch: String = "") async throws -> Report {
    let text = try await run("""
        (function () {
          const P = Object.assign({}, __reference);
          \(patch)
          const compared = {};
          const differences = [];
          for (const c of WEBKIT_CASES) {
            const out = webkitDifferences(c.html, c.truth, P);
            for (const [k, v] of Object.entries(out.counts)) compared[k] = (compared[k] || 0) + v;
            differences.push(...out.errs);
          }
          return JSON.stringify({ pages: WEBKIT_CASES.length, compared, differences });
        })()
        """)
    return try JSONDecoder().decode(Report.self, from: Data(text.utf8))
}

@Test func referenceMatchesTheRecordedWebKitPages() async throws {
    let report = try await judge()
    #expect(report.pages >= 6)
    #expect(report.compared["styles", default: 0] > 1000)
    #expect(report.compared["hits", default: 0] == report.pages * 40)
    #expect(report.differences.isEmpty, "\(report.differences.count) differences: \(report.differences.prefix(5))")
}

/// The judge isn't just for show: a tokenizer that shouts the text makes the pages diverge.
@Test func judgeCatchesABrokenPiece() async throws {
    let report = try await judge(patch: """
    const tokenize = P.tokenize;
    P.tokenize = html => tokenize(html).map(t => t.type === 'text' ? { ...t, data: t.data.toUpperCase() } : t);
    """)
    #expect(!report.differences.isEmpty)
}

/// Each difference also comes with its location, so the lab can draw over the page: a cascade that
/// doesn't read `text-align` shifts centered text, and the inline box that moved has a rectangle on
/// each side, in different places.
@Test func judgeSaysWhereEachDifferenceIs() async throws {
    struct Finding: Decodable {
        let text: String
        let subject: String
        let mineValue: String
        let webkitValue: String
        let path: String?
        let mineRects: [[Double]]
        let webkitRects: [[Double]]
    }
    struct Found: Decodable {
        let errs: [String]
        let found: [Finding]
        let clean: Int
    }
    let text = try await run("""
        (function () {
          const P = Object.assign({}, __reference);
          const computeStyle = P.computeStyle;
          P.computeStyle = (el, sheets, parent, Q) => ({ ...computeStyle(el, sheets, parent, Q), 'text-align': 'left' });
          const errs = [], found = [];
          let clean = 0;
          for (const c of WEBKIT_CASES) {
            const out = webkitDifferences(c.html, c.truth, P);
            errs.push(...out.errs);
            found.push(...out.found);
            clean += webkitDifferences(c.html, c.truth, __reference).found.length;
          }
          return JSON.stringify({ errs, found, clean });
        })()
        """)
    let report = try JSONDecoder().decode(Found.self, from: Data(text.utf8))
    #expect(report.clean == 0)
    #expect(report.found.map(\.text) == report.errs)
    let styles = report.found.filter { $0.subject.hasSuffix(" text-align") }
    #expect(!styles.isEmpty)
    #expect(styles.allSatisfy { $0.mineValue == "start" && $0.path != nil && !$0.webkitRects.isEmpty })
    let moved = report.found.filter { $0.text.hasPrefix("inline ") }
    #expect(!moved.isEmpty)
    #expect(moved.allSatisfy { $0.mineRects.count == 1 && $0.webkitRects.count == 1 && $0.mineRects[0] != $0.webkitRects[0] })
}

private struct Suites: Decodable {
    let tokens: Int
    let trees: Int
    let urls: Int
    let differences: [String]
}

private func suites() async throws -> Suites {
    let text = try await run("""
    (function () {
      const P = __reference;
      const differences = [...tokenSuiteDifferences(P), ...treeSuiteDifferences(P), ...urlSuiteDifferences(P)];
      return JSON.stringify({ tokens: HTML5LIB_TOKENS.length, trees: HTML5LIB_TREES.length, urls: URL_CASES.length, differences });
    })()
    """)
    return try JSONDecoder().decode(Suites.self, from: Data(text.utf8))
}

@Test func referencePassesTheFilteredSuites() async throws {
    let report = try await suites()
    #expect(report.tokens > 1500)
    #expect(report.trees > 300)
    #expect(report.urls > 150)
    #expect(report.differences.isEmpty, "\(report.differences.count) differences: \(report.differences.prefix(5))")
}

/// The tokenizer statement says how many html5lib cases the last test runs: the number has to keep
/// up with the file when `suites.mjs` writes it again.
@Test(arguments: AppLanguage.allCases)
func tokenizerSummaryCountsTheHtml5libCases(language: AppLanguage) async throws {
    let report = try await suites()
    let summary = try #require(checkpoint("tokenizer", language)).summary
    #expect(summary.contains("\(report.tokens)"), "the statement in \(language) does not say \(report.tokens)")
}

@Test(arguments: AppLanguage.allCases)
func treeSummaryCountsTheHtml5libTrees(language: AppLanguage) async throws {
    let report = try await suites()
    let summary = try #require(checkpoint("tree", language)).summary
    #expect(summary.contains("\(report.trees)"), "the statement in \(language) does not say \(report.trees)")
}

/// `expandShorthand` is given to the learner: a shorthand with an invalid part is worth nothing,
/// and `inherit` reaches every longhand. The cases were checked in WebKit.
@Test(arguments: [
    ("margin: 1px big", 0), ("margin: 1px inherit", 0), ("border-color: red foo", 0), ("border: solid inherit", 0),
    ("font: 12px inherit", 0), ("margin: 1px auto", 4), ("margin: inherit", 4), ("border: inherit", 12),
    ("border-top: initial", 3), ("font: inherit", 5),
])
func shorthandsAreAllOrNothing(style: String, longhands: Int) async throws {
    let count = try await run("""
        (function () {
          const d = __reference.parseStylesheet('x{\(style)}')[0].declarations[0];
          return String(expandShorthand(d.name, d.value).filter(([name, value]) => valid(name, value)).length);
        })()
        """)
    #expect(count == "\(longhands)", "\(style)")
}
