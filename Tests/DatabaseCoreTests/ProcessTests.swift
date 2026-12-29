import Foundation
import LearnCore
import PieceCore
import Testing
@testable import DatabaseCore

/// O laboratório Dois processos contra o /usr/bin/sqlite3 de verdade. Nada aqui mede tempo: cada
/// passo espera a resposta do outro processo, e toda trava é tentada sem espera.

private func scenario(_ id: String, _ language: AppLanguage) throws -> (ProcessScript, ProcessScenario) {
    let script = try ProcessScript.load(from: resources, language: language)
    return (script, try #require(script.scenarios.first { $0.id == id }))
}

private func session(_ script: ProcessScript, mine: [MinePiece] = [], _ language: AppLanguage) async throws -> ProcessSession {
    try await ProcessSession.start(sources: sources, setup: script.setup, mine: mine, language: language)
}

/// Roda os passos e confere que cada um imprime o que o roteiro diz, com o cabeçalho do -shm inteiro
/// depois de cada um. Devolve os registros para quem quiser olhar o estado.
@discardableResult
private func play(_ scenario: ProcessScenario, in session: ProcessSession, label: String) async -> [ProcessRecord] {
    var records: [ProcessRecord] = []
    for (i, step) in scenario.steps.enumerated() {
        let record = await session.run(step)
        #expect(record.output.shown == step.expect ?? [],
                "\(label) passo \(i + 1) (\(step.who.rawValue)): \(step.sql) → \(record.output.shown)")
        #expect(record.state?.header != nil, "\(label) passo \(i + 1): o cabeçalho do -shm não é válido")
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
        #expect(a.steps.allSatisfy { !$0.note.isEmpty } && b.steps.allSatisfy { !$0.note.isEmpty }, "\(a.id): passo sem nota")
    }
}

/// Um leitor aberto segura uma marca compartilhada, e o checkpoint do sqlite3 para nela.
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
    #expect(reading.locks.first { $0.byte == 128 }?.theirs == .shared, "o sqlite3 também segura o DMS")

    let stopped = try #require(records[5].state)
    #expect(stopped.backfill == reading.header?.frames, "o checkpoint parou na marca deste banco")
    #expect(stopped.backfill < stopped.header?.frames ?? 0)

    let done = try #require(records[8].state)
    #expect(done.backfill == done.header?.frames)
    #expect(done.locks.allSatisfy { $0.byte == 128 || $0.ours == nil }, "sem transação, este banco só segura o DMS")
    await session.close()
}

/// Durante a transação deste banco, a trava WRITE é dele, exclusiva, e o sqlite3 vê isso.
@Test func theWriterHoldsByte120() async throws {
    let (script, scenario) = try scenario("writers", .en)
    let session = try await session(script, .en)
    let records = await play(scenario, in: session, label: "writers")
    let writing = try #require(records[1].state)
    #expect(writing.engine.writing)
    #expect(writing.locks.first { $0.byte == 120 }?.ours == .exclusive)
    let theirs = try #require(records[5].state)
    #expect(theirs.locks.first { $0.byte == 120 }?.theirs == .exclusive, "BEGIN IMMEDIATE do sqlite3 segura WRITE")
    #expect(theirs.locks.first { $0.byte == 120 }?.ours == nil)
    await session.close()
}

/// Depois de um checkpoint completo, o próximo commit deste banco recomeça o -wal com sais novos,
/// e o sqlite3 o lê.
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

/// Com as soluções no lugar das peças de referência, os mesmos roteiros imprimem o mesmo.
@Test(arguments: ids)
func processScenariosRunWithMyPieces(id: String) async throws {
    let mine = allCheckpoints(.en).map { MinePiece(file: SourceFile(name: $0.id, code: $0.solution), names: $0.pieces) }
    let (script, scenario) = try scenario(id, .en)
    let session = try await session(script, mine: mine, .en)
    await play(scenario, in: session, label: "\(id) com as soluções")
    await session.close()
}

/// Com o código inicial do checkpoint 19 o cabeçalho nunca se lê: o motor desiste de abrir com
/// "database is locked", em vez de ficar tentando ou gravar por cima do que o sqlite3 deixou.
@Test func starterPiecesRefuseToOpen() async throws {
    let shm = try #require(checkpoint("shm", .en))
    let mine = [MinePiece(file: SourceFile(name: shm.id, code: shm.starter), names: shm.pieces)]
    let (script, _) = try scenario("readers", .en)
    await #expect(throws: ProcessSession.Failure.self) {
        let open = try await session(script, mine: mine, .en)
        await open.close()
    }
}

/// Uma memória que mostra as gravações fora de ordem, como um processador ARM pode mostrar: o
/// cabeçalho que A grava chega a B na hora, e o resto só quando A passa por uma barreira.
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
    #expect(shot.page == 9, "B viu o cabeçalho com um quadro e não achou a página 2 no índice")
}

/// Uma aspa sem fechar nem chega ao sqlite3, que segue respondendo; depois do `.quit` ele não volta, e a
/// mensagem diz o que fazer.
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
