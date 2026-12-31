import Foundation
import JavaScriptCore
import LearnCore
import Testing
@testable import PieceCore

/// The deadline on the learner's loops in a WebKit page: the code keeps doing the same, on the same
/// line, and a loop that doesn't finish becomes an error with the piece's name.
private let runner = PieceRunner(sucrase: try! String(contentsOf: LearnResources.sucrase, encoding: .utf8), references: [], harness: "")

private func guarded(_ code: String) async -> String {
    await runner.perform { runner.guardingLoops(code, piece: 0) }
}

/// The value of `code` with and without the deadline, and the exception's name, if any.
private func evaluate(_ code: String, limit: Int = 60_000) throws -> String {
    let ctx = try #require(JSContext())
    ctx.evaluateScript(LoopGuard.prelude(messages: ["a peça Teste parou"]) + "\n__loopLimit = \(limit);")
    let value = ctx.evaluateScript("JSON.stringify((() => {\(code)\n})())")
    if let e = ctx.exception { return "\(e.objectForKeyedSubscript("name")?.toString() ?? ""): \(e.objectForKeyedSubscript("message")?.toString() ?? "")" }
    return value?.toString() ?? ""
}

@Test(arguments: [
    "let i = 0; while (i < 5) i++; return i;",
    "let i = 0, out = []; while (i < 3) { let j = 0; while (j < 2) { out.push([i, j]); j++; } i++; } return out;",
    "let s = 0; for (let i = 0, n = 4; i < n; i++) { if (i === 1) continue; s += i; } return s;",
    "let s = 0, i; for (i = 0; i < 3; i++) s += i; return [s, i];",
    "let i = 0; for (;;) { if (++i > 4) break; } return i;",
    "let i = 0; for (; i < 4;) i++; return i;",
    "let i = 0; do { i++; if (i === 2) continue; } while (i < 5); return i;",
    "let i = 0; if (i) i = 9; else do { i++; } while (i < 3); return i;",
    "let out = []; do { let k = 0; do { out.push(k++); } while (k < 2); } while (out.length < 5); return out;",
    "let out = []; outer: for (const a of [1, 2, 3]) { for (const b of 'xy') { if (a === 2) continue outer; out.push(a + b); } } return out;",
    "let n = 0; again: do { n++; while (true) { if (n < 3) continue again; break again; } } while (true); return n;",
    "let out = []; for (const [k, v] of new Map([[1, 2], [3, 4]])) out.push(k * v); return out;",
    "let out = []; for (const k in { a: 1, b: 2 }) out.push(k); return out;",
    "let out = []; const fs = []; for (let i = 0; i < 3; i++) fs.push(() => i); for (const f of fs) out.push(f()); return out;",
    "const o = { while: 1, do: 2, for: 3, of: [4] }; let s = o.while + o.do + o.for; for (const of of o.of) s += of; return s;",
    "let s = ''; for (const c of `a${[1, 2].map(x => { let k = x; while (k > 0) k--; return ')' + k; }).join('')}b`) s += c; return s;",
    "let n = 0; while (/[)(]/.test('((') && n < 2) n++; // while (\nreturn n;",
    "let x = 1, r = []; switch (x) { case x: do { r.push(x); } while (++x < 3); } return r;",
    "const log = []; function* g() { try { yield 1; yield 2; } finally { log.push('end'); } } for (const v of g()) { log.push(v); break; } return log;",
    "class A { *[Symbol.iterator]() { for (let i = 0; i < 2; i++) yield i; } } return [...new A()];",
])
func guardedCodeDoesTheSame(code: String) async throws {
    let js = await guarded("(() => {" + code + "\n})()")
    #expect(js != "(() => {" + code + "\n})()" || code.contains(" in {"), "nenhum laço ganhou prazo")
    #expect(js.split(separator: "\n", omittingEmptySubsequences: false).count == code.split(separator: "\n", omittingEmptySubsequences: false).count + 1)
    let plain = try evaluate(code)
    #expect(!plain.contains("Error"), "\(plain)")
    #expect(try evaluate("return " + js) == plain)
}

@Test(arguments: [
    "while (true) {}", "for (;;) {}", "do {} while (true);", "const a = [1]; for (const x of a) a.push(x);",
    "for (let i = 0; i < 1; i += 0) {}", "while (true) { for (const x of [1]) try { x(); } catch {} }",
])
func endlessLoopStopsWithTheNameOfThePiece(code: String) async throws {
    #expect(try evaluate(await guarded(code), limit: 40) == "PieceTimeout: a peça Teste parou")
}

/// What the deadline can't rewrite runs as it was.
@Test func aLoopItCannotReadStaysAsItIs() async {
    let code = "let i = 0; do i++; while (i < 3);"
    #expect(await guarded(code) == code)
}

@Test func theMessageNamesThePieceInTheLanguageOfTheScreen() {
    let piece = MinePiece(file: SourceFile(name: "blocks", code: ""), names: [], title: "Blocos")
    #expect(LoopGuard.message(piece, .pt).hasPrefix("A peça Blocos ficou mais de 3 segundos num laço"))
    #expect(LoopGuard.message(piece, .en).hasPrefix("The piece Blocos spent more than 3 seconds in one loop"))
}
