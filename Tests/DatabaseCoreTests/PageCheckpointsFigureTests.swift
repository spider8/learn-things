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
    #expect(bytes[1] == [0x82, 0x2C])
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

@MainActor @Test func trunkFigureIsWhatFreeLeaves() async throws {
    let numbers = try await evaluate("""
    const pager = new Pager(new Disk(), 50);
    while (pager.pageCount < 20) pager.allocate();
    for (const n of [5, 12, 7, 20]) pager.free(n);
    return [0, 4, 8, 12, 16].map(at => getU32(pager.page(5).data, at));
    """, as: [Int].self)
    #expect(numbers == PageCheckpointsFigures.trunkNumbers)
}
