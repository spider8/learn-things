import Foundation
import LearnCore
import PieceCore
import PieceUI
import Testing
@testable import DatabaseCore
@testable import DatabaseUI

/// The pocket database as the screen uses it: what stays from one session to the next, the pages a
/// statement touched and the lab each reading opens.
@MainActor
struct PocketLabTests {
    private func course(storage: URL? = nil, route: String = "pocket", test: String? = "starter") throws -> CourseModel {
        let suite = NSTemporaryDirectory() + "PocketLabTests-\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        // `-test`: progress goes to a temporary file.
        defaults.set(test, forKey: "test")
        return try CourseModel(language: .pt, route: route, launch: LaunchOptions(defaults: defaults), study: .none(.database), labStorage: storage)
    }

    @Test func theDatabaseComesBackInTheNextSession() async throws {
        let storage = FileManager.default.temporaryDirectory.appendingPathComponent("bolso-\(UUID().uuidString)/banco.plist")
        defer { try? FileManager.default.removeItem(at: storage.deletingLastPathComponent()) }

        let first = try course(storage: storage).lab
        await first.loadIfNeeded()
        #expect(!first.hasData)
        await first.run("CREATE TABLE t (id INTEGER PRIMARY KEY, a TEXT)")
        await first.run(".fill t 40")
        await first.run("PRAGMA journal_mode = WAL")
        // Only in the -wal: the database file still has 40 rows.
        await first.run("DELETE FROM t WHERE id > 25")
        #expect(first.overview.frames ?? 0 > 0)

        let second = try course(storage: storage).lab
        await second.loadIfNeeded()
        #expect(second.hasData && second.history.isEmpty)
        #expect(await second.engine.counts() == ["t": 25])

        await second.newDatabase()
        #expect(!second.hasData)
        let third = try course(storage: storage).lab
        await third.loadIfNeeded()
        #expect(!third.hasData, "the deleted database does not come back")
    }

    /// The checkpoint 16 example: B is refused once, and the balance ends with both additions.
    /// Running again uses the same table.
    @Test func theLostUpdateExampleEndsWithBothAdditions() async throws {
        let lab = try course().lab
        for round in 1...2 {
            await lab.playLostUpdate()
            let story = lab.history.suffix(15)
            let refused = story.filter { if case .result(let r) = $0.outcome { !r.ok } else { true } }
            #expect(refused.map(\.sql) == ["UPDATE sample_account SET balance = 120 WHERE id = 1"], "rodada \(round)")
            #expect(refused.first?.connection == "B")
            await lab.run("SELECT balance FROM sample_account")
            #expect(lab.lastResult?.rows == [[.number(130)]])
            #expect(!lab.overview.transactionOpen)
        }
    }

    /// A page with garbage in the header gave 122,332 bytes of pointers in the drawing.
    @Test func aBrokenHeaderStaysInsideThePage() {
        let broken = PageLayout(start: 0, header: 8, pointers: 122_332, free: -175_326, cells: -57_082)
        #expect(broken.areas(.pt).reduce(0) { $0 + $1.bytes } == PageLayout.size)
        #expect(broken.areas(.pt).allSatisfy { $0.bytes >= 0 })
        #expect(broken.warning(.pt) != nil)
        #expect(PageLayout(start: 0, header: 8, pointers: 2, free: 4076, cells: 10).warning(.pt) == nil)
    }

    /// Swapping the pieces reopens the file: what was only in the `-wal` vanished.
    @Test func changingThePiecesKeepsTheLog() async throws {
        let lab = try course().lab
        await lab.loadIfNeeded()
        await lab.run("CREATE TABLE t (id INTEGER PRIMARY KEY, a TEXT)")
        await lab.run("PRAGMA journal_mode = WAL")
        await lab.run(".fill t 12")
        let opened = lab.generation
        await lab.reopen()
        #expect(lab.generation == opened + 1)
        #expect(await lab.engine.counts() == ["t": 12])
    }

    /// Switching language reopened the file and undid the learner's BEGIN.
    @Test func changingTheLanguageKeepsTheTransactionOpen() async throws {
        let lab = try course().lab
        await lab.loadIfNeeded()
        for sql in ["CREATE TABLE t (id INTEGER PRIMARY KEY, a TEXT)", "PRAGMA journal_mode = WAL", "BEGIN", ".fill t 12"] { await lab.run(sql) }
        #expect(lab.overview.transactionOpen)
        let opened = lab.generation
        lab.reload(language: .en)
        try await Task.sleep(for: .milliseconds(300))
        #expect(lab.generation == opened && lab.overview.transactionOpen)
        await lab.run("COMMIT")
        #expect(lab.lastResult?.ok == true)
        #expect(await lab.engine.counts() == ["t": 12])
    }

    /// The pager statement doesn't ask for trace(): the pages of a pager that doesn't call it light up too.
    @Test func aPagerThatTracesNothingStillLightsThePages() async throws {
        let engine = PocketEngine(sources: sources)
        let pager = try #require(checkpoint("pager", .pt))
        let silent = pager.solution.replacingOccurrences(of: #"trace\([^\n]*\);"#, with: ";", options: .regularExpression)
        #expect(!silent.contains("trace("))
        let mine = [MinePiece(file: SourceFile(name: "pager", code: silent), names: pager.pieces)]
        #expect(await engine.open(bytes: nil, mine: mine, language: .pt) == .opened)
        for sql in ["CREATE TABLE t (id INTEGER PRIMARY KEY, a TEXT)", ".fill t 10"] { _ = await engine.exec(sql, language: .pt) }
        guard case .result(let result) = await engine.exec("SELECT * FROM t WHERE id = 5", language: .pt) else {
            Issue.record("the statement did not run")
            return
        }
        #expect(Set(result.touched) == [1, 2])
        #expect(result.events.contains { $0.kind == "hit" && $0.page == 2 })
    }

    @Test(arguments: [("leitores", "Banco de bolso"), ("tipos", "Banco de bolso"), ("alter-esquema", "Banco de bolso"),
                      ("processos", "Dois processos"), ("disco", "Queda de energia"), ("plano", "Banco de bolso")])
    func eachReadingOpensTheLabItTalksAbout(reading: String, lab: String) throws {
        let model = try course(route: "reading:\(reading)")
        let open = try #require(model.currentReading)
        #expect(model.part(of: open)?.lab?.title.contains(lab) == true)
    }

    /// The sentence about the complete database only holds with every piece done; before that, each
    /// part speaks for itself.
    @Test func onlyTheWholeCourseSaysTheDatabaseIsComplete() throws {
        let begun = try course(), done = try course(test: "solution")
        #expect(begun.parts.allSatisfy { !$0.finished.contains("O banco está completo") })
        #expect(begun.parts[3].finished.hasPrefix("A parte 4 está completa"))
        #expect(done.parts.allSatisfy { $0.finished.hasPrefix("O banco está completo: as 19 peças") })
        #expect(done.ownership(of: done.allCheckpoints).mine == 19)
    }

    @Test func theLabsSayWhichPiecesAreInUse() {
        func note(_ mine: Int, _ elsewhere: Int) -> String {
            LabPieces.note(mine: (0..<mine).map { "P\($0)" }, of: 19, elsewhere: elsewhere, lab: "o banco", .pt)
        }
        #expect(note(19, 0) == "As 19 peças são suas: o banco inteiro roda no seu código.")
        #expect(note(1, 0).hasSuffix("O resto é a referência."))
        #expect(note(3, 16).contains("Mais 16 estão guardadas em inglês"))
        #expect(note(0, 19).contains("As 19 peças que você resolveu estão guardadas em inglês"))
        #expect(!note(0, 0).contains("inglês"))
    }
}
