import Foundation
import SQLite3
import Testing
@testable import DatabaseUI

@Test func hashProbeFollowsTheEngine() async throws {
    struct Shot: Decodable, Sendable { let slots: [[Int]], found: [Int] }
    let queries = [7, 2, 7814].flatMap { page in [2, 4].map { [page, $0] } }
    let shot = try await engineShot("""
    const shm = new ShmFile().attach('A');
    \(HashProbe.pages).forEach((page, i) => shmAppend(shm, i + 1, page));
    const slots = [];
    for (let s = 0; s < SHM_SLOTS; s++) { const f = getU16LE(shm.block(0), SHM_HASH + 2 * s); if (f) slots.push([s, f]); }
    return { slots, found: \(queries).map(([page, mark]) => shmFind(shm, page, 1, mark)) };
    """, as: Shot.self)
    #expect(Dictionary(uniqueKeysWithValues: shot.slots.map { ($0[0], $0[1]) }) == HashProbe.slots)
    #expect(shot.found == queries.map { HashProbe.visits($0[0], mark: $0[1]).last!.best ?? 0 })
}

/// Cada par de momentos, nas duas ordens, lido pelo `shmReadHeader` de referência.
@Test(arguments: [true, false]) func twoCopiesAreAcceptedLikeTheEngine(secondFirst: Bool) async throws {
    let race = TwoCopies(secondFirst: secondFirst)
    let read = try await engineShot("""
    const make = frames => {
      const shm = new ShmFile().attach('A');
      shmWriteHeader(shm, { change: 1, bigEndian: true, frames, pages: 5, checksum: [1, 2], salt1: 3, salt2: 4 });
      return shm.block(0).slice(0, 48);
    };
    const [before, after] = [make(4), make(9)];
    const order = \(secondFirst) ? [2, 1] : [1, 2];
    // As duas cópias depois de `moment` das quatro gravações: os bytes 0 a 39, e a soma nos 40 a 47.
    const at = moment => {
      const copies = { 1: before.slice(), 2: before.slice() };
      order.flatMap(copy => [[copy, 0, 40], [copy, 40, 48]]).slice(0, moment)
        .forEach(([copy, from, to]) => copies[copy].set(after.subarray(from, to), from));
      return copies;
    };
    return \(TwoCopies.moments.map { [$0.0, $0.1] }).map(([first, second]) => {
      const [a, b] = [at(first)[1], at(second)[2]];
      const shm = new ShmFile().attach('A');
      shm.block(0).set(a, 0);
      shm.block(0).set(b, 48);
      return [shmReadHeader(shm) ? 1 : 0, a.every((byte, i) => byte === b[i]) ? 1 : 0];
    });
    """, as: [[Int]].self)
    let verdicts = TwoCopies.moments.map { race.verdict($0.0, $0.1) }
    #expect(read == verdicts.map { $0 == .accepted ? [1, 1] : $0 == .badSum ? [0, 1] : [0, 0] })
    #expect(verdicts.count { $0 == .badSum } == (secondFirst ? 0 : 1))
}

@Test func readMarksFollowTheEngine() async throws {
    struct Shot: Decodable, Sendable { let marks: [Int], held: [[String]], taken: Int?, limit: Int? }
    let events = ReadMarksRun.events.map { event in
        switch event {
        case .start: "['start']"
        case .open(let who, let frames): "['open', '\(who)', \(frames)]"
        case .close(let who): "['close', '\(who)']"
        case .checkpoint: "['checkpoint']"
        }
    }
    let shots = try await engineShot("""
    const file = new ShmFile();
    const at = {}, mark = {};
    const open = (who, frames) => { at[who] = file.attach(who); return mark[who] = shmBeginRead(at[who], frames); };
    const set = (i, v) => putU32LE(file.attach('setup').block(0), ShmInfo.READ_MARK + 4 * i, v);
    [0, SHM_NOT_USED, SHM_NOT_USED, SHM_NOT_USED, SHM_NOT_USED].forEach((v, i) => set(i, v));
    open('A', 4); open('B', 7);
    return [\(events.joined(separator: ", "))].map(([kind, who, frames]) => {
      const shot = {};
      if (kind === 'open') shot.taken = open(who, frames);
      if (kind === 'close') at[who].locks.unlock(WAL_READ_LOCK(mark[who]));
      if (kind === 'checkpoint') {
        // O limite do checkpoint de processes.ts: a menor marca cuja trava exclusiva não sai.
        const locks = file.attach('checkpoint').locks;
        shot.limit = Math.min(...[1, 2, 3, 4].map(i => {
          if (!locks.exclusive(WAL_READ_LOCK(i))) return shmInfo(at.B).marks[i];
          locks.unlock(WAL_READ_LOCK(i));
          return Infinity;
        }));
      }
      return { ...shot, marks: shmInfo(at.B).marks, held: [0, 1, 2, 3, 4].map(i => file.held(WAL_READ_LOCK(i)).sort()) };
    });
    """, as: [Shot].self)
    for (step, shot) in zip(ReadMarksRun.steps, shots) {
        #expect(step.marks.map { $0 ?? 0xffffffff } == shot.marks, "\(step.event)")
        #expect(step.holders == shot.held, "\(step.event)")
        #expect(step.taken == shot.taken, "\(step.event)")
        if step.event == .checkpoint { #expect(step.copied == shot.limit) }
    }
}

@Test func lockLadderMatchesSQLite() throws {
    try withDatabaseFolder { folder in
        let file = folder.appending(path: "a.db")
        let connections = try (0..<3).map { _ in try SQLiteConnection(file) }
        connections[0].run("CREATE TABLE conta (saldo INTEGER); INSERT INTO conta VALUES (100)")
        for step in LockLadder.steps {
            guard let who = step.who else { continue }
            let sql = step.sql.replacing("SELECT", with: "SELECT saldo FROM conta").replacing("UPDATE", with: "UPDATE conta SET saldo = 110")
            #expect(connections[who].run(sql) == (step.refused ? SQLITE_BUSY : SQLITE_OK), "\(who) \(step.sql)")
        }
        #expect(connections[2].ints("SELECT saldo FROM conta") == [110])
    }
}

/// Seis leitores para quatro marcas, um depois de cada commit: os dois últimos ficam com uma marca menor
/// que o log e mesmo assim contam tudo o que foi confirmado. Quem para na marca é o checkpoint.
@Test func aSmallerMarkStillReadsTheWholeLog() throws {
    try withDatabaseFolder { folder in
        let file = folder.appending(path: "a.db")
        let writer = try SQLiteConnection(file)
        writer.run("PRAGMA journal_mode = WAL; PRAGMA wal_autocheckpoint = 0; CREATE TABLE t (id INTEGER PRIMARY KEY)")
        var readers: [SQLiteConnection] = []
        for committed in 1...6 {
            #expect(writer.run("INSERT INTO t DEFAULT VALUES") == SQLITE_OK)
            let reader = try SQLiteConnection(file)
            reader.run("BEGIN")
            #expect(reader.ints("SELECT count(*) FROM t") == [committed])
            readers.append(reader)
        }
        let log = writer.ints("PRAGMA wal_checkpoint").count == 1 ? [writer.column("PRAGMA wal_checkpoint", 1), writer.column("PRAGMA wal_checkpoint", 2)].flatMap { $0 }.compactMap(Int.init) : []
        #expect(log.count == 2 && log[1] == log[0] - 5, "o checkpoint para no quadro do primeiro leitor")
        #expect(readers.map { $0.ints("SELECT count(*) FROM t") } == (1...6).map { [$0] })
    }
}
