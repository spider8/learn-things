import Foundation
import JavaScriptCore
import LearnCore
import PieceCore
import Testing
@testable import BrowserCore

/// O motor de referência, no JavaScriptCore do app: as páginas gravadas do WebKit saem iguais, e o
/// juiz acusa uma peça que erra.

private struct Report: Decodable {
    let pages: Int
    let compared: [String: Int]
    let differences: [String]
}

/// Abre um contexto com os fontes do curso, troca o que `patch` disser na referência, e julga
/// todas as páginas gravadas.
private func judge(patch: String = "") async throws -> Report {
    let output = await engine.pieces.perform { () -> String? in
        guard let ctx = JSContext(virtualMachine: JSVirtualMachine()) else { return nil }
        let scripts = [("fonts", sources.fonts), ("kernel", sources.kernel), ("pieces", sources.pieces),
                       ("webkitcases", sources.webkitCases), ("testkit", sources.testkit), ("reference", sources.reference)]
        for (name, source) in scripts {
            guard let js = try? engine.pieces.compiled(PieceScript(name: name, source: source)) else { return "cannot compile \(name)" }
            ctx.evaluateScript(js)
        }
        let run = """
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
        """
        let value = ctx.evaluateScript(run)
        if let e = ctx.exception { return "exception: \(e)" }
        return value?.toString()
    }
    let text = try #require(output)
    return try JSONDecoder().decode(Report.self, from: Data(text.utf8))
}

@Test func referenceMatchesTheRecordedWebKitPages() async throws {
    let report = try await judge()
    #expect(report.pages >= 6)
    #expect(report.compared["styles", default: 0] > 1000)
    #expect(report.compared["hits", default: 0] == report.pages * 40)
    #expect(report.differences.isEmpty, "\(report.differences.count) diferenças: \(report.differences.prefix(5))")
}

/// O juiz não é de enfeite: um tokenizador que grita o texto faz as páginas divergirem.
@Test func judgeCatchesABrokenPiece() async throws {
    let report = try await judge(patch: """
    const tokenize = P.tokenize;
    P.tokenize = html => tokenize(html).map(t => t.type === 'text' ? { ...t, data: t.data.toUpperCase() } : t);
    """)
    #expect(!report.differences.isEmpty)
}
