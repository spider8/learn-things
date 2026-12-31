import Testing
import PieceCore

/// How a wrong answer shows up in the test panel.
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

    /// A token with the wrong type or swapped fields shows up as the object it is, not as `undefined`.
    @Test(arguments: [
        ("tokenizer", "function tokenize(html: string): any { return [{ type: 'tag', tagName: 'p' }]; }", #"{ type: "tag", tagName: "p" }"#),
        ("cssParser", "function tokenizeCSS(css: string): any { return [{ type: 'ident', name: 'color' }]; }\nfunction parseStylesheet(css: string): any { return []; }", #"{ type: "ident", name: "color" }"#),
    ])
    func aTokenWithTheWrongShapeIsShown(id: String, code: String, shown: String) async throws {
        #expect(try await failure(id, code).actual == "[\(shown)]")
    }
}
