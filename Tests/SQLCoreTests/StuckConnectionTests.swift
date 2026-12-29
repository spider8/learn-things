import Foundation
import Testing
import LearnCore
@testable import SQLCore

extension DatabaseTests {
    /// Nada que o aluno escreva pode deixar a conexão das telas presa: um `COPY … TO STDOUT` a prendia até o
    /// app reabrir, porque ninguém lia as linhas que o servidor mandava.
    @Test(.timeLimit(.minutes(3))) func everyCommandGivesTheConnectionBack() async throws {
        let c = try Self.shared.connect("teste")
        func run(_ sql: String) async throws -> PGResult { try await c.exec(sql) }
        func answers() async throws -> Bool { try await run("SELECT 'livre'").rows == [["livre"]] }

        let csv = try await run("COPY (SELECT id, nome FROM categorias WHERE id <= 2 ORDER BY id) TO STDOUT WITH (FORMAT csv, HEADER)")
        #expect(csv.fields.map(\.name) == ["stdout"])
        #expect(csv.rows.first == ["id,nome"] && csv.rows.count == 3)
        #expect(try await answers())
        #expect(try await run("COPY pedidos TO STDOUT").rows.count == 240)
        #expect(try await answers())

        for (sql, code) in [("COPY categorias TO STDOUT WITH (FORMAT binary)", "0A000"), ("COPY categorias FROM STDIN", "0A000"),
                            ("COPY (SELECT 1 / (3 - g) FROM generate_series(1, 9) g) TO STDOUT", "22012"),
                            ("SELECT 1 / (5000 - g) FROM generate_series(1, 9000) g", "22012"),
                            ("SELECT repeat('x', 1000) FROM generate_series(1, 400000)", "54000"),
                            ("COPY (SELECT repeat('x', 1000) FROM generate_series(1, 400000)) TO STDOUT", "54000")] {
            await expect(sql: sql, code: code) { try await run(sql) }
            #expect(try await answers(), "\(sql)")
        }

        // Um texto com vários comandos continua dando o último resultado.
        #expect(try await run("SELECT 1; COPY categorias TO STDOUT; SELECT 2").rows == [["2"]])

        // O Interromper solta quem espera, quem manda linhas sem fim e quem está numa transação.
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

    /// Quem corrige não tem o botão Interromper, e a resposta do aluno pode desligar o `statement_timeout`.
    @Test func theGraderStopsWhatNeverEnds() async throws {
        let c = try Self.shared.connect("teste")
        c.longestStatement = .milliseconds(400)
        await expect(sql: "pg_sleep", code: "57014") { try await c.exec("SET statement_timeout = 0; SELECT pg_sleep(60)") }
        #expect(try await c.exec("SELECT 1").rows == [["1"]])
    }

    /// Acima de 30 mil linhas o `ANALYZE` sorteia uma amostra: dois Macs tinham estatísticas diferentes, e a
    /// solução oficial de um exercício de plano passava num e era recusada no outro. O modelo lê a tabela inteira.
    @Test func theModelHasTheSameStatisticsOnEveryMac() async throws {
        let c = try Self.grader(fresh: true)
        #expect(try await c.exec("SELECT stxname FROM pg_statistic_ext WHERE stxname LIKE 'app%'").rows.isEmpty)
        let read = "SELECT array_agg(md5(s::text) ORDER BY tablename, attname) FROM pg_stats s WHERE schemaname = 'c05'"
        let before = try await c.exec(read).rows
        for statement in StoreDatabase.statements(ofSetup: "ANALYZE c05.eventos_g;", schema: "c05") { _ = try await c.exec(statement) }
        #expect(try await c.exec(read).rows == before)
    }

    private func expect(sql: String, code: String, _ run: () async throws -> PGResult) async {
        do {
            _ = try await run()
            Issue.record("\(sql): não deu erro")
        } catch let e as PGError {
            #expect(e.code == code, "\(sql): \(e.message)")
        } catch { Issue.record("\(sql): \(error)") }
    }
}
