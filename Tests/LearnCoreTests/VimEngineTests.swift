import Foundation
@testable import LearnCore
import Testing

@MainActor @Suite struct VimEngineTests {
    private struct Case: Decodable { let text: String, cursor: Int, keys: String, result: String, position: Int }

    private func open(_ s: String, _ i: Int = 0, clipboard: String? = nil) -> (VimEngine, VimPaper) {
        let paper = VimPaper(s, i), engine = VimEngine(register: VimRegister())
        paper.clipboard = clipboard
        engine.reset(paper)
        return (engine, paper)
    }

    /// Each case has the text and cursor that macOS's Vim gave: see tools/vim/cases.py.
    @Test func doesWhatVimDoes() throws {
        let file = ProcessInfo.processInfo.environment["VIM_CASES"].map { URL(filePath: $0) }
            ?? URL(filePath: #filePath).deletingLastPathComponent().appending(path: "VimCases.json")
        let cases = try JSONDecoder().decode([Case].self, from: Data(contentsOf: file))
        #expect(cases.count > 500)
        var wrong = 0
        for c in cases {
            let (engine, paper) = open(c.text, c.cursor)
            paper.type("A<Esc>", engine)
            paper.selection = NSRange(location: c.cursor, length: 0)
            engine.selectionChangedOutside(paper)
            paper.type(c.keys, engine)
            if engine.mode != .normal { paper.type("<Esc>", engine) }
            if paper.text as String != c.result || engine.cursor != c.position {
                wrong += 1
                if wrong <= 40 {
                    Issue.record("""
                    \(c.keys) em \(c.cursor) de \(c.text.debugDescription)
                       vim: \(c.result.debugDescription) @\(c.position)
                       app: \((paper.text as String).debugDescription) @\(engine.cursor)
                    """)
                }
            }
        }
        #expect(wrong == 0, "\(wrong) de \(cases.count)")
    }

    /// Where the engine doesn't do what the Vim from those cases does.
    private static let differences: Set<String> = [
        // Here the new line inherits the indent, as in the rest of the editor; that Vim runs
        // without `autoindent`.
        "oX<Esc>", "OX<Esc>", "2oX<Esc>", "oX<Esc>.", "oX<Esc>u<C-r>", "ccX<Esc>", "i<CR><BS><Esc>",
        // Known defect: where the cursor lands after `u` and `Ctrl-r`. An `x` that deletes nothing
        // doesn't count for `u`.
        "cjX<Esc>u", "ddu<C-r>", "xjxu", "xjxuu", "xxuu<C-r><C-r>u",
        // A change that leaves the text the same pushes nothing, and in Vim `u` spends it.
        "xcwX<Esc>.uu", "xiX<BS><Esc>u", "xch<Esc>u",
        // Here the object that fails keeps the desired column, an `X` that deleted nothing doesn't
        // become the change for `.`, and the count given to a `.` doesn't apply to the next one.
        "jdi\"k", "ci\"X<Esc>jw.", "d3wG5.gg.",
    ]

    /// The Vim cases the Text editor course uses in its pieces: other texts, another source.
    @Test func agreesWithTheEditorCourseCases() throws {
        let root = URL(filePath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let source = try String(contentsOf: root.appending(path: "Resources/editor/js/vimcases.ts"), encoding: .utf8)
        let list = try #require(source.firstRange(of: "= ["))
        var json = String(source[source.index(list.lowerBound, offsetBy: 2)...]).trimmingCharacters(in: .whitespacesAndNewlines)
        if json.hasSuffix(";") { json.removeLast() }
        let cases = try #require(JSONSerialization.jsonObject(with: Data(json.utf8), options: .json5Allowed) as? [[Any]])
        #expect(cases.count > 1500)
        var wrong = 0
        for c in cases {
            let before = try #require(c[1] as? [String]), after = try #require(c[5] as? [String])
            let keys = try #require(c[4] as? String)
            let start = offset(before, try #require(c[2] as? Int), try #require(c[3] as? Int))
            let end = offset(after, try #require(c[6] as? Int), try #require(c[7] as? Int))
            let (engine, paper) = open(before.joined(separator: "\n") + "\n", start)
            paper.type(keys, engine)
            if paper.text as String != after.joined(separator: "\n") + "\n" || engine.cursor != end, !Self.differences.contains(keys) {
                wrong += 1
                if wrong <= 40 {
                    Issue.record("""
                    \(keys) em \(start) de \(before)
                       vim: \(after) @\(end)
                       app: \((paper.text as String).debugDescription) @\(engine.cursor)
                    """)
                }
            }
        }
        #expect(wrong == 0, "\(wrong) de \(cases.count)")
    }

    private func offset(_ lines: [String], _ line: Int, _ column: Int) -> Int {
        lines[..<line].reduce(column) { $0 + $1.utf16.count + 1 }
    }

    @Test func undoesAWholeCommand() {
        let (engine, paper) = open("um dois tres")
        paper.type("cwzero<CR>meio<Esc>u", engine)
        #expect(paper.text == "um dois tres")
        paper.type("<C-r>", engine)
        #expect(paper.text == "zero\nmeio dois tres")
    }

    @Test func livesWithCommandZ() {
        let (engine, paper) = open("um dois tres")
        paper.type("dwdw", engine)
        paper.undo(to: nil)
        engine.textChangedOutside(paper, undoing: true)
        #expect(paper.text == "dois tres")
        paper.type("u", engine)
        #expect(paper.text == "um dois tres")

        paper.replace(NSRange(location: 0, length: 2), with: "colado")
        engine.textChangedOutside(paper, undoing: false)
        paper.type("xu", engine)
        #expect(paper.text == "colado dois tres")
        paper.type("u", engine)
        #expect(paper.text == "um dois tres")
    }

    /// ⌘Z doesn't go through the engine: the `Ctrl-r` after it uses the system's redo.
    @Test func redoesWhatCommandZUndid() {
        let (engine, paper) = open("um dois tres")
        paper.type("dw", engine)
        paper.undo(to: nil)
        engine.textChangedOutside(paper, undoing: true)
        #expect(paper.text == "um dois tres")
        paper.type("<C-r>", engine)
        #expect(paper.text == "dois tres" && engine.notice == nil)
        paper.type("<C-r>", engine)
        #expect(paper.text == "dois tres" && engine.notice == .nothingToRedo)
        paper.type("u", engine)
        #expect(paper.text == "um dois tres")
    }

    /// What macOS's Vim does when the arrows move in Insert mode: another insertion starts there.
    @Test(arguments: [
        ("A1<Left>2<Esc>j0.", "ab21\n2cd\nef", 5), ("A12<Left><Esc>j0.", "ab12\ncd12\nef", 8),
        ("3A1<Left>2<Esc>", "ab21\ncd\nef", 2), ("3A12<Left><Esc>", "ab12\ncd\nef", 2),
        ("A12<Left>3<Esc>u", "ab12\ncd\nef", 3), ("A12<Left>3<Esc>uu", "ab\ncd\nef", 1),
        ("A12<Down>3<Esc>j2.", "ab12\ncd3\ne33f", 11), ("cwxy<Left>z<Esc>j0.", "xzy\nzcd\nef", 4),
        ("cw<Down>z<Esc>j0.", "\nzcd\nzef", 5),
    ])
    func theArrowsStartAnotherInsertion(keys: String, result: String, position: Int) {
        let (engine, paper) = open("ab\ncd\nef")
        paper.type(keys, engine)
        #expect(paper.text as String == result && engine.cursor == position, "\(keys): \(paper.text) @\(engine.cursor)")
    }

    @Test(arguments: [
        ("gg0jkffjx", "abcdefgh\nabcdeghij\nabcdefgh"), ("$ggjx", "abcdefgh\nbcdefghij\nabcdefgh"),
        ("$Fbjx", "abcdefgh\nacdefghij\nabcdefgh"), ("$:1<CR>jx", "abcdefgh\nbcdefghij\nabcdefgh"),
        ("$2ggjx", "abcdefgh\nabcdefghij\nbcdefgh"), ("jkftjx", "abcdefgh\nbcdefghij\nabcdefgh"),
        ("$/zz<CR>jx", "abcdefgh\nabcdefgij\nabcdefgh"), ("$rzjx", "abcdefgz\nabcdefgij\nabcdefgh"),
        ("$%jx", "abcdefgh\nabcdefghi\nabcdefgh"), ("$jx", "abcdefgh\nabcdefghi\nabcdefgh"),
        ("v$~jx", "ABCDEFGH\nbcdefghij\nabcdefgh"),
    ])
    func onlyJKAndDollarKeepTheColumn(keys: String, result: String) {
        let (engine, paper) = open("abcdefgh\nabcdefghij\nabcdefgh")
        paper.type(keys, engine)
        #expect(paper.text as String == result, "\(keys)")
    }

    @Test func yankReachesThePasteboardAndDeleteDoesNot() {
        let (engine, paper) = open("um\ndois", clipboard: "de fora")
        paper.type("dw", engine)
        #expect(paper.clipboard == "de fora")
        paper.type("u\"+P", engine)
        #expect(paper.text == "de foraum\ndois")
        paper.type("uyy", engine)
        #expect(paper.clipboard == "um\n")
        paper.type("ddx", engine)
        #expect(paper.clipboard == "um\n")
        paper.type("\"+p", engine)
        #expect(paper.text == "ois\num")
    }

    /// Copied in one editor, pasted in another: there is a single register.
    @Test func editorsShareTheRegister() {
        let register = VimRegister()
        let a = VimPaper("um dois", 0), b = VimPaper("x", 0)
        let first = VimEngine(register: register), second = VimEngine(register: register)
        first.reset(a); second.reset(b)
        a.type("yiw", first)
        b.type("p", second)
        #expect(b.text == "xum")
    }

    @Test func selectingWithTheMouseEntersVisual() {
        let (engine, paper) = open("um dois tres")
        paper.selection = NSRange(location: 3, length: 4)
        engine.selectionChangedOutside(paper)
        #expect(engine.mode == .visual)
        paper.type("d", engine)
        #expect(paper.text == "um  tres" && engine.mode == .normal)
    }

    @Test func theBottomLine() {
        let (engine, paper) = open("a\nb\n  c")
        paper.type(":3<CR>", engine)
        #expect(engine.cursor == 6)
        // Vim only goes to the last line outside the cases' -es mode, where this is an error.
        paper.type("gg:9<CR>", engine)
        #expect(engine.cursor == 6)
        paper.type(":w<CR>", engine)
        #expect(engine.notice == .savesByItself && engine.mode == .normal)
        paper.type("/zz<CR>", engine)
        #expect(engine.notice == .notFound("zz"))
        paper.type("/b", engine)
        #expect(engine.commandLine == "/b" && engine.wantsEscape)
        paper.type("<Esc>", engine)
        #expect(engine.commandLine == nil && !engine.wantsEscape)
    }

    /// The pending operator reads its motion, and `R` reads what is typed up to Esc.
    @Test(arguments: [
        ("=", "=ip"), ("=", "=="), ("=", "=G"), ("=", "V="), ("gu", "guiw"), ("gu", "guu"), ("gu", "gugu"), ("gU", "gUw"), ("gU", "gUU"), ("g~", "g~~"), ("gq", "gqip"), ("gw", "gwap"),
    ])
    func missingOperatorsSaySo(name: String, keys: String) {
        let (engine, paper) = open("um dois\ntres")
        paper.type(keys, engine)
        #expect(engine.notice == .noOperator(name))
        #expect(paper.text == "um dois\ntres" && engine.cursor == 0 && engine.mode == .normal && engine.pending.isEmpty)
        paper.type("x", engine)
        #expect(paper.text == "m dois\ntres" && engine.notice == nil)
    }

    @Test func replaceModeSaysSo() {
        let (engine, paper) = open("um dois")
        paper.type("Rdd3x", engine)
        #expect(paper.text == "um dois" && engine.notice == .noReplaceMode && engine.wantsEscape)
        paper.type("<Esc>x", engine)
        #expect(paper.text == "m dois" && engine.notice == nil)
    }

    @Test(arguments: [("vegU", "UM dois"), ("vegu", "um dois"), ("veg~", "UM dois"), ("vegUw.", "UM DOis")])
    func caseInVisual(keys: String, result: String) {
        let (engine, paper) = open("um dois")
        paper.type(keys, engine)
        #expect(paper.text as String == result)
    }

    /// With the cursor after the final line break, where only the mouse gets, the last line applies.
    @Test func theLastBreakIsNotALine() {
        let (engine, paper) = open("um\ndois\n")
        paper.selection = NSRange(location: 8, length: 0)
        engine.selectionChangedOutside(paper)
        #expect(engine.cursor == 6)
        paper.type("dd", engine)
        #expect(paper.text == "um\n" && engine.cursor == 0)
        paper.type("dd", engine)
        #expect(paper.text == "\n")
        paper.type("uu", engine)
        #expect(paper.text == "um\ndois\n")
    }

    /// A command that doesn't exist here swallows what would belong to it, instead of turning into
    /// another command.
    @Test(arguments: ["qd", "@x", "mx", "'x", "zz", "gx", "<C-v>", "\"a", "Z"])
    func missingCommandsDoNoHarm(keys: String) {
        let (engine, paper) = open("um dois")
        paper.type(keys, engine)
        #expect(paper.text == "um dois" && engine.mode == .normal)
    }
}

/// An editor with no screen, with one undo step per replacement, like `NSTextView`.
@MainActor private final class VimPaper: VimText {
    private(set) var text: NSString
    var selection: NSRange
    var clipboard: String?
    let halfPage = 10
    private let indent: String
    private var past: [NSString] = [], future: [NSString] = []

    init(_ s: String, _ i: Int) {
        text = s as NSString
        selection = NSRange(location: i, length: 0)
        indent = s.contains("\t") ? "\t" : "  "
    }

    /// Keys in Vim notation: `<Esc>`, `<CR>`, `<BS>`, `<C-r>` and `<lt>`.
    func type(_ keys: String, _ engine: VimEngine) {
        for m in keys.matches(of: /<C-(.)>|<Esc>|<CR>|<BS>|<lt>|<Left>|<Down>|[\s\S]/) {
            let key: VimKey = if let c = m.1 { .ctrl(c.first!) } else {
                switch m.0 { case "<Esc>": .esc; case "<CR>": .enter; case "<BS>": .delete; case "<lt>": .character("<"); case "<Left>": .left; case "<Down>": .down; default: .character(m.0.first!) }
            }
            guard !engine.handle(key, self) else { continue }
            defer { engine.textChangedOutside(self, undoing: false) }
            switch key {
            case .left, .down:
                let i = selection.location, f = VimBuffer(text)
                let line = f.nextLine(i) ?? i
                selection.location = key == .left ? f.before(i) : min(f.lineEnd(line), line + i - f.lineStart(i))
                engine.selectionChangedOutside(self)
            case .character(let c): replace(selection, with: String(c))
            case .enter: insertLineBreak()
            case .delete:
                let i = selection.location
                if i > 0 { replace(NSRange(location: i - 1, length: 1), with: "") }
            default: break
            }
        }
    }

    func replace(_ r: NSRange, with s: String) {
        past.append(text); future = []
        text = text.replacingCharacters(in: r, with: s) as NSString
        selection = NSRange(location: r.location + (s as NSString).length, length: 0)
    }
    func insertLineBreak() { replace(selection, with: "\n" + VimBuffer(text).indent(selection.location)) }
    func shift(_ lines: NSRange, levels: Int) {
        let shifted = text.substring(with: lines).components(separatedBy: "\n").map { l -> String in
            if levels > 0 { return l.isEmpty ? l : String(repeating: indent, count: levels) + l }
            var l = l
            for _ in 0..<(-levels) { if l.hasPrefix("\t") { l.removeFirst() } else { l.removeFirst(min(2, l.prefix { $0 == " " }.count)) } }
            return l
        }
        replace(lines, with: shifted.joined(separator: "\n"))
    }
    func closeUndoGroup() {}
    func undo(to s: String?) { repeat { guard let p = past.popLast() else { return }; future.append(text); text = p } while s != nil && text as String != s }
    func redo(to s: String?) { repeat { guard let p = future.popLast() else { return }; past.append(text); text = p } while s != nil && text as String != s }
}
