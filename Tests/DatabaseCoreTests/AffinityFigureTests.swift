import Foundation
import Testing
@testable import DatabaseCore
@testable import DatabaseUI

/// What the `affinity-converter` figure stores and answers is what `sqlite3` stores and answers.

@Test(arguments: Affinity.allCases)
func affinityFigureStoresWhatSQLiteStores(affinity: Affinity) throws {
    for value in Affinity.samples {
        let stored = affinity.store(value)
        let answer = try sqlite3("CREATE TABLE t (v \(affinity.rawValue)); INSERT INTO t VALUES (\(value.literal)); SELECT typeof(v) || ' ' || quote(v) FROM t")
        #expect(answer == "\(stored.storageClass) \(stored.literal)", "\(affinity.rawValue) \(value.literal)")
    }
}

@Test func affinityFigureComparesAsSQLiteDoes() async throws {
    let setup = ["CREATE TABLE person (age INTEGER, name TEXT)", "INSERT INTO person VALUES (30, '42')"]
    let engine = PocketEngine(sources: sources)
    try #require(await engine.open(bytes: nil, mine: [], language: .en) == .opened)
    for sql in setup { _ = await engine.exec(sql, language: .en) }
    for comparison in Affinity.comparisons {
        let answer = try sqlite3(setup.joined(separator: "; ") + "; SELECT count(*) FROM person WHERE \(comparison.id)")
        #expect(answer == (comparison.result ? "1" : "0"), "\(comparison.id)")
        guard case .result(let result) = await engine.exec("SELECT age FROM person WHERE \(comparison.id)", language: .en) else {
            Issue.record("\(comparison.id)")
            continue
        }
        #expect(result.ok, "\(comparison.id): \(result.error ?? "")")
        #expect(result.rows?.count == (comparison.result ? 1 : 0), "\(comparison.id), in the pocket database")
    }
}

/// The ordering between classes that the `tipos` reading gives.
@Test func storageClassesSortAsTheReadingSays() throws {
    let order = try sqlite3("CREATE TABLE t (v BLOB); INSERT INTO t VALUES (x'01'), ('b'), (NULL), (3), (2.5), ('10'); SELECT group_concat(quote(v), ' ') FROM (SELECT v FROM t ORDER BY v)")
    #expect(order == "NULL 2.5 3 '10' 'b' X'01'")
}
