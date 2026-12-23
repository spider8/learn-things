import CodeCore
import Foundation
import LearnCore
import Testing
@testable import CodeUI
@testable import GoUI
@testable import RustUI
@testable import ShellUI

/// O Parar do Rascunho.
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
        // Com a suíte inteira na thread principal, os 5 s do limite podem vencer antes do Parar. Só
        // nesse caso, dito pelo próprio resultado, tenta de novo.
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

    /// O programa acabou sozinho, e o Parar veio antes de o resultado chegar à tela.
    @Test(.timeLimit(.minutes(3))) func stoppingAFinishedProgramShowsItsResult() async throws {
        let app = try await model(.shell)
        let playground = try #require(app.playground as? SingleFilePlayground)
        defer { playground.reset() }
        let mark = FileManager.default.temporaryDirectory.appendingPathComponent("parar-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: mark) }
        playground.code = "echo fim\necho > '\(mark.path)'\nexit 3\n"
        playground.run()
        while !FileManager.default.fileExists(atPath: mark.path) { try await Task.sleep(for: .milliseconds(1)) }
        // Segura a thread principal: o processo acaba, e o resultado fica na fila.
        usleep(500_000)
        playground.stop()
        while playground.running { try await Task.sleep(for: .milliseconds(20)) }
        #expect(!playground.stopped)
        #expect(playground.outcome?.process?.status == 3)
    }

    /// Parado durante a compilação, não sobra um erro de compilação que ninguém cometeu.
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
