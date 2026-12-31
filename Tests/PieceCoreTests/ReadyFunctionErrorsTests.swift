import Foundation
import Testing
@testable import PieceCore
import LearnCore

/// The exception born in a ready-made function, with the real sucrase and JavaScriptCore.
struct ReadyFunctionErrorsTests {
    private static let ready = """
    function byteAt(b: Uint8Array, at: number): number { const v = b[at]; return v; }
    function header(b: Uint8Array): number { const v = byteAt(b, 0); return v + 1; }
    function twice(n: number): number { return 2 * n; }
    var __reference = { twice };
    """

    private func failure(_ code: String, language: AppLanguage = .pt) async throws -> TestStep {
        let runner = PieceRunner(
            sucrase: try String(contentsOf: LearnResources.sucrase, encoding: .utf8),
            references: [PieceScript(name: "pieces", source: Self.ready)],
            harness: try String(contentsOf: LearnResources.pieceHarness, encoding: .utf8)
        )
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("ready-errors-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: root) }
        let dir = root.appendingPathComponent("twice")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        for (name, text) in [
            "checkpoint.json": #"{"number": 1, "title": "Twice", "concept": "c", "pieces": ["twice"], "view": "v", "summary": "s", "hints": []}"#,
            "starter.ts": "",
            "tests.ts": "test('t', (t, P) => { t.expect('twice(2)', () => P.twice(2), 4); });",
        ] { try text.write(to: dir.appendingPathComponent(name), atomically: true, encoding: .utf8) }
        let book = try CheckpointBook.load(folder: root, part: "p", badge: "Peça", reference: "/* ---------- Checkpoint 1 ---------- */\nfunction twice() {}\n", language: language)
        let outcome = await runner.test(try #require(book.checkpoints.first), code: code, language: language)
        guard case .ran(let results) = outcome else { throw CancellationError() }
        return try #require(results.first?.firstFailure)
    }

    /// `return byteAt(…)` takes the learner's function off the stack: there is no line, and the
    /// name says where it happened.
    @Test func aTailCallNamesTheReadyFunction() async throws {
        let code = "function twice(n: number): any { return byteAt(undefined as any, 0); }"
        let step = try await failure(code)
        #expect(step.at == nil)
        #expect(step.error == "TypeError: algo aqui é undefined, e não um objeto\nFoi dentro de byteAt, uma função pronta: confira os valores que chegam a ela.")
        #expect(try await failure(code, language: .en).error == "TypeError: undefined is not an object\nIt happened inside byteAt, a ready-made function: check the values that reach it.")
    }

    /// With the learner's line on the stack, it stays, and the name is that of the function they called.
    @Test func theFunctionTheStudentCalledIsTheOneNamed() async throws {
        let step = try await failure("function twice(n: number): any {\n  const h = header(undefined as any);\n  return h;\n}")
        #expect(step.at?.line == 2)
        #expect(step.within == "header")
    }

    @Test(arguments: [
        "function twice(n: number): any { const o: any = undefined; return o.x; }",
        "function twice(n: number): any { return twice(n) + 1; }",
        "function other() {}",
    ])
    func anErrorInTheStudentsCodeNamesNoOther(code: String) async throws {
        #expect(try await failure(code).within == nil)
    }
}
