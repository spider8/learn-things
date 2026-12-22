import Foundation
import JavaScriptCore
import LearnCore
import PieceCore
import Testing
@testable import DatabaseCore
@testable import DatabaseUI

/// As figuras dos checkpoints da queda: o que elas mostram do log é o que as peças de referência fazem.

private typealias Figures = CrashCheckpointsFigures

/// Roda um JavaScript com as peças de referência; `append(páginas, tamanho)` grava uma transação em `wal`,
/// com o número do quadro em todos os bytes de cada página.
private func evaluate<T: Decodable & Sendable>(_ script: String, as type: T.Type) async throws -> T {
    let output = await engine.pieces.perform { () -> String? in
        guard let ctx = JSContext(virtualMachine: JSVirtualMachine()) else { return nil }
        for (name, source) in [("kernel", sources.kernel), ("pieces", sources.pieces), ("wal", sources.wal)] {
            guard let js = try? engine.pieces.compiled(PieceScript(name: name, source: source)) else { return nil }
            ctx.evaluateScript(js)
        }
        let value = ctx.evaluateScript("""
        JSON.stringify((function () {
          const wal = new Wal(new WalFile());
          const append = (pages, size) => walAppend(wal, pages.map((page, i) => ({ page, data: new Uint8Array(PAGE_SIZE).fill(wal.frames + 1 + i) })), size);
          \(script)
        })())
        """)
        return ctx.exception.map { "exception: \($0)" } ?? value?.toString()
    }
    return try JSONDecoder().decode(type, from: Data(try #require(output).utf8))
}

@Test func snapshotFigureReadsLikeTheEngine() async throws {
    let log = Figures.SampleLog.reads
    let found = try await evaluate("append(\(log.pages), 7); return [2, 4].map(mark => [2, 5, 7].map(page => walFind(wal, page, mark)));", as: [[Int]].self)
    #expect(found == [2, 4].map { mark in [2, 5, 7].map { log.newest($0, upTo: mark) ?? 0 } })
}

@Test(arguments: 1...4)
func checkpointFigureCopiesLikeTheEngine(limit: Int) async throws {
    let log = Figures.SampleLog.copies
    let writes = try await evaluate("""
    append(\(log.pages), 5);
    const writes = [];
    walCheckpoint(wal, { write: (page, data) => writes.push([page, data[0]]), sync() {} }, \(limit));
    return writes;
    """, as: [[Int]].self)
    #expect(writes == Set(log.pages).sorted().compactMap { page in log.newest(page, upTo: limit).map { [page, $0] } })
}

@Test func recoveryFigureStopsWhereTheEngineDoes() async throws {
    let log = Figures.SampleLog.crashed
    let frames = try await evaluate("""
    append([2, 3], 3); append([4, 5], 5); append([6, 7], 7);
    const torn = new WalFile();
    torn.write(0, wal.file.read(0, Wal.offset(\(log.whole + 1)) + 1000));
    return walOpen(torn).frames;
    """, as: Int.self)
    #expect(frames == log.recovered)
}

@Test func walFigureHasTheFieldsWhereTheEngineWritesThem() async throws {
    struct Shot: Decodable { let header: [Int]; let frame: [Int]; let expectedHeader: [Int]; let expectedFrame: [Int]; let starts: [Int] }
    let shot = try await evaluate("""
    wal.checkpointSeq = 9;
    append([6], 7);
    const words = (at, offsets) => offsets.map(o => getU32(wal.file.read(at + o, 4), 0));
    const sum = walChecksum(wal.file.read(0, 24), 0, 24, [0, 0], true);
    return {
      header: words(0, \(Figures.headerFields.map(\.offset))),
      frame: words(\(Figures.frameOffset(1)), \(Figures.frameFields.map(\.offset))),
      expectedHeader: [WAL_MAGIC_BE, WAL_VERSION, PAGE_SIZE, 9, wal.salt1, wal.salt2, ...sum],
      expectedFrame: [6, 7, wal.salt1, wal.salt2, ...wal.checksum],
      starts: [1, 2, 3].map(k => Wal.offset(k)),
    };
    """, as: Shot.self)
    #expect(shot.header == shot.expectedHeader)
    #expect(shot.frame == shot.expectedFrame)
    #expect(shot.starts == (1...3).map(Figures.frameOffset))
    #expect(Figures.headerFields.prefix(3).map(\.value) == [String(format: "0x%08x", shot.header[0]), "\(shot.header[1])", "\(shot.header[2])"])
}
