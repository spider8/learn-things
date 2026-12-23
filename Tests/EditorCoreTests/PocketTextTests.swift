import AppKit
import LearnCore
import PieceUI
import SwiftUI
import Testing
@testable import EditorCore
@testable import EditorUI

/// O texto do Editor de bolso com a página de verdade. Sair da tela e voltar mostrava o texto de
/// quando o app abriu, e o `:w` seguinte gravava essa versão por cima da mais nova.
@MainActor @Suite(.serialized, .timeLimit(.minutes(1))) struct PocketTextTests {
    private let lab: PocketLab
    private let progress: PieceProgressStore

    init() {
        progress = PieceProgressStore(url: FileManager.default.temporaryDirectory.appendingPathComponent("bolso-\(UUID().uuidString).json"))
        // Um motor só daqui: a fila do compartilhado fica ocupada com os testes das peças.
        lab = PocketLab(engine: EditorEngine(sources: sources), progress: progress, language: .pt, launch: LaunchOptions(defaults: UserDefaults()))
    }

    private func text() async -> String? {
        await withCheckedContinuation { c in lab.web.text { c.resume(returning: $0) } }
    }

    /// Espera a página ter `expected`: ela carrega e responde fora desta fila.
    private func expectText(_ expected: String, _ comment: Comment, at location: SourceLocation = #_sourceLocation) async throws {
        var now: String?
        for _ in 0..<200 {
            now = await text()
            if now == expected { return }
            try await Task.sleep(for: .milliseconds(25))
        }
        Issue.record("\(comment): \(now ?? "nada")", sourceLocation: location)
    }

    private func type(_ keys: String) { lab.web.run("__page.send(\(PocketLab.jsString(keys)))") }

    private var sample: String { PocketLab.sample(.pt) }

    @Test func leavingTheScreenKeepsTheText() async throws {
        let screen = PocketView().environment(lab).environment(\.appLanguage, .pt)
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 900, height: 700), styleMask: [.titled], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.contentView = NSHostingView(rootView: AnyView(screen))
        window.layoutIfNeeded()
        try await expectText(sample, "ao abrir")
        type("ggOTERCEIRA<Esc>:w<CR>")
        try await expectText("TERCEIRA\n" + sample, "gravado")
        type("ggOsem gravar<Esc>")
        try await expectText("sem gravar\nTERCEIRA\n" + sample, "digitado")

        window.contentView = NSHostingView(rootView: AnyView(Text("outra tela")))
        window.layoutIfNeeded()
        #expect(lab.web.view.window == nil)
        window.contentView = NSHostingView(rootView: AnyView(screen))
        window.layoutIfNeeded()
        try await Task.sleep(for: .milliseconds(300))
        #expect(lab.web.view.window === window)
        try await expectText("sem gravar\nTERCEIRA\n" + sample, "na volta")
        type("u")
        try await expectText("TERCEIRA\n" + sample, "o desfazer também fica")
        #expect(lab.savedText == "TERCEIRA\n" + sample)
    }

    @Test func theChallengeGivesTheTextBack() async throws {
        await lab.loadIfNeeded()
        try await expectText(sample, "ao abrir")
        type("ggOmeu<Esc>")
        try await expectText("meu\n" + sample, "digitado")
        lab.startChallenge()
        try await expectText(try #require(lab.challenge).text, "no desafio")
        lab.startChallenge()
        lab.endChallenge()
        try await expectText("meu\n" + sample, "depois do desafio")
    }

    @Test func anotherLanguageKeepsOnlyWhatWasNotSaved() async throws {
        await lab.loadIfNeeded()
        try await expectText(sample, "ao abrir")
        lab.reload(language: .en)
        try await expectText(PocketLab.sample(.en), "o exemplo do outro idioma")
        type("ggOmine<Esc>")
        try await expectText("mine\n" + PocketLab.sample(.en), "digitado")
        lab.reload(language: .pt)
        try await Task.sleep(for: .milliseconds(500))
        try await expectText("mine\n" + PocketLab.sample(.en), "o que não foi gravado")
        progress.resetAll()
        lab.progressWasReset()
        try await expectText(sample, "progresso zerado")
    }
}
