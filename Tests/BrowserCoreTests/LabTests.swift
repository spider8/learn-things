import Foundation
import JavaScriptCore
import LearnCore
import PieceCore
import Testing
@testable import BrowserCore
@testable import BrowserUI
@testable import PieceUI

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
         "tokens":["<p>"],"dom":[{"depth":0,"kind":"element","text":"html","attrs":[{"name":"lang","value":"\\"pt\\""}]}],
         "boxes":[{"depth":0,"kind":"block","label":"html","frame":{"x":"0","y":"0","width":"400","height":"300"}},
                  {"depth":1,"kind":"inline","label":"a","frame":null}],
         "lines":[{"block":"p","lines":["8, 8  100 × 18  \\"Oi\\""]}],"diffs":null,"focus":null,"overlay":true,
         "selected":{"label":"p.lead","rules":[{"origin":"agent","selector":"p","specificity":"0,0,1","declarations":["margin-top: 1em"]}],
                     "declared":["margin-top: 1em"],"computed":[["display","block"]]}}
        """
    let state = try JSONDecoder().decode(PageState.self, from: Data(json.utf8))
    #expect(state.canBack && !state.canForward)
    #expect(state.diffs == nil)
    #expect(state.dom.first?.attrs.first?.value == "\"pt\"")
    #expect(state.boxes.map(\.frame?.width) == ["400", nil])
    #expect(state.selected?.rules.first?.specificity == "0,0,1")
    #expect(state.selected?.computed.first == ["display", "block"])
}

/// As árvores que o painel desenha, lidas como ele as lê: a página de verdade percorre o que o motor
/// montou, e o resultado passa pelo mesmo decodificador.
private struct Trees: Decodable {
    let dom: [PageState.DOMRow]
    let boxes: [PageState.BoxRow]
    /// As linhas do último `b` da página nas duas árvores.
    let domRow: Int?
    let boxRow: Int?
}

private func trees(_ html: String, spoil: String = "") async throws -> Trees {
    let page = String(decoding: try JSONEncoder().encode(html), as: UTF8.self)
    let output = await engine.pieces.perform { () -> String? in
        guard let ctx = JSContext(virtualMachine: JSVirtualMachine()) else { return nil }
        // A página procura os elementos dela ao carregar; aqui nenhum é usado.
        ctx.evaluateScript("var nothing = new Proxy(function () {}, { get: () => nothing, apply: () => nothing, set: () => true }), document = nothing, window = nothing;")
        for (name, source) in [("fonts", sources.fonts), ("kernel", sources.kernel), ("pieces", sources.pieces), ("reference", sources.reference)] {
            guard let js = try? engine.pieces.compiled(PieceScript(name: name, source: source)) else { return nil }
            ctx.evaluateScript(js)
        }
        ctx.evaluateScript("var __pieces = __reference;")
        guard let js = try? engine.pieces.compiled(PieceScript(name: "page", source: sources.page)) else { return nil }
        ctx.evaluateScript(js)
        let value = ctx.evaluateScript("""
            (() => {
              const { document, root } = render(\(page), 400, __reference);
              const b = elementsOf(document).findLast(el => el.tag === 'b');
              \(spoil)
              return JSON.stringify({
                dom: domRows(document), boxes: boxRows(root, pathsOf(document)),
                domRow: b ? domRowOf(document, b) : null, boxRow: b ? boxRowOf(root, b) : null,
              });
            })()
            """)
        return ctx.exception == nil ? value?.toString() : "exception: \(ctx.exception!)"
    }
    let json = try #require(output)
    return try JSONDecoder().decode(Trees.self, from: Data(json.utf8))
}

/// O elemento escolhido na página tem a linha dele nas duas árvores, contando textos e comentários.
@Test func theChosenElementHasItsRowInBothTrees() async throws {
    let trees = try await BrowserCoreTests.trees("<p><b>um</b> <!--c--><b id=x>dois</b> três</p>")
    let dom = try #require(trees.domRow), box = try #require(trees.boxRow)
    #expect(trees.dom[dom].text == "b" && trees.dom[dom].attrs.first?.name == "id")
    #expect(trees.boxes[box].label == "b#x")
    // O clique numa linha escolhe o elemento dela; num texto, o que o contém.
    #expect(trees.dom[dom].path == "1.0.1" && trees.boxes[box].path == "1.0.1")
    #expect(trees.dom[0].path == "" && trees.dom[dom + 1].path == "1.0.1" && trees.boxes[box + 1].path == "1.0.1")
    // Um elemento sem caixa aparece só na árvore do DOM.
    let hidden = try await BrowserCoreTests.trees("<p>a<b style=\"display: none\">x</b></p>")
    #expect(hidden.domRow != nil && hidden.boxRow == nil)
}

/// O fim da última parte só diz que o site é das peças do aluno quando as doze são dele.
@MainActor
@Test func theLastPartCountsWhatIsStillTheReference() throws {
    let suite = NSTemporaryDirectory() + "BrowserLab-\(UUID().uuidString)"
    let defaults = try #require(UserDefaults(suiteName: suite))
    defer { defaults.removePersistentDomain(forName: suite) }
    defaults.set("starter", forKey: "test")
    let model = try CourseModel(language: .pt, route: "welcome", launch: LaunchOptions(defaults: defaults), study: .none(.browser))
    func finished() -> String { model.parts.last?.finished ?? "" }
    model.installSolutions()
    #expect(finished().contains("cada página do site é desenhada pelas suas peças"))
    model.progress.update("tokenizer") { $0.solved = false }
    #expect(finished().contains("Uma das 12 peças ainda é a de referência"))
    for id in ["tree", "cssParser", "selectors", "cascade"] { model.progress.update(id) { $0.solved = false } }
    #expect(finished().contains("5 das 12 peças ainda são as de referência"))
}

@Test func theTreesReachThePanel() async throws {
    let trees = try await BrowserCoreTests.trees("<!DOCTYPE html><body style=\"margin: 10px\"><!--c--><p id=a class=\"b c\">Oi <b>lá</b><br>\n</p>solto<p>x</p>")
    let (dom, boxes) = (trees.dom, trees.boxes)
    #expect(dom.map { "\($0.depth) \($0.kind) \($0.text)" } == [
        "0 element html", "1 element head", "1 element body", "2 comment c", "2 element p", "3 text \"Oi \"", "3 element b",
        "4 text \"lá\"", "3 element br", "3 text \"\\n\"", "2 text \"solto\"", "2 element p", "3 text \"x\"",
    ])
    #expect(dom[4].attrs.map { "\($0.name)=\($0.value)" } == ["id=\"a\"", "class=\"b c\""])

    #expect(boxes.map { "\($0.depth) \($0.kind) \($0.label)" }.prefix(8) == [
        "0 block html", "1 block body", "2 block p#a.b.c", "3 text \"Oi \"", "3 inline b", "4 text \"lá\"", "3 break <br>", "2 anonymous (anonymous)",
    ])
    #expect(boxes[1].frame?.x == "10" && boxes[1].frame?.width == "380")
    #expect(boxes.allSatisfy { ($0.frame != nil) == ["block", "anonymous"].contains($0.kind) })
}

/// Uma peça do aluno pode deixar um NaN ou um campo sem valor: a árvore ainda chega, com o defeito à vista.
@Test func aBrokenPieceStillShowsItsTrees() async throws {
    let trees = try await BrowserCoreTests.trees("<p id=a>x</p>", spoil: """
        root.x = NaN; root.height = undefined;
        document.children[0].children[1].children[0].attrs.id = undefined;
        document.children[0].children[1].children[0].children[0].data = undefined;
        """)
    let (dom, boxes) = (trees.dom, trees.boxes)
    #expect(boxes[0].frame?.x == "NaN" && boxes[0].frame?.height == "NaN")
    #expect(dom[3].attrs.first?.value == "\"undefined\"")
    #expect(dom[4].text == "\"undefined\"")
}

/// As hastes: em cada nível, se a linha segue para baixo até um irmão que ainda vem.
@Test func railsJoinSiblings() {
    // html > (head, body > (p > texto, p))
    #expect(TreeRail.rails([0, 1, 1, 2, 3, 2]).map(\.goesOn) == [[], [true], [false], [false, true], [false, true, false], [false, false]])
    #expect(TreeRail.rails([]).isEmpty)
    // O teto não perde linhas: os níveis além dele ficam no último recuo.
    #expect(TreeRail.rails(Array(0..<500)).map(\.goesOn.count).max() == TreeRail.deepest)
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
    #expect(diff("text \"Um…\"").title(.pt) == "texto \"Um…\"")
    #expect(diff("x").shown("null", .en) == "nothing")
    #expect(diff("x").shown("start", .pt) == "start")

    let subjects = ["style a b", "box a", "inline a", "text 1", "text nodes", "word 1", "word count",
                    "break before word 1", "hit at 1,2", "tree differs at line 1", "no element at 1"]
    for subject in subjects {
        #expect(diff(subject).title(.pt) != subject, "sem tradução: \(subject)")
    }
}

@Test func theLabSaysWhichPiecesAreInUse() {
    func note(_ mine: Int, _ elsewhere: Int) -> String {
        LabPieces.note(mine: (0..<mine).map { "P\($0)" }, of: 12, elsewhere: elsewhere, lab: "o navegador", .pt)
    }
    #expect(note(12, 0) == "As 12 peças são suas: o navegador inteiro roda no seu código.")
    #expect(note(1, 0).hasSuffix("O resto é a referência."))
    #expect(note(3, 9).contains("Mais 9 estão guardadas em inglês"))
    #expect(note(0, 12).contains("As 12 peças que você resolveu estão guardadas em inglês"))
    #expect(!note(0, 0).contains("inglês"))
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

/// O rodapé dos capítulos cita a primeira peça no meio da frase: a sigla continua em maiúsculas.
@MainActor
@Test func theEndOfTheChaptersKeepsAcronyms() throws {
    let suite = NSTemporaryDirectory() + "BrowserLab-\(UUID().uuidString)"
    let defaults = try #require(UserDefaults(suiteName: suite))
    defer { defaults.removePersistentDomain(forName: suite) }
    defaults.set("starter", forKey: "test")
    let model = try CourseModel(language: .pt, route: "welcome", launch: LaunchOptions(defaults: defaults), study: .none(.browser))
    let ends = model.parts.map(\.readingsEnd)
    #expect(ends[0].hasSuffix("começando pelo tokenizador."))
    #expect(ends[1].hasSuffix("começando pelo parser de CSS."))
}
