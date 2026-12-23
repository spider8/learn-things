import Foundation
import Testing
@testable import SQLCore
import LearnCore

/// O que o app diz do resultado e do comando. Nenhum precisa do PostgreSQL.
@Suite struct VerdictTextTests {
    private func result(_ rows: [[String]], columns: [String] = ["n"]) -> PGResult {
        PGResult(fields: columns.map { PGField(name: $0, type: 23) }, rows: rows)
    }

    @Test func theCountAgreesWithTheVerb() {
        func reason(_ user: PGResult, _ expected: PGResult, _ lang: AppLanguage) -> String {
            ResultCompare.compare(user: user, expected: expected, language: lang).reason
        }
        #expect(reason(result([["1"], ["2"]]), result([["1"]]), .pt).contains("o esperado é 1"))
        #expect(reason(result([["1"]]), result([["1"], ["2"]]), .pt).contains("o esperado são 2"))
        #expect(reason(result([["1", "2"]], columns: ["a", "b"]), result([["1"]], columns: ["a"]), .pt).contains("o esperado é 1 (a)"))
        let user = result([["8"], ["9"]]), expected = result([["1"], ["2"]])
        #expect(reason(user, expected, .pt).contains("(ou têm valores diferentes)"))
        #expect(reason(user, expected, .en).contains("(or have different values)"))
        #expect(reason(result([["1"], ["9"]]), expected, .pt).contains("(ou tem valores diferentes)"))
    }

    @Test func theExcerptIsTheStatementAsTyped() {
        #expect(SQLText.excerpt("select 1") == "select 1")
        #expect(SQLText.excerpt("SELECT id\n  FROM pedidos") == "SELECT id FROM pedidos")
        let long = SQLText.excerpt("INSERT INTO comentarios_arco VALUES (10, 999, NULL, 'x')")
        #expect(long.hasPrefix("INSERT INTO comentarios_arco") && long.hasSuffix("…") && long.count <= 41)
    }

    @Test func aSentenceIsNotSQL() {
        for sql in ["SELECT 1", "-- nota\nwith a as (select 1) table a", "(SELECT 1) UNION (SELECT 2)", "explain select 1"] {
            #expect(SQLText.looksLikeSQL(sql), "\(sql)")
        }
        for prose in ["O índice não serve porque a coluna vem depois.", "", "Porque o SELECT lê tudo"] {
            #expect(!SQLText.looksLikeSQL(prose), "\(prose)")
        }
    }

    @Test func examplesHaveADeadlineUnlessTheyShowIt() {
        #expect(ScriptRunner.exampleTimeout("SELECT 1") == 60_000)
        #expect(ScriptRunner.exampleTimeout("SHOW Statement_Timeout") == nil)
    }
}
