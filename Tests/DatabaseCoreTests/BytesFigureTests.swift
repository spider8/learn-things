import Foundation
import JavaScriptCore
import Testing
import PieceCore
@testable import DatabaseCore
@testable import DatabaseUI

/// The math in the byte figures is that of JavaScript and of the reference pieces.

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

/// The reading's code block says what the operators do with large numbers.
@Test func theThirtyTwoBitTrapIsReal() async throws {
    let js = try await evaluate("return [2 ** 31 | 0, 1 << 32, (2 ** 40 + 5) | 0, 2 ** 40 >>> 8];")
    #expect(js == [-2_147_483_648, 1, 5, 0])
}

@Test func maskFigureMatchesJavaScript() async throws {
    for operation in MaskOperation.allCases {
        let js = try await evaluate("return Array.from({ length: 256 }, (_, x) => x \(operation.rawValue));")
        #expect((0...255).map { operation.result(UInt8($0)) } == js)
    }
}

/// The start of each byte and the remaining bits, put together, are those of the code point.
@Test func textFigureSpreadsTheCodePointOverTheBytes() async throws {
    #expect(EncodedCharacter.samples.map { $0.scalar.value } == [97, 233, 26_085, 128_512])
    #expect(EncodedCharacter.samples.map(\.bytes.count) == [1, 2, 3, 4])
    for character in EncodedCharacter.samples {
        #expect(character.bytes.map(Int.init) == (try await evaluate("return Array.from(utf8Encode('\(character.scalar)'));")))
        let value = character.bytes.enumerated().reduce(0) { sum, byte in
            let kept = 8 - character.prefix(byte.offset)
            return sum << kept | Int(byte.element) & (1 << kept - 1)
        }
        #expect(value == Int(character.scalar.value))
    }
    // What the reading says about `length` and the ordering of strings.
    #expect(try await evaluate("return ['é'.length, '😀'.length, '😀' < '\\uFF5E' ? 1 : 0, '😀'.codePointAt(0) > '\\uFF5E'.codePointAt(0) ? 1 : 0];") == [1, 2, 1, 1])
}
