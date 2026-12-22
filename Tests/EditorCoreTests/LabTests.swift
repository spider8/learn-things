import Foundation
import JavaScriptCore
import LearnCore
import PieceCore
import Testing
@testable import EditorCore
@testable import EditorUI

/// O que o Editor de bolso acrescenta às peças: o desafio final, abrir um arquivo e o estado que a
/// página manda ao painel.

/// A linha `row` (contada de 1) depois de todas as `keys`, no editor de referência.
private func referenceLine(text: String, keys: String, row: Int) async -> String? {
    await engine.pieces.perform { () -> String? in
        guard let ctx = JSContext(virtualMachine: JSVirtualMachine()) else { return nil }
        for (name, source) in zip(["kernel", "pieces", "reference"], [sources.kernel, sources.pieces, sources.reference]) {
            guard let js = try? engine.pieces.compiled(PieceScript(name: name, source: source)) else { return nil }
            ctx.evaluateScript(js)
        }
        ctx.setObject(text, forKeyedSubscript: "__text" as NSString)
        ctx.setObject(keys, forKeyedSubscript: "__keys" as NSString)
        let value = ctx.evaluateScript("(() => { const ed = new Editor(__text, __reference); ed.send(__keys); return ed.lines()[\(row - 1)]; })()")
        if ctx.exception != nil { return nil }
        return value?.toString()
    }
}

@Test(arguments: AppLanguage.allCases)
func challengeAnswersAreWhatTheEditorDoes(language: AppLanguage) async throws {
    let challenge = try Challenge.load(from: resources, language: language)
    #expect(challenge.steps.count >= 5)
    var keys = ""
    for step in challenge.steps {
        keys += step.keys
        #expect(step.choices.count == 3 && Set(step.choices).count == 3, "\(step.keys): três respostas diferentes")
        #expect(step.choices.indices.contains(step.answer))
        #expect(!step.why.isEmpty)
        let line = await referenceLine(text: challenge.text, keys: keys, row: step.row)
        #expect(line == step.choices[step.answer], "\(language) \(step.keys): o editor deixa \(String(describing: line))")
    }
}

@Test func challengeHasTheSameShapeInBothLanguages() throws {
    let en = try Challenge.load(from: resources, language: .en)
    let pt = try Challenge.load(from: resources, language: .pt)
    #expect(en.steps.map(\.row) == pt.steps.map(\.row))
    #expect(en.steps.map(\.answer) == pt.steps.map(\.answer))
    #expect(en.text.split(separator: "\n").count == pt.text.split(separator: "\n").count)
}

@Test func openedFileComesInWithUnixLineEnds() throws {
    let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: folder) }

    let windows = folder.appendingPathComponent("a.txt")
    try Data("um\r\ndois\rtrês\n".utf8).write(to: windows)
    #expect(TextFile.read(windows) == .success("um\ndois\ntrês\n"))

    let binary = folder.appendingPathComponent("b.bin")
    try Data([0xFF, 0xFE, 0x00, 0x41]).write(to: binary)
    #expect(TextFile.read(binary) == .failure(.notText))

    let large = folder.appendingPathComponent("c.txt")
    try Data(repeating: 0x61, count: TextFile.limit + 1).write(to: large)
    #expect(TextFile.read(large) == .failure(.tooLarge))

    #expect(TextFile.read(folder.appendingPathComponent("missing.txt")) == .failure(.unreadable))
}

/// O estado como a página o manda, com o último trecho de caracteres e o de linhas.
@Test func pageStateDecodesTheLastRangeAndTheTape() throws {
    let base = """
    "mode":"normal","pending":"","cursor":{"row":0,"col":2},"want":2,"lines":3,"length":20,
    "register":{"text":"um ","linewise":false},"message":"","error":null,"modified":true,
    "buffer":{"kind":"lines","lines":3},"undo":1,"redo":0,"dot":"dw",
    "keys":[{"key":"d","mode":"normal","pending":"d","beep":false},{"key":"w","mode":"normal","pending":"","beep":false}]
    """
    let chars = try JSONDecoder().decode(PageState.self, from: Data("""
    {\(base),"range":{"kind":"chars","start":{"row":0,"col":0},"end":{"row":0,"col":3},"at":1},"peek":0}
    """.utf8))
    #expect(chars.range?.kind == "chars" && chars.range?.end?.col == 3 && chars.range?.at == 1)
    #expect(chars.peek == 0)

    let lines = try JSONDecoder().decode(PageState.self, from: Data("""
    {\(base),"range":{"kind":"lines","first":0,"last":1,"start":{"row":0,"col":0},"at":1},"peek":null}
    """.utf8))
    #expect(lines.range?.first == 0 && lines.range?.last == 1 && lines.range?.end == nil)
    #expect(lines.peek == nil)
}

/// O estado que a página de verdade manda depois das teclas, lido como o `PocketLab` o lê. A página
/// roda sem navegador: os elementos dela são um objeto que aceita tudo.
private func pageState(_ text: String, keys: String, buffer: String) async throws -> PageState {
    let data = await engine.pieces.perform { () -> Data? in
        guard let ctx = JSContext(virtualMachine: JSVirtualMachine()) else { return nil }
        ctx.evaluateScript("""
            var sent, nothing = new Proxy(function () {}, {
              get: (_, key) => key === Symbol.toPrimitive ? () => 10 : nothing,
              set: () => true, apply: () => nothing, construct: () => nothing,
            });
            var document = nothing, ResizeObserver = nothing, getComputedStyle = nothing, clearTimeout = nothing;
            var window = { setTimeout: nothing, webkit: { messageHandlers: { editor: { postMessage: m => { sent = m; } } } } };
            """)
        for (name, source) in [("kernel", sources.kernel), ("pieces", sources.pieces), ("reference", sources.reference), ("page", sources.page)] {
            guard let js = try? engine.pieces.compiled(PieceScript(name: name, source: source)) else { return nil }
            ctx.evaluateScript(name == "page" ? "var __pieces = __reference;\n" + js : js)
        }
        let arguments = [text, "pt", buffer].map(PieceRunner.jsString).joined(separator: ",")
        ctx.evaluateScript("__page.start(\(arguments)); __page.send(\(PieceRunner.jsString(keys)));")
        guard ctx.exception == nil, let state = ctx.objectForKeyedSubscript("sent")?.toDictionary()?["state"] else { return nil }
        return try? JSONSerialization.data(withJSONObject: state)
    }
    return try JSONDecoder().decode(PageState.self, from: #require(data, "o painel recusa o estado"))
}

/// Os cortes do painel contam unidades UTF-16, como o array do buffer: um que caísse no meio de um
/// emoji mandava meio par, e o painel recusava o estado inteiro.
@Test(arguments: [0, 1])
func aCutNeverSplitsAnEmoji(shift: Int) async throws {
    let text = String(repeating: "a", count: shift) + String(repeating: "🙂", count: 60) + "\n"
    // A linha de cima põe o buraco antes dos emojis, o fim da linha, depois.
    let above = try await pageState("\n" + text, keys: "ix<Esc>", buffer: "gap").buffer
    #expect(above.after?.contains("\u{FFFD}") == false)
    #expect(try #require(above.after).utf16.count >= 23)
    let below = try await pageState(text, keys: "Ax<Esc>", buffer: "gap").buffer
    #expect(below.before?.contains("\u{FFFD}") == false)
    #expect(try #require(below.before).utf16.count >= 23)

    let piece = try #require(try await pageState(text, keys: "", buffer: "pieces").buffer.pieces?.first)
    #expect(piece.text == String(text.prefix(20)))
}

/// Apagar uma unidade de um emoji deixa a outra no texto: o painel a mostra como "�" e segue vivo.
@Test(arguments: ["gap", "pieces", "lines"])
func halfAnEmojiInTheTextReachesThePanel(buffer: String) async throws {
    let state = try await pageState("🙂b\n", keys: "x", buffer: buffer)
    #expect(state.length == 2)
    #expect(state.register?.text == "\u{FFFD}")
}
