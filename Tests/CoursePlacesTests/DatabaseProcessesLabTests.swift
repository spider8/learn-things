import Foundation
import LearnCore
import Testing
@testable import DatabaseUI

/// Two processes opens at the script and step given by `-scenario` and `-step`, moves forward and
/// back, and runs a learner's command after the script. Each rewind restarts both processes, so
/// what the screen shows at a step doesn't depend on the path there.
@MainActor
struct DatabaseProcessesLabTests {
    @Test func stepsForwardAndBackGiveTheSameFiles() async throws {
        let suite = NSTemporaryDirectory() + "DatabaseProcessesLabTests-\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        defaults.set("database/processes", forKey: "route")
        defaults.set("solution", forKey: "test")
        defaults.set("writers", forKey: "scenario")
        defaults.set(3, forKey: "step")
        let launch = LaunchOptions(defaults: defaults)
        let model = try CourseModel(language: .pt, route: "processes", launch: launch, study: .none(.database))
        let lab = model.processes
        #expect(lab.pocket.myPieces)

        await lab.sync()
        #expect(lab.failure == nil)
        #expect(lab.refused == nil, "the solutions load as the learner's pieces")
        #expect(lab.scenarioID == "writers")
        #expect(lab.step == 3, "\(lab.records.map(\.output.shown)) total \(lab.total)")
        #expect(lab.records.last?.output.error == "Error: database is locked")
        let atThree = lab.state

        await lab.go(to: 1)
        #expect(lab.step == 1)
        #expect(lab.state?.locks.first { $0.byte == 120 }?.ours == nil)
        await lab.next()
        await lab.next()
        #expect(lab.step == 3)
        #expect(lab.state?.locks == atThree?.locks)
        #expect(lab.state?.header?.frames == atThree?.header?.frames)

        await lab.go(to: lab.total)
        lab.who = .sqlite3
        lab.input = "SELECT count(*) FROM account"
        await lab.runInput()
        #expect(lab.extra.last?.output.shown == ["4"])
        #expect(lab.input.isEmpty)

        await lab.previous()
        #expect(lab.extra.isEmpty)
        #expect(lab.step == lab.total - 1)
        await lab.suspend()
    }
}
