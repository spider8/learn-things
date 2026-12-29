import Foundation
import JavaScriptCore
import LearnCore
import PieceCore
import Testing
@testable import EditorCore

/// O motor de referência, no JavaScriptCore do app: os casos que o Vim rodou batem nas três
/// estruturas de texto, e a página do Editor de bolso monta com as peças do aluno ou sem elas.

/// Roda os casos do Vim num contexto com o kernel, as peças e a referência, e devolve os que
/// diferem.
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
    #expect(wrong.isEmpty, "\(wrong.count) casos diferem do Vim: \(wrong.prefix(5))")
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
    #expect(scripts == page.html.components(separatedBy: "<script").count - 1, "um </script> do texto fechou o script antes da hora")
}

/// Com as soluções no lugar das peças, a página carrega todas e não usa a referência no lugar.
@Test(arguments: AppLanguage.allCases)
func pageTakesEveryStudentPiece(language: AppLanguage) async throws {
    let page = try await engine.page(mine: solutionPieces(language), text: "x\n", buffer: "gap", title: "t", language: language).get()
    #expect(page.refused == nil, "\(String(describing: page.refused))")
    #expect(!page.html.contains("var __pieces = __reference;"))
    for piece in allCheckpoints(language).flatMap(\.pieces) {
        #expect(page.html.contains("__pieces.\(piece) = \(piece);"), "\(piece) não foi trocada pela do aluno")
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

/// O prazo é tempo de CPU e a fila do `engine` é dividida com os outros testes, então medir o
/// relógio de parede em volta da página falhava com a máquina carregada. O teste usa um motor
/// próprio com prazo curto e um laço que só terminaria sozinho em 60 s: se o motor não cortar,
/// a página carrega sem recusa e o teste falha, em vez de travar.
@Test func endlessLoopWhileLoadingIsCutByTheLoadLimit() async throws {
    let quick = EditorEngine(sources: sources, loadLimit: 0.2)
    let looping = MinePiece(file: SourceFile(name: "view", code: "const end = Date.now() + 60000; while (Date.now() < end) {}"),
                            names: ["layoutScreen"])
    let page = try await quick.page(mine: [looping], text: "x\n", buffer: "pieces", title: "t", language: .pt).get()
    #expect(page.refused?.file == "view")
    #expect(page.refused?.message.contains("laço sem fim") == true)
}

/// Os laços das peças do aluno vão para a página com prazo: sem ele, um que não termina prendia o
/// Editor de bolso, e nem a Referência voltava.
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
