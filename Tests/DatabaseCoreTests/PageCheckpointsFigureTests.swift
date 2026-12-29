import Foundation
import JavaScriptCore
import PieceCore
import Testing
@testable import DatabaseCore
@testable import DatabaseUI

/// Os números das figuras dos checkpoints de páginas são os que as peças de referência gravam.

private func evaluate<T: Decodable & Sendable>(_ script: String, as type: T.Type) async throws -> T {
    let output = await engine.pieces.perform { () -> String? in
        guard let ctx = JSContext(virtualMachine: JSVirtualMachine()) else { return nil }
        for (name, source) in [("kernel", sources.kernel), ("pieces", sources.pieces)] {
            guard let js = try? engine.pieces.compiled(PieceScript(name: name, source: source)) else { return nil }
            ctx.evaluateScript(js)
        }
        let value = ctx.evaluateScript("JSON.stringify((function () { \(script) })())")
        return ctx.exception.map { "exception: \($0)" } ?? value?.toString()
    }
    return try JSONDecoder().decode(type, from: Data(try #require(output).utf8))
}

@MainActor @Test func varintFigureWritesWhatThePieceWrites() async throws {
    let values = PageCheckpointsFigures.varintExamples
    let bytes = try await evaluate("""
    return \(values).map(v => { const b = new Uint8Array(9); return Array.from(b.subarray(0, putVarint(b, 0, v))); });
    """, as: [[Int]].self)
    #expect(bytes == values.map(PageCheckpointsFigures.varintBytes))
    #expect(bytes[values.firstIndex(of: 300)!] == [0x82, 0x2C])
    #expect(bytes.map(\.count) == [1, 2, 2, 2, 3, 8])
}

@MainActor @Test func recordFigureIsTheEncodedRecord() async throws {
    let bytes = try await evaluate("return Array.from(encodeRecord([7, 'ana', null, 2.5]));", as: [Int].self)
    let types = PageCheckpointsFigures.recordTypes
    #expect(bytes == [types.count + 1] + types + PageCheckpointsFigures.recordBodies.joined())
}

@MainActor @Test func headerFigureIsAnInteriorPage() async throws {
    let bytes = try await evaluate("""
    const page = new Page(2, new Uint8Array(PAGE_SIZE));
    page.init(5);
    page.rightChild = 9;
    for (let i = 0; i < 3; i++) page.insertCell(i, Uint8Array.of(0, 0, 0, 3 + i, 10 * (i + 1)));
    return Array.from(page.data.subarray(0, page.headerSize));
    """, as: [Int].self)
    #expect(bytes == Array(PageCheckpointsFigures.interiorHeader.joined()))
}

@Test func theVarintFieldRefusesWhatThePieceRefuses() {
    #expect(["0", "300", " 16384 ", "9007199254740991", "1e3", "2.0"].map { VarintInput($0, in: .en).number } == [0, 300, 16384, 9_007_199_254_740_991, 1000, 2])
    for refused in ["-1", "1.5", "1,5", "9007199254740992", "99999999999999999999"] { #expect(VarintInput(refused, in: .pt) == .refused(refused)) }
    for text in ["", "abc", "12a", "nan", "inf"] { #expect(VarintInput(text, in: .pt) == .notANumber, "\(text)") }
    #expect(["16.383", "50.000", "9.007.199.254.740.991"].map { VarintInput($0, in: .pt).number } == [16383, 50_000, 9_007_199_254_740_991])
    #expect(["16,383", "50,000"].map { VarintInput($0, in: .en).number } == [16383, 50_000])
    #expect(VarintInput("16.383", in: .en) == .refused("16.383"))
}
