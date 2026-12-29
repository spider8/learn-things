import Foundation
import SQLite3
import Testing
@testable import DatabaseCore
@testable import DatabaseUI

@Test func aCutLosesWhatDidNotReachTheDisk() {
    var path = WritePath()
    for action in [WritePath.Action.write, .full, .write, .write, .system, .cut] { path.run(action) }
    #expect(path.safe == [7, 9] && path.lost == [3])
    #expect(path.microseconds == 3_802)

    var fast = WritePath()
    for action in [WritePath.Action.write, .fsync] { fast.run(action) }
    #expect(fast.microseconds == 31)
    fast.run(.cut)
    #expect(fast.safe.isEmpty && fast.lost == [7])
}

/// Só há ordem trocada quando uma página gravada antes ainda não chegou ao disco.
@Test func aPageOnlyOvertakesTheOnesStillAbove() {
    func overtaken(_ actions: [WritePath.Action]) -> [Int] {
        var path = WritePath()
        actions.forEach { path.run($0) }
        return path.overtaken
    }
    #expect(overtaken([.write, .system]) == [])
    #expect(overtaken([.write, .write, .system]) == [7])
    #expect(overtaken([.write, .full, .write, .write, .system]) == [3])
    #expect(overtaken([.write, .write, .system, .system]) == [])
}

/// Monta o disco de cada passo com arquivos de verdade do SQLite, em toda combinação do que ainda não
/// tinha sync, abre com o SQLite e confere os saldos que ele recupera.
@Test(arguments: CommitWalk.Mode.allCases) func everyCrashPointRecoversAsTheFigureSays(mode: CommitWalk.Mode) throws {
    try withDatabaseFolder { folder in
        let file = folder.appending(path: "a.db"), aside = URL(filePath: file.path + (mode == .journal ? "-journal" : "-wal"))
        let live = try SQLiteConnection(file)
        // Cada conta na sua página.
        live.run("""
        PRAGMA journal_mode = \(mode == .journal ? "DELETE" : "WAL");
        CREATE TABLE ana (saldo INTEGER); CREATE TABLE bia (saldo INTEGER);
        INSERT INTO ana VALUES (100); INSERT INTO bia VALUES (50);
        PRAGMA wal_checkpoint(TRUNCATE);
        """)
        let size = live.ints("PRAGMA page_size")[0]
        let roots = ["ana", "bia"].map { live.ints("SELECT rootpage FROM sqlite_schema WHERE name = '\($0)'")[0] }
        let old = try Data(contentsOf: file)
        live.run("BEGIN; UPDATE ana SET saldo = 70; UPDATE bia SET saldo = 80")
        var side = mode == .journal ? try Data(contentsOf: aside) : Data()
        live.run("COMMIT")
        if mode == .wal { side = try Data(contentsOf: aside); live.run("PRAGMA wal_checkpoint(FULL)") }
        let new = try Data(contentsOf: file)

        func page(_ number: Int) -> Range<Int> { (number - 1) * size..<number * size }
        /// O arquivo do lado com o que chegou ao disco. O SQLite deixa zeros no lugar da
        /// assinatura e da contagem, e só as grava depois do primeiro sync.
        func sideFile(_ arrived: [Bool]) -> Data? {
            switch mode {
            case .journal:
                guard arrived[0] || arrived[1] else { return nil }
                var journal = side
                let sector = Int(journal[20...23].reduce(0) { $0 << 8 | UInt32($1) })
                let record = size + 8
                #expect(journal.count >= sector + 2 * record)
                #expect(journal.prefix(12) == Data(count: 12))
                if arrived[2] { journal.replaceSubrange(0..<12, with: [0xD9, 0xD5, 0x05, 0xF9, 0x20, 0xA1, 0x63, 0xD7, 0, 0, 0, 2]) }
                for i in 0..<2 where !arrived[i] {
                    let at = sector + i * record
                    journal.replaceSubrange(at..<at + record, with: Data(count: record))
                }
                return journal
            case .wal:
                #expect(side.count == 32 + 2 * (size + 24))
                var log = side
                for i in 0..<2 where !arrived[i] {
                    let at = 32 + i * (size + 24)
                    log.replaceSubrange(at..<at + size + 24, with: Data(count: size + 24))
                }
                return log
            }
        }

        var number = 0
        for step in CommitWalk.steps(mode) {
            var seen: Set<CommitWalk.Outcome> = []
            let held = step.side + step.database
            for choice in 0..<(1 << held.count) {
                let arrived = held.indices.map { choice & (1 << $0) != 0 }
                // O que tem sync chegou; o que não foi gravado, não; o apagar vale para o journal inteiro.
                guard zip(held, arrived).allSatisfy({ ($0 != .safe || $1) && ($0 != .none || !$1) }) else { continue }
                if held.contains(.leaving), Set(arrived.prefix(step.side.count)).count > 1 { continue }

                var image = old
                for (i, root) in roots.enumerated() where arrived[step.side.count + i] { image.replaceSubrange(page(root), with: new[page(root)]) }
                number += 1
                let copy = folder.appending(path: "crash-\(number).db")
                try image.write(to: copy)
                try sideFile(Array(arrived.prefix(step.side.count)))?.write(to: URL(filePath: copy.path + aside.lastPathComponent.dropFirst(file.lastPathComponent.count)))
                let opened = try SQLiteConnection(copy)
                let balances = opened.ints("SELECT saldo FROM ana UNION ALL SELECT saldo FROM bia")
                #expect(opened.column("PRAGMA integrity_check") == ["ok"])
                #expect(balances == [100, 50] || balances == [70, 80], "\(step.action): \(balances)")
                seen.insert(balances == [100, 50] ? .before : .after)
            }
            #expect(seen == step.outcomes, "\(step.action)")
        }
    }
}

/// O laboratório corta a energia numa gravação de verdade, e o tamanho do log diz quais gravações chegaram.
@Test func powerCutFigureFollowsTheLab() async throws {
    let lab = PocketEngine(sources: sources)
    _ = await lab.open(bytes: nil, mine: [], language: .en)
    let recording = try #require(await lab.crashRecord(.transfer, mode: .wal, language: .pt))
    #expect(recording.ops.allSatisfy { $0.isWAL && ($0.isSync || $0.kind == "write") })
    let sizes = recording.ops.map { $0.isSync ? 0 : $0.header == true ? 32 : 4120 }
    let figure = PowerCut(ops: recording.ops.map { $0.isSync ? nil : $0.i })
    for cut in 0...recording.ops.count {
        for fate in PowerCut.Fate.allCases {
            _ = await lab.crashCut(cut, lose: fate == .lost, torn: fate == .torn, language: .en)
            let bytes = zip(figure.disk(after: cut, fate), sizes).map { copy, size in copy == .new ? size : copy == .torn ? size / 2 : 0 }.reduce(0, +)
            #expect(try #require(await lab.crashFiles()).wal?.count ?? 0 == bytes, "\(cut) \(fate)")
        }
    }
}
