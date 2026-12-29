import Foundation
import LearnCore
import Testing
import PieceCore
@testable import DatabaseCore

/// `page.bytes` no lugar de `page.data`, o engano que a varredura achou no catálogo: o erro nasce no
/// `getU32` pronto, e a mensagem cita o nome dele, e não as variáveis de dentro.
@Test func aWrongFieldPassedToAReadyFunctionNamesIt() async throws {
    let catalog = try #require(checkpoint("catalog", .pt))
    #expect(catalog.solution.contains(".data"))
    let code = catalog.solution.replacingOccurrences(of: ".data", with: ".bytes")
    let step = try #require(await results(catalog, code, language: .pt)?.first { !$0.passed }?.firstFailure)
    let error = try #require(step.error)
    #expect(error.contains("Foi dentro de getU32, uma função pronta"), "\(error)")
    #expect(!error.contains("b[at]"), "\(error)")
}

/// Um corte que rasga uma página é o assunto da Queda de energia: o veredito diz isso no idioma da tela, e
/// a mensagem da peça vem depois, também nele.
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

/// O erro de uma peça do aluno no console e na célula de uma página.
@Test func aPieceThatBreaksSpeaksPortugueseInThePocketDatabase() async throws {
    let engine = PocketEngine(sources: sources)
    let record = try #require(checkpoint("record", .pt))
    let code = record.solution + "\nfunction __broken() {}\n"
    let broken = code.replacing(/function decodeRecord\([^)]*\)[^{]*\{/, with: { "\($0.output)\n  new Uint8Array(2).set(new Uint8Array(9));" })
    #expect(broken != code)
    #expect(await engine.open(bytes: nil, mine: [MinePiece(file: SourceFile(name: "record", code: broken), names: record.pieces)], language: .pt) == .opened)
    _ = await engine.exec("CREATE TABLE t (id INTEGER PRIMARY KEY, a TEXT)", language: .pt)
    guard case .result(let result) = await engine.exec("SELECT * FROM t", language: .pt) else {
        Issue.record("o comando não rodou")
        return
    }
    #expect(result.error == "RangeError: o trecho não cabe no destino: a posição mais o tamanho passam do fim")
}
