import Foundation
import Testing
@testable import SQLCore
import LearnCore

@Suite struct StatementSplitTests {
    @Test func splitsOnSemicolonsOutsideQuotes() {
        let s = SQLText.split("SELECT 'a;b'; -- x;\nSELECT $$ ; $$;  /* ; */ SELECT \"c;d\"")
        #expect(s.map(\.text) == ["SELECT 'a;b'", "SELECT $$ ; $$", "SELECT \"c;d\""])
    }

    @Test func keepsBeginAtomicTogether() {
        let sql = "CREATE FUNCTION f() RETURNS int LANGUAGE sql BEGIN ATOMIC SELECT CASE WHEN true THEN 1 END; END; SELECT f();"
        #expect(SQLText.split(sql).count == 2)
    }

    @Test func startPointsAfterComments() {
        let sql = "-- comentário\n  SELECT 1;\nSELECT 2"
        let s = SQLText.split(sql)
        let ns = sql as NSString
        #expect(ns.substring(with: NSRange(location: s[0].start, length: 8)) == "SELECT 1")
        #expect(SQLText.lineColumn(sql, offset: s[1].start).line == 3)
    }

    @Test func escapedStrings() {
        #expect(SQLText.split("SELECT E'it\\'s; ok'; SELECT 2").count == 2)
    }

    @Test func transactionControl() {
        #expect(SQLText.isTxControl("BEGIN"))
        #expect(SQLText.isTxControl("  commit"))
        #expect(!SQLText.isTxControl("ROLLBACK TO SAVEPOINT a"))
        #expect(SQLText.needsNoTx("VACUUM ANALYZE t"))
        #expect(SQLText.needsNoTx("DO $$ BEGIN UPDATE t SET a = 1; COMMIT; END $$"))
        #expect(!SQLText.needsNoTx("DO $$ BEGIN UPDATE t SET a = 1; END $$"))
        #expect(SQLText.undoesTx("rollback work") && SQLText.undoesTx("ABORT"))
        #expect(!SQLText.undoesTx("ROLLBACK TO a") && !SQLText.undoesTx("COMMIT"))
    }
}

@Suite struct CompareTests {
    let fields = [PGField(name: "id", type: 23), PGField(name: "name", type: 25)]

    @Test func numbersCompareByValue() {
        #expect(ResultCompare.canon("10.50") == ResultCompare.canon("10.5"))
        #expect(ResultCompare.canon("t") == ResultCompare.canon("true"))
        #expect(ResultCompare.canon(nil) != ResultCompare.canon("NULL"))
    }

    @Test func detectsOrderAndContent() {
        let exp = PGResult(fields: fields, rows: [["1", "a"], ["2", "b"]])
        let swapped = PGResult(fields: fields, rows: [["2", "b"], ["1", "a"]])
        #expect(ResultCompare.compare(user: swapped, expected: exp, ordered: false).ok)
        #expect(ResultCompare.compare(user: swapped, expected: exp, ordered: true).kind == .order)
        let off = PGResult(fields: fields, rows: [["1", "a"], ["2", "x"]])
        let cmp = ResultCompare.compare(user: off, expected: exp)
        #expect(cmp.kind == .content)
        #expect(cmp.userCells[1] == [1])
        #expect(cmp.reason.contains("\"name\""))
    }

    @Test func verificationColumnsAreNamedAsSuch() {
        let exp = PGResult(fields: fields, rows: [["1", "a"], ["2", "b"]])
        let off = PGResult(fields: fields, rows: [["1", "a"], ["2", "x"]])
        let short = PGResult(fields: fields, rows: [["1", "a"]])
        func reason(_ user: PGResult, _ language: AppLanguage) -> String {
            ResultCompare.compare(user: user, expected: exp, names: false, source: .verification, language: language).reason
        }
        #expect(reason(off, .pt).contains("na coluna \"name\" da consulta de verificação"))
        #expect(reason(off, .en).contains("in column \"name\" of the verification query"))
        #expect(!reason(short, .pt).contains("Seu resultado") && !reason(short, .en).contains("Your result"))
        let swapped = PGResult(fields: fields, rows: [["2", "b"], ["1", "a"]])
        #expect(!ResultCompare.compare(user: swapped, expected: exp, ordered: true, source: .verification).reason.contains("ORDER BY"))
    }

    @Test func columnNames() {
        let exp = PGResult(fields: fields, rows: [])
        let other = PGResult(fields: [PGField(name: "id", type: 23), PGField(name: "title", type: 25)], rows: [])
        #expect(ResultCompare.compare(user: other, expected: exp).kind == .names)
        #expect(ResultCompare.compare(user: other, expected: exp, names: false).ok)
    }
}

@Suite struct ContentTests {
    let dir = ResourceLocator.content(.pt)

    @Test func guideLoads() throws {
        let g = try Guide.load(from: dir)
        #expect(g.chapters.count == 33)
        #expect(g.parts.count == 8)
        #expect(g.chapters.reduce(0) { $0 + $1.exercises.count } == 755)
        #expect(g.section(id: "c04-3")?.section.title.hasPrefix("WHERE") == true)
    }

    @Test func exercisesAndLabsLoad() throws {
        let book = try ExerciseBook.load(from: dir)
        #expect(book.exercises.count == 34)
        let labs = try LabRecording.loadAll(from: dir)
        #expect(labs.count == 31)
        // Recorded with node-postgres, which keeps only the first word of the server's response.
        let halves = labs.values.flatMap(\.steps).compactMap(\.command).filter { ["ALTER", "CREATE", "DROP", "REFRESH", "LOCK"].contains($0) }
        #expect(halves.isEmpty)
        let db = try DatabaseInfo.load(from: ResourceLocator.directory)
        #expect(db.storeTables.count == 8)
        // Every manual passage cited by an exercise exists in the guide.
        let g = try Guide.load(from: dir)
        for ex in book.exercises { for m in ex.manual { #expect(g.section(id: m) != nil, "\(ex.id): \(m)") } }
    }

    @Test func highlighter() {
        let spans = SQLHighlighter.highlight("SELECT count(*) FROM t WHERE x = 'a' -- c")
        #expect(spans.contains { $0.kind == .keyword })
        #expect(spans.contains { $0.kind == .function })
        #expect(spans.contains { $0.kind == .string })
        #expect(spans.last?.kind == .comment)
    }
}

@Suite struct ChapterSetupTests {
    @Test func bareAnalyzeStaysInsideTheChapter() {
        let setup = "CREATE TABLE t (id int);\nANALYZE t;\n-- tudo\nANALYZE;\nVACUUM ANALYZE t;"
        let s = StoreDatabase.statements(ofSetup: setup, schema: "c21")
        #expect(s.count == 4)
        #expect(s[1] == "ANALYZE t")
        #expect(s[2].contains("'c21'::regnamespace") && s[2].contains("EXECUTE 'ANALYZE '"))
        #expect(s[3] == "VACUUM ANALYZE t")
        // The DO block has semicolons inside: it remains a single command when split again.
        #expect(SQLText.split(s.joined(separator: ";\n")).count == 4)
        // Where two plans tie, each ANALYZE comes between the command that raises the sample and
        // the one that puts it back.
        let exact = StoreDatabase.statements(ofSetup: setup, schema: "c05")
        #expect(exact.count == 10 && exact[2] == s[1] && exact[8] == s[3])
        #expect(SQLText.split(exact.joined(separator: ";\n")).count == 10)
    }
}

/// A word the statement forbids counts in the code, and not in a comment or a text.
@Test func bannedPhrasesAreFoundOnlyInTheCode() {
    #expect(SQLText.used(["DISTINCT", "GROUP BY"], in: "select distinct a from t group\n  by a") == ["DISTINCT", "GROUP BY"])
    #expect(SQLText.used(["DISTINCT", "GROUP BY"], in: "SELECT 'distinct' -- group by\nFROM t") == [])
    #expect(SQLText.used(["(SELECT"], in: "SELECT ( select 1)") == ["(SELECT"])
    #expect(SQLText.used(["(SELECT"], in: "SELECT max(a) FROM t") == [])
    #expect(SQLText.used(["@>", "ANY"], in: "SELECT 1 WHERE tags @> x") == ["@>"])
    #expect(SQLText.used(["ANY"], in: "SELECT company FROM t") == [])
}

@Suite struct CodeTextTests {
    private func pieces(_ sql: String, _ kind: HighlightKind) -> [String] {
        SQLHighlighter.highlight(sql).filter { $0.kind == kind }.map { (sql as NSString).substring(with: $0.range) }
    }

    @Test func functionBodiesAreHighlightedAsCode() {
        let block = "DO $$\nBEGIN\n  -- ação\n  RAISE NOTICE 'oi %', 1;\nEND $$;"
        #expect(pieces(block, .keyword) == ["DO", "BEGIN", "RAISE", "NOTICE", "END"])
        #expect(pieces(block, .comment) == ["-- ação"])
        #expect(pieces(block, .string) == ["'oi %'"])
        let function = "CREATE FUNCTION f() RETURNS int LANGUAGE sql AS $f$ SELECT 1 $f$"
        #expect(pieces(function, .string).isEmpty)
        #expect(pieces(function, .keyword).last == "SELECT")
    }

    @Test func dollarQuotedTextStaysAString() {
        #expect(pieces("SELECT $$from here$$", .string) == ["$$from here$$"])
        #expect(pieces("DO $$ BEGIN EXECUTE $q$select 1$q$; END $$", .string) == ["$q$select 1$q$"])
    }

    @Test func anUnfinishedBodyRunsToTheEnd() {
        let typing = "DO $$ BEGIN"
        #expect(pieces(typing, .keyword) == ["DO", "BEGIN"])
        #expect(SQLHighlighter.highlight(typing).allSatisfy { NSMaxRange($0.range) <= typing.utf16.count })
        #expect(pieces("DO $$", .keyword) == ["DO"])
    }

    @Test func wrappedRowsFollowTheHangingIndent() {
        #expect(CodeWrap.rows(of: "FROM t;", width: 48) == 1)
        #expect(CodeWrap.rows(of: "       pg_column_size(jsonb_build_object('key_bem_comprida', 1, 'outra', 2)) AS size_in_disk,", width: 48) == 3)
        #expect(CodeWrap.rows(of: "       count(*)   AS customers_x_orders_with_name_big -- um comentário longo que não cabe", width: 48) == 3)
        #expect(CodeWrap.rows(of: Substring(String(repeating: "x", count: 100)), width: 40) == 3)
        // In a narrow column, the continuation of deeply indented code takes two thirds of the width.
        #expect(CodeWrap.continuation(indent: 4, width: 60) == 6)
        #expect(CodeWrap.continuation(indent: 24, width: 27) == 9)
        #expect(CodeWrap.rows(of: "                        v_restricao = CONSTRAINT_NAME,", width: 27) == 3)
    }

    @Test func databaseErrorsSayWhatHappened() {
        let error: any Error = PGError(code: "08001", message: "connection refused")
        #expect(error.localizedDescription == "08001: connection refused")
        #expect(PGError(code: "57014", message: "canceling statement due to statement timeout").timedOut)
        #expect(!PGError(code: "57014", message: "canceling statement due to user request").timedOut)
    }
}
