import LearnCore
import LearnUI
import SwiftUI

enum GrepFigures: String, FigureGroup {
    case options = "grep-options"
    case context = "context-window"

    var body: some View {
        switch self {
        case .options: GrepOptionsFigure()
        case .context: ContextFigure()
        }
    }
}

/// The course's `app.log`. The test compares it with the file.
nonisolated enum LogSample {
    static let lines = [
        "2026-12-12 08:00:01 INFO server started on port 8080",
        "2026-12-12 08:00:02 INFO connected to database orders",
        "2026-12-12 08:03:17 INFO user=ana action=login took=120ms",
        "2026-12-12 08:04:55 WARN user=bruno action=login took=1830ms slow response",
        "2026-12-12 08:05:10 INFO user=ana action=search took=95ms",
        "2026-12-12 08:07:42 ERROR user=carla action=checkout took=3021ms payment gateway timeout",
        "2026-12-12 08:08:03 INFO user=carla action=checkout took=410ms",
        "2026-12-12 08:12:30 INFO user=davi action=login took=133ms",
        "2026-12-12 08:15:00 WARN disk usage at 81%",
        "2026-12-12 08:16:21 INFO user=bruno action=search took=88ms",
        "2026-12-12 08:20:45 ERROR user=davi action=upload took=52ms file too large",
        "2026-12-12 08:22:09 INFO user=ana action=logout took=12ms",
        "2026-12-12 08:30:00 WARN disk usage at 86%",
        "2026-12-12 08:31:14 INFO user=eva action=login took=140ms",
        "2026-12-12 08:33:58 INFO user=eva action=checkout took=502ms",
        "2026-12-12 08:40:26 ERROR user=bruno action=checkout took=3005ms payment gateway timeout",
        "2026-12-12 08:41:02 INFO user=bruno action=checkout took=455ms",
        "2026-12-12 08:45:00 WARN disk usage at 91%",
        "2026-12-12 08:47:33 INFO user=davi action=search took=101ms",
        "2026-12-12 08:52:18 ERROR database orders connection lost",
        "2026-12-12 08:52:19 INFO reconnected to database orders",
        "2026-12-12 08:58:40 INFO user=eva action=logout took=10ms",
        "2026-12-12 09:00:00 INFO server stopping",
    ]
}

// MARK: The options

/// `grep` with a basic-syntax pattern and the figure's options. What the drawing can't read becomes
/// a `problem`, never an answer. The test runs the Mac's `grep` with many patterns.
nonisolated struct GrepSketch: Sendable {
    struct Option: OptionSet, Hashable, Sendable {
        let rawValue: Int
        static let ignoreCase = Option(rawValue: 1), invert = Option(rawValue: 2), number = Option(rawValue: 4)
        static let only = Option(rawValue: 8), count = Option(rawValue: 16), word = Option(rawValue: 32)
        static let all: [(Option, Character)] = [(.ignoreCase, "i"), (.invert, "v"), (.number, "n"), (.only, "o"), (.count, "c"), (.word, "w")]
    }

    enum Problem: Sendable, Equatable {
        /// `grep` rejects the pattern and exits with 2: a list that doesn't close or a leftover `\`.
        case brokenList, looseBackslash
        /// Starts with a hyphen: `grep` reads it as options.
        case option
        /// Works in `grep`, but this drawing doesn't know it.
        case beyond(String)
        /// `-w` with something that isn't plain text.
        case wordAndPattern
    }

    let pattern: String
    let options: Option
    let lines: [String]
    let problem: Problem?
    /// The snippets found in each line, counted in characters. An empty snippet selects the line
    /// and doesn't show.
    let hits: [[Range<Int>]]
    private let matched: [Bool]

    init(_ pattern: String, _ options: Option, lines: [String]) {
        self.pattern = pattern
        self.options = options
        self.lines = lines
        problem = Self.problem(pattern, options)
        let found: [[Range<Int>]]
        if problem != nil {
            found = lines.map { _ in [] }
        } else if Self.isPlain(pattern) {
            found = lines.map { Self.find(pattern, in: Array($0), options) }
        } else {
            var regex = RegexSketch(pattern, extended: false)
            regex.foldsCase = options.contains(.ignoreCase)
            found = lines.map(regex.matches)
        }
        matched = found.map { !$0.isEmpty }
        hits = found.map { $0.filter { !$0.isEmpty } }
    }

    private static func isPlain(_ pattern: String) -> Bool { !pattern.contains { ".*[]^$\\".contains($0) } }

    private static func problem(_ pattern: String, _ options: Option) -> Problem? {
        if pattern.hasPrefix("-") { return .option }
        if pattern.contains("'") { return .beyond("'") }
        if isPlain(pattern) { return nil }
        // Outside lists, only these escapes mean "this character itself". `\+`, `\|` and `\b`
        // belong to macOS `grep`.
        var chars = Array(pattern)[...]
        while let char = chars.popFirst() {
            if char == "\\" {
                guard let next = chars.popFirst() else { return .looseBackslash }
                if !".*[]^$\\/".contains(next) { return .beyond("\\\(next)") }
            } else if char == "[" {
                if chars.first == "^" { chars.removeFirst() }
                var first = true, closed = false
                while !closed, let inside = chars.popFirst() {
                    if inside == "[", let kind = chars.first, ".=:".contains(kind) {
                        guard kind == ":" else { return .beyond("[\(kind)") }
                        guard let end = chars.dropFirst().firstIndex(of: ":"), end + 1 < chars.endIndex, chars[end + 1] == "]" else { return .brokenList }
                        chars = chars[(end + 2)...]
                    } else {
                        closed = inside == "]" && !first
                    }
                    first = false
                }
                if !closed { return .brokenList }
            }
        }
        switch RegexSketch(pattern, extended: false).problem {
        case nil: return options.contains(.word) ? .wordAndPattern : nil
        case .openBracket: return .brokenList
        case .nothingToRepeat: return .beyond("**")
        default: return .beyond(pattern)
        }
    }

    var flags: String {
        let letters = Option.all.filter { options.contains($0.0) }.map { String($0.1) }.joined()
        return letters.isEmpty ? "" : "-\(letters) "
    }

    var command: String { "grep \(flags)'\(pattern)' app.log" }

    /// Whether the line is one of those `grep` selects.
    func picks(_ index: Int) -> Bool { problem == nil && matched[index] != options.contains(.invert) }
    var picked: Int { lines.indices.filter(picks).count }
    /// Nil if the drawing doesn't know.
    var status: Int? {
        switch problem {
        case nil: picked > 0 ? 0 : 1
        case .brokenList, .looseBackslash: 2
        default: nil
        }
    }

    var output: [String] {
        if problem != nil { return [] }
        if options.contains(.count) { return ["\(picked)"] }
        return lines.indices.filter(picks).flatMap { index -> [String] in
            let number = options.contains(.number) ? "\(index + 1):" : ""
            // With `-v` there's no snippet: macOS `grep` prints the line.
            guard options.contains(.only), !options.contains(.invert) else { return [number + lines[index]] }
            let chars = Array(lines[index])
            return hits[index].map { number + String(chars[$0]) }
        }
    }

    private static func find(_ pattern: String, in line: [Character], _ options: Option) -> [Range<Int>] {
        guard !pattern.isEmpty else { return [] }
        let fold = { (char: Character) in options.contains(.ignoreCase) ? Character(char.lowercased()) : char }
        let wanted = pattern.map(fold), text = line.map(fold)
        var found: [Range<Int>] = [], at = 0
        while at + wanted.count <= text.count {
            let end = at + wanted.count
            let whole = !options.contains(.word) || ((at == 0 || !isWord(line[at - 1])) && (end == line.count || !isWord(line[end])))
            if Array(text[at..<end]) == wanted, whole {
                found.append(at..<end)
                at = end
            } else {
                at += 1
            }
        }
        return found
    }

    private static func isWord(_ char: Character) -> Bool { char.isLetter || char.isNumber || char == "_" }

    static let patterns = ["ERROR", "user=ana", "on", "error", "DEBUG"]
}

private struct GrepOptionsFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @State private var pattern = GrepSketch.patterns[2]
    @State private var typed = ""
    @State private var options: GrepSketch.Option = []

    private static let rows = 9

    var body: some View {
        let sketch = GrepSketch(typed.isEmpty ? pattern : typed, options, lines: Array(LogSample.lines.prefix(Self.rows)))
        VStack(spacing: 14) {
            FlowLayout(spacing: 10) {
                FigurePicker(label: lang.t("Pattern", "Padrão"), selection: Binding { typed.isEmpty ? pattern : "" } set: { pattern = $0; typed = "" },
                             options: GrepSketch.patterns.map { ($0, $0) } + (typed.isEmpty ? [] : [("", lang.t("yours", "o seu"))]))
                LimitedField($typed, upTo: .characters(16)) {
                    TextField(lang.t("or type a pattern", "ou digite um padrão"), text: $0)
                        .accessibilityLabel(lang.t("or type a pattern", "ou digite um padrão"))
                        .textFieldStyle(.roundedBorder)
                        .font(Theme.scaled(12, scale: scale, maxFactor: 1.4, design: .monospaced))
                        .autocorrectionDisabled()
                }
                .frame(width: 150 * scale.figureScale)
            }
            FlowLayout(spacing: 6) {
                ForEach(GrepSketch.Option.all, id: \.1) { option, letter in
                    ToolOption("-\(letter)", Binding { options.contains(option) } set: { on in
                        if on { options.insert(option) } else { options.remove(option) }
                    })
                }
            }
            ToolCommand(sketch.command)
            MeasuredWidth { width in
                VStack(alignment: .leading, spacing: 1) {
                    ToolLabel(lang.t("the first 9 lines of app.log", "as 9 primeiras linhas de app.log"))
                        .padding(.bottom, 4)
                    ForEach(sketch.lines.indices, id: \.self) { row($0, sketch, width) }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            ToolOutput(lang.t("what grep prints", "o que o grep imprime"), sketch.output, rows: Self.rows, status: sketch.status)
            FigureNote(sketch.problem.map(words) ?? note(sketch), color: sketch.problem == nil ? Theme.secondary : Theme.warn, reserving: [String(repeating: "a", count: 150)], lines: .center)
                .frame(maxWidth: 560)
        }
        .glides(options)
        .glides(sketch.pattern)
    }

    private func row(_ index: Int, _ sketch: GrepSketch, _ width: CGFloat) -> some View {
        let picks = sketch.picks(index), unit = scale.figureScale
        let marks = sketch.hits[index].enumerated().map { TextRail.Mark(id: $0, range: $1, tint: ToolInk.hit) }
        return HStack(spacing: 6) {
            Image(systemName: picks ? "arrow.right.circle.fill" : "circle")
                .font(Theme.scaled(10, scale: scale, maxFactor: 1.4))
                .foregroundStyle(picks ? ToolInk.goesOut : Theme.tertiary.opacity(0.5))
                .frame(width: 13 * unit)
                .accessibilityLabel(picks ? lang.t("comes out", "sai") : lang.t("stays", "não sai"))
            ToolText("\(index + 1)", options.contains(.number) && picks ? Theme.text : Theme.tertiary, size: 10.5)
            TextRail(sketch.lines[index], marks: marks, width: width - 34 * unit, size: 11, clips: true)
                .opacity(picks ? 1 : 0.5)
        }
        .accessibilityElement(children: .combine)
    }

    private func words(_ problem: GrepSketch.Problem) -> String {
        switch problem {
        case .brokenList: lang.t("`grep` refuses this pattern: the `[` has no `]`, or a range runs backwards. Nothing is searched, and the status is 2. To find a real `[`, write `\\[`.", "O `grep` recusa este padrão: o `[` está sem o `]`, ou uma faixa está ao contrário. Nada é procurado, e o código é 2. Para achar um `[` de verdade, escreva `\\[`.")
        case .looseBackslash: lang.t("`grep` refuses this pattern: the last `\\` has nothing after it. The status is 2. To find a real `\\`, write `\\\\`.", "O `grep` recusa este padrão: não há nada depois da última `\\`. O código é 2. Para achar uma `\\` de verdade, escreva `\\\\`.")
        case .option: lang.t("A pattern that starts with `-` is read as options. In the terminal, put `-e` before it. This drawing does not search for it.", "Um padrão que começa com `-` é lido como opções. No terminal, ponha `-e` antes dele. Este desenho não o procura.")
        case .beyond(let piece): lang.t("This drawing does not know `\(piece)`. It knows text, `.`, `*`, `[ ]`, `^` and `$`. Try the line in the Playground.", "Este desenho não conhece `\(piece)`. Ele conhece texto, `.`, `*`, `[ ]`, `^` e `$`. Experimente a linha no Rascunho.")
        case .wordAndPattern: lang.t("This drawing uses `-w` only with plain text. Turn it off, or try the line in the Playground.", "Este desenho só usa o `-w` com texto simples. Desligue-o, ou experimente a linha no Rascunho.")
        }
    }

    private func note(_ sketch: GrepSketch) -> String {
        let has = { (option: GrepSketch.Option) in options.contains(option) }
        if has(.count), sketch.picked == 0 { return lang.t("`0` was printed, and the status is still 1: `-c` answers how many, the status answers whether there was any.", "Saiu `0`, e mesmo assim o código é 1: o `-c` diz quantas, e o código diz se houve alguma.") }
        if has(.count), has(.invert) { return lang.t("`-v` chooses the lines first, and `-c` counts the chosen ones: here, the ones without the text.", "Primeiro o `-v` escolhe as linhas, depois o `-c` conta as escolhidas: aqui, as que não têm o texto.") }
        if has(.count) { return lang.t("`-c` counts lines, not matches. A line lit in two places counts once.", "O `-c` conta linhas, e não trechos. Uma linha acesa em dois lugares conta uma vez.") }
        if has(.only), has(.invert) { return lang.t("A line without the text has no stretch for `-o` to show. The Mac's `grep` ignores the `-o` and prints the whole line.", "Uma linha sem o texto não tem trecho para o `-o` mostrar. O `grep` do Mac ignora o `-o` e imprime a linha inteira.") }
        if has(.only), sketch.output.isEmpty, sketch.picked > 0 { return lang.t("The pattern accepts nothing at all, so every line matches. But the stretches are empty, and `-o` has nothing to print.", "O padrão aceita até nada, então toda linha casa. Mas os trechos são vazios, e o `-o` não tem o que imprimir.") }
        if sketch.picked == 0 { return lang.t("No line was chosen: nothing comes out, and the status is 1.", "Nenhuma linha foi escolhida: não sai nada, e o código é 1.") }
        if has(.only) { return lang.t("`-o` changes **what** comes out: only the stretch that matched, one per line of output.", "O `-o` muda **o que** sai: só o trecho que casou, um por linha de saída.") }
        if has(.invert) { return lang.t("`-v` changes **which** lines come out: the ones where nothing matched.", "O `-v` muda **quais** linhas saem: as que não casaram em lugar nenhum.") }
        if has(.word) { return lang.t("With `-w`, the stretch can't touch a letter, a digit or a `_` on either side.", "Com o `-w`, o trecho não pode encostar numa letra, num dígito nem num `_`, de nenhum lado.") }
        if has(.ignoreCase) { return lang.t("With `-i`, capitals and small letters are the same letter.", "Com o `-i`, maiúscula e minúscula são a mesma letra.") }
        if has(.number) { return lang.t("`-n` puts the line's number in the file in front, and a colon.", "O `-n` põe na frente o número da linha no arquivo e dois-pontos.") }
        return lang.t("The whole line comes out, however small the stretch that matched. Turn the options on one by one.", "Sai a linha inteira, por menor que seja o trecho que casou. Ligue as opções uma a uma.")
    }
}

// MARK: The context

/// The `-B` and `-A` windows around the matched lines. The test compares with `grep -n`.
nonisolated struct ContextSketch: Sendable {
    let count: Int
    /// The lines that matched, counting from 1.
    let hits: [Int]
    let before: Int
    let after: Int

    static let hits = LogSample.lines.indices.filter { LogSample.lines[$0].contains("ERROR") }.map { $0 + 1 }

    init(before: Int, after: Int) {
        count = LogSample.lines.count
        hits = Self.hits
        self.before = before
        self.after = after
    }

    func window(_ hit: Int) -> ClosedRange<Int> { max(hit - before, 1)...min(hit + after, count) }
    func shows(_ line: Int) -> Bool { hits.contains { window($0).contains(line) } }

    /// The spans that come out: windows that touch become one.
    var groups: [ClosedRange<Int>] {
        hits.map(window).reduce(into: []) { all, next in
            if let last = all.last, next.lowerBound <= last.upperBound + 1 { all[all.count - 1] = last.lowerBound...max(last.upperBound, next.upperBound) } else { all.append(next) }
        }
    }

    /// What `grep -n` prints at the start of each line: the number, with `:` on the one that
    /// matched and `-` on the neighbors. Without `-A` or `-B`, there is no separator.
    var output: [String] {
        let parts = groups.map { group in group.map { "\($0)\(hits.contains($0) ? ":" : "-")" } }
        return before + after == 0 ? parts.flatMap(\.self) : Array(parts.joined(separator: ["--"]))
    }
}

private struct ContextFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @State private var before = 1
    @State private var after = 1

    var body: some View {
        let sketch = ContextSketch(before: before, after: after)
        let command = "grep" + (before > 0 ? " -B\(before)" : "") + (after > 0 ? " -A\(after)" : "") + " ERROR app.log"
        VStack(spacing: 14) {
            ToolCommand(command)
            FlowLayout(spacing: 22) {
                slider("-B", lang.t("before", "antes"), $before)
                slider("-A", lang.t("after", "depois"), $after)
            }
            VStack(spacing: 6) {
                ToolLabel(lang.t("app.log, without the date at the start", "app.log, sem a data do começo"))
                MeasuredWidth { width in list(sketch, width: min(width, 620 * scale.figureScale)) }
            }
            FigureNote(note(sketch), reserving: [String(repeating: "a", count: 150)], lines: .center)
                .frame(maxWidth: 560)
        }
        .glides(before)
        .glides(after)
    }

    private func slider(_ flag: String, _ name: String, _ value: Binding<Int>) -> some View {
        HStack(spacing: 8) {
            ToolText("\(flag) \(value.wrappedValue)", ToolInk.argument, size: 13, weight: .semibold)
            Slider(value: Binding { Double(value.wrappedValue) } set: { value.wrappedValue = Int($0.rounded()) }, in: 0...4, step: 1)
                .labelsHidden()
                .figureControls()
                .frame(width: 110)
                .accessibilityLabel("\(flag), \(name)")
                .accessibilityValue("\(value.wrappedValue)")
            ToolLabel(name).fixedSize()
        }
    }

    private func list(_ sketch: ContextSketch, width: CGFloat) -> some View {
        let unit = scale.figureScale, row = 17 * unit, gutter = 46 * unit
        let y = { (line: Int) in row * CGFloat(line - 1) }
        return SpotBoard(width, row * CGFloat(sketch.count)) {
            ForEach(sketch.groups.indices, id: \.self) { index in
                let group = sketch.groups[index]
                Color.clear.toolBox(ToolInk.goesOut, lit: false)
                    .spot(CGRect(x: gutter - 3, y: y(group.lowerBound) + 1, width: width - gutter + 3, height: row * CGFloat(group.count) - 2))
            }
            // One window per matched line, on two tracks: that way you see when two overlap.
            ForEach(Array(sketch.hits.enumerated()), id: \.element) { index, hit in
                let window = sketch.window(hit)
                WindowBracket(focus: CGFloat(hit - window.lowerBound) + 0.5, count: CGFloat(window.count))
                    .stroke(ToolInk.hit, style: StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))
                    .spot(CGRect(x: index.isMultiple(of: 2) ? 4 * unit : 18 * unit, y: y(window.lowerBound) + 3, width: index.isMultiple(of: 2) ? 32 * unit : 18 * unit, height: row * CGFloat(window.count) - 6))
            }
            ForEach(1...sketch.count, id: \.self) { line in
                let hit = sketch.hits.contains(line), shown = sketch.shows(line)
                HStack(spacing: 7) {
                    ToolText("\(line)", shown ? Theme.text : Theme.tertiary, size: 10.5).frame(width: 18 * unit, alignment: .trailing)
                    TextRail(String(LogSample.lines[line - 1].dropFirst(11)), marks: hit ? [.init(id: 0, range: 9..<14, tint: ToolInk.hit)] : [], width: width - gutter - (shown ? 34 : 66) * unit, size: 10.5, clips: true)
                        .opacity(shown ? 1 : 0.45)
                }
                .spot(gutter, y(line) + row / 2, .leading)
            }
            if sketch.before + sketch.after > 0 {
                ForEach(Array(zip(sketch.groups, sketch.groups.dropFirst()).enumerated()), id: \.offset) { _, pair in
                    ToolText("--", ToolInk.goesOut, size: 12, weight: .bold)
                        .padding(.horizontal, 6)
                        .background(Theme.panel, in: Capsule())
                        .overlay(Capsule().strokeBorder(ToolInk.goesOut.opacity(0.6)))
                        .spot(width - 6, (y(pair.0.upperBound + 1) + y(pair.1.lowerBound)) / 2, .trailing)
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(lang.t("Lines printed: ", "Linhas impressas: ") + sketch.groups.map { "\($0.lowerBound)–\($0.upperBound)" }.joined(separator: ", "))
    }

    private func note(_ sketch: ContextSketch) -> String {
        let lines = sketch.groups.reduce(0) { $0 + $1.count }
        if sketch.before + sketch.after == 0 { return lang.t("With no context, only the four lines with ERROR come out, and no separator.", "Sem contexto, saem só as quatro linhas com ERROR, e nenhum separador.") }
        let total = lang.t("**\(lines) lines** come out", "Saem **\(lines) linhas**")
        switch sketch.groups.count {
        case 1: return lang.t("\(total) in one stretch. All the windows touch, so there is nothing to separate, and a line in two windows is printed once.", "\(total), num trecho só. As janelas todas se encostam: não há o que separar, e uma linha que está em duas janelas sai uma vez.")
        case 4: return lang.t("\(total) in 4 stretches, with a `--` where lines were skipped. No window touches another.", "\(total) em 4 trechos, com um `--` onde linhas foram puladas. Nenhuma janela encosta na outra.")
        default: return lang.t("\(total) in \(sketch.groups.count) stretches. Where two windows touch, the `--` between them disappears.", "\(total) em \(sketch.groups.count) trechos. Onde duas janelas se encostam, o `--` entre elas some.")
        }
    }
}

/// A bracket around a window's lines, with the tip on the matched line.
private struct WindowBracket: Shape {
    var focus: CGFloat
    var count: CGFloat

    var animatableData: AnimatablePair<CGFloat, CGFloat> {
        get { AnimatablePair(focus, count) }
        set { focus = newValue.first; count = newValue.second }
    }

    func path(in rect: CGRect) -> Path {
        Path { path in
            let x = rect.minX + 2, right = rect.maxX, y = rect.minY + rect.height * focus / max(count, 1)
            path.move(to: CGPoint(x: x + 5, y: rect.minY))
            path.addLine(to: CGPoint(x: x, y: rect.minY + 3))
            path.addLine(to: CGPoint(x: x, y: rect.maxY - 3))
            path.addLine(to: CGPoint(x: x + 5, y: rect.maxY))
            path.move(to: CGPoint(x: x, y: y))
            path.addLine(to: CGPoint(x: right, y: y))
        }
    }
}
