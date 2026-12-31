import Foundation
import LearnCore
import Testing
@testable import DatabaseUI

/// The pocket database opens the engine once with the learner's pieces. A piece that passes again,
/// with different code, has to reach the next lab screen: before, the Power failure screen kept the
/// old piece while the banner already said the new one was in use.
@MainActor
struct DatabaseLabPiecesTests {
    @Test func aChangedPieceReopensTheLabOnItsNextScreen() async throws {
        let suite = NSTemporaryDirectory() + "DatabaseLabPiecesTests-\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        defaults.set("database/crash", forKey: "route")
        defaults.set("solution", forKey: "test")
        let launch = LaunchOptions(defaults: defaults)
        let model = try CourseModel(language: .en, route: "crash", launch: launch, study: .none(.database))
        let lab = model.lab
        #expect(lab.myPieces)

        await lab.loadIfNeeded()
        let opened = lab.generation
        await lab.loadIfNeeded()
        #expect(lab.generation == opened, "nothing changed, and the engine must not reopen")

        // Changing the recovery code without passing the tests doesn't reach the lab: it keeps the
        // last version that passed.
        let recovery = try #require(model.allCheckpoints.first { $0.id == "recovery" })
        let edited = recovery.solution + "\n// mexi\n"
        model.progress.update(recovery.id) { $0.code = edited }
        await lab.loadIfNeeded()
        #expect(lab.generation == opened, "an edit that has not passed yet reopened the engine")

        // It passed again: the new version goes into the next screen.
        model.progress.update(recovery.id) { $0.record(run: edited, passed: 3, total: 3, allPassed: true) }
        await lab.loadIfNeeded()
        #expect(lab.generation == opened + 1, "the piece changed and the engine went on with the old one")
        await lab.loadIfNeeded()
        #expect(lab.generation == opened + 1)
    }
}
