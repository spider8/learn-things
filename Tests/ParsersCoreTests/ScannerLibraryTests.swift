import Foundation
import JavaScriptCore
@testable import ParsersCore
import LearnCore
import Testing

private let resources = URL(fileURLWithPath: #filePath)
    .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    .appendingPathComponent("Resources")

@Test(arguments: AppLanguage.allCases)
func libraryTablesLoad(_ language: AppLanguage) throws {
    let lib = try ScannerLibrary.load(from: ResourceLocator.directory(for: language))
    #expect(lib.methods.count == 10)
    #expect(lib.mistakes.count == 5)
    #expect(lib.pick.last?.code == "s.expectEnd();")
    #expect(lib.tokenStream.first?.tokenStream == "ts.peek(k): Token")
}

@Test(arguments: AppLanguage.allCases)
func libraryPageLoadsWithEverySection(_ language: AppLanguage) throws {
    let page = try ScannerLibrary.load(from: ResourceLocator.directory(for: language)).page
    for section in LibraryPage.Section.allCases {
        #expect(page.titles[section] != section.rawValue && !page.titles[section].isEmpty, "\(language):\(section)")
    }
    #expect(page.summaryTable.rows.count == 5)
    #expect(page.tokenStreamExample.hasPrefix("let t;"))
    #expect(page.editorNotes.first?.title == "TypeScript")
}

/// The summary table keeps `skipWs()` apart from `next()`: it may consume nothing, and the
/// positions it quotes are the ones the real Scanner reaches.
@Test(arguments: AppLanguage.allCases)
func summaryTableShowsThatSkipWsMayNotMove(_ language: AppLanguage) throws {
    let page = try ScannerLibrary.load(from: ResourceLocator.directory(for: language)).page
    let row = try #require(page.summaryTable.rows.first { $0[0] == "<code>skipWs()</code>" })
    #expect(page.summaryTable.rows.contains { $0[0] == "<code>next()</code>" })
    #expect(row[2].contains("<code>\"abc\"</code>, <code>pos</code> 0 → 0"))
    #expect(row[2].contains("<code>\"  abc\"</code>, 0 → 2"))

    let sources = try RuntimeSources.load(for: language)
    let ctx = JSContext()!
    for script in [sources.shared, sources.runtime, sources.scanner] { ctx.evaluateScript(script) }
    let moves = ctx.evaluateScript(#"["abc", "  abc"].map(t => { const s = new Scanner(t); s.skipWs(); return s.pos; })"#)
    #expect(ctx.exception == nil)
    #expect(moves?.toArray() as? [Int] == [0, 2])
}

@Test func libraryWithoutItsPageTextFailsToLoad() throws {
    // Only library.json, without library-page.json beside it: the course opens the error screen.
    let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: dir) }
    try FileManager.default.copyItem(
        at: ResourceLocator.directory(for: .en).appendingPathComponent("library.json"),
        to: dir.appendingPathComponent("library.json")
    )
    #expect(throws: (any Error).self) { try ScannerLibrary.load(from: dir) }

    // A missing section title doesn't pass either.
    let page = try Data(contentsOf: ResourceLocator.directory(for: .en).appendingPathComponent("library-page.json"))
    var json = try #require(JSONSerialization.jsonObject(with: page) as? [String: Any])
    var titles = try #require(json["titles"] as? [String: String])
    titles["lab"] = nil
    json["titles"] = titles
    try JSONSerialization.data(withJSONObject: json).write(to: dir.appendingPathComponent("library-page.json"))
    #expect(throws: DecodingError.self) { try ScannerLibrary.load(from: dir) }
}

@Test(arguments: AppLanguage.allCases)
func everyMethodHasItsSourceExcerpt(_ language: AppLanguage) throws {
    let dir = ResourceLocator.directory(for: language)
    let lib = try ScannerLibrary.load(from: dir)
    let text = try String(contentsOf: dir.appendingPathComponent("scanner.ts"), encoding: .utf8)
    let source = LibrarySource(text: text, language: language)
    for method in lib.methods {
        let excerpt = try #require(source.excerpt(method.key), "\(language):\(method.key) missing excerpt")
        #expect(excerpt.hasPrefix("  /**"), "\(language):\(method.key) missing doc comment")
        #expect(excerpt.hasSuffix("  }"), "\(language):\(method.key) missing closing brace")
    }
    let check = try #require(source.excerpt("Scanner.check"))
    #expect(check.contains("check(p: Pattern): string | null {"))
    #expect(!check.contains("match(p: Pattern)"))
    #expect(source.item("TokenStream")?.isHeader == true)
    #expect(source.excerpt("ParseError")?.contains("constructor(message: string, pos?: number)") == true)
}

@Test func cursorLabLooksAndConsumes() {
    var lab = CursorLab(source: "-42, x")
    lab.run(.check, pattern: "-")
    #expect(lab.pos == 0)
    #expect(lab.log[0].result(.en) == "\"-\"")
    #expect(lab.highlight?.kind == .look)
    lab.run(.match, pattern: "-")
    #expect(lab.pos == 1)
    lab.run(.expect, pattern: "/[0-9]+/")
    #expect(lab.pos == 3)
    #expect(lab.log[0].call == "s.expect(/[0-9]+/)")
    #expect(lab.log[0].result(.en) == "\"42\"")
    #expect(lab.highlight?.range == 1..<3)
    lab.run(.match, pattern: "x")
    #expect(lab.log[0].result(.en) == "null")
    #expect(lab.pos == 3)
}

@Test(arguments: AppLanguage.allCases)
func cursorLabErrors(_ language: AppLanguage) {
    var lab = CursorLab(source: "ab ")
    lab.run(.expect, pattern: "b")
    #expect(lab.log[0].isError)
    #expect(lab.log[0].result(language) == language.t(
        "ParseError at position 0: expected \"b\", got \"a\"",
        "ParseError na posição 0: esperava \"b\", encontrou \"a\""
    ))
    lab.run(.check, pattern: "/[/")
    #expect(lab.log[0].result(language) == language.t("invalid pattern", "padrão inválido"))
    lab.run(.next, pattern: "")
    lab.run(.next, pattern: "")
    lab.run(.expectEnd, pattern: "")
    #expect(lab.log[0].result(language) == language.t(
        "ParseError at position 2: expected end of input, got \" \"",
        "ParseError na posição 2: esperava fim da entrada, encontrou \" \""
    ))
    lab.run(.skipWs, pattern: "")
    lab.run(.expectEnd, pattern: "")
    #expect(!lab.log[0].isError)
    lab.run(.next, pattern: "")
    #expect(lab.log[0].result(language) == language.t(
        "ParseError: unexpected end of input",
        "ParseError: fim inesperado da entrada"
    ))
    #expect(lab.log.count == 8)
}

/// The log is written in the reader's language: switching language in the menu translates what was
/// already there, instead of leaving the line half in one language, half in the other.
@Test func cursorLabLogFollowsTheLanguage() {
    var lab = CursorLab(source: "a")
    lab.run(.expect, pattern: "b")
    #expect(lab.log[0].result(.en) == "ParseError at position 0: expected \"b\", got \"a\"")
    #expect(lab.log[0].result(.pt) == "ParseError na posição 0: esperava \"b\", encontrou \"a\"")
}

@Test func aMethodThatReturnsNothingSaysSo() {
    var lab = CursorLab(source: "  a")
    lab.run(.skipWs, pattern: "")
    #expect(lab.log.last?.result(.pt) == "nada")
    #expect(lab.log.last?.result(.en) == "nothing")
}
