import Testing
import PieceCore

/// Como uma resposta errada aparece no painel de testes.
struct FailureTextTests {
    private func failure(_ id: String, _ code: String) async throws -> TestStep {
        let checkpoint = try #require(checkpoint(id, .pt))
        let results = try #require(await results(checkpoint, code, language: .pt))
        return try #require(results.first { !$0.passed }?.firstFailure)
    }

    @Test func aTreeOfBoxesComesOneBoxPerLine() async throws {
        let starter = try #require(checkpoint("boxes", .pt)).starter
        let difference = try #require(try await failure("boxes", starter).difference)
        #expect(difference.expected.prefix(2) == ["block html", "  block body"])
        #expect(difference.actual == ["block html"])
        #expect(difference.first == 1)
    }

    /// Um token com o tipo ou os campos trocados aparece como o objeto que é, e não como `undefined`.
    @Test(arguments: [
        ("tokenizer", "function tokenize(html: string): any { return [{ type: 'tag', tagName: 'p' }]; }", #"{ type: "tag", tagName: "p" }"#),
        ("cssParser", "function tokenizeCSS(css: string): any { return [{ type: 'ident', name: 'color' }]; }\nfunction parseStylesheet(css: string): any { return []; }", #"{ type: "ident", name: "color" }"#),
    ])
    func aTokenWithTheWrongShapeIsShown(id: String, code: String, shown: String) async throws {
        #expect(try await failure(id, code).actual == "[\(shown)]")
    }
}
