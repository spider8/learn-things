import LearnCore
import LearnUI
import SwiftUI

enum SedFigures: String, FigureGroup {
    case groups = "sed-groups"
    case cycle = "sed-cycle"
    case range = "sed-range"

    var body: some View {
        switch self {
        case .groups: SedGroupsFigure()
        case .cycle: SedCycleFigure()
        case .range: SedRangeFigure()
        }
    }
}

// MARK: Each line's cycle

/// The first four lines of `grades.txt`, with only the name and the first grade.
nonisolated enum GradeSample {
    static let lines = ["ana 8.5", "bruno 6.0", "carla 9.5", "davi 4.0"]
}

private struct SedCycleFigure: View {
    @Environment(\.appLanguage) private var lang
    @State private var example = 0
    @State private var typed: String?
    @State private var quiet = SedSketch.examples[0].quiet

    var body: some View {
        let chosen = SedSketch.examples[example], isMine = typed != nil || quiet != chosen.quiet
        let script = typed ?? chosen.script, sketch = SedSketch(script, quiet: quiet, input: GradeSample.lines)
        VStack(spacing: 14) {
            FigurePicker(label: lang.t("Script", "Script"), selection: Binding { isMine ? -1 : example } set: { example = max($0, 0); typed = nil; quiet = SedSketch.examples[example].quiet },
                         options: SedSketch.examples.enumerated().map { ($0, ($1.quiet ? "-n " : "") + $1.script) } + (isMine ? [(-1, lang.t("yours", "o seu"))] : []))
            HStack(alignment: .bottom, spacing: 10) {
                ToolField(lang.t("sed script", "script do sed"), Binding { script } set: { typed = $0 }, limit: 26, width: 210)
                ToolOption("-n", $quiet)
            }
            if let problem = sketch.problem {
                FigureNote(words(problem), color: Theme.warn, lines: .center).frame(maxWidth: 480, minHeight: 260)
            } else {
                SedSteps(sketch: sketch).id(script + "\(quiet)")
            }
        }
    }

    private func words(_ problem: SedSketch.Problem) -> String {
        switch problem {
        case .empty: lang.t("Type a script, such as `2p`.", "Digite um script, como `2p`.")
        case .unknown: lang.t("This drawing knows `p d s N h H g G x = q`, separated by `;`.", "Este desenho conhece `p d s N h H g G x = q`, separados por `;`.")
        case .address: lang.t("The address is a number, `$`, `/text/` or two of these with a comma.", "O endereço é um número, `$`, `/text/` ou dois destes com vírgula.")
        case .substitution: lang.t("A substitution is `s/find/replace/`, with an optional `g` or `p`. This drawing has no groups.", "A troca é `s/find/replace/`, com `g` ou `p` no fim. Este desenho não tem grupos.")
        case .tooLong: lang.t("This script takes more than \(SedSketch.stepLimit) steps. Try a shorter one.", "Este script passa de \(SedSketch.stepLimit) passos. Tente um mais curto.")
        }
    }
}

private struct SedSteps: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    let sketch: SedSketch

    private var usesHold: Bool {
        sketch.commands.contains { [.hold, .holdAppend, .get, .getAppend, .exchange].contains($0.action) }
    }

    var body: some View {
        FigureSteps(notes: sketch.steps.map(note), pace: .milliseconds(1500)) { index in
            MeasuredWidth { width in board(sketch.steps[index], width: min(width, 660 * scale.figureScale)) }
        }
    }

    private func board(_ step: SedSketch.Step, width: CGFloat) -> some View {
        let unit = scale.figureScale, row = 20 * unit, head = 18 * unit, wide = width > 520 * unit
        let side = wide ? width * 0.25 : (width - 14) / 2
        let tallest = max(sketch.steps.compactMap { $0.pattern?.count }.max() ?? 1, sketch.steps.map(\.hold.count).max() ?? 1)
        let listRows = max(sketch.input.count, sketch.output.count)
        let boxHeight = CGFloat(tallest) * row + 10
        // When wide, the cycle sits between the input and the output; when narrow, below both.
        let middle = wide ? CGRect(x: side + 22, y: 0, width: width - 2 * side - 44, height: 0) : CGRect(x: 0, y: head + CGFloat(listRows) * row + 22, width: width, height: 0)
        let commandTop = middle.minY + head + boxHeight + 14
        let holdTop = commandTop + 46 * unit
        let bottom = (usesHold ? holdTop + head + boxHeight : commandTop + 40 * unit)
        let height = max(head + CGFloat(listRows) * row + 8, bottom)
        let outX = width - side

        return SpotBoard(width, height) {
            ToolLabel(lang.t("input", "entrada")).fixedSize().spot(0, 0)
            ToolLabel(lang.t("output", "saída")).fixedSize().spot(outX, 0)
            Color.clear.toolBox(ToolInk.goesOut, lit: false).spot(CGRect(x: outX - 6, y: head - 2, width: side + 6, height: CGFloat(listRows) * row + 6))
            ToolLabel(lang.t("pattern space", "espaço de padrão"), ToolInk.now, strong: true).fixedSize().spot(middle.minX, middle.minY)
            Color.clear.toolBox(ToolInk.now, lit: step.pattern != nil).spot(CGRect(x: middle.minX, y: middle.minY + head, width: middle.width, height: boxHeight))
            lines(step.pattern, row).spot(middle.minX + 9, middle.minY + head + 5)

            ForEach(sketch.input.indices, id: \.self) { line in
                let isRead = line < step.read, now = line == step.read - 1 && step.pattern != nil
                ToolText("\(line + 1)", now ? ToolInk.now : Theme.tertiary, size: 10.5).spot(0, head + row * (CGFloat(line) + 0.5), .leading)
                ToolText(sketch.input[line], isRead ? Theme.tertiary : Theme.text).spot(16 * unit, head + row * (CGFloat(line) + 0.5), .leading)
                // The copy that goes into the pattern space.
                ToolText(sketch.input[line], ToolInk.now)
                    .opacity(isRead ? 0 : 0.01)
                    .spot(isRead ? middle.minX + 9 : 16 * unit, isRead ? middle.minY + head + 5 + row / 2 : head + row * (CGFloat(line) + 0.5), .leading)
            }
            commands(step).frame(width: middle.width).spot(middle.minX, commandTop)
            if usesHold {
                ToolLabel(lang.t("hold space", "espaço de guardar"), ToolInk.kept, strong: true).fixedSize().spot(middle.minX, holdTop)
                Color.clear.toolBox(ToolInk.kept, lit: step.hold != [""]).spot(CGRect(x: middle.minX, y: holdTop + head, width: middle.width, height: boxHeight))
                lines(step.hold, row).spot(middle.minX + 9, holdTop + head + 5)
            }
            // Each printed line leaves the pattern space and goes to its place in the output.
            ForEach(sketch.output.indices, id: \.self) { line in
                let out = line < step.output.count
                ToolText(sketch.output[line], out && line >= printedBefore(step) ? ToolInk.goesOut : Theme.text)
                    .opacity(out ? 1 : 0)
                    .spot(out ? outX : middle.minX + 9, out ? head + row * (CGFloat(line) + 0.5) : middle.minY + head + 5 + row / 2, .leading)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(lang.t("Pattern space", "Espaço de padrão") + ": " + (step.pattern?.joined(separator: " / ") ?? lang.t("empty", "vazio")) + (usesHold ? ". " + lang.t("Hold space", "Espaço de guardar") + ": " + step.hold.joined(separator: " / ") : "")
            + ". " + lang.t("Output", "Saída") + ": " + (step.output.isEmpty ? lang.t("nothing yet", "nada ainda") : step.output.joined(separator: "; ")))
    }

    /// How many lines had come out before this step: the new ones are highlighted.
    private func printedBefore(_ step: SedSketch.Step) -> Int {
        guard let index = sketch.steps.firstIndex(of: step), index > 0, step.kind != .done else { return step.output.count }
        return sketch.steps[index - 1].output.count
    }

    /// The lines of one of the spaces, with the break that separates them.
    private func lines(_ text: [String]?, _ row: CGFloat) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(Array((text ?? []).enumerated()), id: \.offset) { index, line in
                HStack(spacing: 2) {
                    ToolText(line)
                    if index < (text?.count ?? 0) - 1 { ToolText("\\n", Theme.tertiary, size: 10) }
                }
                .frame(height: row)
            }
        }
    }

    private func commands(_ step: SedSketch.Step) -> some View {
        let now: Int? = if case .command(let index, _) = step.kind { index } else { nil }
        let atEnd = step.kind == .autoPrint || step.kind == .quietEnd
        return FlowLayout(spacing: 6) {
            ForEach(sketch.commands.indices, id: \.self) { index in
                let ran = now == index && { if case .command(_, true) = step.kind { true } else { false } }()
                chip(sketch.commands[index].source, isNow: now == index, tint: now == index && !ran ? Theme.tertiary : ToolInk.program)
            }
            chip(sketch.quiet ? lang.t("end: silent", "fim: calado") : lang.t("end: prints", "fim: imprime"), isNow: atEnd, tint: sketch.quiet ? Theme.tertiary : ToolInk.goesOut)
        }
        .frame(maxWidth: .infinity)
    }

    private func chip(_ text: String, isNow: Bool, tint: Color) -> some View {
        ToolText(text, isNow ? Theme.text : Theme.secondary, size: 12, weight: isNow ? .semibold : .regular)
            .padding(.horizontal, 8)
            .frame(minHeight: 26 * scale.figureScale)
            .toolBox(tint, lit: isNow)
            .overlay { if isNow { RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous).strokeBorder(ToolInk.now, lineWidth: 2) } }
    }

    private func note(_ step: SedSketch.Step) -> String {
        switch step.kind {
        case .read: return lang.t("A new lap: line \(step.read) goes into the pattern space.", "Começa uma volta: a linha \(step.read) entra no espaço de padrão.")
        case .autoPrint: return lang.t("The end of the lap prints what is in the pattern space.", "O fim da volta imprime o que está no espaço de padrão.")
        case .quietEnd: return lang.t("The end of the lap. With `-n`, nothing is printed here.", "O fim da volta. Com `-n`, nada é impresso aqui.")
        case .done: return lang.t("There are no more lines. \(step.output.count == 0 ? "None" : "\(step.output.count)") came out.", "Não há mais linhas. \(step.output.count == 0 ? "Não saiu nenhuma" : step.output.count == 1 ? "Saiu 1" : "Saíram \(step.output.count)").")
        case .command(let index, ran: false):
            return lang.t("`\(sketch.commands[index].source)` doesn't apply to line \(step.read): `sed` skips it.", "`\(sketch.commands[index].source)` não vale para a linha \(step.read): o `sed` pula.")
        case .command(let index, ran: true):
            let name = "`\(sketch.commands[index].source)`"
            switch sketch.commands[index].action {
            case .print: return lang.t("\(name) prints on the spot. The line is still in the pattern space.", "\(name) imprime na hora. A linha continua no espaço de padrão.")
            case .delete: return lang.t("\(name) empties the pattern space and ends the lap: nothing else runs, not even the printing.", "\(name) esvazia o espaço de padrão e encerra a volta: nada mais roda, nem a impressão.")
            case .number: return lang.t("\(name) prints the number of the line.", "\(name) imprime o número da linha.")
            case .hold: return lang.t("\(name) copies the pattern space to the hold space.", "\(name) copia o espaço de padrão para o de guardar.")
            case .holdAppend: return lang.t("\(name) appends the pattern space to the hold space, after a line break.", "\(name) junta o espaço de padrão ao de guardar, depois de uma quebra de linha.")
            case .get: return lang.t("\(name) copies the hold space back over the pattern space.", "\(name) copia o espaço de guardar por cima do de padrão.")
            case .getAppend: return lang.t("\(name) appends what was held, after a line break: the current line stays on top.", "\(name) junta o que estava guardado, depois de uma quebra: a linha atual fica em cima.")
            case .exchange: return lang.t("\(name) swaps the two spaces.", "\(name) troca os dois espaços.")
            case .quit: return lang.t("\(name) ends the program after this lap.", "\(name) encerra o programa depois desta volta.")
            case .join where step.pattern?.count == 1: return lang.t("\(name) wants the next line and there is none: the Mac's `sed` ends right here, and this line is lost. `$!N` avoids it.", "\(name) quer a próxima linha e não há: o `sed` do Mac acaba aqui mesmo, e esta linha se perde. `$!N` evita isso.")
            case .join: return lang.t("\(name) reads line \(step.read) in the same lap: now the pattern space has a line break in the middle.", "\(name) lê a linha \(step.read) na mesma volta: agora o espaço de padrão tem uma quebra de linha no meio.")
            case .substitute: return step.missed ? lang.t("\(name) finds nothing to replace here.", "\(name) não acha nada para trocar aqui.") : lang.t("\(name) changes the text inside the pattern space. Nothing has come out yet.", "\(name) muda o texto dentro do espaço de padrão. Ainda não saiu nada.")
            }
        }
    }
}

// MARK: Groups

private struct SedGroupsFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @State private var replacement = GroupSwap.samples[0]
    private static let size: CGFloat = 19

    var body: some View {
        let swap = GroupSwap(replacement)
        VStack(spacing: 14) {
            FlowLayout(spacing: 12) {
                FigurePicker(label: lang.t("Replacement", "Troca"), selection: Binding { GroupSwap.samples.contains(replacement) ? replacement : "" } set: { replacement = $0 },
                             options: GroupSwap.samples.map { ($0, $0) } + (GroupSwap.samples.contains(replacement) ? [] : [("", lang.t("yours", "o seu"))]))
                LimitedField($replacement, upTo: .characters(14)) {
                    TextField(lang.t("Replacement", "Troca"), text: $0)
                        .accessibilityLabel(lang.t("Replacement", "Troca"))
                        .textFieldStyle(.roundedBorder)
                        .font(Theme.scaled(12, scale: scale, maxFactor: 1.4, design: .monospaced))
                        .autocorrectionDisabled()
                }
                .frame(width: 130 * scale.figureScale)
            }
            ToolCommand("sed -E 's|\(GroupSwap.pattern)|\(replacement)|'", size: 12)
            MeasuredWidth { width in board(swap, width) }
            FigureNote(note(swap), color: swap.missing == nil && swap.unknown == nil ? Theme.secondary : Theme.warn, reserving: [String(repeating: "a", count: 130)], lines: .center)
                .frame(maxWidth: 520)
        }
        .glides(replacement)
    }

    private func tint(_ group: Int?) -> Color { group.map { $0 == 0 ? ToolInk.hit : ToolInk.part($0 - 1) } ?? Theme.tertiary }

    private func board(_ swap: GroupSwap, _ width: CGFloat) -> some View {
        let unit = scale.figureScale, font = Self.size * unit
        let count = max(GroupSwap.line.count, swap.output.count)
        // The longest line sets the font size, so that both fit.
        let fitted = min(font, font * (width - 8) / (TextRail.advance(font) * CGFloat(max(count, 1)))), cell = TextRail.advance(fitted)
        let tall = fitted * 1.5, top = 40 * unit, gap = 74 * unit
        let left = (width - cell * CGFloat(GroupSwap.line.count)) / 2, outLeft = (width - cell * CGFloat(swap.output.count)) / 2
        let bottom = top + tall + gap
        let uses = swap.pieces.enumerated().filter { $0.element.group != nil }
        let source = { (group: Int) in group == 0 ? 0..<GroupSwap.line.count : GroupSwap.groups[group - 1] }

        return SpotBoard(width, bottom + tall + 22 * unit) {
            ForEach(0...3, id: \.self) { group in
                let range = source(group), used = uses.contains { $0.element.group == group }
                if group > 0 || used {
                    let y = group == 0 ? top - 5 : top
                    Color.clear.toolBox(tint(group), lit: used && group > 0).spot(CGRect(x: left + CGFloat(range.lowerBound) * cell - (group == 0 ? 5 : 0), y: y, width: CGFloat(range.count) * cell + (group == 0 ? 10 : 0), height: tall + (group == 0 ? 10 : 0)))
                    ToolText(group == 0 ? "&" : "\\\(group)", used ? tint(group) : Theme.tertiary, size: 13, weight: .bold)
                        .spot(group == 0 ? left - 12 : left + (CGFloat(range.lowerBound) + CGFloat(range.count) / 2) * cell, group == 0 ? top + tall / 2 : top - 6, group == 0 ? .trailing : .bottom)
                }
            }
            ForEach(Array(GroupSwap.line.enumerated()), id: \.offset) { index, char in
                glyph(char, fitted, Theme.text).spot(left + CGFloat(index) * cell, top + tall / 2, .leading)
            }
            ForEach(uses, id: \.offset) { index, piece in
                let range = source(piece.group ?? 0), pad: CGFloat = piece.group == 0 ? 5 : 0
                SwapWire(from: CGPoint(x: left + (CGFloat(range.lowerBound) + CGFloat(range.count) / 2) * cell, y: top + tall + pad), to: CGPoint(x: outLeft + (CGFloat(piece.range.lowerBound) + CGFloat(piece.range.count) / 2) * cell, y: bottom))
                    .stroke(tint(piece.group), style: StrokeStyle(lineWidth: 1.8, lineCap: .round))
                    .spot(CGRect(x: 0, y: 0, width: width, height: bottom))
                Color.clear.toolBox(tint(piece.group)).spot(CGRect(x: outLeft + CGFloat(piece.range.lowerBound) * cell, y: bottom, width: CGFloat(piece.range.count) * cell, height: tall))
            }
            ForEach(Array(swap.output.enumerated()), id: \.offset) { index, char in
                let literal = swap.pieces.contains { $0.group == nil && $0.range.contains(index) }
                glyph(char, fitted, literal ? Theme.secondary : Theme.text).spot(outLeft + CGFloat(index) * cell, bottom + tall / 2, .leading)
            }
            ToolLabel(lang.t("what comes out", "o que sai")).fixedSize().spot(width / 2, bottom + tall + 5, .top)
        }
        .opacity(swap.missing == nil && swap.unknown == nil ? 1 : 0.4)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(GroupSwap.line): \(swap.output)")
    }

    private func glyph(_ char: Character, _ size: CGFloat, _ color: Color) -> some View {
        Text(String(char)).font(.system(size: size, design: .monospaced)).foregroundStyle(color).fixedSize()
    }

    private func note(_ swap: GroupSwap) -> String {
        switch swap.unknown {
        case nil: break
        case "|": return lang.t("In this command, `|` marks where the replacement ends, and a loose one ends it early. For a real `|`, write `\\|`.", "Neste comando, o `|` marca o fim da troca, e um solto a encerra antes da hora. Para um `|` de verdade, escreva `\\|`.")
        case "\\": return lang.t("A `\\` needs a character after it. For a real `\\`, write `\\\\`.", "Uma `\\` precisa de um caractere depois dela. Para uma `\\` de verdade, escreva `\\\\`.")
        case let piece?: return lang.t("This drawing does not know what `\(piece)` does here. It knows text, `&` and `\\1` to `\\9`.", "Este desenho não sabe o que `\(piece)` faz aqui. Ele conhece texto, `&` e `\\1` a `\\9`.")
        }
        if let missing = swap.missing { return lang.t("`\\\(missing)` has no group: there are three pairs of parentheses. `sed` refuses with `\\\(missing) not defined in the RE`.", "`\\\(missing)` não tem grupo: há três pares de parênteses. O `sed` recusa com `\\\(missing) not defined in the RE`.") }
        let used = Set(swap.pieces.compactMap(\.group))
        if used.contains(0) { return lang.t("`&` is the whole match, with no parentheses needed.", "O `&` é o trecho todo que casou, e não precisa de parênteses.") }
        let lost = (1...3).filter { !used.contains($0) }
        if used.isEmpty { return lang.t("No piece of the match is used: only the text of the replacement comes out.", "Nenhum pedaço do que casou é usado: sai só o texto da troca.") }
        if !lost.isEmpty { return lang.t("What the replacement doesn't mention disappears: \(lost.map { "`\\\($0)`" }.joined(separator: ", ")) and the hyphens of the date.", "O que a troca não cita some: \(lost.map { "`\\\($0)`" }.joined(separator: ", ")) e os hifens da data.") }
        return lang.t("The hyphens matched too, but outside the groups: they go away, and the text of the replacement takes their place.", "Os hifens também casaram, mas fora dos grupos: somem, e o texto da troca entra no lugar.")
    }
}

/// A wire from the group to its place in the output.
private struct SwapWire: Shape {
    var from: CGPoint
    var to: CGPoint

    var animatableData: AnimatablePair<CGPoint.AnimatableData, CGPoint.AnimatableData> {
        get { AnimatablePair(from.animatableData, to.animatableData) }
        set { from.animatableData = newValue.first; to.animatableData = newValue.second }
    }

    func path(in rect: CGRect) -> Path {
        Path { path in
            let bend = (to.y - from.y) * 0.5
            path.move(to: from)
            path.addCurve(to: to, control1: CGPoint(x: from.x, y: from.y + bend), control2: CGPoint(x: to.x, y: to.y - bend))
        }
    }
}

// MARK: The range

private struct SedRangeFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @State private var lines = RangeSketch.sample

    var body: some View {
        let sketch = RangeSketch(lines), start = lang.t("START", "INI"), end = lang.t("END", "FIM")
        VStack(spacing: 12) {
            ToolCommand("sed -n '/\(start)/,/\(end)/p'")
            VStack(spacing: 0) {
                ForEach(lines.indices, id: \.self) { row($0, sketch, start, end) }
            }
            .frame(maxWidth: 480 * scale.figureScale)
            FigureNote(note(sketch, start, end), reserving: [String(repeating: "a", count: 150)], lines: .center)
                .frame(maxWidth: 540)
        }
        .glides(lines)
    }

    private func text(_ index: Int, _ start: String, _ end: String) -> String {
        switch lines[index] {
        case .plain: lang.t("line \(index + 1)", "linha \(index + 1)")
        case .start: start
        case .end: end
        case .both: start + " " + end
        }
    }

    private func row(_ index: Int, _ sketch: RangeSketch, _ start: String, _ end: String) -> some View {
        let row = sketch.rows[index], unit = scale.figureScale, height = 27 * unit
        return Button {
            lines[index] = .init(rawValue: (lines[index].rawValue + 1) % 4) ?? .plain
        } label: {
            HStack(spacing: 10) {
                ToolLabel(row.wasOpen ? lang.t("looks for `\(end)`", "procura `\(end)`") : lang.t("looks for `\(start)`", "procura `\(start)`"), row.wasOpen ? ToolInk.now : Theme.secondary)
                    .fixedSize()
                    .frame(width: 112 * unit, alignment: .trailing)
                // The open range is a continuous bar: it starts on the line that opens and ends on
                // the one that closes.
                VStack(spacing: 0) {
                    Rectangle().fill(row.wasOpen ? ToolInk.now : .clear)
                    Rectangle().fill(row.isOpen ? ToolInk.now : .clear)
                }
                .frame(width: 4)
                .overlay { if row.wasOpen != row.isOpen { Circle().fill(ToolInk.now).frame(width: 11, height: 11) } }
                .frame(width: 12)
                ToolText(text(index, start, end), row.prints ? Theme.text : Theme.tertiary, size: 13, weight: lines[index] == .plain ? .regular : .semibold)
                    .padding(.horizontal, 9)
                    .frame(width: 118 * unit, height: height - 5, alignment: .leading)
                    .toolBox(row.prints ? ToolInk.goesOut : Theme.tertiary, lit: row.prints)
                ToolLabel(row.prints ? lang.t("comes out", "sai") : "", ToolInk.goesOut, strong: true).fixedSize().frame(width: 62 * unit, alignment: .leading)
            }
            .frame(height: height)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help(lang.t("Click to change the line", "Clique para trocar a linha"))
        .accessibilityLabel(lang.t("Line \(index + 1): ", "Linha \(index + 1): ") + text(index, start, end) + ", " + (row.prints ? lang.t("comes out", "sai") : lang.t("does not come out", "não sai")))
        .accessibilityHint(lang.t("Changes the text of the line", "Troca o texto da linha"))
    }

    private func note(_ sketch: RangeSketch, _ start: String, _ end: String) -> String {
        let runs = zip(sketch.rows, [false] + sketch.rows.map(\.isOpen)).filter { !$0.0.wasOpen && $0.0.isOpen }.count
        if sketch.rows.last?.isOpen == true { return lang.t("The range opened \(runs == 1 ? "once" : "\(runs) times"). The last one found no `\(end)`, and runs to the last line. Click a line to change it.", "A faixa abriu \(runs == 1 ? "uma vez" : "\(runs) vezes"). A última não achou o `\(end)`, e vai até o fim da entrada. Clique numa linha para trocá-la.") }
        if zip(lines, sketch.rows).contains(where: { $0 == .both && !$1.wasOpen }) { return lang.t("On the line that opens the range, `\(end)` is not tested: it is only looked for from the next line on. Click a line to change it.", "Na linha que abre a faixa, o `\(end)` não é testado: ele só é procurado da linha seguinte em diante. Clique numa linha para trocá-la.") }
        return runs == 0 ? lang.t("No line has `\(start)`: the range never opens, and nothing comes out. Click a line to change it.", "Nenhuma linha tem `\(start)`: a faixa nunca abre, e não sai nada. Clique numa linha para trocá-la.")
            : lang.t("The range opened \(runs == 1 ? "once" : "\(runs) times"): after each `\(end)`, `sed` looks for `\(start)` again. Click a line to change it.", "A faixa abriu \(runs == 1 ? "uma vez" : "\(runs) vezes"): depois de cada `\(end)`, o `sed` volta a procurar `\(start)`. Clique numa linha para trocá-la.")
    }
}
