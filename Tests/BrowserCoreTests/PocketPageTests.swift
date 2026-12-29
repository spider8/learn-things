import AppKit
import BrowserCore
import LearnCore
import PieceCore
import Testing
import WebKit

/// A página do Navegador de bolso num WebKit de verdade: o que ela faz com a rolagem, com o que se
/// digita na barra e numa janela estreita não aparece sem layout.
@MainActor @Suite(.serialized, .timeLimit(.minutes(1))) struct PocketPageTests {
    // Um motor só daqui: a fila do compartilhado fica ocupada com os testes das peças.
    private let engine = BrowserEngine(sources: sources)

    private func open(width: CGFloat, mine: [MinePiece] = [], verdict: String = "Igual ao WebKit") async throws -> WKWebView {
        let site = try BrowserSources.site(from: resources, language: .pt)
        let page = try await engine.page(mine: mine, site: site, address: nil, title: "Bolso", language: .pt).get()
        let view = WKWebView(frame: NSRect(x: 0, y: 0, width: width, height: 400))
        view.loadHTMLString(page.html, baseURL: nil)
        try await expect(view, "document.getElementById('verdict')?.textContent", verdict)
        return view
    }

    private func expect(_ view: WKWebView, _ script: String, _ expected: String, at location: SourceLocation = #_sourceLocation) async throws {
        var now = ""
        for _ in 0..<400 {
            now = (try? await view.evaluateJavaScript("String(\(script))") as? String) ?? ""
            if now == expected { return }
            try await Task.sleep(for: .milliseconds(25))
        }
        Issue.record("\(script): \(now), esperado \(expected)", sourceLocation: location)
    }

    private func run(_ view: WKWebView, _ script: String) async throws {
        _ = try await view.evaluateJavaScript(script + "; 0")
    }

    /// O título da página aberta, no lado do WebKit, com a comparação terminada.
    private func expectPage(_ view: WKWebView, _ name: String, at location: SourceLocation = #_sourceLocation) async throws {
        let html = try #require(try BrowserSources.site(from: resources, language: .pt)[name])
        let title = try #require(html.firstMatch(of: /<title>(.*?)<\/title>/)?.output.1)
        try await expect(view, "document.getElementById('frame').contentDocument.title + ' ' + document.getElementById('verdict').textContent",
                         "\(title) Igual ao WebKit", at: location)
    }

    @Test func goingBackReturnsToWhereThePageWas() async throws {
        let view = try await open(width: 900)
        try await run(view, "window.scrollTo(0, 240)")
        try await run(view, "__page.open('css.html')")
        try await expectPage(view, "css.html")
        try await expect(view, "window.scrollY", "0")
        try await run(view, "window.scrollTo(0, 90)")
        try await run(view, "__page.back()")
        try await expectPage(view, "index.html")
        try await expect(view, "window.scrollY", "240")
        try await run(view, "__page.forward()")
        try await expectPage(view, "css.html")
        try await expect(view, "window.scrollY", "90")
        // Uma visita nova começa do topo, mesmo no lugar de uma entrada que tinha posição.
        try await run(view, "__page.back()")
        try await expectPage(view, "index.html")
        try await run(view, "__page.open('html5.html')")
        try await expectPage(view, "html5.html")
        try await expect(view, "window.scrollY", "0")
    }

    @Test func aDomainInTheBarIsASite() async throws {
        let view = try await open(width: 900)
        for (typed, page) in [("example.com", "offline.html"), ("pocket.test/css.html", "css.html"), ("example.com:8080/a", "offline.html"),
                              ("html5.html", "html5.html"), ("nada.html", "not-found.html"), ("/index.html", "index.html")] {
            // Um nome de página vale ao lado da aberta: cada caso começa na capa.
            try await run(view, "__page.home()")
            try await expectPage(view, "index.html")
            try await run(view, "__page.open('\(typed)')")
            try await expectPage(view, page)
        }
    }

    /// Com as doze soluções a página sai igual: o prazo nos laços não muda o que as peças fazem.
    @Test func theWholeEngineRunsWithTimedLoops() async throws {
        let mine = allCheckpoints(.pt).map { MinePiece(file: SourceFile(name: $0.id, code: $0.solution), names: $0.pieces, title: $0.title) }
        let view = try await open(width: 900, mine: mine)
        try await run(view, "__page.open('torture.html')")
        try await expectPage(view, "torture.html")
    }

    /// Um laço sem fim travava a página, e nem a Referência voltava.
    @Test func anEndlessLoopStopsAndNamesThePiece() async throws {
        let stuck = MinePiece(file: SourceFile(name: "blocks", code: "function layoutBlock() { while (true) {} }"), names: ["layoutBlock"], title: "Blocos")
        let view = try await open(width: 900, mine: [stuck], verdict: "Não desenhou")
        try await expect(view, "document.getElementById('crash').textContent.startsWith('A peça Blocos ficou mais de 3 segundos num laço')", "true")
    }

    /// Só o teste de clique não termina: a página desenhada fica, e o laço é cortado também na comparação.
    @Test func anEndlessHitTestLeavesThePageUp() async throws {
        let stuck = MinePiece(file: SourceFile(name: "hitTest", code: "function hitTest() { for (;;) {} }"), names: ["hitTest"], title: "Teste de clique")
        let view = try await open(width: 900, mine: [stuck], verdict: "Uma peça parou")
        try await expect(view, "document.getElementById('canvas').height > 200", "true")
    }

    /// O clique numa árvore do painel escolhe o elemento e o traz para a vista.
    @Test func choosingFromTheTreeMarksTheElement() async throws {
        let view = try await open(width: 900)
        try await run(view, "const all = [...document.getElementById('frame').contentDocument.querySelectorAll('body p')]; var path = []; for (let n = all[all.length - 1]; n.parentElement; n = n.parentElement) path.unshift([...n.parentElement.children].indexOf(n)); __page.choose(path.join('.'))")
        try await expect(view, "!document.getElementById('mine-mark').hidden && window.scrollY > 0", "true")
    }

    @Test func aNarrowWindowShowsOneSideAtATime() async throws {
        let view = try await open(width: 408)
        let shown = "['canvas', 'frame'].map(id => getComputedStyle(document.getElementById(id)).visibility + ' ' + document.getElementById(id).offsetWidth)"
        let width = try #require(try await view.evaluateJavaScript("document.documentElement.clientWidth - 32") as? Int)
        #expect(width > 340)
        try await expect(view, shown, "visible \(width),hidden \(width)")
        try await run(view, "document.getElementById('see-webkit').click()")
        try await expect(view, shown, "hidden \(width),visible \(width)")
        try await expect(view, "document.getElementById('mine-sheet').getBoundingClientRect().top === document.getElementById('truth-sheet').getBoundingClientRect().top", "true")
        try await run(view, "document.getElementById('see-mine').click()")
        try await expect(view, shown, "visible \(width),hidden \(width)")
    }
}
