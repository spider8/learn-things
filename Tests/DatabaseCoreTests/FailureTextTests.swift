import Foundation
import LearnCore
import Testing
import PieceCore
@testable import DatabaseCore

/// `page.bytes` instead of `page.data`, the mistake the sweep found in the catalog: the error comes
/// from the ready-made `getU32`, and the message cites its name, not the variables inside it.
@Test func aWrongFieldPassedToAReadyFunctionNamesIt() async throws {
    let catalog = try #require(checkpoint("catalog", .pt))
    #expect(catalog.solution.contains(".data"))
    let code = catalog.solution.replacingOccurrences(of: ".data", with: ".bytes")
    let step = try #require(await results(catalog, code, language: .pt)?.first { !$0.passed }?.firstFailure)
    let error = try #require(step.error)
    #expect(error.contains("Foi dentro de getU32, uma função pronta"), "\(error)")
    #expect(!error.contains("b[at]"), "\(error)")
}

/// A cut that tears a page is the subject of Power failure: the verdict says so in the screen's
/// language, and the piece's message comes after, also in it.
@Test(arguments: AppLanguage.allCases)
func aTornFileIsExplainedInTheLanguageOfTheScreen(language: AppLanguage) async throws {
    let engine = PocketEngine(sources: sources)
    #expect(await engine.open(bytes: nil, mine: [], language: language) == .opened)
    var problems: [String] = []
    _ = try #require(await engine.crashRecord(.transfer, mode: .off, language: language))
    let points = try #require(await engine.crashAll(language: language)).points
    for point in 0..<points {
        if let problem = try #require(await engine.crashCut(point, lose: false, torn: true, language: language)).problem { problems.append(problem) }
    }
    let raw = problems.filter { $0.contains("Error:") }
    #expect(!raw.isEmpty)
    for problem in raw {
        #expect(problem.hasPrefix(language.t("Reading the file back stopped with an error", "A leitura do arquivo parou com um erro")), "\(problem)")
        #expect(problem.hasSuffix("."))
        if language == .pt { #expect(problem.firstMatch(of: /\b(the|past|has|bounds|is not)\b/) == nil, "\(problem)") }
    }
}

/// The error from a learner's piece in the console and in a page's cell.
@Test func aPieceThatBreaksSpeaksPortugueseInThePocketDatabase() async throws {
    let engine = PocketEngine(sources: sources)
    let record = try #require(checkpoint("record", .pt))
    let code = record.solution + "\nfunction __broken() {}\n"
    let broken = code.replacing(/function decodeRecord\([^)]*\)[^{]*\{/, with: { "\($0.output)\n  new Uint8Array(2).set(new Uint8Array(9));" })
    #expect(broken != code)
    #expect(await engine.open(bytes: nil, mine: [MinePiece(file: SourceFile(name: "record", code: broken), names: record.pieces)], language: .pt) == .opened)
    _ = await engine.exec("CREATE TABLE t (id INTEGER PRIMARY KEY, a TEXT)", language: .pt)
    guard case .result(let result) = await engine.exec("SELECT * FROM t", language: .pt) else {
        Issue.record("the statement did not run")
        return
    }
    #expect(result.error == "RangeError: o trecho não cabe no destino: a posição mais o tamanho passam do fim")
}
