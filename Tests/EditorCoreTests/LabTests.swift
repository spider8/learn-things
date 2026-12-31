import Foundation
import JavaScriptCore
import LearnCore
import PieceCore
@testable import PieceUI
import Testing
@testable import EditorCore
@testable import EditorUI

/// What the pocket editor adds to the pieces: the final challenge, opening a file and the state the
/// page sends to the panel.

/// What the step asks, after all the `keys`, in the reference editor.
private func referenceAnswer(text: String, keys: String, step: Challenge.Step) async -> String? {
    let asked = step.asks == .pieces ? "ed.doc.buffer.pieces.length" : "ed.lines()[\(step.row - 1)]"
    return await engine.pieces.perform { () -> String? in
        guard let ctx = JSContext(virtualMachine: JSVirtualMachine()) else { return nil }
        for (name, source) in zip(["kernel", "pieces", "reference"], [sources.kernel, sources.pieces, sources.reference]) {
            guard let js = try? engine.pieces.compiled(PieceScript(name: name, source: source)) else { return nil }
            ctx.evaluateScript(js)
        }
        ctx.setObject(text, forKeyedSubscript: "__text" as NSString)
        ctx.setObject(keys, forKeyedSubscript: "__keys" as NSString)
        let value = ctx.evaluateScript("(() => { const ed = new Editor(__text, __reference); ed.send(__keys); return \(asked); })()")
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
        let answer = await referenceAnswer(text: challenge.text, keys: keys, step: step)
        #expect(answer == step.choices[step.answer], "\(language) \(step.keys): o editor deixa \(String(describing: answer))")
    }
}

/// "cor =" and "cor = " were two identical answers to the eyes and the screen reader: only the
/// button's width changed.
@Test(arguments: AppLanguage.allCases)
func challengeChoicesLookAndSoundDifferent(language: AppLanguage) throws {
    for step in try Challenge.load(from: resources, language: language).steps {
        #expect(Set(step.choices.map { visible($0).filter { $0 != " " } }).count == step.choices.count, "\(language) \(step.keys)")
        #expect(Set(step.choices.map { spokenLine($0, language).filter { $0 != " " } }).count == step.choices.count, "\(language) \(step.keys)")
    }
}

@Test func spacesAtTheEdgesOfALineAreVisible() {
    #expect(visible("cor = ") == "cor =·")
    #expect(visible(" azul azul") == "·azul azul")
    #expect(visible("um \n\tdois\n") == "um·↵→dois↵")
    #expect(visible("  ") == "··")
    #expect(visible("") == "")
    #expect(spokenLine("cor =", .pt) == "cor =")
    #expect(spokenLine("cor = ", .pt) == "cor =, com 1 espaço no fim")
    #expect(spokenLine("color =  ", .en) == "color =, with 2 spaces at the end")
}

@Test func challengeHasTheSameShapeInBothLanguages() throws {
    let en = try Challenge.load(from: resources, language: .en)
    let pt = try Challenge.load(from: resources, language: .pt)
    #expect(en.steps.map(\.row) == pt.steps.map(\.row))
    #expect(en.steps.map(\.answer) == pt.steps.map(\.answer))
    #expect(en.steps.map(\.asks) == pt.steps.map(\.asks))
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

/// The state as the page sends it, with the last characterwise range and the linewise one.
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

/// The state the real page sends after the keys, read the way `PocketLab` reads it. The page runs
/// without a browser: its elements are an object that accepts anything.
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

/// The lines the page draws after `script`, on an 80 by 24 screen it can resize with `size(colunas, linhas)`.
private func drawnRows(_ text: String, _ script: String) async throws -> [String] {
    let rows = await engine.pieces.perform { () -> [String]? in
        guard let ctx = JSContext(virtualMachine: JSVirtualMachine()) else { return nil }
        ctx.evaluateScript("""
            class Box {
              kids = []; own = ''; style = { setProperty() {} }; classList = { add() {}, remove() {}, toggle() {} };
              get textContent() { return this.kids.length ? this.kids.map(k => k.textContent).join('') : this.own; }
              set textContent(text) { this.kids = []; this.own = text; }
              appendChild(kid) { kid.parent = this; this.kids.push(kid); return kid; }
              remove() { this.parent.kids = this.parent.kids.filter(k => k !== this); }
              getBoundingClientRect() { return { width: 80 }; }
              addEventListener() {} setAttribute() {} setSelectionRange() {} focus() {}
            }
            const boxes = {}, observed = [];
            var document = {
              documentElement: new Box(), activeElement: null, getElementById: id => boxes[id] ??= new Box(), createElement: () => new Box(),
              createTextNode: text => Object.assign(new Box(), { own: text }),
            };
            var ResizeObserver = class { constructor(f) { observed.push(f); } observe() {} };
            var window = { setTimeout() {} }, clearTimeout = () => {};
            var getComputedStyle = () => ({ lineHeight: '20', paddingLeft: '0', paddingRight: '0', paddingTop: '0', paddingBottom: '0' });
            var size = (columns, rows) => {
              Object.assign(document.getElementById('screen'), { clientWidth: columns * 8, clientHeight: rows * 20 });
              observed.forEach(f => f());
            };
            size(80, 24);
            """)
        for (name, source) in [("kernel", sources.kernel), ("pieces", sources.pieces), ("reference", sources.reference), ("page", sources.page)] {
            guard let js = try? engine.pieces.compiled(PieceScript(name: name, source: source)) else { return nil }
            ctx.evaluateScript(name == "page" ? "var __pieces = __reference;\n" + js : js)
        }
        ctx.evaluateScript("__page.start(\(PieceRunner.jsString(text)), 'pt', 'pieces'); \(script)")
        guard ctx.exception == nil else { return nil }
        return ctx.evaluateScript("document.getElementById('screen').kids.map(k => k.textContent.trimEnd())")?.toArray() as? [String]
    }
    return try #require(rows, "a página parou")
}

/// Outside the window the page has no size, and it scrolled until the cursor fit in ten columns and
/// three lines: on return, the text seemed to be gone.
@Test func comingBackToThePageShowsTheTextAsItWas() async throws {
    let lines = (1...20).map { "linha \($0) do arquivo, com trinta e poucas" }
    let whole = lines + Array(repeating: "~", count: 4)
    #expect(try await drawnRows(lines.joined(separator: "\n") + "\n", "__page.send('G$')") == whole)
    #expect(try await drawnRows(lines.joined(separator: "\n") + "\n", "__page.send('G$'); size(0, 0); size(80, 24)") == whole)
}

/// With the font small again, what the large font hid fits.
@Test func aScreenThatGrowsShowsWhatItCan() async throws {
    let lines = (1...20).map { "linha \($0) do arquivo, com trinta e poucas" }
    let text = lines.joined(separator: "\n") + "\n"
    #expect(try await drawnRows(text, "__page.send('G$'); size(12, 5); size(80, 24)") == lines + Array(repeating: "~", count: 4))
    // On a screen still smaller than the text, only what's needed: the last line at the bottom and
    // its end on the right.
    let part = try await drawnRows(text, "__page.send('G$'); size(12, 5); size(20, 10)")
    #expect(part.count == 10 && part.last == String(lines[19].suffix(20)))
}

/// The panel's cuts count UTF-16 units, like the buffer's array: one that fell in the middle of an
/// emoji sent half a pair, and the panel refused the whole state.
@Test(arguments: [0, 1])
func aCutNeverSplitsAnEmoji(shift: Int) async throws {
    let text = String(repeating: "a", count: shift) + String(repeating: "🙂", count: 60) + "\n"
    // The line above puts the gap before the emojis; the end of the line puts it after.
    let above = try await pageState("\n" + text, keys: "ix<Esc>", buffer: "gap").buffer
    #expect(above.after?.contains("\u{FFFD}") == false)
    #expect(try #require(above.after).utf16.count >= 23)
    let below = try await pageState(text, keys: "Ax<Esc>", buffer: "gap").buffer
    #expect(below.before?.contains("\u{FFFD}") == false)
    #expect(try #require(below.before).utf16.count >= 23)

    let piece = try #require(try await pageState(text, keys: "", buffer: "pieces").buffer.pieces?.first)
    #expect(piece.text == String(text.prefix(20)))
}

/// Deleting one unit of an emoji leaves the other in the text: the panel shows it as "�" and stays alive.
@Test(arguments: ["gap", "pieces", "lines"])
func halfAnEmojiInTheTextReachesThePanel(buffer: String) async throws {
    let state = try await pageState("🙂b\n", keys: "x", buffer: buffer)
    #expect(state.length == 2)
    #expect(state.register?.text == "\u{FFFD}")
}

/// A Vim command this editor doesn't have is swallowed whole. Search turned into commands:
/// `/foo<CR>` opened a new line and typed in it.
@Test(arguments: [
    ("/foo<CR>", "este editor não tem busca"), ("?ddx<CR>", "busca"), ("d/dd<CR>", "busca"), ("/dd<Esc>", "busca"), ("/<BS>", "busca"),
    ("Rxdd<Esc>", "Substituição"), ("rx", "não troca um caractere"), ("\"x", "registrador"), ("qx", "macro"), ("@x", "macro"),
    ("mx", "marca"), ("'x", "marca"), (">>", "não recua"), (">ip", "não recua"), ("2>2j", "não recua"), (">fx", "não recua"),
    ("v", "Visual"), ("V", "Visual"), ("<C-v>", "Visual"), ("J", "J não é um comando"), ("gx", "gx não é um comando"), ("dq", "macro"),
])
func aCommandTheEditorLacksChangesNothing(keys: String, notice: String) async throws {
    // dq still reads the macro's name.
    let state = try await pageState("um dois\ntres\n", keys: keys == "dq" ? "dqx" : keys, buffer: "lines")
    #expect(state.length == 12 && !state.modified && state.undo == 0)
    #expect(state.mode == "normal" && state.pending.isEmpty)
    #expect(state.cursor == .init(row: 0, col: 0))
    #expect(state.message.contains(notice), "\(state.message)")
    #expect(state.keys.last?.beep == true)
}

/// After the swallowed command the editor carries on, and what it has isn't mistaken for what's missing.
@Test func theNextCommandWorksAfterOneTheEditorLacks() async throws {
    let after = try await pageState("um dois\n", keys: "/foo<CR>dw", buffer: "lines")
    #expect(after.length == 4 && after.message.isEmpty)
    let quotes = try await pageState("a \"b\" /c\n", keys: "ci\"x<Esc>f/x", buffer: "lines")
    #expect(quotes.length == 7 && quotes.message.isEmpty)
    let middle = try await pageState("um dois\n", keys: "/fo", buffer: "lines")
    #expect(middle.pending == "/fo" && middle.keys.count == 3)
}

/// Every command on the list the pocket editor shows is accepted, and the grammar's keys are all on it.
@Test(arguments: AppLanguage.allCases)
func everyListedCommandIsACommand(language: AppLanguage) async throws {
    let groups = EditorCommands.groups(language)
    var listed: [String] = []
    for (index, group) in groups.enumerated() {
        for keys in group.commands.flatMap({ $0.keys.split(separator: " ").map(String.init) }) where keys != "<Esc>" && keys != ":w" {
            let full = keys.replacingOccurrences(of: "{c}", with: "a").replacingOccurrences(of: language.t("{mot}", "{mov}"), with: "w")
            listed.append(index == 3 ? "d" + full : full)
        }
    }
    let list = listed.map(PieceRunner.jsString).joined(separator: ",")
    let answers = await engine.pieces.perform { () -> [String]? in
        guard let ctx = JSContext(virtualMachine: JSVirtualMachine()) else { return nil }
        for (name, source) in [("kernel", sources.kernel), ("pieces", sources.pieces), ("reference", sources.reference)] {
            guard let js = try? engine.pieces.compiled(PieceScript(name: name, source: source)) else { return nil }
            ctx.evaluateScript(js)
        }
        let refused = ctx.evaluateScript("[\(list)].filter(k => parseCommand(parseKeys(k)).status !== 'done')")?.toArray() as? [String]
        let missing = ctx.evaluateScript("""
            [...MOTION_KEYS, ...ACTIONS, ...Object.keys(SHORTCUTS)].filter(k => k !== ':' && ![\(list)].includes(k))
            """)?.toArray() as? [String]
        return refused.flatMap { refused in missing.map { refused + $0 } }
    }
    #expect(answers == [])
}

/// The status line messages follow the app's language, with Vim's error code.
@Test(arguments: [("x:w<CR>", "2L gravadas"), ("dd:w<CR>", "1L gravada"), (":foo<CR>", "E492: Não é um comando do editor: foo"),
                  ("x:q<CR>", "E37: Alterações não gravadas (adicione ! para forçar)")])
func statusMessagesSpeakPortuguese(keys: String, message: String) async throws {
    #expect(try await pageState("um\ndois\n", keys: keys, buffer: "lines").message == message)
}

/// The end of the last part only says the editor is the learner's when all the pieces are theirs.
@MainActor
@Test func theLastPartCountsWhatIsStillTheReference() throws {
    let suite = NSTemporaryDirectory() + "EditorLab-\(UUID().uuidString)"
    let defaults = try #require(UserDefaults(suiteName: suite))
    defer { defaults.removePersistentDomain(forName: suite) }
    defaults.set("starter", forKey: "test")
    let model = try CourseModel(language: .pt, route: "welcome", launch: LaunchOptions(defaults: defaults), study: .none(.editor))
    func finished() -> String { model.parts.last?.finished ?? "" }
    model.installSolutions()
    #expect(finished().contains("O editor é seu"))
    model.progress.update("words") { $0.solved = false }
    #expect(finished().contains("Uma das 16 peças ainda é a de referência: Palavras."))
    model.progress.update("gap") { $0.solved = false }
    #expect(finished().contains("2 das 16 peças ainda são as de referência. A primeira é Gap buffer."))
    // Both solved in the other language: their code isn't here.
    for id in ["words", "gap"] {
        model.progress.update(id) { ($0.solved, $0.code, $0.passingCode) = (true, nil, nil) }
    }
    #expect(finished().contains("Você resolveu as 16 peças, 2 delas em inglês."))
}

@Test func theLabSaysWhichPiecesAreInUse() {
    func note(_ mine: Int, _ elsewhere: Int, _ lang: AppLanguage = .pt) -> String {
        LabPieces.note(mine: (0..<mine).map { "P\($0)" }, of: 16, elsewhere: elsewhere, lab: lang.t("the editor", "o editor"), lang)
    }
    #expect(note(16, 0) == "As 16 peças são suas: o editor inteiro roda no seu código.")
    #expect(note(1, 0).hasSuffix("O resto é a referência."))
    #expect(note(3, 9).contains("Mais 9 estão guardadas em inglês"))
    #expect(note(0, 16).hasPrefix("As 16 peças que você resolveu estão guardadas em inglês, e o editor roda na referência."))
    #expect(note(0, 1, .en).hasPrefix("The piece you solved is saved in Portuguese, so the editor runs on the reference."))
    #expect(!note(0, 0).contains("inglês"))
}

/// Undoing back to the saved text clears the `[+]`, and `:q` quits; redoing from there brings it back.
@Test(arguments: [
    (":w<CR>ix<Esc>u", false), (":w<CR>ix<Esc>", true), (":w<CR>ix<Esc>u<C-r>", true), ("ix<Esc>u", false),
    ("ix<Esc>:w<CR>u", true), ("ix<Esc>:w<CR>u<C-r>", false), (":w<CR>xxuu", false), (":w<CR>xxu", true),
])
func undoingToTheSavedTextLeavesNothingToSave(keys: String, modified: Bool) async throws {
    #expect(try await pageState("um dois\n", keys: keys, buffer: "pieces").modified == modified, "\(keys)")
}
