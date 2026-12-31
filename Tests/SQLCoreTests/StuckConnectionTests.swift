import Foundation
import Testing
import LearnCore
@testable import SQLCore

extension DatabaseTests {
    /// Nothing the learner writes may leave the screens' connection stuck: a `COPY … TO STDOUT`
    /// held it until the app was reopened, because nobody read the rows the server was sending.
    @Test(.timeLimit(.minutes(3))) func everyCommandGivesTheConnectionBack() async throws {
        let c = try Self.shared.connect("teste")
        func run(_ sql: String) async throws -> PGResult { try await c.exec(sql) }
        func answers() async throws -> Bool { try await run("SELECT 'livre'").rows == [["livre"]] }

        let csv = try await run("COPY (SELECT id, name FROM categories WHERE id <= 2 ORDER BY id) TO STDOUT WITH (FORMAT csv, HEADER)")
        #expect(csv.fields.map(\.name) == ["stdout"])
        #expect(csv.rows.first == ["id,name"] && csv.rows.count == 3)
        #expect(try await answers())
        #expect(try await run("COPY orders TO STDOUT").rows.count == 240)
        #expect(try await answers())

        for (sql, code) in [("COPY categories TO STDOUT WITH (FORMAT binary)", "0A000"), ("COPY categories FROM STDIN", "0A000"),
                            ("COPY (SELECT 1 / (3 - g) FROM generate_series(1, 9) g) TO STDOUT", "22012"),
                            ("SELECT 1 / (5000 - g) FROM generate_series(1, 9000) g", "22012"),
                            ("SELECT repeat('x', 1000) FROM generate_series(1, 400000)", "54000"),
                            ("COPY (SELECT repeat('x', 1000) FROM generate_series(1, 400000)) TO STDOUT", "54000")] {
            await expect(sql: sql, code: code) { try await run(sql) }
            #expect(try await answers(), "\(sql)")
        }

        // A text with several commands still gives the last result.
        #expect(try await run("SELECT 1; COPY categories TO STDOUT; SELECT 2").rows == [["2"]])

        // Interromper releases a command that is waiting, one that sends rows endlessly and one
        // that is in a transaction.
        for sql in ["SELECT pg_sleep(60)", "COPY (SELECT g FROM generate_series(1, 100000000) g) TO STDOUT", "SELECT count(*) FROM generate_series(1, 10000000000)"] {
            let task = Task { try await c.exec(sql) }
            try await Task.sleep(for: .milliseconds(300))
            c.cancel()
            _ = await task.result
            #expect(try await answers(), "\(sql)")
        }

        for sql in ["LISTEN avisos; NOTIFY avisos", "BEGIN; DECLARE x CURSOR FOR SELECT 1; FETCH ALL FROM x", "ROLLBACK"] {
            _ = try await run(sql)
            #expect(try await answers(), "\(sql)")
        }
        _ = try await run("UNLISTEN *")
    }

    /// The grader has no Interromper button, and the learner's answer can turn off `statement_timeout`.
    @Test func theGraderStopsWhatNeverEnds() async throws {
        let c = try Self.shared.connect("teste")
        c.longestStatement = .milliseconds(400)
        await expect(sql: "pg_sleep", code: "57014") { try await c.exec("SET statement_timeout = 0; SELECT pg_sleep(60)") }
        #expect(try await c.exec("SELECT 1").rows == [["1"]])
    }

    /// Above 30 thousand rows `ANALYZE` takes a random sample: two Macs had different statistics,
    /// and the official solution of a plan exercise passed on one and was rejected on the other.
    /// The template reads the whole table.
    @Test func theModelHasTheSameStatisticsOnEveryMac() async throws {
        let c = try Self.grader(fresh: true)
        #expect(try await c.exec("SELECT stxname FROM pg_statistic_ext WHERE stxname LIKE 'app%'").rows.isEmpty)
        let read = "SELECT array_agg(md5(s::text) ORDER BY tablename, attname) FROM pg_stats s WHERE schemaname = 'c05'"
        let before = try await c.exec(read).rows
        for statement in StoreDatabase.statements(ofSetup: "ANALYZE c05.events_g;", schema: "c05") { _ = try await c.exec(statement) }
        #expect(try await c.exec(read).rows == before)
    }

    private func expect(sql: String, code: String, _ run: () async throws -> PGResult) async {
        do {
            _ = try await run()
            Issue.record("\(sql): gave no error")
        } catch let e as PGError {
            #expect(e.code == code, "\(sql): \(e.message)")
        } catch { Issue.record("\(sql): \(error)") }
    }
}
