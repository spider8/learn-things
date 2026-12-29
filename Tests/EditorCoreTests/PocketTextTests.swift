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
        type("u")
        try await expectText(sample, "o desfazer de antes do desafio")
        type("<C-r>")
        try await expectText("meu\n" + sample, "e o refazer")
    }

    /// Trocar de buffer ou de peças começava outro editor: o `u` não desfazia mais nada.
    @Test func changingTheBufferOrThePiecesKeepsTheUndo() async throws {
        await lab.loadIfNeeded()
        try await expectText(sample, "ao abrir")
        type("ggOmeu<Esc>j0xggyyj")
        let first = String(sample.dropFirst())
        try await expectText("meu\n" + first, "digitado")
        for buffer in [PocketLab.Buffer.gap, .lines, .pieces] {
            lab.buffer = buffer
            type("u")
            try await expectText("meu\n" + sample, "desfeito no \(buffer)")
            type("<C-r>")
            try await expectText("meu\n" + first, "refeito no \(buffer)")
        }
        let page = try #require(lab.page)
        lab.myPieces = true
        for _ in 0..<200 where lab.page == page { try await Task.sleep(for: .milliseconds(25)) }
        try await expectText("meu\n" + first, "com as peças do aluno")
        type("P")
        try await expectText("meu\nmeu\n" + first, "o registrador e o cursor")
        type("uuu")
        try await expectText(sample, "o desfazer inteiro")
    }

    /// Com o foco no campo escondido, as teclas de verdade continuam chegando ao editor, e não a ele.
    @Test func aRealKeyReachesTheEditor() async throws {
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 600, height: 400), styleMask: [.titled], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        await lab.loadIfNeeded()
        window.contentView = lab.web.view
        try await expectText(sample, "ao abrir")
        lab.web.focus()
        for (key, code) in [("x", UInt16(7)), ("i", 34), ("é", 14)] {
            for kind in [NSEvent.EventType.keyDown, .keyUp] {
                let event = try #require(NSEvent.keyEvent(with: kind, location: .zero, modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime,
                                                          windowNumber: window.windowNumber, context: nil, characters: key,
                                                          charactersIgnoringModifiers: key, isARepeat: false, keyCode: code))
                window.sendEvent(event)
            }
        }
        try await expectText("é" + sample.dropFirst(), "digitado no teclado")
    }

    private func evaluate(_ js: String) async throws -> String? { try await lab.web.view.evaluateJavaScript(js) as? String }

    /// O aviso de gravado ficava na tela com o texto já diferente, e nada marcava a mudança por gravar.
    @Test func theSavedNoteLeavesWithTheFirstChange() async throws {
        await lab.loadIfNeeded()
        try await expectText(sample, "ao abrir")
        type("ggOmeu<Esc>:w<CR>")
        try await expectText("meu\n" + sample, "gravado")
        #expect(lab.savedNote != nil)
        #expect(try await evaluate("document.getElementById('where').textContent")?.contains("[+]") == false)
        type("x")
        try await expectText("me\n" + sample, "mudado")
        #expect(lab.savedNote == nil)
        #expect(try await evaluate("document.getElementById('where').textContent")?.contains("[+]") == true)
    }

    /// Com uma tela antiga à mostra, a tecla que volta para a de agora também mudava o texto.
    @Test func theKeyThatLeavesTheTapeOnlyLeavesIt() async throws {
        await lab.loadIfNeeded()
        try await expectText(sample, "ao abrir")
        type("ggOmeu<Esc>")
        lab.peek(0)
        let press = "document.getElementById('editor').dispatchEvent(new KeyboardEvent('keydown', { key: 'x', bubbles: true, cancelable: true })); document.getElementById('mode').textContent"
        #expect(try await evaluate("document.getElementById('mode').textContent") == "FITA")
        #expect(try await evaluate(press) == "NORMAL")
        try await expectText("meu\n" + sample, "a primeira só volta")
        _ = try await evaluate(press)
        try await expectText("me\n" + sample, "a segunda vale")
    }

    /// Com o texto a 150% na janela mínima, a mensagem parava em "Aqui não h…".
    @Test func aLongMessageIsShownWhole() async throws {
        await lab.loadIfNeeded()
        lab.web.view.frame = NSRect(x: 0, y: 0, width: 420, height: 320)
        lab.web.setFontSize(22.5)
        try await expectText(sample, "ao abrir")
        type(":q<CR>")
        try await expectText(sample, "depois do :q")
        let fits = "(() => { const l = document.getElementById('line'); return [String(l.scrollWidth <= l.clientWidth), document.getElementById('status').className, l.textContent.slice(0, 12)].join('|'); })()"
        #expect(try await evaluate(fits) == "true|long|Aqui não há ")
        type(":<Esc>")
        try await expectText(sample, "sem mensagem")
        #expect(try await evaluate(fits) == "true||")
    }

    /// O VoiceOver lê o campo escondido: o texto e o cursor dele acompanham o editor.
    @Test func theHiddenFieldFollowsTheEditor() async throws {
        await lab.loadIfNeeded()
        try await expectText(sample, "ao abrir")
        type("ggOmeu<Esc>j")
        try await expectText("meu\n" + sample, "digitado")
        let read = try await lab.web.view.evaluateJavaScript("""
            (() => { const r = document.getElementById('reader');
              return [r.value + '\\n', String(r.selectionStart), String(document.activeElement === r), document.getElementById('mode').textContent]; })()
            """) as? [String]
        #expect(read == ["meu\n" + sample, "6", "true", "NORMAL"])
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
