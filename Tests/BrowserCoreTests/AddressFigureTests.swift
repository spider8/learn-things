import Foundation
import LearnCore
import Testing
@testable import BrowserUI

/// O leitor de endereços da figura aceita o que o aluno digitar, e por isso é comparado com a peça em casos de todo tipo.
@Test func urlFigureResolvesLikeTheEngine() async throws {
    let pages = AppLanguage.allCases.map(AddressSketch.page) + ["https://a.test:8443/", "http://a.test/x/y/", "http://A.test:80/p?q", "http://a.test/%2e/b/../c?é#ç", "x.html", "ftp://a.test/", "http:///a.test", ""]
    let links = AppLanguage.allCases.flatMap(AddressSketch.links) + [
        "", "?", "#", ".", "..", "./", "../", "a/./b/../c", "a/..", "a/.", "/", "//", "///x.test/y", "\\\\x.test\\y", "a\\b", "%2E%2e", "%2e", "a b.html?q=é&x=\"1\"#ç d",
        "http:x.html", "https:x.html", "http://b.test", "http://b.test:443/", "https://b.test:443/", "http://b.test:/x", "http://b.test:99999/", "http://b.test:x/", "http://u@b.test/", "http://b c.test/",
        "HTTP://B.TEST/ÁB?<>'#`", "mailto:x@y", "javascript:1", "  x.html\t", "a\tb\nc", "a?b?c#d#e", "a{b}^`|", "http://b.test?x", "http://b.test#x", "/a//b", "😀", "x:y", "1:2", "http:/b.test/z", "http:\\\\b.test",
    ]
    struct Row: Decodable, Sendable { let page: String?; let links: [String?] }
    let real = try await pageEngine("""
        const links = \(jsJSON(links));
        return \(jsJSON(pages)).map(p => { const page = P.parseURL(p, null);
          return { page: page && P.serializeURL(page), links: links.map(l => { const u = P.parseURL(l, page); return u && P.serializeURL(u); }) }; });
        """, as: [Row].self)
    for (page, row) in zip(pages, real) {
        let base = AddressSketch.parse(page)
        #expect(base?.text == row.page, "\(page)")
        for (link, answer) in zip(links, row.links) {
            #expect(AddressSketch.parse(link, page: base)?.text == answer, "\(link) em \(page)")
        }
    }
}

@Test func urlFigureColorsTheLentParts() throws {
    let page = try #require(AddressSketch.parse(AddressSketch.page(.pt)))
    let sources = { (link: String) -> String in
        guard let url = AddressSketch.parse(link, page: page) else { return "" }
        let path = url.path.map(\.source), all = [url.schemeSource, url.hostSource] + path + (url.query == nil ? [] : [url.querySource])
        return all.map { $0 == .page ? "p" : "l" }.joined()
    }
    #expect(["mosaic.html", "../index.html", "?v=3", "#topo", "//outro.test/x", "https://a.test/b?c"].map(sources) == ["pppl", "ppl", "ppppl", "ppppp", "pll", "llll"])
}

/// Cem sequências de visitas e botões, com a `History` de referência ao lado.
@Test func historyFigureFollowsTheEngine() async throws {
    var random = SystemRandomNumberGenerator()
    let runs = (0..<100).map { _ in (0..<14).map { _ in Int.random(in: 0...4, using: &random) } }
    struct Place: Decodable, Equatable, Sendable { let entries: [String]; let index: Int; let back, forward: Bool }
    let real = try await pageEngine("""
        return \(jsJSON(runs)).map(run => { const h = new P.History();
          return run.map((op, i) => { if (op === 0) h.back(); else if (op === 1) h.forward(); else h.visit('p' + op + i);
            return { entries: h.entries.slice(), index: h.index, back: h.canGoBack, forward: h.canGoForward }; }); });
        """, as: [[Place]].self)
    for (run, places) in zip(runs, real) {
        var history = HistorySketch()
        for (step, op) in run.enumerated() {
            if op == 0 { history.back() } else if op == 1 { history.forward() } else { history.visit("p\(op)\(step)") }
            #expect(Place(entries: history.entries.map(\.page), index: history.index, back: history.canGoBack, forward: history.canGoForward) == places[step], "\(run)")
        }
    }
}

@Test func processFigureKeepsWhatTheReadingSays() {
    let webKit = BrowserProcesses(isolated: false), chrome = BrowserProcesses(isolated: true)
    #expect(webKit.lost(with: .ads) == [.news, .ads] && webKit.lost(with: .bank) == [.bank] && webKit.lost(with: nil).isEmpty)
    #expect(BrowserProcesses.Site.allCases.allSatisfy { chrome.lost(with: $0) == [$0] })
}

@Test func urlFigureSeesAUserAndPassword() {
    for text in ["http://user:pw@h.test:81/p", "https://ana@h.test", "//ana:x@h.test/"] { #expect(AddressSketch.hasCredentials(text), "\(text)") }
    for text in ["http://h.test/@ana", "mailto:ana@h.test", "/a@b", "http://h.test?q=a@b"] { #expect(!AddressSketch.hasCredentials(text), "\(text)") }
}
