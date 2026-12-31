import Foundation
import LearnCore
import Testing
@testable import DatabaseUI

/// Check with SQLite runs the last query again. A statement that succeeded after it changed what it
/// would read: ALTER TABLE dropped a column and SQLite reported "not the same".
@MainActor
struct DatabaseLabCheckTests {
    private func lab() throws -> PocketLab {
        let suite = NSTemporaryDirectory() + "DatabaseLabCheckTests-\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defaults.set("database/pocket", forKey: "route")
        let model = try CourseModel(language: .en, route: "pocket", launch: LaunchOptions(defaults: defaults), study: .none(.database))
        defaults.removePersistentDomain(forName: suite)
        return model.lab
    }

    private func ours(_ lab: PocketLab) -> PocketLab.Ours? {
        if case .done(_, let ours) = lab.check { return ours }
        return nil
    }

    @Test func aWriteAfterTheQueryLeavesNothingToCompare() async throws {
        let lab = try lab()
        await lab.run("CREATE TABLE t (id INTEGER PRIMARY KEY, a TEXT, b REAL)")
        await lab.run(".fill t 20")
        await lab.run("SELECT * FROM t WHERE id > 15")
        await lab.checkWithSQLite()
        #expect(ours(lab)?.query == "SELECT * FROM t WHERE id > 15")

        await lab.run("ALTER TABLE t DROP COLUMN b")
        await lab.checkWithSQLite()
        #expect(ours(lab) != nil, "\(String(describing: lab.check))")
        #expect(ours(lab)?.query == nil)

        await lab.run("EXPLAIN QUERY PLAN SELECT a FROM t WHERE id = 3")
        await lab.run("SELECT a FROM t WHERE id > 18 ORDER BY id")
        await lab.run("SELECT nope FROM t")
        await lab.checkWithSQLite()
        #expect(ours(lab)?.query == "SELECT a FROM t WHERE id > 18 ORDER BY id", "a statement that failed does not count")
    }
}
