import Testing
@testable import DatabaseUI

/// Os mesmos acontecimentos com o log de referência: de onde vem cada leitura e o que o checkpoint copia.
@Test(arguments: [true, false]) func snapshotTimelineFollowsTheEngine(waits: Bool) async throws {
    struct Shot: Decodable, Sendable { let source: Int?, version: Int?, limit: Int?, file: [Int], frames: Int }
    let run = SnapshotRun(waits: waits)
    let events = run.steps.map { step -> String in
        switch step.event {
        case .empty: "['empty']"
        case .commit: "['commit']"
        case .open(let who): "['open', \(who)]"
        case .close(let who): "['close', \(who)]"
        case .read(let who, let page): "['read', \(who), \(page)]"
        case .checkpoint: "['checkpoint']"
        }
    }
    let shots = try await engineShot("""
    const wal = new Wal(new WalFile());
    const file = { 2: 0, 5: 0, 7: 0 };
    const disk = { write: (page, data) => { file[page] = data[0]; }, sync() {} };
    const readers = [null, null];
    const pages = \(SnapshotRun.log.pages);
    return [\(events.joined(separator: ", "))].map(([kind, who, page]) => {
      const shot = {};
      if (kind === 'commit') walAppend(wal, [0, 1].map(i => ({ page: pages[wal.frames + i], data: new Uint8Array(PAGE_SIZE).fill(wal.frames + i + 1) })), 7);
      if (kind === 'open') readers[who] = beginRead(wal);
      if (kind === 'close') endRead(wal, readers[who]);
      if (kind === 'read') {
        const frame = walFind(wal, page, readers[who].mark);
        shot.version = frame || file[page];
        if (frame) shot.source = frame;
      }
      if (kind === 'checkpoint') {
        shot.limit = \(waits) ? checkpointLimit(wal) : wal.frames;
        walCheckpoint(wal, disk, shot.limit);
      }
      return { ...shot, file: [2, 5, 7].map(p => file[p]), frames: wal.frames };
    });
    """, as: [Shot].self)
    for (step, shot) in zip(run.steps, shots) {
        #expect(step.source == shot.source && step.version == shot.version && step.limit == shot.limit, "\(step.event)")
        #expect([2, 5, 7].map { step.file[$0]! } == shot.file, "\(step.event)")
        #expect(step.frames == shot.frames, "\(step.event)")
    }
    // Só quem copia tudo entrega a um leitor uma versão de depois da marca dele.
    let future = run.steps.contains { if case .read(let who, _) = $0.event { $0.version! > $0.marks[who]! } else { false } }
    #expect(future == !waits)
}
