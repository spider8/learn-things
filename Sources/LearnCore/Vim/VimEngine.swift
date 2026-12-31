import Foundation

/// vim mode, knowing nothing about the screen: it takes keys and changes the text.
@MainActor public final class VimEngine {
    public enum Mode: Sendable, Equatable { case normal, insert, visual, visualLine }
    private enum Operator: Character {
        case delete = "d", change = "c", yank = "y", right = ">", left = "<"
        /// A Vim operator that doesn't exist here: reads its motion and does nothing.
        case missing = "="
    }
    /// Whether the character where the motion stops is part of the range, or whole lines count.
    public enum Extent: Sendable, Equatable { case exclusive, inclusive, linewise }
    private struct Motion {
        var to: Int, extent: Extent
        /// The column `j` and `k` try to keep: only they, `$` and `|` save one.
        var column: Int?
    }
    private struct Change {
        var keys: [VimKey], count: Int?, inserted: String?
        /// The size of what was selected, to repeat a visual mode command.
        var visual: (mode: Mode, breaks: Int, rest: Int)?
    }
    private struct Snapshot { let text: String, cursor: Int, endsInBreak: Bool }
    private struct Insertion {
        let before: String, at: Int
        var count = 1, indent = false
        /// Started because the cursor moved, and not by a command.
        var isResumed = false
    }

    public private(set) var mode = Mode.normal
    public private(set) var cursor = 0
    /// What the last key had to say, such as "not found".
    public private(set) var notice: VimNotice?
    /// The bottom line while typing a search or a command.
    public private(set) var commandLine: String?
    /// What has been typed so far of a half-finished command.
    public var pending: String { String(typed.suffix(10)) }
    /// `Esc` still has something to do here; otherwise, it belongs to the window.
    public var wantsEscape: Bool { mode != .normal || commandLine != nil || !typed.isEmpty }

    /// The next key is text, not a command: in a search, or the target of `f`, `t` and `r`.
    public var awaitsText: Bool { commandLine != nil || pendingPrefix.map("rftFTR".contains) == true }

    private let register: VimRegister
    private var anchor = 0
    private var typed = ""
    private var keys: [VimKey] = []
    private var count: Int?, motionCount: Int?
    private var pendingOperator: Operator?
    /// How the pending `missing` operator is written: `=`, `gu`.
    private var missingOperator: String?
    private var pendingPrefix: Character?
    private var requestedRegister: Character?
    private var column: Int?
    private var find: (c: Character, forward: Bool, till: Bool)?
    private var search: (text: String, forward: Bool)?
    private var lastChange: Change?
    private var isRepeating = false
    private var isChanging = false
    private var undoStack: [Snapshot] = [], redoStack: [Snapshot] = []
    private var knownText = ""
    /// The last line ends in a break, which doesn't count as another line. It goes away when that
    /// break is deleted, so an empty line created later at the end counts as a line.
    private var endsInBreak = false
    private var insertion: Insertion?

    public init(register: VimRegister = .shared) { self.register = register }

    private func buffer(_ t: VimText) -> VimBuffer { VimBuffer(t.text, endsInBreak: endsInBreak) }

    // MARK: input

    /// Back to the start: another file in the editor, or the mode was just turned on.
    public func reset(_ t: VimText) {
        mode = .normal; undoStack = []; redoStack = []; insertion = nil; isChanging = false; commandLine = nil; notice = nil
        clear()
        knownText = t.text as String
        endsInBreak = knownText.hasSuffix("\n")
        cursor = t.selection.location
        place(cursor, t)
    }

    /// The text changed without going through here: ⌘V, ⌘Z, "Start over".
    public func textChangedOutside(_ t: VimText, undoing: Bool) {
        if mode == .insert {
            endsInBreak = endsInBreak && t.text.hasSuffix("\n")
            if undoing { return resumeInsertion(t) }
            knownText = t.text as String
            cursor = t.selection.location
            return
        }
        guard !isChanging else { return }
        let now = t.text as String
        guard now != knownText else { return }
        if undoing, let i = undoStack.lastIndex(where: { $0.text == now }) {
            // ⌘Z has already gone back some of our steps.
            endsInBreak = undoStack[i].endsInBreak
            undoStack.removeSubrange(i...)
            redoStack = []
        } else {
            takeSnapshot(knownText, cursor)
            endsInBreak = now.hasSuffix("\n")
        }
        knownText = now
    }

    /// The mouse or a shortcut changed the selection.
    public func selectionChangedOutside(_ t: VimText) {
        if mode == .insert {
            // Typing also moves the cursor, but then the text changes along with it.
            if t.selection != NSRange(location: cursor, length: 0), t.text as String == knownText { resumeInsertion(t) }
            return
        }
        guard !isChanging else { return }
        let r = t.selection
        if r.length > 0 {
            mode = .visual; anchor = r.location; cursor = buffer(t).before(NSMaxRange(r))
        } else {
            mode = .normal
            cursor = r.location
            place(cursor, t)
        }
        column = nil
    }

    /// Returns false when the key belongs to the editor: typing in Insert mode.
    public func handle(_ k: VimKey, _ t: VimText) -> Bool {
        notice = nil
        let missing = missingOperator
        defer { if let name = missingOperator ?? missing, wantsNotice(k) { notice = .noOperator(name) } }
        if mode == .insert { guard handleInsert(k, t) else { return false }
        } else if commandLine != nil { handleCommandLine(k, t)
        } else { command(k, t) }
        knownText = t.text as String
        if mode == .insert { cursor = t.selection.location }
        return true
    }

    private func clear() {
        typed = ""; keys = []; count = nil; motionCount = nil; pendingOperator = nil; missingOperator = nil; pendingPrefix = nil; requestedRegister = nil
    }

    private var total: Int? { count == nil && motionCount == nil ? nil : min(99_999, (count ?? 1) * (motionCount ?? 1)) }
    private var isVisual: Bool { mode == .visual || mode == .visualLine }

    // MARK: cursor and undo

    private func place(_ i: Int, _ t: VimText) {
        let f = buffer(t)
        var j = f.characterStart(min(max(0, i), f.end))
        switch mode {
        case .insert:
            cursor = j; t.selection = NSRange(location: j, length: 0)
        case .normal:
            j = min(j, f.lastInLine(j))
            cursor = j; t.selection = NSRange(location: j, length: 0)
        case .visual:
            cursor = j
            let a = min(anchor, j), b = max(anchor, j)
            t.selection = NSRange(location: a, length: f.after(b) - a)
        case .visualLine:
            cursor = j
            let a = f.lineStart(min(anchor, j)), b = f.lineEnd(max(anchor, j))
            t.selection = NSRange(location: a, length: min(f.end, b + 1) - a)
        }
    }

    private func takeSnapshot(_ s: String, _ c: Int) {
        undoStack.append(Snapshot(text: s, cursor: c, endsInBreak: endsInBreak))
        if undoStack.count > 300 { undoStack.removeFirst() }
        redoStack = []
    }

    private func beginChange(_ t: VimText, at position: Int? = nil) {
        guard !isChanging else { return }
        isChanging = true
        t.closeUndoGroup()
        takeSnapshot(t.text as String, position ?? (isVisual ? t.selection.location : cursor))
    }
    private func endChange(_ t: VimText) {
        guard isChanging else { return }
        isChanging = false
        t.closeUndoGroup()
        knownText = t.text as String
        if undoStack.last?.text == knownText { undoStack.removeLast() }
    }

    private func undo(_ n: Int, _ t: VimText) {
        for _ in 0..<n {
            let now = t.text as String
            isChanging = true
            let target = undoStack.popLast()
            t.undo(to: target?.text)
            isChanging = false
            if t.text as String == now { notice = .nothingToUndo; return }
            redoStack.append(Snapshot(text: now, cursor: target?.cursor ?? t.selection.location, endsInBreak: endsInBreak))
            if let target { endsInBreak = target.endsInBreak }
            place(target?.cursor ?? t.selection.location, t)
        }
    }
    private func redo(_ n: Int, _ t: VimText) {
        for _ in 0..<n {
            let now = t.text as String
            isChanging = true
            // Without a step of ours, the system's: it is where what a ⌘Z undid is.
            let target = redoStack.popLast()
            t.redo(to: target?.text)
            isChanging = false
            if t.text as String == now { notice = .nothingToRedo; return }
            undoStack.append(Snapshot(text: now, cursor: target?.cursor ?? t.selection.location, endsInBreak: endsInBreak))
            if let target { endsInBreak = target.endsInBreak }
            place(target?.cursor ?? t.selection.location, t)
        }
    }

    // MARK: Insert mode

    private func insert(at i: Int, _ t: VimText, indent: Bool = false) {
        let n = pendingOperator == nil && !isVisual ? total ?? 1 : 1
        beginChange(t, at: i)
        mode = .insert
        place(i, t)
        insertion = Insertion(before: t.text as String, at: cursor, count: n, indent: indent)
        record()
        clear()
    }

    /// The cursor left where the typing was. As in Vim, from then on it is another insertion: the
    /// count is lost, and `.` and `u` apply only to the last stretch. `edit` changes the text
    /// between the two, with a `u` of its own.
    public func resumeInsertion(_ t: VimText, after edit: () -> Void = {}) {
        guard mode == .insert, let ins = insertion else { return }
        remember(Self.inserted(from: ins.before as NSString, at: ins.at, to: knownText as NSString), ins)
        endChange(t)
        beginChange(t, at: cursor)
        edit()
        endChange(t)
        cursor = t.selection.location
        beginChange(t, at: cursor)
        knownText = t.text as String
        insertion = Insertion(before: knownText, at: cursor, isResumed: true)
    }

    private func remember(_ new: String, _ ins: Insertion) {
        if isRepeating { return }
        if !ins.isResumed { lastChange?.inserted = new
        } else if !new.isEmpty { lastChange = Change(keys: [.character("i")], count: nil, inserted: new) }
    }

    private func handleInsert(_ k: VimKey, _ t: VimText) -> Bool {
        let f = buffer(t), i = t.selection.location
        switch k {
        case .esc, .ctrl("["), .ctrl("c"): leaveInsert(t)
        case .ctrl("w"):
            let a = f.lineStart(i)
            let start = i == a ? max(0, i - 1) : max(a, insertionFloor(i), f.previousWord(i, 1, false).position)
            t.replace(NSRange(location: start, length: i - start), with: "")
        case .ctrl("u"):
            let a = max(f.lineStart(i), insertionFloor(i))
            t.replace(NSRange(location: a, length: i - a), with: "")
        default: return false
        }
        return true
    }

    /// `Ctrl-w` and `Ctrl-u` stop first where the typing started.
    private func insertionFloor(_ i: Int) -> Int { insertion.map { $0.at < i ? $0.at : 0 } ?? 0 }

    private func leaveInsert(_ t: VimText) {
        cursor = t.selection.location
        var indentColumn: Int?
        if let ins = insertion {
            let new = Self.inserted(from: ins.before as NSString, at: ins.at, to: t.text)
            remember(new, ins)
            if !new.isEmpty {
                for _ in 1..<max(1, ins.count) {
                    let command = lastChange?.keys.last
                    if command == .character("o") || command == .character("O") {
                        t.selection = NSRange(location: buffer(t).lineEnd(cursor), length: 0)
                        t.insertLineBreak()
                        cursor = t.selection.location
                    }
                    t.replace(NSRange(location: cursor, length: 0), with: new)
                    cursor += (new as NSString).length
                }
            } else if ins.indent {
                // The indent the editor added on its own doesn't stay behind on an empty line.
                let f = buffer(t), a = f.lineStart(cursor), b = f.lineEnd(cursor)
                if b > a, f.indent(cursor).utf16.count == b - a { indentColumn = f.column(b); t.replace(NSRange(location: a, length: b - a), with: ""); cursor = a }
            }
        }
        insertion = nil
        mode = .normal
        let f = buffer(t)
        place(cursor > f.lineStart(cursor) ? f.before(cursor) : cursor, t)
        // `j` and `k` continue at the level of the indent that was there.
        column = indentColumn
        endChange(t)
        clear()
    }

    /// What was typed between entering Insert mode and leaving it.
    static func inserted(from a: NSString, at i: Int, to b: NSString) -> String {
        let rest = a.length - i
        if b.length >= a.length, b.substring(to: i) == a.substring(to: i), b.substring(from: b.length - rest) == a.substring(from: i) {
            return b.substring(with: NSRange(location: i, length: b.length - rest - i))
        }
        let shorter = min(a.length, b.length)
        var p = 0, q = 0
        while p < shorter, a.character(at: p) == b.character(at: p) { p += 1 }
        while q < shorter - p, a.character(at: a.length - 1 - q) == b.character(at: b.length - 1 - q) { q += 1 }
        return b.substring(with: NSRange(location: p, length: b.length - q - p))
    }

    // MARK: repeat

    private func record() {
        guard !isRepeating else { return }
        lastChange = Change(keys: keys, count: total, inserted: nil, visual: visualExtent)
    }
    private var visualExtent: (mode: Mode, breaks: Int, rest: Int)?

    private func measureVisual(_ t: VimText) {
        guard isVisual else { visualExtent = nil; return }
        let f = buffer(t), a = min(anchor, cursor), b = max(anchor, cursor)
        var breaks = 0, j = a
        while j < b { if f.isBreak(j) { breaks += 1 }; j += 1 }
        visualExtent = (mode, breaks, column == Int.max ? Int.max : breaks == 0 ? b - a : b - f.lineStart(b))
    }

    private func repeatChange(_ n: Int?, _ t: VimText) {
        guard let r = lastChange else { return }
        clear()
        isRepeating = true
        defer { isRepeating = false }
        if let v = r.visual {
            let f = buffer(t)
            anchor = cursor
            mode = v.mode
            var end = cursor
            if v.breaks > 0 { end = f.skipLines(cursor, v.breaks) ?? f.lineStart(f.end) }
            if v.mode == .visual { end += min(v.rest, f.lineEnd(end) - end) }
            place(end, t)
        }
        count = n ?? r.count
        for k in r.keys { _ = commandLine != nil ? handleCommandLine(k, t) : command(k, t) }
        if mode == .insert {
            if let s = r.inserted, !s.isEmpty {
                let i = t.selection.location
                t.replace(NSRange(location: i, length: 0), with: s)
                t.selection = NSRange(location: i + (s as NSString).length, length: 0)
            }
            leaveInsert(t)
        }
    }

    // MARK: the bottom line: / ? :

    private func handleCommandLine(_ k: VimKey, _ t: VimText) {
        guard let l = commandLine else { return }
        if l.first != ":" { keys.append(k) }
        switch k {
        case .character(let c): commandLine = l + String(c)
        case .delete: commandLine = l.count > 1 ? String(l.dropLast()) : nil; if commandLine == nil { clear() }
        case .esc, .ctrl("["), .ctrl("c"): commandLine = nil; clear()
        case .enter:
            commandLine = nil
            let rest = String(l.dropFirst())
            if l.first == ":" { clear(); execute(rest, t); return }
            let forward = l.first == "/"
            if !rest.isEmpty { search = (rest, forward) } else if let b = search { search = (b.text, forward) }
            if let m = runSearch(forward: forward, t) { move(m, t) } else { column = nil; clear() }
        default: break
        }
    }

    private func execute(_ c: String, _ t: VimText) {
        if let n = Int(c) { move(Motion(to: buffer(t).firstNonBlank(buffer(t).line(n)), extent: .linewise), t)
        } else if c == "$" { move(Motion(to: buffer(t).firstNonBlank(buffer(t).end), extent: .linewise), t)
        } else if ["w", "wq", "x", "q", "wa", "up"].contains(c) { notice = .savesByItself
        } else if !c.isEmpty { notice = .unknownCommand(c) }
        if isVisual { mode = .normal; place(cursor, t) }
    }

    private func runSearch(forward: Bool, _ t: VimText) -> Motion? {
        guard let b = search else { notice = .noSearchYet; return nil }
        let s = t.text
        var i = cursor
        for _ in 0..<(total ?? 1) {
            let r: NSRange
            if forward {
                let start = min(s.length, buffer(t).after(i))
                let a = s.range(of: b.text, options: .literal, range: NSRange(location: start, length: s.length - start))
                r = a.location != NSNotFound ? a : s.range(of: b.text, options: .literal)
            } else {
                // Only what starts before the cursor counts.
                let stop = min(s.length, max(0, i - 1) + (i > 0 ? (b.text as NSString).length : 0))
                let a = s.range(of: b.text, options: [.literal, .backwards], range: NSRange(location: 0, length: stop))
                r = a.location != NSNotFound ? a : s.range(of: b.text, options: [.literal, .backwards])
            }
            guard r.location != NSNotFound else { notice = .notFound(b.text); return nil }
            i = r.location
        }
        return Motion(to: i, extent: .exclusive)
    }

    // MARK: Normal and visual modes

    private func command(_ k: VimKey, _ t: VimText) {
        if !isVisual { visualExtent = nil }
        if case .character(let c) = k, pendingPrefix == nil, c.isASCII, let d = c.wholeNumberValue, d > 0 || (pendingOperator == nil ? count : motionCount) != nil {
            typed.append(c)
            let n = min(99_999, ((pendingOperator == nil ? count : motionCount) ?? 0) * 10 + d)
            if pendingOperator == nil { count = n } else { motionCount = n }
            return
        }
        keys.append(k)
        if case .character(let c) = k { typed.append(c) }

        if k == .esc || k == .ctrl("[") || k == .ctrl("c") {
            if isVisual { mode = .normal; place(cursor, t) }
            return clear()
        }
        // The text `R` would overwrite with is read up to Esc, so it doesn't become a command.
        if pendingPrefix == "R" { notice = .noReplaceMode; return }
        if let p = pendingPrefix { pendingPrefix = nil; return prefixedCommand(p, k, t) }
        if let m = motion(k, t) { return move(m, t) }
        if motionFailed { motionFailed = false; return clear() }

        guard case .character(let c) = k else {
            switch k {
            case .ctrl("r"): redo(total ?? 1, t)
            case .ctrl("v"): notice = .noVisualBlock
            default: break
            }
            return clear()
        }
        if "gftFTrz\"mq@'`".contains(c) && !(c == "r" && pendingOperator != nil) { return expect(c) }
        if isVisual { return visualCommand(c, t) }
        if let op = pendingOperator {
            if op == .missing ? missingOperator?.last == c : c == op.rawValue { return operateOnLines(t) }
            if c == "i" || c == "a" { return expect(c) }
            if c == "/" || c == "?" { commandLine = String(c); return }
            return clear()
        }
        if let op = Operator(rawValue: c) {
            pendingOperator = op
            if op == .missing { missingOperator = "=" }
            return
        }
        normalCommand(c, t)
    }

    private func expect(_ c: Character) { pendingPrefix = c }

    /// An operator that doesn't exist here, on its second key. `gugu` is the same as `guu`.
    private func expectMotion(ofMissing name: String, _ t: VimText) {
        if isVisual { return refuseInVisual(name, t) }
        if pendingOperator == .missing, missingOperator == name { return operateOnLines(t) }
        guard pendingOperator == nil else { return clear() }
        pendingOperator = .missing
        missingOperator = name
    }

    private func refuseInVisual(_ name: String, _ t: VimText) {
        mode = .normal
        place(cursor, t)
        clear()
        notice = .noOperator(name)
    }

    private func wantsNotice(_ k: VimKey) -> Bool { ![.esc, .ctrl("["), .ctrl("c")].contains(k) }

    /// A motion that exists but has nowhere to go cancels the command.
    private var motionFailed = false

    private func normalCommand(_ c: Character, _ t: VimText) {
        let f = buffer(t), n = total ?? 1
        if !"vVyu:/?".contains(c) { column = nil }
        switch c {
        case "i": insert(at: cursor, t)
        case "a": insert(at: f.isEmptyLine(cursor) ? cursor : f.after(cursor), t)
        case "I": insert(at: f.lineStart(cursor) + f.indent(cursor).utf16.count, t)
        case "A": insert(at: f.lineEnd(cursor), t)
        case "o":
            beginChange(t)
            t.selection = NSRange(location: f.lineEnd(cursor), length: 0)
            t.insertLineBreak()
            insert(at: t.selection.location, t, indent: true)
        case "O":
            beginChange(t)
            let a = f.lineStart(cursor), r = f.indent(cursor)
            t.replace(NSRange(location: a, length: 0), with: r + "\n")
            insert(at: a + r.utf16.count, t, indent: true)
        case "x", "X", "s":
            let a = f.lineStart(cursor), b = f.lineEnd(cursor)
            var start = cursor, stop = cursor
            for _ in 0..<n { if c == "X" { if start > a { start = f.before(start) } } else if stop < b { stop = f.after(stop) } }
            guard start < stop || c == "s" else { return clear() }
            operate(c == "s" ? .change : .delete, NSRange(location: start, length: stop - start), linewise: false, t)
        case "D", "C":
            let end = f.lineEnd(f.skipLines(cursor, n - 1) ?? cursor)
            guard end > cursor || c == "C" else { return clear() }
            operate(c == "C" ? .change : .delete, NSRange(location: cursor, length: end - cursor), linewise: false, t)
        case "S": pendingOperator = .change; operateOnLines(t)
        case "Y": pendingOperator = .yank; operateOnLines(t)
        case "p", "P": paste(after: c == "p", n, t)
        case "J": joinLines(withoutSpace: false, t)
        case "~":
            var stop = cursor
            for _ in 0..<n where stop < f.lineEnd(cursor) { stop = f.after(stop) }
            guard stop > cursor else { return clear() }
            record(); beginChange(t)
            let r = NSRange(location: cursor, length: stop - cursor)
            t.replace(r, with: Self.toggledCase(f.s.substring(with: r)))
            place(stop, t)
            endChange(t); clear()
        case "u": undo(n, t); clear()
        case ".": let v = count; repeatChange(v, t); clear()
        case "v", "V": enterVisual(c == "v" ? .visual : .visualLine, t); clear()
        case "/", "?", ":": commandLine = String(c)
        case "R": expect(c); notice = .noReplaceMode
        default: clear()
        }
    }

    private static func toggledCase(_ s: String) -> String {
        s.map { c in c.isUppercase ? c.lowercased() : c.isLowercase && c != "ß" ? c.uppercased() : String(c) }.joined()
    }

    private func enterVisual(_ m: Mode, _ t: VimText) {
        anchor = cursor
        mode = m
        place(cursor, t)
    }

    private func visualCommand(_ c: Character, _ t: VimText) {
        let f = buffer(t), n = total ?? 1
        let a = min(anchor, cursor), b = max(anchor, cursor)
        let byLine = mode == .visualLine
        let r = byLine ? NSRange(location: f.lineStart(a), length: f.lineEnd(b) - f.lineStart(a)) : NSRange(location: a, length: f.after(b) - a)
        let wholeLines = NSRange(location: f.lineStart(a), length: f.lineEnd(b) - f.lineStart(a))
        switch c {
        case "v", "V":
            let m: Mode = c == "v" ? .visual : .visualLine
            mode = mode == m ? .normal : m
            place(cursor, t); clear()
        case "o": swap(&anchor, &cursor); place(cursor, t); clear()
        case "i", "a": expect(c)
        case "/", "?", ":": commandLine = String(c)
        case "=": refuseInVisual("=", t)
        case "d", "x": operate(.delete, r, linewise: byLine, t)
        case "D", "X": operate(.delete, wholeLines, linewise: true, t)
        case "c", "s": operate(.change, r, linewise: byLine, t)
        case "C", "S", "R": operate(.change, wholeLines, linewise: true, t)
        case "y": operate(.yank, r, linewise: byLine, t)
        case "Y": operate(.yank, wholeLines, linewise: true, t)
        case ">", "<": operate(c == ">" ? .right : .left, wholeLines, linewise: true, t)
        case "J", "g":
            measureVisual(t); record(); beginChange(t)
            var lineCount = 1, j = f.lineStart(a)
            while let k = f.nextLine(j), k <= b { lineCount += 1; j = k }
            mode = .normal
            join(start: byLine ? f.lineStart(a) : a, lines: max(2, lineCount), withoutSpace: c == "g", t)
            endChange(t); clear()
        case "~", "u", "U":
            let s = f.s.substring(with: r)
            changeVisual(r, with: c == "u" ? s.lowercased() : c == "U" ? s.uppercased() : Self.toggledCase(s), t)
        case "p", "P":
            let (text, linewise) = readRegister(t)
            let removed = f.s.substring(with: r)
            measureVisual(t); record(); beginChange(t)
            mode = .normal
            let pasted = Array(repeating: text, count: n).joined(separator: linewise ? "\n" : "")
            t.replace(r, with: !byLine && linewise ? "\n" + pasted + (f.end == 0 ? "" : "\n") : pasted)
            if c == "p", !removed.isEmpty || byLine { store(removed, linewise: byLine, yanked: false, t) }
            let g = buffer(t)
            if pasted.isEmpty, !linewise { place(r.location, t)
            } else if linewise || byLine { place(g.firstNonBlank(r.location + (!byLine && linewise ? 1 : 0)), t)
            } else { place(text.contains("\n") ? r.location : g.before(r.location + pasted.utf16.count), t) }
            endChange(t); clear()
        default: clear()
        }
    }

    private func changeVisual(_ r: NSRange, with s: String, _ t: VimText) {
        measureVisual(t); record(); beginChange(t)
        mode = .normal
        t.replace(r, with: s)
        place(r.location, t)
        column = nil
        endChange(t); clear()
    }

    private func prefixedCommand(_ p: Character, _ k: VimKey, _ t: VimText) {
        let f = buffer(t)
        if p == "r" {
            let new: String
            switch k { case .character(let c): new = String(c); case .enter: new = "\n"; default: return clear() }
            if isVisual {
                let r = t.selection
                return changeVisual(r, with: f.s.substring(with: r).map { $0 == "\n" ? "\n" : new }.joined(), t)
            }
            let n = total ?? 1
            var stop = cursor
            for _ in 0..<n { guard stop < f.lineEnd(cursor) else { return clear() }; stop = f.after(stop) }
            record(); beginChange(t)
            let indent = new == "\n" ? f.indent(cursor) : ""
            if new == "\n" {
                // Enter replaces the character with a single break, and the indent follows.
                while f.isBlank(stop) { stop += 1 }
                let kept = stop < f.lineEnd(cursor) ? indent : ""
                t.replace(NSRange(location: cursor, length: stop - cursor), with: "\n" + kept)
                place(cursor + 1 + max(0, kept.utf16.count - 1), t)
            } else {
                t.replace(NSRange(location: cursor, length: stop - cursor), with: String(repeating: new, count: n))
                place(cursor + new.utf16.count * (n - 1), t)
            }
            column = nil
            endChange(t)
            return clear()
        }
        guard case .character(let c) = k else { return clear() }
        switch p {
        case "g":
            switch c {
            case "g": move(Motion(to: f.firstNonBlank(f.line(total ?? 1)), extent: .linewise), t)
            case "e", "E":
                let e = f.previousWordEnd(cursor, total ?? 1, c == "E")
                guard e.found else { return fall(short: e.position, t) }
                move(Motion(to: e.position, extent: .inclusive), t)
            case "J" where isVisual: visualCommand("g", t)
            case "J" where pendingOperator == nil: joinLines(withoutSpace: true, t)
            case "u", "U", "~":
                if isVisual { return visualCommand(c, t) }
                expectMotion(ofMissing: "g\(c)", t)
            case "q", "w", "?": expectMotion(ofMissing: "g\(c)", t)
            default: clear()
            }
        case "f", "t", "F", "T":
            find = (c, p == "f" || p == "t", p == "t" || p == "T")
            if let m = findInLine(reversing: false, isRepeating: false, t) { move(m, t) } else { clear() }
        case "\"": requestedRegister = c
        case "i", "a":
            let i = isVisual ? max(anchor, cursor) : cursor
            guard let o = f.textObject(c, around: p == "a", at: i, count: total ?? 1) else { return clear() }
            guard o.found else {
                if isVisual, anchor == cursor { anchor = o.start }
                return fall(short: o.stop, t)
            }
            if isVisual {
                guard o.stop > o.start || o.linewise || o.last != nil else { return clear() }
                // With something already selected, the object only extends the selection.
                if anchor == cursor || "([{<)]}>bB\"'`".contains(c) { anchor = o.start }
                if o.linewise { mode = .visualLine } else if mode == .visualLine { mode = .visual }
                place(o.linewise ? o.stop : o.last ?? f.before(o.stop), t)
                return clear()
            }
            guard let op = pendingOperator else { return clear() }
            applyRange(op, o.start, o.stop, linewise: o.linewise || o.stopsAtLineStart && f.inIndent(o.start), t)
        default: notice = p == "q" || p == "@" ? .noMacros : p == "z" ? nil : .noMarks; clear()
        }
    }

    // MARK: motions

    private func findInLine(reversing: Bool, isRepeating: Bool, _ t: VimText) -> Motion? {
        guard let p = find, let target = String(p.c).utf16.first else { return nil }
        let f = buffer(t), forward = p.forward != reversing, step = forward ? 1 : -1
        let a = f.lineStart(cursor), b = f.lineEnd(cursor), n = total ?? 1
        var i = cursor
        // `;` after a `t` skips the character the cursor is already up against.
        if isRepeating, p.till, n == 1, f.at(i + step) == target { i += step }
        for _ in 0..<n {
            i += step
            while i >= a, i < b, f.at(i) != target { i += step }
            guard i >= a, i < b else { return nil }
        }
        if p.till { i -= step }
        return Motion(to: i, extent: forward ? .inclusive : .exclusive)
    }

    private func motion(_ k: VimKey, _ t: VimText) -> Motion? {
        let f = buffer(t), n = total ?? 1, i = cursor
        func vertical(_ d: Int, exact: Bool = true) -> Motion? {
            let target = f.skipLines(i, d) ?? (exact ? nil : d > 0 ? f.lineStart(f.end) : 0)
            guard let target else { motionFailed = true; return nil }
            let c = column ?? f.column(i, atTabEnd: !isVisual || cursor > anchor)
            let to = c == Int.max ? (isVisual ? f.lineEnd(target) : f.lastInLine(target)) : f.positionAt(c, inLine: target, toBreak: isVisual)
            return Motion(to: to, extent: .linewise, column: c)
        }
        func repeated(_ step: (Int) -> Int) -> Int { var j = i; for _ in 0..<n { let k = step(j); if k == j { break }; j = k }; return j }
        func byLines(_ d: Int) -> Motion? {
            guard let l = f.skipLines(i, d) else { motionFailed = true; return nil }
            return Motion(to: f.firstNonBlank(l), extent: .linewise)
        }
        switch k {
        case .down, .character("j"), .ctrl("j"), .ctrl("n"): return vertical(n)
        case .up, .character("k"), .ctrl("p"): return vertical(-n)
        case .ctrl("d"): return vertical(total ?? t.halfPage, exact: false)
        case .ctrl("u"): return vertical(-(total ?? t.halfPage), exact: false)
        case .ctrl("f"): return vertical(n * t.halfPage * 2, exact: false)
        case .ctrl("b"): return vertical(-n * t.halfPage * 2, exact: false)
        default: break
        }
        switch k {
        case .character("h"), .left, .ctrl("h"), .delete:
            let a = f.lineStart(i), crossesLines = k == .delete || k == .ctrl("h")
            // At the start of the line `h` only fails on its own: `ch` there starts writing. `l`
            // does the same on an empty line.
            guard crossesLines ? i > 0 : i > a || pendingOperator != nil else { motionFailed = true; return nil }
            return Motion(to: repeated { j in
                if crossesLines, j == f.lineStart(j), j > 0 { return pendingOperator == nil ? f.lastInLine(j - 1) : j - 1 }
                return crossesLines || j > a ? f.before(j) : j
            }, extent: .exclusive)
        case .character("l"), .right:
            let end = f.lineEnd(i), last = pendingOperator == nil && !isVisual ? f.lastInLine(i) : end
            guard i < last || pendingOperator != nil else { motionFailed = true; return nil }
            return Motion(to: repeated { $0 < last ? f.after($0) : $0 }, extent: .exclusive)
        case .character(" "):
            guard i < f.end, pendingOperator != nil || f.after(i) < f.end || f.nextLine(i) != nil else { motionFailed = true; return nil }
            return Motion(to: repeated { j in
                let k = f.after(j)
                return pendingOperator == nil && f.isBreak(k) && !f.isEmptyLine(j) && k < f.end ? k + 1 : k
            }, extent: .exclusive)
        case .character("w"), .character("W"):
            let big = k == .character("W")
            // `cw` changes only the word, without the space after it.
            if pendingOperator == .change, f.kind(i, big) != .blank {
                return Motion(to: f.wordEnd(i, n, big, staying: true).position, extent: .inclusive)
            }
            return Motion(to: f.nextWord(i, n, big, stopsAtLine: pendingOperator != nil), extent: .exclusive)
        case .character("b"), .character("B"):
            let b = f.previousWord(i, n, k == .character("B"))
            guard b.found else { fall(short: b.position, t); motionFailed = true; return nil }
            return Motion(to: b.position, extent: .exclusive)
        case .character("e"), .character("E"): return Motion(to: f.wordEnd(i, n, k == .character("E")).position, extent: .inclusive)
        case .character("0"), .home: return Motion(to: f.lineStart(i), extent: .exclusive)
        case .character("|"):
            return Motion(to: f.positionAt(n - 1, inLine: i, toBreak: isVisual), extent: .exclusive, column: n - 1)
        case .character("^"): return Motion(to: f.firstNonBlank(i), extent: .exclusive)
        case .character("$"), .end:
            guard let l = f.skipLines(i, n - 1) else { motionFailed = true; return nil }
            if pendingOperator != nil, f.isEmptyLine(l) { return Motion(to: l, extent: .exclusive) }
            return Motion(to: isVisual ? f.lineEnd(l) : f.lastInLine(l), extent: .inclusive, column: Int.max)
        case .character("_"): return byLines(n - 1)
        case .character("+"), .enter, .ctrl("m"): return byLines(n)
        case .character("-"): return byLines(-n)
        case .character("G"): return Motion(to: f.firstNonBlank(total.map(f.line) ?? f.end), extent: .linewise)
        case .character("{"), .character("}"):
            guard let j = f.paragraph(from: i, n, forward: k == .character("}")) else { motionFailed = true; return nil }
            return Motion(to: j, extent: .exclusive)
        case .character("%"):
            // With a count, the line at that percentage of the file.
            if let total {
                guard total <= 100 else { motionFailed = true; return nil }
                return Motion(to: f.firstNonBlank(f.line((total * f.lineCount + 99) / 100)), extent: .linewise)
            }
            guard let j = f.matchingPair(i) else { motionFailed = true; return nil }
            return Motion(to: j, extent: .inclusive)
        case .character(";"), .character(","):
            let m = findInLine(reversing: k == .character(","), isRepeating: true, t)
            motionFailed = m == nil
            return m
        case .character("n"), .character("N"):
            let m = runSearch(forward: (search?.forward ?? true) == (k == .character("n")), t)
            motionFailed = m == nil
            return m
        case .character("*"), .character("#"):
            guard let m = wordUnderCursor(forward: k == .character("*"), t) else { motionFailed = true; return nil }
            return m
        default: return nil
        }
    }

    /// `*` and `#`: the next time the cursor's word appears as a whole.
    private func wordUnderCursor(forward: Bool, _ t: VimText) -> Motion? {
        let f = buffer(t), b = f.lineEnd(cursor)
        var i = cursor
        while i < b, f.kind(i, false) != .word { i += 1 }
        // With no word from there to the end of the line, the run of punctuation counts.
        let symbols = i == b
        if symbols { i = cursor; while i < b, f.kind(i, true) == .blank { i += 1 } }
        guard i < b, let o = f.textObject("w", around: false, at: i, count: 1), o.found else { return nil }
        let p = f.s.substring(with: NSRange(location: o.start, length: o.stop - o.start))
        search = (p, forward)
        var hits: [Int] = [], j = 0
        while true {
            let r = f.s.range(of: p, options: .literal, range: NSRange(location: j, length: f.end - j))
            if r.location == NSNotFound { break }
            if symbols || f.kind(r.location - 1, false) != .word && f.kind(NSMaxRange(r), false) != .word { hits.append(r.location) }
            j = NSMaxRange(r)
        }
        guard let mine = hits.firstIndex(of: o.start) else { return nil }
        let n = (total ?? 1) % hits.count
        return Motion(to: hits[(mine + (forward ? n : hits.count - n)) % hits.count], extent: .exclusive)
    }

    /// The count didn't fit: Vim gives up on the command, but leaves the cursor where the search stopped.
    private func fall(short i: Int, _ t: VimText) {
        place(i, t)
        column = nil
        clear()
    }

    private func move(_ m: Motion, _ t: VimText) {
        guard let op = pendingOperator else {
            place(m.to, t)
            column = m.column
            return clear()
        }
        let f = buffer(t)
        let a = min(cursor, m.to)
        var b = max(cursor, m.to), linewise = m.extent == .linewise
        if m.extent == .inclusive { b = f.isBreak(b) ? b : f.after(b) }
        if m.extent == .exclusive, b == f.lineStart(b), a < b {
            // Stopping at the start of a line is stopping at the end of the previous one.
            b -= 1
            if f.inIndent(a) { linewise = true }
        }
        if op == .yank, m.extent == .linewise {
            // Copying lines downward leaves the cursor where it is.
            let origin = m.to < cursor ? m.to : cursor
            applyRange(op, a, b, linewise: true, t)
            return place(origin, t)
        }
        guard a < b || linewise || op == .change else { return clear() }
        applyRange(op, a, b, linewise: linewise, t)
    }

    /// From `a` up to before `b`, or the whole lines it passes through.
    private func applyRange(_ op: Operator, _ a: Int, _ b: Int, linewise: Bool, _ t: VimText) {
        let f = buffer(t)
        var linewise = linewise || op == .right || op == .left
        // A `d` across several lines, with nothing before or after, takes the lines too.
        if op == .delete, !linewise, f.inIndent(a), f.lineEnd(a) < b {
            var j = b
            while f.isBlank(j) { j += 1 }
            if j == f.lineEnd(b) { linewise = true }
        }
        let start = linewise ? f.lineStart(a) : a, stop = linewise ? f.lineEnd(b) : b
        operate(op, NSRange(location: start, length: stop - start), linewise: linewise, returningTo: a, t)
    }

    // MARK: operators

    private func operateOnLines(_ t: VimText) {
        guard let op = pendingOperator else { return }
        let f = buffer(t), n = total ?? 1
        guard let end = f.skipLines(cursor, n - 1) else { return clear() }
        let a = f.lineStart(cursor), origin = cursor
        operate(op, NSRange(location: a, length: f.lineEnd(end) - a), linewise: true, returningTo: end == a ? min(cursor, f.firstNonBlank(a)) : cursor, t)
        if op == .yank { place(origin, t) }
    }

    /// `r` never includes the final break: with `linewise`, it goes along.
    private func operate(_ op: Operator, _ r: NSRange, linewise: Bool, returningTo origin: Int? = nil, _ t: VimText) {
        if op == .missing { return clear() }
        let f = buffer(t), n = total ?? 1, wasVisual = isVisual
        // Where `u` will leave the cursor.
        let origin = origin ?? r.location
        measureVisual(t)
        if op != .yank { record() }
        let s = f.s.substring(with: r)
        switch op {
        case .yank:
            store(s, linewise: linewise, yanked: true, t)
            mode = .normal
            place(r.location, t)
        case .delete:
            beginChange(t, at: origin)
            if r.length > 0 || linewise && f.end > 0 { store(s, linewise: linewise, yanked: false, t) }
            mode = .normal
            if linewise {
                var target = r
                if NSMaxRange(r) < f.end { target.length += 1 } else if r.location > 0 { target.location -= 1; target.length += 1 }
                t.replace(target, with: "")
                let g = buffer(t)
                place(g.firstNonBlank(min(r.location, g.end)), t)
            } else {
                t.replace(r, with: "")
                place(r.location, t)
            }
            endChange(t)
        case .change:
            beginChange(t, at: origin)
            if r.length > 0 || linewise && f.end > 0 { store(s, linewise: linewise, yanked: false, t) }
            let indent = linewise ? f.indent(r.location) : ""
            mode = .normal
            if s != indent || !linewise { t.replace(r, with: indent) }
            pendingOperator = .change
            return insert(at: r.location + indent.utf16.count, t, indent: linewise)
        case .right, .left:
            beginChange(t, at: origin)
            mode = .normal
            t.shift(r, levels: (wasVisual ? n : 1) * (op == .right ? 1 : -1))
            let g = buffer(t)
            place(g.firstNonBlank(r.location), t)
            endChange(t)
        case .missing: break
        }
        column = nil
        clear()
    }

    // MARK: registers, put and join

    private func store(_ s: String, linewise: Bool, yanked: Bool, _ t: VimText) {
        if requestedRegister == "_" { return }
        register.text = s
        register.linewise = linewise
        // Yanking also goes to ⌘V; deleting doesn't, so an `x` doesn't spoil what was there.
        if yanked || requestedRegister == "+" || requestedRegister == "*" { t.clipboard = linewise ? s + "\n" : s }
    }
    private func readRegister(_ t: VimText) -> (String, Bool) {
        guard requestedRegister == "+" || requestedRegister == "*" else { return (register.text, register.linewise) }
        let s = t.clipboard ?? ""
        return s.hasSuffix("\n") ? (String(s.dropLast()), true) : (s, false)
    }

    private func paste(after: Bool, _ n: Int, _ t: VimText) {
        let (s, linewise) = readRegister(t), f = buffer(t)
        guard !s.isEmpty || linewise else { return clear() }
        record(); beginChange(t)
        if linewise {
            let block = Array(repeating: s, count: n).joined(separator: "\n")
            let i = after ? f.lineEnd(cursor) : f.lineStart(cursor)
            t.replace(NSRange(location: i, length: 0), with: after ? "\n" + block : block + "\n")
            place(buffer(t).firstNonBlank(after ? i + 1 : i), t)
        } else {
            let i = after && !f.isEmptyLine(cursor) ? f.after(cursor) : cursor
            let block = String(repeating: s, count: n)
            t.replace(NSRange(location: i, length: 0), with: block)
            place(s.contains("\n") ? i : buffer(t).before(i + block.utf16.count), t)
        }
        column = nil
        endChange(t); clear()
    }

    private func joinLines(withoutSpace: Bool, _ t: VimText) {
        let n = total ?? 1, f = buffer(t)
        guard f.nextLine(cursor) != nil else {
            if n > 2 { place(f.lineStart(cursor), t) }
            return clear()
        }
        record(); beginChange(t)
        join(start: cursor, lines: max(2, n), withoutSpace: withoutSpace, t)
        endChange(t); clear()
    }

    private func join(start i: Int, lines n: Int, withoutSpace glued: Bool, _ t: VimText) {
        cursor = i
        for _ in 1..<n {
            let f = buffer(t), end = f.lineEnd(cursor)
            guard end < f.end else { break }
            var j = end + 1
            while !glued, f.isBlank(j) { j += 1 }
            let withoutSpace = glued || end == f.lineStart(cursor) || f.isBlank(end - 1) || f.at(j) == 41 || j == f.lineEnd(j)
            t.replace(NSRange(location: end, length: j - end), with: withoutSpace ? "" : " ")
            cursor = end
        }
        place(cursor, t)
        column = nil
    }
}
