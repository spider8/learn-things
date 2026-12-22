import Foundation
import JavaScriptCore
import LearnCore
import PieceCore
import Testing
@testable import BrowserCore
@testable import BrowserUI

/// O Navegador de bolso: a página monta com a referência e com as peças do aluno, o site de bolso
/// tem as mesmas páginas nos dois idiomas, todo link dele leva a uma página que existe, e o
/// estado que a página manda chega ao painel.

@Test(arguments: AppLanguage.allCases)
func pocketPageBuildsWithTheReference(language: AppLanguage) async throws {
    let site = try BrowserSources.site(from: resources, language: language)
    let result = await engine.page(mine: [], site: site, address: nil, title: "Pocket", language: language)
    let page = try result.get()
    #expect(page.refused == nil)
    #expect(page.html.contains("var __pieces = __reference;"))
    #expect(page.html.contains("__page.start("))
    #expect(!page.html.contains("/*SCRIPT*/") && !page.html.contains("/*STYLE*/"))
    // Nenhum </script> do site ou das peças fecha o script da página antes da hora.
    #expect(page.html.components(separatedBy: "</script>").count == 2)
}

@Test func pocketPageTakesTheStudentsPiecesAndRefusesABrokenOne() async throws {
    let site = try BrowserSources.site(from: resources, language: .pt)
    let mine = allCheckpoints(.pt).map { MinePiece(file: SourceFile(name: $0.id, code: $0.solution), names: $0.pieces) }
    let page = try await engine.page(mine: mine, site: site, address: "http://pocket.test/css.html", title: "Bolso", language: .pt).get()
    #expect(page.refused == nil)
    #expect(page.html.contains("__pieces.buildTree = buildTree"))
    #expect(page.html.contains("css.html\", true);"))

    let broken = [MinePiece(file: SourceFile(name: "tree", code: "function buildTree( {"), names: ["buildTree"])]
    let refused = try await engine.page(mine: broken, site: site, address: nil, title: "Bolso", language: .pt).get()
    #expect(refused.refused?.file == "tree")
    #expect(refused.html.contains("var __pieces = __reference;"))
}

@Test func siteHasTheSamePagesInBothLanguages() throws {
    let en = try BrowserSources.site(from: resources, language: .en)
    let pt = try BrowserSources.site(from: resources, language: .pt)
    #expect(Set(en.keys) == Set(pt.keys))
    #expect(en.keys.contains("index.html") && en.keys.contains("not-found.html") && en.keys.contains("offline.html"))
}

/// Cada link de cada página, lido pelo tokenizador e resolvido pelo parseURL de referência, cai
/// numa página do site, no mesmo idioma.
@Test(arguments: AppLanguage.allCases)
func everySiteLinkLeadsToAPage(language: AppLanguage) async throws {
    let site = try BrowserSources.site(from: resources, language: language)
    let json = String(decoding: try JSONSerialization.data(withJSONObject: site), as: UTF8.self)
    let output = await engine.pieces.perform { () -> String? in
        guard let ctx = JSContext(virtualMachine: JSVirtualMachine()) else { return nil }
        for (name, source) in [("fonts", sources.fonts), ("kernel", sources.kernel), ("pieces", sources.pieces), ("reference", sources.reference)] {
            guard let js = try? engine.pieces.compiled(PieceScript(name: name, source: source)) else { return nil }
            ctx.evaluateScript(js)
        }
        let value = ctx.evaluateScript("""
            (() => {
              const site = \(json);
              const broken = [];
              let links = 0;
              for (const [name, html] of Object.entries(site)) {
                const base = parseURL('http://pocket.test/' + name);
                for (const t of tokenize(html)) {
                  if (t.type !== 'start' || t.name !== 'a') continue;
                  const href = t.attrs.find(a => a.name === 'href');
                  if (!href) continue;
                  links++;
                  const url = parseURL(href.value, base);
                  const page = url && url.host === 'pocket.test' ? (url.path.join('/') || 'index.html') : null;
                  if (!page || !(page in site)) broken.push(name + ' → ' + href.value);
                }
              }
              return JSON.stringify({ links, broken });
            })()
            """)
        return ctx.exception == nil ? value?.toString() : "exception: \(ctx.exception!)"
    }
    struct Report: Decodable { let links: Int; let broken: [String] }
    let report = try JSONDecoder().decode(Report.self, from: Data(try #require(output).utf8))
    #expect(report.links >= 30, "\(report.links) links")
    #expect(report.broken.isEmpty, "\(report.broken)")
}

@Test func pageStateDecodesWhatThePageSends() throws {
    let json = """
        {"url":"http://pocket.test/index.html","title":"A Web de bolso","canBack":true,"canForward":false,"crash":null,
         "tokens":["<p>"],"dom":["<html>"],"boxes":["html  0, 0  400 × 300"],
         "lines":[{"block":"p","lines":["8, 8  100 × 18  \\"Oi\\""]}],"diffs":null,"focus":null,"overlay":true,
         "selected":{"label":"p.lead","rules":[{"origin":"agent","selector":"p","specificity":"0,0,1","declarations":["margin-top: 1em"]}],
                     "declared":["margin-top: 1em"],"computed":[["display","block"]]}}
        """
    let state = try JSONDecoder().decode(PageState.self, from: Data(json.utf8))
    #expect(state.canBack && !state.canForward)
    #expect(state.diffs == nil)
    #expect(state.selected?.rules.first?.specificity == "0,0,1")
    #expect(state.selected?.computed.first == ["display", "block"])
}

@Test func pageStateDecodesTheDifferences() throws {
    let json = """
        {"url":"http://pocket.test/torture.html","title":"Torture page","canBack":false,"canForward":false,"crash":null,
         "tokens":[],"dom":[],"boxes":[],"lines":[],"focus":0,"overlay":false,"selected":null,
         "diffs":[{"text":"style p@1.14 text-align: mine start webkit center","subject":"style p@1.14 text-align",
                   "mineValue":"start","webkitValue":"center"}]}
        """
    let state = try JSONDecoder().decode(PageState.self, from: Data(json.utf8))
    #expect(state.focus == 0 && !state.overlay)
    #expect(state.diffs?.first?.webkitValue == "center")
}

/// A lista do painel fala o idioma do app, mas o texto do juiz é só em inglês: um começo que a
/// tela não conhece sairia cru.
@Test func differencesSpeakTheAppLanguage() {
    func diff(_ subject: String) -> PageState.Difference {
        .init(text: "", subject: subject, mineValue: "true", webkitValue: "null")
    }
    #expect(diff("style p@1.14 text-align").title(.pt) == "estilo de p@1.14 text-align")
    #expect(diff("break before word 3 \"a\"").title(.pt) == "quebra antes da palavra 3 \"a\"")
    #expect(diff("text nodes").title(.pt) == "número de textos")
    #expect(diff("text 2").title(.en) == "text 2")
    #expect(diff("word count").title(.en) == "number of words")
    #expect(diff("x").shown("true", .pt) == "sim")
    #expect(diff("x").shown("null", .en) == "nothing")
    #expect(diff("x").shown("start", .pt) == "start")

    let subjects = ["style a b", "box a", "inline a", "text 1", "text nodes", "word 1", "word count",
                    "break before word 1", "hit at 1,2", "tree differs at line 1", "no element at 1"]
    for subject in subjects {
        #expect(diff(subject).title(.pt) != subject, "sem tradução: \(subject)")
    }
}

/// `-test mistake` tira uma linha da solução da cascata. Se a linha mudar, o laboratório abriria
/// sem diferença nenhuma, e a captura que mostra a sobreposição sairia igual à das soluções.
@Test(arguments: AppLanguage.allCases)
func launchMistakeBreaksTheCascade(language: AppLanguage) throws {
    let mistake = CourseModel.launchMistake
    let cascade = try #require(checkpoint(mistake.checkpoint, language))
    #expect(cascade.solution.components(separatedBy: mistake.find).count == 2)
    let site = try BrowserSources.site(from: resources, language: language)
    #expect(site[String(mistake.address.split(separator: "/").last!)] != nil)
}
