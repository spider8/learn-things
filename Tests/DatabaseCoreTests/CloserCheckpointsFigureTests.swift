import Foundation
import JavaScriptCore
import PieceCore
import Testing
@testable import DatabaseCore
@testable import DatabaseUI

/// O mapa do `-shm` é o que as peças de referência gravam.

private func evaluate(_ script: String) async throws -> [Int] {
    let output = await engine.pieces.perform { () -> String? in
        guard let ctx = JSContext(virtualMachine: JSVirtualMachine()) else { return nil }
        for (name, source) in [("kernel", sources.kernel), ("pieces", sources.pieces), ("wal", sources.wal), ("shm", sources.shm)] {
            guard let js = try? engine.pieces.compiled(PieceScript(name: name, source: source)) else { return nil }
            ctx.evaluateScript(js)
        }
        let value = ctx.evaluateScript("JSON.stringify((function () { \(script) })())")
        return ctx.exception.map { "exception: \($0)" } ?? value?.toString()
    }
    return try JSONDecoder().decode([Int].self, from: Data(try #require(output).utf8))
}

@Test func shmFigureUsesTheEngineOffsets() async throws {
    let js = try await evaluate("""
    return [SHM_HEADER, SHM_HASH, SHM_BLOCK, SHM_FRAMES_FIRST, SHM_SLOTS,
            ShmInfo.BACKFILL, ShmInfo.LOCKS, ShmInfo.BACKFILL_ATTEMPTED, ...[0, 1, 2, 3, 4].map(i => ShmInfo.READ_MARK + 4 * i)];
    """)
    func start(_ role: ShmLayout.Role) -> Int { ShmLayout.info.first { $0.role == role }?.start ?? -1 }
    var shown = [ShmLayout.list, ShmLayout.hash, ShmLayout.block, ShmLayout.frames, ShmLayout.slots, start(.backfill), start(.lock), start(.attempted)]
    for i in 0..<5 { shown.append(start(.mark(i))) }
    #expect(js == shown)
    // O byte 128 faz os dois papéis: a trava dele não toca no número.
    #expect(start(.attempted) == SharedFiles.deadMansSwitch)
}

@Test func shmFigureLeavesNoByteOut() {
    #expect(ShmLayout.header.flatMap(\.bytes) == Array(0..<ShmLayout.copy))
    #expect(ShmLayout.info.flatMap(\.bytes) == Array(2 * ShmLayout.copy..<ShmLayout.list))
}

/// Cada campo gravado com um byte repetido aparece no lugar que a figura dá a ele, nas duas cópias.
@Test func shmFigureHeaderIsWhatThePieceWrites() async throws {
    let bytes = try await evaluate("""
    const shm = new ShmFile().attach('A');
    shmWriteHeader(shm, { change: 0x11111111, bigEndian: true, frames: 0x22222222, pages: 0x33333333,
      checksum: [0x44444444, 0x44444444], salt1: 0x55555555, salt2: 0x55555555 });
    return Array.from(shm.block(0).subarray(0, 96)).concat(walChecksum(shm.block(0), 0, 40, [0, 0], false));
    """)
    #expect(Array(bytes[0..<48]) == Array(bytes[48..<96]))
    let filled: [ShmLayout.Role: Int] = [.unused: 0, .change: 0x11, .frames: 0x22, .pages: 0x33, .logSum: 0x44, .salts: 0x55]
    for field in ShmLayout.header {
        if let byte = filled[field.role] { #expect(bytes[field.bytes].allSatisfy { $0 == byte }, "\(field.role)") }
    }
    let sum = try #require(ShmLayout.header.first { $0.role == .headerSum })
    let words: [UInt32] = bytes[96...].map { UInt32(truncatingIfNeeded: $0) }
    let written: [Int] = words.flatMap { word in withUnsafeBytes(of: word.littleEndian) { $0.map(Int.init) } }
    #expect(Array(bytes[sum.bytes]) == written)
}
