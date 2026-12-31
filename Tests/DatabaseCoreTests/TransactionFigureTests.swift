import Foundation
import SQLite3
import Testing
@testable import DatabaseUI

/// A program crash is the file and the journal as they are, opened by another connection.
@Test(arguments: [false, true]) func transferStepsMatchSQLite(guarded: Bool) throws {
    try withDatabaseFolder { folder in
        let file = folder.appending(path: "a.db")
        let mine = try SQLiteConnection(file)
        mine.run("CREATE TABLE conta (nome TEXT, saldo INTEGER); INSERT INTO conta VALUES ('Ana', 100), ('Bia', 50)")
        let sql: [TransferSteps.Command: String] = [
            .begin: "BEGIN", .commit: "COMMIT",
            .debit: "UPDATE conta SET saldo = saldo - 30 WHERE nome = 'Ana'",
            .credit: "UPDATE conta SET saldo = saldo + 30 WHERE nome = 'Bia'",
        ]
        let read = "SELECT saldo FROM conta ORDER BY nome"
        for (i, step) in TransferSteps(guarded: guarded).steps.enumerated() {
            if let command = step.command { #expect(mine.run(sql[command]!) == SQLITE_OK) }
            #expect(mine.ints(read) == step.seen)
            let copy = folder.appending(path: "copy-\(i).db")
            for suffix in ["", "-journal"] where FileManager.default.fileExists(atPath: file.path + suffix) {
                try FileManager.default.copyItem(atPath: file.path + suffix, toPath: copy.path + suffix)
            }
            #expect(try SQLiteConnection(copy).ints(read) == step.kept)
        }
    }
}

/// Runs a script with two connections and checks, turn by turn, what it says.
private func play(_ rivalry: Rivalry, setup: String, read: String, stored: String, write: (_ side: Int, _ held: Int) -> String) throws {
    try withDatabaseFolder { folder in
        let file = folder.appending(path: "a.db")
        let sides = [try SQLiteConnection(file), try SQLiteConnection(file)]
        let other = try SQLiteConnection(file)
        sides[0].run("PRAGMA journal_mode = WAL; \(setup)")
        #expect(other.ints(stored) == [rivalry.start])
        var held: [Int?] = [nil, nil]
        for turn in rivalry.turns {
            var last = SQLITE_OK
            for move in turn.moves {
                switch move {
                case .read:
                    held[turn.side] = sides[turn.side].ints(read).first
                case .write:
                    last = sides[turn.side].run(write(turn.side, try #require(held[turn.side])))
                    if last == SQLITE_OK { held[turn.side] = nil }
                default:
                    last = sides[turn.side].run(move.rawValue)
                }
            }
            #expect((last & 0xFF == SQLITE_BUSY) == turn.refused)
            // Only a stale snapshot is refused after reading; in BEGIN IMMEDIATE it's the turn that is taken.
            if turn.refused { #expect(last == (turn.moves == [.write] ? SQLITE_BUSY | (2 << 8) : SQLITE_BUSY)) }
            #expect(other.ints(stored) == [turn.stored])
            #expect(held == turn.holds)
        }
    }
}

@Test(arguments: Rivalry.Sum.allCases) func lostUpdateMatchesSQLite(way: Rivalry.Sum) throws {
    try play(.sum(way), setup: "CREATE TABLE conta (id INTEGER PRIMARY KEY, saldo INTEGER); INSERT INTO conta VALUES (1, 100)",
             read: "SELECT saldo FROM conta", stored: "SELECT saldo FROM conta") { side, value in
        "UPDATE conta SET saldo = \(value + Rivalry.adds[side]) WHERE id = 1"
    }
}

@Test func writeSkewIsRefusedBySQLite() throws {
    try play(.shift(sqlite: true), setup: "CREATE TABLE plantao (medico INTEGER PRIMARY KEY, presente INTEGER); INSERT INTO plantao VALUES (1, 1), (2, 1)",
             read: "SELECT count(*) FROM plantao WHERE presente", stored: "SELECT coalesce(sum(medico), 0) FROM plantao WHERE presente") { side, _ in
        "UPDATE plantao SET presente = 0 WHERE medico = \(side + 1)"
    }
}
