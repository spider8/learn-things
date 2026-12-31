import EditorCore
import LearnCore
import LearnUI
import SwiftUI

// Part 2, the modes reading: the state machine, the desired column, the six entries into Insert
// mode and the modem.

enum ModeFigure: String, FigureGroup {
    case repaintBudget = "repaint-budget", modeMachine = "mode-machine", insertEntries = "insert-entries", wantedColumn = "wanted-column"

    var body: some View {
        switch self {
        case .repaintBudget: RepaintBudgetFigure()
        case .modeMachine: ModeMachineFigure()
        case .insertEntries: InsertEntriesFigure()
        case .wantedColumn: WantedColumnFigure()
        }
    }
}

// MARK: - mode-machine

/// The editor's four states, the key that leads from one to another, and what each key means now.
private struct ModeMachineFigure: View {
    @Environment(\.appLanguage) private var lang
    @State private var machine = ModeSketch()

    private static let size = CGSize(width: 356, height: 238)
    /// The text fits in the small screen: after that Insert mode doesn't accept more letters.
    private static let columns = 26

    private typealias State_ = ModeSketch.State

    var body: some View {
        VStack(spacing: 14) {
            TerminalRows(rows: [String(machine.line), "~", status], cursor: cursor, inserting: machine.state == .insert || machine.state == .command, columns: Self.columns)
            NodeStage(size: Self.size, growth: 1.3, spoken: spoken) { zoom in
                roads(zoom)
                ForEach(State_.allCases, id: \.self) { card($0, zoom) }
            }
            TileGrid(minimum: 63) {
                ForEach(ModeSketch.keys, id: \.self) { key in
                    KeyButton(key: key, meaning: name(machine.meaning(key), key: key)) { machine.press(key) }
                        .frame(maxWidth: .infinity)
                        .disabled(!allowed(key))
                }
            }
            FigureNote(note, reserving: [longest], lines: .center).frame(maxWidth: 560)
            Button { machine = ModeSketch() } label: { Label(lang.t("Restart", "Recomeçar"), systemImage: "arrow.counterclockwise") }
                .figureControls()
                .disabled(machine.last == nil)
        }
        .motionSafeAnimation(.snappy, value: machine)
    }

    private func allowed(_ key: String) -> Bool {
        if key == "<CR>" { return machine.state == .command }
        return machine.meaning(key) != .letter || (machine.state == .insert ? machine.line.count : machine.typed.count + 1) < Self.columns - 1
    }

    // Vim's bottom line: the mode, the ex command or the pending keys.
    private var status: String {
        switch machine.state {
        case .normal: ""
        case .waiting: machine.pending
        case .insert: lang.t("-- INSERT --", "-- INSERÇÃO --")
        case .command: ":" + machine.typed
        }
    }

    private var cursor: TextPos {
        machine.state == .command ? TextPos(2, machine.typed.count + 1) : TextPos(0, machine.column)
    }

    // MARK: the scene

    private struct Road: Hashable {
        let from: State_, to: State_
        let label: String
        let start: CGPoint, end: CGPoint, tag: CGPoint
        /// The label, measured by its letters: they all have the same width.
        var box: CGRect {
            let width = CGFloat(label.count) * 6.8 + 12
            return CGRect(x: tag.x - width / 2, y: tag.y - 8.5, width: width, height: 17)
        }
    }

    private static func frame(_ state: State_) -> CGRect {
        switch state {
        case .normal: CGRect(x: 54, y: 0, width: 248, height: 46)
        case .waiting: CGRect(x: 0, y: 152, width: 108, height: 54)
        case .insert: CGRect(x: 117, y: 152, width: 108, height: 54)
        case .command: CGRect(x: 234, y: 152, width: 122, height: 54)
        }
    }

    private static let roads: [Road] = [
        Road(from: .normal, to: .waiting, label: "d c", start: CGPoint(x: 84, y: 46), end: CGPoint(x: 28, y: 152), tag: CGPoint(x: 62, y: 84)),
        Road(from: .waiting, to: .normal, label: "dw diw dd", start: CGPoint(x: 80, y: 152), end: CGPoint(x: 120, y: 46), tag: CGPoint(x: 94, y: 114)),
        Road(from: .normal, to: .insert, label: "i a", start: CGPoint(x: 156, y: 46), end: CGPoint(x: 156, y: 152), tag: CGPoint(x: 156, y: 84)),
        Road(from: .insert, to: .normal, label: "<Esc>", start: CGPoint(x: 188, y: 152), end: CGPoint(x: 188, y: 46), tag: CGPoint(x: 188, y: 114)),
        Road(from: .normal, to: .command, label: ":", start: CGPoint(x: 236, y: 46), end: CGPoint(x: 272, y: 152), tag: CGPoint(x: 251, y: 84)),
        Road(from: .command, to: .normal, label: "<CR> <Esc>", start: CGPoint(x: 322, y: 152), end: CGPoint(x: 272, y: 46), tag: CGPoint(x: 301, y: 114)),
        Road(from: .waiting, to: .insert, label: "cw ciw cc", start: CGPoint(x: 54, y: 206), end: CGPoint(x: 171, y: 206), tag: CGPoint(x: 112.5, y: 227)),
    ]

    private func lit(_ road: Road) -> Bool { machine.last?.from == road.from && machine.state == road.to }

    /// The paths, with a hole where each label sits: the line doesn't run under the text.
    private func roads(_ zoom: CGFloat) -> some View {
        let at = { (p: CGPoint) in CGPoint(x: p.x * zoom, y: p.y * zoom) }
        let boxes = Self.roads.map { $0.box.applying(CGAffineTransform(scaleX: zoom, y: zoom)) }
        return ZStack(alignment: .topLeading) {
            ForEach(Self.roads, id: \.self) { road in
                RoadShape(from: at(road.start), to: at(road.end), sag: road.start.y == road.end.y ? 28 * zoom : 0)
                    .stroke(lit(road) ? FigureInk.verb : Theme.tertiary, style: StrokeStyle(lineWidth: lit(road) ? 2.2 : 1.2, lineCap: .round, lineJoin: .round))
                    .clipShape(Holes(boxes: boxes), style: FillStyle(eoFill: true))
            }
            ForEach(Array(zip(Self.roads, boxes)), id: \.0) { road, box in
                Text(verbatim: road.label)
                    .font(NodeStage<EmptyView>.font(11, zoom, weight: lit(road) ? .bold : .medium, mono: true))
                    .foregroundStyle(lit(road) ? FigureInk.verb : Theme.text)
                    .fixedSize()
                    .frame(width: box.width, height: box.height)
                    .background(Theme.fill, in: Capsule())
                    .overlay(Capsule().strokeBorder(lit(road) ? FigureInk.verb : Theme.hairline))
                    .offset(x: box.minX, y: box.minY)
            }
        }
    }

    private func card(_ state: State_, _ zoom: CGFloat) -> some View {
        let frame = Self.frame(state), on = state == machine.state
        let shape = RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous)
        return VStack(spacing: 2 * zoom) {
            Text(verbatim: title(state)).font(NodeStage<EmptyView>.font(12.5, zoom, weight: .semibold)).foregroundStyle(on ? FigureInk.verb : Theme.text)
            Text(verbatim: state == .waiting && on ? machine.pending : role(state))
                .font(NodeStage<EmptyView>.font(10.5, zoom, weight: state == .waiting && on ? .bold : .regular, mono: state == .waiting && on))
                .foregroundStyle(Theme.secondary)
        }
        .lineLimit(1)
        .minimumScaleFactor(0.9)
        .frame(width: frame.width * zoom, height: frame.height * zoom)
        .background(on ? FigureInk.verb.opacity(0.2) : Theme.fill, in: shape)
        .overlay(shape.strokeBorder(on ? FigureInk.verb : Theme.hairline, lineWidth: on ? 2 : 1))
        .position(x: frame.midX * zoom, y: frame.midY * zoom)
    }

    // MARK: as palavras

    private func title(_ state: State_) -> String {
        switch state {
        case .normal: "Normal"
        case .waiting: lang.t("Waiting", "Esperando")
        case .insert: lang.t("Insert", "Inserção")
        case .command: lang.t("Command line", "Linha de comando")
        }
    }

    private func role(_ state: State_) -> String {
        switch state {
        case .normal: lang.t("a key is a command", "uma tecla é um comando")
        case .waiting: lang.t("a motion is missing", "falta o movimento")
        case .insert: lang.t("a key is text", "uma tecla é texto")
        case .command: lang.t("ex commands", "comandos do ex")
        }
    }

    private func name(_ meaning: ModeSketch.Meaning, key: String) -> String {
        switch meaning {
        case .startDelete: lang.t("delete…", "apagar…")
        case .startChange: lang.t("change…", "trocar…")
        case .wholeLine: lang.t("the whole line", "a linha toda")
        case .nextWord: machine.state == .waiting ? lang.t("up to the next word", "até a outra palavra") : lang.t("next word", "outra palavra")
        case .inside: lang.t("inside…", "dentro…")
        case .around: lang.t("around…", "em volta…")
        case .theWord: lang.t("the word", "a palavra")
        case .insertBefore: lang.t("type before", "digitar antes")
        case .insertAfter: lang.t("type after", "digitar depois")
        case .deleteLetter: lang.t("delete one", "apagar uma")
        case .commandLine: lang.t("open the line", "abrir a linha")
        case .letter: lang.t("the letter", "a letra") + " \(key)"
        case .run: lang.t("run it", "rodar")
        case .back: machine.state == .normal ? lang.t("nothing", "nada") : lang.t("back to Normal", "voltar")
        case .nothing: machine.state == .waiting ? lang.t("give up", "desistir") : "–"
        }
    }

    private var note: String {
        guard let last = machine.last else {
            return lang.t("Press `a`, and then `a` again: the same key, with two meanings.", "Aperte `a`, e depois `a` de novo: a mesma tecla, com dois significados.")
        }
        // The key's label before it changes the state.
        let meaning = said(last)
        return last.from == machine.state
            ? lang.t("In **\(title(last.from))**, `\(last.key)` \(meaning). The state is the same.", "Em **\(title(last.from))**, o `\(last.key)` \(meaning). O estado é o mesmo.")
            : lang.t("In **\(title(last.from))**, `\(last.key)` \(meaning). The editor goes to **\(title(machine.state))**.", "Em **\(title(last.from))**, o `\(last.key)` \(meaning). O editor vai para **\(title(machine.state))**.")
    }

    private func said(_ last: (key: String, meaning: ModeSketch.Meaning, from: State_)) -> String {
        switch last.meaning {
        case .startDelete: lang.t("starts a delete and waits for what to delete", "começa a apagar e espera o quê")
        case .startChange: lang.t("starts a change and waits for what to change", "começa a trocar e espera o quê")
        case .wholeLine: lang.t("repeats the operator, which means the whole line", "repete o operador, que assim vale para a linha toda")
        case .nextWord: last.from == .waiting ? lang.t("completes the command", "completa o comando") : lang.t("goes to the next word", "vai à próxima palavra")
        case .inside: lang.t("asks for the inside of an object", "pede a parte de dentro de um objeto")
        case .around: lang.t("asks for an object and the space around it", "pede um objeto com o espaço em volta")
        case .theWord: lang.t("says which object: the word", "diz qual objeto: a palavra")
        case .insertBefore: lang.t("starts typing before the cursor", "começa a digitar antes do cursor")
        case .insertAfter: lang.t("starts typing after the cursor", "começa a digitar depois do cursor")
        case .deleteLetter: lang.t("deletes the letter under the cursor", "apaga a letra sob o cursor")
        case .commandLine: lang.t("opens the command line", "abre a linha de comando")
        case .letter: lang.t("is just a letter", "é só uma letra")
        case .run: lang.t("runs the command", "roda o comando")
        case .back: last.from == .normal ? lang.t("does nothing", "não faz nada") : lang.t("goes back", "volta")
        case .nothing: last.from == .waiting ? lang.t("completes no command, so it is dropped", "não completa comando nenhum, e ele é desfeito") : lang.t("does nothing", "não faz nada")
        }
    }

    private var longest: String {
        lang.t("In **Waiting**, `x` completes no command, so it is dropped. The editor goes to **Normal**.",
               "Em **Esperando**, o `w` repete o operador, que assim vale para a linha toda. O editor vai para **Inserção**.")
    }

    private var spoken: String {
        lang.t("State: \(title(machine.state))", "Estado: \(title(machine.state))")
    }
}

/// A cena inteira menos as etiquetas.
private struct Holes: Shape {
    let boxes: [CGRect]

    func path(in rect: CGRect) -> Path {
        Path { path in
            path.addRect(rect.insetBy(dx: -4, dy: -4))
            boxes.forEach { path.addRoundedRect(in: $0, cornerSize: CGSize(width: $0.height / 2, height: $0.height / 2)) }
        }
    }
}

/// The path between two states, with the arrowhead: an S between steps, or hanging between neighbors.
private struct RoadShape: Shape {
    let from: CGPoint, to: CGPoint
    let sag: CGFloat

    func path(in rect: CGRect) -> Path {
        Path { path in
            let bend = (to.y - from.y) * 0.45
            path.move(to: from)
            path.addCurve(to: to, control1: CGPoint(x: from.x, y: from.y + bend + sag), control2: CGPoint(x: to.x, y: to.y - bend + sag))
            let up: CGFloat = sag > 0 || to.y < from.y ? 5 : -5
            path.move(to: CGPoint(x: to.x - 4.5, y: to.y + up))
            path.addLine(to: to)
            path.addLine(to: CGPoint(x: to.x + 4.5, y: to.y + up))
        }
    }
}

// MARK: - wanted-column

/// The cursor and the column it desires, going down past a short line and an empty one.
private struct WantedColumnFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @State private var editor = Self.start
    @State private var key = "j"
    @State private var stuck = false

    private static let lines = ["abcdef", "ab", "", "abcdef"]
    private static let start = { var editor = MiniEditor(lines, cursor: TextPos(0, 4), height: 4); editor.press("j"); return editor }()
    private static let wanted = Theme.warn

    var body: some View {
        VStack(spacing: 14) {
            HStack(spacing: 10) {
                ForEach(["h", "j", "k", "l", "0", "$"], id: \.self) { name in
                    KeyButton(key: name, tint: FigureInk.motion) {
                        let before = editor
                        key = name
                        editor.press(name)
                        stuck = editor == before && "hjkl".contains(name)
                    }
                }
            }
            grid
            HStack(spacing: 8) {
                ValueChip(name: "cursor.col", value: "\(editor.cursor.col)", tint: FigureInk.verb)
                ValueChip(name: "want", value: endless ? "∞" : "\(editor.want)", tint: Self.wanted)
            }
            FigureNote(note, reserving: [longest], lines: .center).frame(maxWidth: 560)
        }
        .motionSafeAnimation(.snappy, value: editor)
    }

    private var endless: Bool { editor.want == MiniEditor.endOfLine }

    private var grid: some View {
        let s = scale.figureScale, side = 34 * s, gap = 4 * s, step = side + gap
        let column = CGFloat(endless ? 6 : editor.want)
        let shape = RoundedRectangle(cornerRadius: Theme.chipRadius, style: .continuous)
        return VStack(alignment: .leading, spacing: 5) {
            HStack(spacing: gap) {
                ForEach(0..<7, id: \.self) { i in
                    let on = i == Int(column)
                    Tag(i == 6 ? (endless ? "∞" : "") : "\(i)", color: on ? Self.wanted : Theme.tertiary, weight: on ? .bold : .regular).frame(width: side)
                }
            }
            ZStack(alignment: .topLeading) {
                // The desired column crosses all the lines, with a letter or without.
                shape.fill(Self.wanted.opacity(0.13))
                    .overlay(shape.strokeBorder(Self.wanted, style: StrokeStyle(lineWidth: 1.5, dash: [4, 3])))
                    .frame(width: side + 4, height: step * 4 - gap + 6)
                    .offset(x: column * step - 2, y: -3)
                ForEach(Self.lines.indices, id: \.self) { row in
                    ForEach(Array(Self.lines[row].enumerated()), id: \.offset) { col, char in
                        Tag(String(char), color: Theme.text, size: 15, weight: .medium, mono: true)
                            .frame(width: side, height: side)
                            .background(Theme.fill, in: shape)
                            .overlay(shape.strokeBorder(Theme.hairline))
                            .offset(x: CGFloat(col) * step, y: CGFloat(row) * step)
                    }
                    if Self.lines[row].isEmpty {
                        Tag(lang.t("empty line", "linha vazia"), color: Theme.tertiary).frame(height: side).offset(x: step + 2, y: CGFloat(row) * step)
                    }
                }
                shape.fill(FigureInk.verb.opacity(0.38))
                    .overlay(shape.strokeBorder(FigureInk.verb, lineWidth: 2))
                    .frame(width: side, height: side)
                    .offset(x: CGFloat(editor.cursor.col) * step, y: CGFloat(editor.cursor.row) * step)
            }
            .frame(width: step * 7 - gap, height: step * 4 - gap, alignment: .topLeading)
        }
        // The ∞ column is to the right of the letters: on the other side, the same space leaves the
        // word in the middle.
        .padding(.leading, step)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(lang.t("Cursor on line \(editor.cursor.row), column \(editor.cursor.col)", "Cursor na linha \(editor.cursor.row), coluna \(editor.cursor.col)"))
    }

    private var note: String {
        let col = editor.cursor.col, row = editor.cursor.row, want = endless ? "∞" : "\(editor.want)"
        if stuck {
            return switch key {
            case "j": lang.t("There is no line below line \(row): nothing changes, and `want` is still \(want).", "Não há linha abaixo da \(row): nada muda, e `want` continua \(want).")
            case "k": lang.t("There is no line above line \(row): nothing changes, and `want` is still \(want).", "Não há linha acima da \(row): nada muda, e `want` continua \(want).")
            default: lang.t("`\(key)` has nowhere to go from column \(col): nothing changes, and `want` is still \(want).", "O `\(key)` não tem para onde andar na coluna \(col): nada muda, e `want` continua \(want).")
            }
        }
        if key == "$" { return lang.t("`$` asks for the end of every line: `want` becomes ∞.", "O `$` pede o fim de qualquer linha: `want` vira ∞.") }
        guard key == "j" || key == "k" else {
            return lang.t("`\(key)` moves sideways, so the wanted column is the one the cursor is on: `want` = \(want).", "O `\(key)` anda de lado, então a coluna desejada é a do próprio cursor: `want` = \(want).")
        }
        let last = max(Self.lines[row].count - 1, 0)
        if editor.want == col { return lang.t("Line \(row) has column \(col), so the cursor is where it wants to be.", "A linha \(row) tem a coluna \(col), então o cursor está onde queria estar.") }
        return lang.t("The last column of line \(row) is \(last): the cursor stops there, and `want` is still \(want).", "A última coluna da linha \(row) é a \(last): o cursor para ali, e `want` continua \(want).")
    }

    private var longest: String {
        lang.t("`h` moves sideways, so the wanted column is the one the cursor is on: `want` = 4.", "O `h` anda de lado, então a coluna desejada é a do próprio cursor: `want` = 4.")
    }
}

// MARK: - insert-entries

/// The six keys that enter Insert mode: where typing starts, and where `<Esc>` leaves the cursor.
private struct InsertEntriesFigure: View {
    @Environment(\.appLanguage) private var lang
    @State private var key = "a"

    var body: some View {
        let entry = InsertEntry.all.first { $0.key == key }!
        VStack(spacing: 14) {
            HStack(spacing: 10) {
                ForEach(InsertEntry.all, id: \.key) { entry in
                    KeyButton(key: entry.key, tint: entry.key == key ? FigureInk.verb : Theme.secondary) { key = entry.key }
                        .accessibilityAddTraits(entry.key == key ? .isSelected : [])
                }
            }
            HStack(alignment: .top, spacing: 8) {
                moment(lang.t("before", "antes"), [InsertEntry.line], TextPos(0, InsertEntry.cursor), inserting: false)
                hop(key)
                moment(lang.t("typing here", "digita aqui"), entry.lines, TextPos(entry.row, entry.column), inserting: true)
                hop("<Esc>")
                moment(lang.t("after", "depois"), entry.lines, TextPos(entry.row, entry.afterEscape), inserting: false)
            }
            FigureNote(note(entry), reserving: InsertEntry.all.map(note), lines: .center).frame(maxWidth: 560)
        }
        .motionSafeAnimation(.snappy, value: key)
    }

    private func hop(_ key: String) -> some View {
        VStack(spacing: 4) {
            Keycap(key: key, tint: FigureInk.verb, size: 11)
            FigureArrow()
        }
        .padding(.top, 20)
    }

    private func moment(_ title: String, _ lines: [String], _ cursor: TextPos, inserting: Bool) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            FigureNote(title)
            // Always two lines: `o` and `O` open one, and nothing jumps in height.
            TerminalRows(rows: (lines + ["~"]).prefix(2).map { $0.replacing(" ", with: "·") }, cursor: cursor, inserting: inserting, columns: 7)
            Tag(lang.t("column", "coluna") + " \(cursor.col)", color: FigureInk.verb, weight: .semibold)
        }
    }

    private func note(_ entry: InsertEntry) -> String {
        switch entry.key {
        case "i": lang.t("`i` types before the letter under the cursor, and `<Esc>` steps back: `i<Esc>` moves the cursor one column to the left.", "O `i` digita antes da letra sob o cursor, e o `<Esc>` recua: `i<Esc>` leva o cursor uma coluna para a esquerda.")
        case "a": lang.t("`a` types after the letter under the cursor, and `<Esc>` steps back onto it: `a<Esc>` leaves the cursor where it was.", "O `a` digita depois da letra sob o cursor, e o `<Esc>` recua até ela: `a<Esc>` deixa o cursor onde estava.")
        case "I": lang.t("`I` types before the first character that is not blank, column 2 here, and not in column 0.", "O `I` digita antes do primeiro caractere que não é branco, aqui a coluna 2, e não a 0.")
        case "A": lang.t("`A` types at the end of the line, in column 6, where no letter is.", "O `A` digita no fim da linha, na coluna 6, onde não há letra nenhuma.")
        case "o": lang.t("`o` opens a line below. It is empty, so `<Esc>` has nowhere to step back to.", "O `o` abre uma linha embaixo. Ela está vazia, e o `<Esc>` não tem para onde recuar.")
        default: lang.t("`O` opens a line above, and the old one moves down.", "O `O` abre uma linha em cima, e a antiga desce.")
        }
    }
}

// MARK: - repaint-budget

/// A terminal screen filling at modem speed, in real time.
private struct RepaintBudgetFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @State private var baud = 300
    @State private var job = Job.screen
    /// When the painting started. Before the first click, the screen shows stopped at `preview`.
    @State private var began: Date?
    @State private var done = false

    private static let preview = 20.0

    private enum Job: CaseIterable {
        case screen, line, rest
        var letters: Int { [ModemSketch.rows * ModemSketch.columns, ModemSketch.columns, ModemSketch.columns / 2][Job.allCases.firstIndex(of: self)!] }
        /// The first slot that needs to be written; the others are already on screen.
        var first: Int { [0, 10 * ModemSketch.columns, 10 * ModemSketch.columns + ModemSketch.columns / 2][Job.allCases.firstIndex(of: self)!] }
    }

    var body: some View {
        let total = ModemSketch.seconds(letters: job.letters, baud: baud)
        VStack(spacing: 14) {
            FlowLayout(spacing: 10) {
                FigurePicker(label: lang.t("What to paint", "O que pintar"), selection: $job, options: [
                    (.screen, lang.t("The whole screen", "A tela toda")), (.line, lang.t("One line", "Uma linha")), (.rest, lang.t("After a dw", "Depois de um dw")),
                ])
                FigurePicker(label: lang.t("Speed", "Velocidade"), selection: $baud, options: ModemSketch.speeds.map { ($0, "\(lang.number($0)) baud") })
            }
            TimelineView(.animation(minimumInterval: 1 / 30, paused: began == nil || done)) { context in
                let elapsed = done ? total : began.map { min(context.date.timeIntervalSince($0), total) } ?? min(Self.preview, total)
                VStack(spacing: 12) {
                    Measured { width in
                        let cell = min((width - 12) / CGFloat(ModemSketch.columns), 6 * scale.figureScale)
                        screen(painted: Int(elapsed / total * Double(job.letters)), cell: cell)
                    }
                    HStack(spacing: 8) {
                        ValueChip(name: lang.t("characters", "caracteres"), value: "\(lang.number(Int(elapsed / total * Double(job.letters)))) / \(lang.number(job.letters))", tint: FigureInk.motion)
                        ValueChip(name: lang.t("time", "tempo"), value: "\(clock(elapsed)) / \(clock(total)) s", tint: FigureInk.verb)
                    }
                }
                .onChange(of: elapsed >= total) { _, finished in if finished, began != nil { done = true } }
            }
            Button {
                began = .now
                done = false
            } label: { Label(lang.t("Paint in real time", "Pintar no tempo real"), systemImage: "play.fill") }
                .figureControls()
            FigureNote(sum(total), reserving: [sum(64)], lines: .center).frame(maxWidth: 560)
        }
        .onChange(of: baud) { restart() }
        .onChange(of: job) { restart() }
    }

    private func restart() {
        began = .now
        done = false
    }

    private func clock(_ seconds: Double) -> String {
        seconds.formatted(.number.precision(.fractionLength(seconds < 10 && seconds != seconds.rounded() ? (seconds < 0.1 ? 2 : 1) : 0)).locale(lang.locale))
    }

    private func sum(_ total: Double) -> String {
        lang.t("\(lang.number(baud)) bits a second, 10 bits a character: \(lang.number(baud / 10)) characters a second. \(lang.number(job.letters)) ÷ \(lang.number(baud / 10)) = **\(clock(total)) s**.",
               "\(lang.number(baud)) bits por segundo, 10 bits por caractere: \(lang.number(baud / 10)) caracteres por segundo. \(lang.number(job.letters)) ÷ \(lang.number(baud / 10)) = **\(clock(total)) s**.")
    }

    /// Each slot is a character: those with a letter become a dash, and the one being written lights up.
    private func screen(painted: Int, cell: CGFloat) -> some View {
        let columns = ModemSketch.columns, rows = ModemSketch.rows, size = CGSize(width: cell, height: cell * 1.75)
        let first = job.first, last = first + job.letters
        return Canvas { context, _ in
            for i in 0..<columns * rows {
                let ours = i >= first && i < last
                let shown = !ours || i < first + painted
                let point = CGPoint(x: CGFloat(i % columns) * size.width, y: CGFloat(i / columns) * size.height)
                if i == first + painted, i < last {
                    context.fill(Path(CGRect(origin: point, size: size)), with: .color(FigureInk.verb))
                } else if shown, Self.inked(i) {
                    let box = CGRect(x: point.x + size.width * 0.1, y: point.y + size.height * 0.3, width: size.width * 0.8, height: size.height * 0.42)
                    context.fill(Path(roundedRect: box, cornerRadius: 1), with: .color(ours ? FigureInk.motion : Theme.tertiary.opacity(0.55)))
                }
            }
        }
        .frame(width: size.width * CGFloat(columns), height: size.height * CGFloat(rows))
        .padding(6)
        .background(Theme.fill, in: RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous).strokeBorder(Theme.hairline))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(lang.t("A screen of 24 lines of 80 columns", "Uma tela de 24 linhas de 80 colunas"))
    }

    /// Fake text: indentation, words of varied sizes and lines that end in different places.
    private static func inked(_ i: Int) -> Bool {
        let row = i / ModemSketch.columns, column = i % ModemSketch.columns
        let indent = [0, 0, 2, 4, 4, 6, 4, 2][row % 8] * 2, length = 34 + (row * 29 + 11) % 44
        guard column >= indent, column < length else { return false }
        return (column * 7 + row * 5) % 23 > 3 && (column + row * 3) % 9 != 0
    }
}
