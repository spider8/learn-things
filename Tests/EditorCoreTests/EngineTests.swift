import Foundation
import JavaScriptCore
import LearnCore
import PieceCore
import Testing
@testable import EditorCore

/// The reference engine, in the app's JavaScriptCore: the cases Vim ran match in all three text
/// structures, and the pocket editor page builds with the learner's pieces or without them.

/// Runs the Vim cases in a context with the kernel, the pieces and the reference, and returns the
/// ones that differ.
private func vimMismatches(kind: String) async throws -> (total: Int, wrong: [String]) {
    let output = await engine.pieces.perform { () -> String? in
        guard let ctx = JSContext(virtualMachine: JSVirtualMachine()) else { return nil }
        let names = ["kernel", "pieces", "vimcases", "testkit", "reference"]
        let scripts = [sources.kernel, sources.pieces, sources.vimCases, sources.testkit, sources.reference]
        for (name, source) in zip(names, scripts) {
            guard let js = try? engine.pieces.compiled(PieceScript(name: name, source: source)) else { return nil }
            ctx.evaluateScript(js)
        }
        let run = """
        (function () {
          const same = (a, b) => JSON.stringify(a, Object.keys(a).concat(['row', 'col', 'text', 'linewise']).sort())
            === JSON.stringify(b, Object.keys(b).concat(['row', 'col', 'text', 'linewise']).sort());
          const cases = vimCases(() => true);
          const wrong = [];
          for (const c of cases) {
            let got;
            try {
              const ed = openEditor(__reference, c.lines, c.at, '\(kind)');
              ed.send(c.keys);
              got = resultOf(ed);
            } catch (e) {
              got = String(e);
            }
            const want = { lines: c.after, cursor: c.cursor, register: c.register };
            if (typeof got === 'string' || !same(got, want)) wrong.push(c.group + ' ' + JSON.stringify(c.lines) + ' ' + c.keys);
          }
          return JSON.stringify({ total: cases.length, wrong: wrong });
        })()
        """
        let value = ctx.evaluateScript(run)
        if let e = ctx.exception { return "exception: \(e)" }
        return value?.toString()
    }
    let text = try #require(output)
    struct Report: Decodable { let total: Int; let wrong: [String] }
    let report = try JSONDecoder().decode(Report.self, from: Data(text.utf8))
    return (report.total, report.wrong)
}

@Test(arguments: ["lines", "gap", "pieces"])
func referenceMatchesVimOnEveryBuffer(kind: String) async throws {
    let (total, wrong) = try await vimMismatches(kind: kind)
    #expect(total > 1500)
    #expect(wrong.isEmpty, "\(wrong.count) cases differ from Vim: \(wrong.prefix(5))")
}

@Test(arguments: AppLanguage.allCases)
func pageBuildsWithTheReference(language: AppLanguage) async throws {
    let page = try await engine.page(mine: [], text: "um dois\n</script>\n", buffer: "pieces", title: "pocket <txt>", language: language).get()
    #expect(page.refused == nil)
    #expect(page.html.contains("__page.start("))
    #expect(page.html.contains("var __pieces = __reference;"))
    #expect(page.html.contains("<title>pocket &lt;txt&gt;</title>"))
    #expect(!page.html.contains("/*SCRIPT*/") && !page.html.contains("/*STYLE*/"))
    let scripts = page.html.components(separatedBy: "</script>").count - 1
    #expect(scripts == page.html.components(separatedBy: "<script").count - 1, "a </script> in the text closed the script too early")
}

/// With the solutions in place of the pieces, the page loads them all and doesn't use the reference instead.
@Test(arguments: AppLanguage.allCases)
func pageTakesEveryStudentPiece(language: AppLanguage) async throws {
    let page = try await engine.page(mine: solutionPieces(language), text: "x\n", buffer: "gap", title: "t", language: language).get()
    #expect(page.refused == nil, "\(String(describing: page.refused))")
    #expect(!page.html.contains("var __pieces = __reference;"))
    for piece in allCheckpoints(language).flatMap(\.pieces) {
        #expect(page.html.contains("__pieces.\(piece) = \(piece);"), "\(piece) was not replaced by the learner's")
    }
}

@Test func brokenStudentPieceFallsBackToTheReference() async throws {
    let broken = MinePiece(file: SourceFile(name: "words", code: "function charClass( {"), names: ["charClass"])
    let page = try await engine.page(mine: [broken], text: "x\n", buffer: "pieces", title: "t", language: .pt).get()
    let refused = try #require(page.refused)
    #expect(refused.file == "words")
    #expect(page.html.contains("var __pieces = __reference;"))
}

@Test func studentPieceThatThrowsWhileLoadingIsRefused() async throws {
    let throwing = MinePiece(file: SourceFile(name: "keys", code: "throw new Error('boom');"), names: ["keyName"])
    let page = try await engine.page(mine: [throwing], text: "x\n", buffer: "pieces", title: "t", language: .en).get()
    #expect(page.refused?.file == "keys")
    #expect(page.refused?.message.contains("boom") == true)
}

/// The deadline is CPU time and the `engine` queue is shared with the other tests, so measuring
/// wall-clock time around the page failed on a loaded machine. The test uses its own engine with a
/// short deadline and a loop that would only end by itself in 60 s: if the engine doesn't cut it
/// off, the page loads without a refusal and the test fails, instead of hanging.
@Test func endlessLoopWhileLoadingIsCutByTheLoadLimit() async throws {
    let quick = EditorEngine(sources: sources, loadLimit: 0.2)
    let looping = MinePiece(file: SourceFile(name: "view", code: "const end = Date.now() + 60000; while (Date.now() < end) {}"),
                            names: ["layoutScreen"])
    let page = try await quick.page(mine: [looping], text: "x\n", buffer: "pieces", title: "t", language: .pt).get()
    #expect(page.refused?.file == "view")
    #expect(page.refused?.message.contains("laço sem fim") == true)
}

/// The loops in the learner's pieces go to the page with a deadline: without it, one that never
/// ends froze the pocket editor, and not even Reference came back.
@Test(arguments: AppLanguage.allCases)
func studentLoopsReachThePageWithALimit(language: AppLanguage) async throws {
    let looping = MinePiece(file: SourceFile(name: "keys", code: "function keyName(e) { while (true) {} }"), names: ["keyName"], title: "Teclas")
    let page = try await engine.page(mine: [looping], text: "x\n", buffer: "pieces", title: "t", language: language).get()
    #expect(page.refused == nil)
    #expect(page.html.contains(/function keyName\(e\) \{ for ?\(const (\w+)=__loop\(0\);\1\(\)&&\(true\);\) \{\} \}/))
    #expect(page.html.contains(language.t("The piece Teclas spent", "A peça Teclas ficou")))
    let solved = try await engine.page(mine: solutionPieces(language), text: "x\n", buffer: "pieces", title: "t", language: language).get()
    #expect(solved.refused == nil)
}
