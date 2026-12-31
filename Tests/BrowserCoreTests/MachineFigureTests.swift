import Foundation
import LearnCore
import Testing
@testable import BrowserCore
@testable import BrowserUI

/// The figures of the HTML and CSS machines run on their own, in Swift. Here they answer the same
/// questions as the reference engine, on the official cases and on random input.

/// Deliberately mangled input, always the same: pieces that change the state, in any order.
private func scrambled(_ pieces: [String], count: Int, length: ClosedRange<Int>) -> [String] {
    var seed: UInt64 = 42
    func next(_ bound: Int) -> Int {
        seed = seed &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
        return Int((seed >> 33) % UInt64(bound))
    }
    return (0..<count).map { _ in
        (0..<(length.lowerBound + next(length.count))).map { _ in pieces[next(pieces.count)] }.joined()
    }
}

private let markupPieces = ["<", ">", "/", "!", "-", "--", "=", "\"", "'", " ", "\n", "a", "b", "P", "&", "&amp", "&copy", "&copy;", "&#65;", "&#x41", "&#", ";",
                            "<p>", "</p>", "<div>", "</div>", "<li>", "<ul>", "</ul>", "<span>", "</span>", "<style>", "</style>", "<title>", "</title>", "<h1>", "</h2>",
                            "<br>", "</br>", "<!-- x -->", "<!doctype html>", "<head>", "</head>", "<body a=1>", "</body>", "<html b=2>", "</html>", "<meta>", "?", "é", "\r\n"]

@Test func tokenizerFigureReadsLikeTheEngine() async throws {
    struct Case: Decodable, Sendable { let input: String; let tokens: [String] }
    let own = AppLanguage.allCases.flatMap { StackFigure.examples($0) } + TokenizerFigure.examples + scrambled(markupPieces, count: 3000, length: 1...12)
    let cases = try await reference("""
        return HTML5LIB_TOKENS.map(c => c[0]).concat(HTML5LIB_TREES.map(c => c[0]), \(js(own)))
          .map(input => ({ input, tokens: shownTokens(P.tokenize(input)) }));
        """, as: [Case].self)
    var wrong: [String] = []
    for item in cases {
        let got = TokenizerSketch(item.input).tokens.map(\.shown)
        if got != item.tokens { wrong.append("\(item.input.debugDescription): \(got), e não \(item.tokens)") }
    }
    #expect(cases.count > 4000)
    #expect(wrong.isEmpty, "\(wrong.count) of \(cases.count)\n\(wrong.prefix(12).joined(separator: "\n"))")
}

@Test func stackFigureBuildsTheEnginesTree() async throws {
    struct Case: Decodable, Sendable { let input: String; let tree: [String] }
    let own = AppLanguage.allCases.flatMap { StackFigure.examples($0) } + scrambled(markupPieces, count: 3000, length: 1...12)
    let cases = try await reference("""
        return HTML5LIB_TREES.map(c => c[0]).concat(\(js(own)))
          .map(input => ({ input, tree: shownTree(P.buildTree(P.tokenize(input))) }));
        """, as: [Case].self)
    var wrong: [String] = []
    for item in cases {
        let got = TreeSketch(item.input).shownTree
        if got != item.tree { wrong.append("\(item.input.debugDescription)\n\(got.joined(separator: "\n"))\ne não\n\(item.tree.joined(separator: "\n"))") }
    }
    #expect(cases.count > 3000)
    #expect(wrong.isEmpty, "\(wrong.count) of \(cases.count)\n\(wrong.prefix(5).joined(separator: "\n\n"))")
}

/// Each element on the stack is inside the one below it: the reading says so, and the figure shows
/// it. Inside, not a child: a `<title>` after `</head>` goes into head, which has already left the
/// stack.
@Test func stackAlwaysGoesDownTheTree() {
    func holds(_ nodes: [Int: TreeSketch.Node], _ parent: Int, _ child: Int) -> Bool {
        nodes[parent]?.children.contains { $0 == child || holds(nodes, $0, child) } == true
    }
    for html in AppLanguage.allCases.flatMap({ StackFigure.examples($0) }) + scrambled(markupPieces, count: 400, length: 1...12) {
        for step in TreeSketch(html).steps {
            for (parent, child) in zip(step.stack, step.stack.dropFirst()) {
                #expect(holds(step.nodes, parent, child), "\(html.debugDescription)")
            }
        }
    }
}

/// XML stops at the piece the figure marks, and HTML reads the whole list.
@Test(arguments: StrictPages.Mistake.allCases, AppLanguage.allCases)
func strictFigureStopsWhereXMLStops(mistake: StrictPages.Mistake, language: AppLanguage) async throws {
    final class Reader: NSObject, XMLParserDelegate {
        var column: Int?
        func parser(_ parser: XMLParser, parseErrorOccurred parseError: Error) { column = parser.columnNumber }
    }
    let pieces = StrictPages.html(mistake, language)
    let reader = Reader()
    let parser = XMLParser(data: Data(pieces.joined().utf8))
    parser.delegate = reader
    #expect(parser.parse() == (StrictPages.stop(mistake) == nil))
    if let stop = StrictPages.stop(mistake), let column = reader.column {
        let before = pieces[..<stop].joined().utf8.count, end = before + pieces[stop].utf8.count
        #expect((before...(end + 1)).contains(column), "column \(column), not from \(before) to \(end)")
    }
    let items = try await reference("""
        const list = find(P.buildTree(P.tokenize(\(js(pieces.joined())))), 'ul');
        return list.children.map(li => li.tag + ' ' + li.children.map(c => c.data).join(''));
        """, as: [String].self)
    #expect(items == StrictPages.htmlItems(mistake, language).map { "li " + $0 })
}

/// Removes each signal from the sheet, and each pair of them: what remains is what the engine's
/// cascade picks.
@Test(arguments: AppLanguage.allCases)
func recoveryFigureKeepsWhatTheEngineKeeps(language: AppLanguage) async throws {
    let comment = CssRecoveryFigure.comment(language)
    let marks = CssSketch(comment: comment).pieces.filter(\.isMark).map(\.id)
    let removals = [[]] + marks.map { [$0] } + marks.flatMap { a in marks.filter { $0 > a }.map { [a, $0] } }
    let sketches = removals.map { CssSketch(comment: comment, removed: Set($0)) }
    let kept = try await reference("""
        return \(js(sketches.map(\.css))).map(css => {
          const sheets = [{ origin: 'author', rules: P.parseStylesheet(css) }];
          return ['p', 'h1', 'h2'].flatMap(tag => {
            const el = find(P.buildTree(P.tokenize('<' + tag + '>')), tag);
            const style = P.cascade(el, sheets, P);
            return ['color', 'margin-top', 'height'].filter(name => style[name]).map(name => `${tag} ${name}: ${cssText(style[name])}`);
          });
        });
        """, as: [[String]].self)
    for (sketch, kept) in zip(sketches, kept) {
        let mine = sketch.survivors.map { "\($0.selector) \($0.property == "margin" ? "margin-top" : $0.property): \($0.value)" }
        #expect(Set(mine) == Set(kept), "\(sketch.css)")
    }
}

/// A name the course doesn't know gets a different note from that of a lone `&`.
@Test func tokenizerFigureTellsAnUnknownNameApart() {
    func reasons(_ input: String) -> [TokenizerSketch.Reason] { TokenizerSketch(input).steps.map(\.reason) }
    #expect(reasons("&eacute;").contains(.unknownName("eacute")))
    for input in ["AT&T", "a & b", "&#;", "?a=1&copy=2"] {
        #expect(!reasons(input).contains { if case .unknownName = $0 { true } else { false } }, "\(input)")
    }
}
