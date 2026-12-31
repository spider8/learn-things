import Foundation
import LearnCore
import PieceCore
import Testing
@testable import DatabaseCore

/// The Two processes lab against the real /usr/bin/sqlite3. Nothing here measures time: each step
/// waits for the other process's response, and every lock is attempted without waiting.

private func scenario(_ id: String, _ language: AppLanguage) throws -> (ProcessScript, ProcessScenario) {
    let script = try ProcessScript.load(from: resources, language: language)
    return (script, try #require(script.scenarios.first { $0.id == id }))
}

private func session(_ script: ProcessScript, mine: [MinePiece] = [], _ language: AppLanguage) async throws -> ProcessSession {
    try await ProcessSession.start(sources: sources, setup: script.setup, mine: mine, language: language)
}

/// Runs the steps and checks that each prints what the script says, with the -shm header intact
/// after each one. Returns the records for whoever wants to look at the state.
@discardableResult
private func play(_ scenario: ProcessScenario, in session: ProcessSession, label: String) async -> [ProcessRecord] {
    var records: [ProcessRecord] = []
    for (i, step) in scenario.steps.enumerated() {
        let record = await session.run(step)
        #expect(record.output.shown == step.expect ?? [],
                "\(label) passo \(i + 1) (\(step.who.rawValue)): \(step.sql) → \(record.output.shown)")
        #expect(record.state?.header != nil, "\(label) step \(i + 1): the -shm header is not valid")
        records.append(record)
    }
    return records
}

private let ids = ["readers", "writers", "restart"]

@Test(arguments: ids, AppLanguage.allCases)
func processScenarioPrintsWhatItSays(id: String, language: AppLanguage) async throws {
    let (script, scenario) = try scenario(id, language)
    let session = try await session(script, language)
    await play(scenario, in: session, label: "\(id) [\(language.rawValue)]")
    await session.close()
}

@Test func scenariosMatchAcrossLanguages() throws {
    let en = try ProcessScript.load(from: resources, language: .en)
    let pt = try ProcessScript.load(from: resources, language: .pt)
    #expect(en.setup == pt.setup)
    #expect(en.scenarios.map(\.id) == pt.scenarios.map(\.id))
    for (a, b) in zip(en.scenarios, pt.scenarios) {
        #expect(a.steps.map(\.who) == b.steps.map(\.who), "\(a.id)")
        #expect(a.steps.map(\.sql) == b.steps.map(\.sql), "\(a.id)")
        #expect(a.steps.map(\.expect) == b.steps.map(\.expect), "\(a.id)")
        #expect(a.steps.allSatisfy { !$0.note.isEmpty } && b.steps.allSatisfy { !$0.note.isEmpty }, "\(a.id): step with no note")
    }
}

/// An open reader holds a shared mark, and sqlite3's checkpoint stops at it.
@Test func aReadMarkHoldsTheCheckpointOfSQLite() async throws {
    let (script, scenario) = try scenario("readers", .en)
    let session = try await session(script, .en)
    let records = await play(scenario, in: session, label: "readers")
    let reading = try #require(records[2].state)
    let slot = reading.engine.slot
    #expect((1...4).contains(slot))
    #expect(reading.marks[slot] == reading.header?.frames)
    #expect(reading.locks.first { $0.byte == 123 + slot }?.ours == .shared)
    #expect(reading.locks.first { $0.byte == 128 }?.ours == .shared)
    #expect(reading.locks.first { $0.byte == 128 }?.theirs == .shared, "sqlite3 also holds the DMS")

    let stopped = try #require(records[5].state)
    #expect(stopped.backfill == reading.header?.frames, "o checkpoint parou na marca deste banco")
    #expect(stopped.backfill < stopped.header?.frames ?? 0)

    let done = try #require(records[8].state)
    #expect(done.backfill == done.header?.frames)
    #expect(done.locks.allSatisfy { $0.byte == 128 || $0.ours == nil }, "with no transaction, this database only holds the DMS")
    await session.close()
}

/// During this database's transaction, the WRITE lock is its own, exclusive, and sqlite3 sees that.
@Test func theWriterHoldsByte120() async throws {
    let (script, scenario) = try scenario("writers", .en)
    let session = try await session(script, .en)
    let records = await play(scenario, in: session, label: "writers")
    let writing = try #require(records[1].state)
    #expect(writing.engine.writing)
    #expect(writing.locks.first { $0.byte == 120 }?.ours == .exclusive)
    let theirs = try #require(records[5].state)
    #expect(theirs.locks.first { $0.byte == 120 }?.theirs == .exclusive, "sqlite3's BEGIN IMMEDIATE holds WRITE")
    #expect(theirs.locks.first { $0.byte == 120 }?.ours == nil)
    await session.close()
}

/// After a full checkpoint, this database's next commit restarts the -wal with new salts, and
/// sqlite3 reads it.
@Test func theLogStartsOverWithNewSalts() async throws {
    let (script, scenario) = try scenario("restart", .en)
    let session = try await session(script, .en)
    let records = await play(scenario, in: session, label: "restart")
    let before = try #require(records[5].state)
    let after = try #require(records[6].state)
    #expect(after.log.salt1 == before.log.salt1 &+ 1)
    #expect(after.log.salt2 != before.log.salt2)
    #expect(after.log.frames.first?.frame == 1)
    #expect(after.log.frames.allSatisfy { $0.frame > after.header?.frames ?? 0 || $0.valid })
    #expect(after.header?.salt1 == after.log.salt1)
    #expect(after.backfill == 0)
    await session.close()
}

/// With the solutions in place of the reference pieces, the same scripts print the same.
@Test(arguments: ids)
func processScenariosRunWithMyPieces(id: String) async throws {
    let mine = allCheckpoints(.en).map { MinePiece(file: SourceFile(name: $0.id, code: $0.solution), names: $0.pieces) }
    let (script, scenario) = try scenario(id, .en)
    let session = try await session(script, mine: mine, .en)
    await play(scenario, in: session, label: "\(id) com as soluções")
    await session.close()
}

/// With the checkpoint 19 starter code the header is never read: the engine gives up opening with
/// "database is locked", instead of retrying forever or writing over what sqlite3 left.
@Test func starterPiecesRefuseToOpen() async throws {
    let shm = try #require(checkpoint("shm", .en))
    let mine = [MinePiece(file: SourceFile(name: shm.id, code: shm.starter), names: shm.pieces)]
    let (script, _) = try scenario("readers", .en)
    await #expect(throws: ProcessSession.Failure.self) {
        let open = try await session(script, mine: mine, .en)
        await open.close()
    }
}

/// A memory that shows writes out of order, as an ARM processor can: the header A writes reaches B
/// right away, and the rest only when A goes through a barrier.
@Test func readersSeeTheIndexBeforeTheHeaderThatAnnouncesIt() async throws {
    struct Shot: Decodable { let frames: Int, page: Int, database: Int }
    let shot = try await engineShot("""
    const memory = bytes => ({
      size: () => bytes.length,
      read: (at, n) => Uint8Array.from(bytes.slice(at, at + n)),
      write(at, data) { while (bytes.length < at + data.length) bytes.push(0); data.forEach((b, i) => { bytes[at + i] = b; }); },
      sync() {}, truncate(n) { bytes.length = n; },
    });
    const db = memory(Array(3 * PAGE_SIZE).fill(1)), wal = memory([]);
    const real = new ShmFile(), a = real.attach('A'), b = real.attach('B');
    const cache = new Uint8Array(SHM_BLOCK), seen = b.block(0);
    const slow = { block: () => cache, locks: a.locks, barrier() { seen.set(cache); } };
    const fast = () => seen.set(cache.subarray(0, 96));
    const A = new SharedWal(db, wal, slow), B = new SharedWal(db, wal, b);
    A.beginRead(); fast(); B.beginRead(); B.endRead();
    A.beginWrite();
    A.write(2, new Uint8Array(PAGE_SIZE).fill(9));
    A.commit(3);
    fast();
    A.endWrite(); A.endRead();
    B.beginRead();
    return { frames: B.header.frames, page: B.read(2)[0], database: db.read(PAGE_SIZE, 1)[0] };
    """, as: Shot.self)
    #expect(shot.frames == 1 && shot.database == 1)
    #expect(shot.page == 9, "B saw the header with one frame and did not find page 2 in the index")
}

/// An unclosed quote never even reaches sqlite3, which keeps responding; after `.quit` it doesn't
/// come back, and the message says what to do.
@Test func anUnclosedQuoteDoesNotCostTheProcess() async throws {
    let (script, _) = try scenario("readers", .pt)
    let session = try await session(script, .pt)
    let command = { (sql: String) in await session.run(ProcessStep(who: .sqlite3, sql: sql)).output }
    for unfinished in ["SELECT 'abc", "SELECT \"abc", "SELECT 1 /* abc"] {
        #expect(await command(unfinished).error == "O comando não foi enviado: falta fechar uma aspa ou um comentário nele.", "\(unfinished)")
    }
    #expect(await command("SELECT 2").lines == ["2"])
    #expect(await command("SELECT 'a;b'").lines == ["a;b"])
    #expect(await command("SELECT 3 -- três").lines == ["3"])
    #expect(session.sqlitePID != nil)
    for sql in [".quit", "SELECT 4"] {
        #expect(await command(sql).error == "O sqlite3 saiu. Aperte Recomeçar para abrir outro.")
    }
    #expect(session.sqlitePID == nil)
    await session.close()
}
