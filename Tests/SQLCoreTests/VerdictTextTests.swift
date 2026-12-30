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
        let expected = result([["1"], ["2"]])
        #expect(reason(result([["8"], ["9"]]), expected, .pt) == "2 linhas têm valores diferentes.")
        #expect(reason(result([["8"], ["9"]]), expected, .en) == "2 rows have different values.")
        #expect(reason(result([["1"], ["9"]]), expected, .pt) == "1 linha tem valores diferentes.")
    }

    /// Uma linha quase certa aparecia três vezes: como a que falta, a que sobra e a que quase bate.
    @Test func eachRowIsCountedOnce() {
        func reason(_ user: [[String]], _ expected: [[String]], _ lang: AppLanguage = .pt) -> String {
            let columns = ["id", "nome", "total"]
            return ResultCompare.compare(user: result(user, columns: columns), expected: result(expected, columns: columns), language: lang).reason
        }
        let expected = [["1", "a", "10"], ["2", "b", "20"]]
        #expect(reason([["1", "a", "11"], ["2", "b", "21"]], expected) == "2 linhas diferem só na coluna \"total\".")
        #expect(reason([["1", "a", "11"], ["2", "b", "20"]], expected, .en) == "1 row differs only in column \"total\".")
        #expect(reason([["1", "a", "11"], ["7", "x", "70"]], expected) == "1 linha difere só na coluna \"total\". 1 outra linha tem valores diferentes.")
        #expect(reason([["1", "a", "11"]], expected) == "Seu resultado tem 1 linha; o esperado são 2. 1 linha difere só na coluna \"total\". 1 linha esperada não aparece.")
        let many = (0..<600).map { ["\($0)", "n\($0)", "1"] }
        #expect(reason(many.map { [$0[0], $0[1], "2"] }, many) == "Pelo menos 500 linhas diferem só na coluna \"total\".")
    }

    @Test func swappedColumnsAreNamedAsSuch() {
        let expected = result([["1", "10"]], columns: ["id", "total"]), swapped = result([["10", "1"]], columns: ["total", "id"])
        for names in [true, false] {
            let verdict = ResultCompare.compare(user: swapped, expected: expected, names: names, language: .pt)
            #expect(verdict.kind == .cols)
            #expect(verdict.reason == "As colunas estão em outra ordem. A ordem esperada é id, total.")
        }
        // Onde o nome não conta, trocar só os nomes continua valendo.
        #expect(ResultCompare.compare(user: result([["1", "10"]], columns: ["total", "id"]), expected: expected, names: false).ok)
    }

    @Test func explainMeasuresTheLastQueryOnlyWhenNothingChangesAfterIt() {
        func target(_ sql: String) -> Int? { SQLText.explainTarget(SQLText.split(sql)) }
        #expect(target("SELECT 1; SELECT 2;") == 1)
        #expect(target("BEGIN; UPDATE t SET a = 1; COMMIT; SHOW work_mem;") == 1)
        #expect(target("SELECT 1; ROLLBACK; ALTER TABLE t DROP CONSTRAINT c;") == nil)
        #expect(target("CREATE TABLE t (a int);") == nil)
    }

    /// "O caso muda os dados da loja" só quando ele muda linhas: apagar um índice, voltar um parâmetro ou contar os
    /// comandos com um trigger deixa as linhas como estavam.
    @Test func onlySomeCasesChangeTheRows() {
        func changes(_ setup: String) -> Bool { GuideExercise.Case(title: "", setup: setup, verify: nil, says: []).changesRows }
        #expect(changes("UPDATE produtos SET preco = 1;"))
        #expect(changes("DO $$ BEGIN UPDATE produtos SET preco = 1; END $$;"))
        #expect(!changes("RESET enable_seqscan; DO $$ BEGIN EXECUTE 'DROP INDEX i'; END $$;"))
        #expect(!changes("CREATE TEMP TABLE c (n int); CREATE FUNCTION pg_temp.f() RETURNS trigger LANGUAGE plpgsql AS $$ BEGIN INSERT INTO c VALUES (1); RETURN NULL; END $$; CREATE TRIGGER t AFTER INSERT ON importacao EXECUTE FUNCTION pg_temp.f();"))
        #expect(!changes(""))
    }

    @Test func aStoppedQueryIsNotATimeout() {
        #expect(PGError(code: "57014", message: "canceling statement due to user request").interrupted)
        #expect(!PGError(code: "57014", message: "canceling statement due to statement timeout").interrupted)
        #expect(!PGError(code: "42P01", message: "x").interrupted)
    }

    @Test func lineCommentsLeaveQuotedDashesAlone() {
        #expect(SQLText.withoutLineComments("-- topo\nSELECT 1; -- fim\nSELECT ' -- ';\n\nSELECT 2;") == "SELECT 1;\nSELECT ' -- ';\n\nSELECT 2;")
    }

    /// Os trechos que a correção procura no plano, ditos sem o formato interno das linhas dele.
    @Test func aPlanTermIsSaidInWords() {
        #expect(GuideGrader.planTerm("on lojas", .pt) == "a leitura da tabela \"lojas\"")
        #expect(GuideGrader.planTerm("on lojas", .en) == "a read of the table \"lojas\"")
        #expect(GuideGrader.planTerm("Bitmap Index Scan [eventos_sessao_brin]", .pt) == "\"Bitmap Index Scan\" no índice \"eventos_sessao_brin\"")
        #expect(GuideGrader.planTerm("Seq Scan on eventos", .pt) == "\"Seq Scan on eventos\"")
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
