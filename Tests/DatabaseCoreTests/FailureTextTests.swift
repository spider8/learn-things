import Foundation
import Testing
import PieceCore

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
