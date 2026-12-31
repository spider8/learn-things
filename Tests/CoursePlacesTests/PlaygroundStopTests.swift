import CodeCore
import Foundation
import LearnCore
import Testing
@testable import CodeUI
@testable import GoUI
@testable import RustUI
@testable import ShellUI

/// The Playground's Stop.
@MainActor @Suite(.serialized) struct PlaygroundStopTests {
    private func model(_ spec: CourseSpec) async throws -> CodeUI.CourseModel {
        var launch = LaunchOptions(defaults: UserDefaults())
        launch.test = "nenhum"
        let app = try CodeUI.CourseModel(spec: spec, language: .pt, route: nil, launch: launch, study: .none(spec.id))
        while app.runner == nil { try await Task.sleep(for: .milliseconds(20)) }
        return app
    }

    @Test(.timeLimit(.minutes(3))) func stoppingKeepsWhatWasPrinted() async throws {
        let app = try await model(.shell)
        let playground = try #require(app.playground as? SingleFilePlayground)
        defer { playground.reset() }
        let mark = FileManager.default.temporaryDirectory.appendingPathComponent("parar-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: mark) }
        playground.code = "echo primeira\necho > '\(mark.path)'\nsleep 40\necho nunca\n"
        // With the whole suite on the main thread, the 5 s limit can expire before Stop. Only in
        // that case, as reported by the result itself, it tries again.
        repeat {
            try? FileManager.default.removeItem(at: mark)
            playground.run()
            #expect(playground.running && playground.outcome == nil)
            while !FileManager.default.fileExists(atPath: mark.path), playground.running { try await Task.sleep(for: .milliseconds(20)) }
            playground.stop()
            while playground.running { try await Task.sleep(for: .milliseconds(20)) }
        } while playground.outcome?.process?.timedOut == true
        #expect(playground.stopped)
        let process = try #require(playground.outcome?.process)
        #expect(process.stdout == "primeira\n")
        #expect(!process.timedOut)

        playground.code = "echo de novo\n"
        playground.run()
        while playground.running { try await Task.sleep(for: .milliseconds(20)) }
        #expect(!playground.stopped)
        #expect(playground.outcome?.process?.stdout == "de novo\n")
    }

    /// The program ended on its own, and Stop came before the result reached the screen.
    @Test(.timeLimit(.minutes(3))) func stoppingAFinishedProgramShowsItsResult() async throws {
        let app = try await model(.shell)
        let playground = try #require(app.playground as? SingleFilePlayground)
        defer { playground.reset() }
        let mark = FileManager.default.temporaryDirectory.appendingPathComponent("parar-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: mark) }
        playground.code = "echo fim\necho > '\(mark.path)'\nexit 3\n"
        playground.run()
        while !FileManager.default.fileExists(atPath: mark.path) { try await Task.sleep(for: .milliseconds(1)) }
        // Holds the main thread: the process finishes, and the result stays queued.
        usleep(500_000)
        playground.stop()
        while playground.running { try await Task.sleep(for: .milliseconds(20)) }
        #expect(!playground.stopped)
        #expect(playground.outcome?.process?.status == 3)
    }

    /// Stopped during compilation, no compile error is left that nobody made.
    @Test(.timeLimit(.minutes(3))) func stoppingTheCompilerShowsNoError() async throws {
        let app = try await model(.rust)
        let playground = try #require(app.playground as? Playground)
        defer { playground.reset() }
        playground.run()
        playground.stop()
        while playground.running { try await Task.sleep(for: .milliseconds(20)) }
        #expect(playground.stopped && playground.outcome == nil)
    }
}
