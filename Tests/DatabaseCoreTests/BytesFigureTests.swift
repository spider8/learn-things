import Foundation
import JavaScriptCore
import Testing
import PieceCore
@testable import DatabaseCore
@testable import DatabaseUI

/// As contas das figuras de bytes são as do JavaScript e as das peças de referência.

private func evaluate(_ script: String) async throws -> [Int] {
    let output = await engine.pieces.perform { () -> String? in
        guard let ctx = JSContext(virtualMachine: JSVirtualMachine()) else { return nil }
        for (name, source) in [("kernel", sources.kernel), ("pieces", sources.pieces)] {
            guard let js = try? engine.pieces.compiled(PieceScript(name: name, source: source)) else { return nil }
            ctx.evaluateScript(js)
        }
        let value = ctx.evaluateScript("JSON.stringify((function () { \(script) })())")
        return ctx.exception.map { "exception: \($0)" } ?? value?.toString()
    }
    return try JSONDecoder().decode([Int].self, from: Data(try #require(output).utf8))
}

@Test(arguments: [(4096, 2, "10 00"), (70000, 4, "00 01 11 70")])
func byteOrderFigureMatchesTheKernel(value: Int, size: Int, hex: String) async throws {
    let written = try await evaluate("const b = new Uint8Array(\(size)); putU\(size * 8)(b, 0, \(value)); return Array.from(b);")
    let shown = ByteMath.bigEndian(value, size: size)
    #expect(shown.map(Int.init) == written)
    #expect(shown.map(ByteMath.hex).joined(separator: " ") == hex)
}

@Test(arguments: [(127, 1, "7f"), (-1, 1, "ff"), (-128, 1, "80"), (-300, 2, "fe d4")])
func twosComplementFigureMatchesTheRecordPiece(value: Int, size: Int, hex: String) async throws {
    let written = try await evaluate("const b = new Uint8Array(\(size)); writeInteger(new DataView(b.buffer), 0, \(value), \(size)); return Array.from(b);")
    let shown = ByteMath.bigEndian(value, size: size)
    #expect(shown.map(Int.init) == written)
    #expect(shown.map(ByteMath.hex).joined(separator: " ") == hex)
}

@Test(arguments: [300, 1 << 40 | 5])
func arithmeticFigureMatchesJavaScript(x: Int) async throws {
    let js = try await evaluate("const x = \(x), g = 5; return [x & 127, x >>> 7, (x << 7) | g, x % 128, Math.floor(x / 128), x * 128 + g];")
    #expect([ByteMath.and127(x), ByteMath.shiftRight7(x), ByteMath.shiftLeft7(x, or: 5), x % 128, x / 128, x * 128 + 5] == js)
}

/// O bloco de código da leitura diz o que os operadores fazem com números grandes.
@Test func theThirtyTwoBitTrapIsReal() async throws {
    let js = try await evaluate("return [2 ** 31 | 0, 1 << 32, (2 ** 40 + 5) | 0, 2 ** 40 >>> 8];")
    #expect(js == [-2_147_483_648, 1, 5, 0])
}
