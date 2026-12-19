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
