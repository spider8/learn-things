import Foundation
import Testing
@testable import PieceCore
import LearnCore

/// What the learner reads when the file doesn't run, with the real sucrase and JavaScriptCore.
struct ErrorWordsTests {
    private static let runner = PieceRunner(
        sucrase: try! String(contentsOf: LearnResources.sucrase, encoding: .utf8),
        references: [PieceScript(name: "piece", source: "function twice(n: number): number { return 2 * n; }\nvar __reference = { twice };\n")],
        harness: try! String(contentsOf: LearnResources.pieceHarness, encoding: .utf8)
    )

    private func test(_ code: String, tests: String = "test('t', (t, P) => { t.expect('twice(2)', () => P.twice(2), 4); });") async throws -> SuiteOutcome {
        let checkpoint = try #require(try folder(tests: tests).checkpoints.first)
        return await Self.runner.test(checkpoint, code: code, language: .pt)
    }

    private func folder(tests: String) throws -> CheckpointBook {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("error-words-\(UUID().uuidString)")
        let dir = root.appendingPathComponent("twice")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        try #"{"number": 1, "title": "Twice", "concept": "c", "pieces": ["twice"], "view": "v", "summary": "s", "hints": []}"#
            .write(to: dir.appendingPathComponent("checkpoint.json"), atomically: true, encoding: .utf8)
        try "".write(to: dir.appendingPathComponent("starter.ts"), atomically: true, encoding: .utf8)
        try tests.write(to: dir.appendingPathComponent("tests.ts"), atomically: true, encoding: .utf8)
        return try CheckpointBook.load(folder: root, part: "p", badge: "Peça", reference: "/* ---------- Checkpoint 1 ---------- */\nfunction twice() {}\n", language: .pt)
    }

    @Test func aMissingBracePointsAtTheOneThatOpened() async throws {
        let code = "function twice(n: number): number {\n  if (n > 0) {\n    return 2 * n;\n  return 0;\n}\n"
        guard case .compileFailed(let error) = try await test(code) else { Issue.record("devia falhar"); return }
        #expect(error.message == "SyntaxError: falta um } para fechar o { da linha 2")
        #expect(error.line == 2)
    }

    @Test func aNameDeclaredTwice() async throws {
        guard case .compileFailed(let error) = try await test("const a = 1;\nconst a = 2;\n") else { Issue.record("devia falhar"); return }
        #expect(error.message == "SyntaxError: \"a\" já foi declarado neste mesmo bloco")
        #expect(error.line == 2)
    }

    @Test func anExceptionInsideAStep() async throws {
        guard case .ran(let results) = try await test("function twice(n: number): number { return m * 2; }") else { Issue.record("devia rodar"); return }
        #expect(results.first?.firstFailure?.error == "ReferenceError: não existe nada com o nome \"m\"")
    }

    /// A value with the wrong shape shows up whole, not as `{ }` or `undefined`.
    @Test func whatCameBackIsShown() async throws {
        guard case .ran(let results) = try await test("function twice(n: number): any { return new Map([['n', new Uint8Array([n])]]); }") else { Issue.record("devia rodar"); return }
        #expect(results.first?.firstFailure?.actual == #"Map { "n" → Uint8Array [2] }"#)
    }

    /// A tree as a list of strings arrives one line per item, indented and without the quotes.
    @Test func aListOfTextsComesOneItemPerLine() async throws {
        let tests = "test('t', (t, P) => { t.expect('twice(2)', () => P.twice(2), ['block html', '  block body', '    text \"a\"']); });"
        func failure(_ value: String) async throws -> TestStep {
            guard case .ran(let results) = try await test("function twice(n: number): any { return \(value); }", tests: tests) else { throw CancellationError() }
            return try #require(results.first?.firstFailure)
        }
        let tree = try #require(try await failure("['block html', '  inline body', '    text \"a\"']").difference)
        #expect(tree.expected == ["block html", "  block body", "    text \"a\""])
        #expect(tree.first == 1)
        // An item that isn't text shows up as the object it is.
        #expect(try await failure("['block html', { tag: 'body' }]").actualLines?.last == #"{ tag: "body" }"#)
        // Without the quotes, the trailing space wouldn't show.
        #expect(try await failure("['block html ', '  block body']").actualLines == [#""block html ""#, #""  block body""#])
        #expect(try await failure("4").difference == nil)
        #expect(try await failure("[]").difference == nil)
    }

    @Test func aLongListShowsTheLinesAroundTheDifference() {
        let expected = (0..<100).map(String.init)
        var actual = expected
        actual[60] = "x"
        #expect(LineDifference(expected: expected, actual: actual).shown(of: actual) == 55..<71)
        let short = LineDifference(expected: expected, actual: Array(expected.prefix(10)))
        #expect(short.first == 10)
        #expect(short.shown(of: short.actual) == 5..<10)
        #expect(short.shown(of: expected) == 5..<21)
        #expect(LineDifference(expected: ["a", "b"], actual: ["a"]).shown(of: ["a", "b"]) == 0..<2)
    }
}
