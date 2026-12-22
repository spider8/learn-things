import AppKit
import CodeCore
import Foundation
import LearnCore
import LearnUI
import ShellCore
import SwiftUI
import Testing
@testable import CodeUI
@testable import ShellUI

/// Um script que imprime sem parar, do bash até a tela: o painel desenhava uma linha de texto por
/// `echo`, milhares de uma vez, na thread principal, e a janela ficava presa por muitos segundos.
@MainActor
@Suite(.serialized) struct EndlessOutputTests {
    /// O que cada laço enche: linhas curtas, uma linha só sem fim, e a saída de erro.
    nonisolated static let loops = [
        "while true; do echo oi; done",
        "while true; do printf x; done",
        "while true; do echo oi >&2; done",
        "while true; do nao_existe; done",
    ]

    private func model(_ script: String, route: String, language: AppLanguage) throws -> CodeUI.CourseModel {
        let file = LearnResources.temporary("endless-\(UUID().uuidString).sh")
        try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try script.write(to: file, atomically: true, encoding: .utf8)
        var launch = LaunchOptions(defaults: UserDefaults())
        launch.test = file.path
        return try CodeUI.CourseModel(spec: .shell, language: language, route: route, launch: launch, study: .none(.shell))
    }

    private func wait(for done: () -> Bool) async throws {
        while !done() { try await Task.sleep(for: .milliseconds(20)) }
    }

    /// Quanto a thread principal gasta para montar e medir a tela, em segundos de CPU: o relógio
    /// contaria também o que os outros testes fazem.
    private func layoutCost(_ view: some View, app: CodeUI.CourseModel) -> Double {
        let start = clock_gettime_nsec_np(CLOCK_THREAD_CPUTIME_ID)
        let host = NSHostingView(rootView: view.environment(app).environment(\.codeLanguage, app.engine)
            .environment(\.appLanguage, app.language))
        host.frame = NSRect(x: 0, y: 0, width: 900, height: 600)
        host.layoutSubtreeIfNeeded()
        return Double(clock_gettime_nsec_np(CLOCK_THREAD_CPUTIME_ID) - start) / 1e9
    }

    @Test(.timeLimit(.minutes(3)), arguments: loops)
    func testPanelStaysLight(_ loop: String) async throws {
        let app = try model(loop, route: "exercise:ola", language: .pt)
        let session = app.session(try #require(app.currentExercise))
        try await wait { session.finishedOnce }
        let cost = layoutCost(TestPanel(session: session) { _ in }, app: app)
        #expect(cost < 2)
    }

    @Test(.timeLimit(.minutes(3)), arguments: loops)
    func playgroundOutputStaysLight(_ loop: String) async throws {
        let app = try model(loop, route: "playground", language: .en)
        let playground = try #require(app.playground as? SingleFilePlayground)
        try await wait { playground.outcome != nil }
        let outcome = try #require(playground.outcome)
        let cost = layoutCost(ScrollView { RunOutput(outcome: outcome, fileName: "playground.sh") }, app: app)
        #expect(cost < 2)
    }

    @Test(.timeLimit(.minutes(3)), arguments: loops)
    func stagesStayLight(_ loop: String) async throws {
        let app = try model("", route: "welcome", language: .pt)
        let trace = PipelineTrace(preamble: "", stages: [loop, "cat"], sources: [loop, "cat"])
        let stages = await ShellRunner(language: .pt).stages(trace)
        #expect(stages.count == 2)
        #expect(layoutCost(StagesView(stages: stages, brand: app.spec.brand), app: app) < 2)
    }
}
