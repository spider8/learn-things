import Foundation
import Testing
@testable import TCPCore
import PieceCore
import LearnCore

/// A conversão dos erros dos checkpoints para o Explicar, com rodadas de verdade.
@Suite struct TCPErrorReportTests {
    let sources = try! StackSources.load(from: StackSources.resourceDirectory)
    var runner: NetworkRunner { NetworkRunner(sources: sources) }
    var checkpoint: Checkpoint {
        try! CheckpointBook.load(from: StackSources.resourceDirectory, sources: sources, language: .pt).checkpoints[0]
    }

    @Test func compileErrorPointsAtTheStudentsFile() async throws {
        let code = "class ByteStream {\n  push(data: string) {\n"
        guard case .compileFailed(let error) = await runner.pieces.test(checkpoint, code: code, language: .pt) else {
            Issue.record("esperava erro de compilação"); return
        }
        let report = ErrorReport.piece(error, checkpoint: checkpoint, code: code, course: .tcp)
        #expect(report.course == .tcp)
        #expect(report.fileName == "bytestream.ts")
        guard case .compile(let problems) = report.failure else { Issue.record("esperava compile"); return }
        #expect(problems.first?.message == error.message)
    }

    /// A linha do erro chega ao Explicar: o arquivo vem pelo id, e o relatório o nomeia com `.ts`.
    @Test func compileErrorKeepsItsLine() async throws {
        let code = "const ok = 1;\nconst broken = ;\n"
        guard case .compileFailed(let error) = await runner.pieces.test(checkpoint, code: code, language: .pt) else {
            Issue.record("esperava erro de compilação"); return
        }
        #expect(error.line == 2)
        let report = ErrorReport.piece(error, checkpoint: checkpoint, code: code, course: .tcp)
        guard case .compile(let problems) = report.failure else { Issue.record("esperava compile"); return }
        #expect(problems.first?.line == 2)
    }

    @Test func exceptionInAStepKeepsItsLine() async throws {
        let broken = checkpoint.solution.replacingOccurrences(
            of: "  pop(len: number): void {\n",
            with: "  pop(len: number): void {\n    throw new Error('ainda não');\n"
        )
        #expect(broken != checkpoint.solution)
        guard case .ran(let runs) = await runner.pieces.test(checkpoint, code: broken, language: .pt) else {
            Issue.record("os testes não rodaram"); return
        }
        let run = try #require(runs.first { $0.firstFailure?.error != nil })
        let report = ErrorReport.piece(run, checkpoint: checkpoint, code: broken, course: .tcp, timeLimit: 3, language: .pt)
        guard case .test(let failed) = report.failure else { Issue.record("esperava test"); return }
        let line = broken.components(separatedBy: "\n").firstIndex { $0.contains("ainda não") }.map { $0 + 1 }
        #expect(failed.line != nil)
        #expect(failed.line == line)
    }

    @Test func failingTestCarriesTheStepThatBroke() async throws {
        guard case .ran(let runs) = await runner.pieces.test(checkpoint, code: checkpoint.starter, language: .pt) else {
            Issue.record("os testes não rodaram"); return
        }
        let run = try #require(runs.first { !$0.passed })
        let report = ErrorReport.piece(run, checkpoint: checkpoint, code: checkpoint.starter, course: .tcp, timeLimit: 3, language: .pt)
        guard case .test(let failed) = report.failure else { Issue.record("esperava test"); return }
        #expect(failed.name == run.name)
        let step = try #require(run.firstFailure)
        #expect(failed.facts.contains(.init("Passo que falhou", step.label)))
        #expect(failed.facts.first { $0.label == "Passos até a falha" }?.text.hasSuffix("✗ " + step.label) == true)
        let prompt = ExplainPrompt.prompt(for: report, in: .pt)
        #expect(ExplainPrompt.instructions(for: report.course, in: .pt).contains("TypeScript"))
        #expect(!prompt.contains(checkpoint.solution))
    }
}
