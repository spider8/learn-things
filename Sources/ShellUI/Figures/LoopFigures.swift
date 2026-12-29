import LearnCore
import LearnUI
import SwiftUI

enum LoopFigures: String, FigureGroup {
    case readLoopCursor = "read-loop-cursor"
    case pipeSubshell = "pipe-subshell"

    var body: some View {
        switch self {
        case .readLoopCursor: CursorFigure()
        case .pipeSubshell: PipeSumFigure()
        }
    }
}

// MARK: O cursor do while read

/// O `read` e os comandos do laço andam com o mesmo cursor. O teste roda os cinco laços.
nonisolated struct CursorSketch: Sendable {
    enum Scenario: Int, CaseIterable, Sendable { case normal, swallowed, closed, noBreak, accepted }
    struct State: Equatable, Sendable {
        /// O próximo byte a ler.
        var position = 0
        var line: String?
        var passes = 0
        /// Quem leu o trecho deste passo.
        var taken: Range<Int>?
        var takenByBody = false
        var over = false
    }

    let scenario: Scenario
    let text: String
    let states: [State]

    static func lines(_ lang: AppLanguage) -> [String] { [lang.t("one", "um"), lang.t("two", "dois"), lang.t("six", "seis")] }

    func code(_ lang: AppLanguage) -> String {
        let name = lang.t("line", "linha"), file = lang.t("list.txt", "lista.txt"), body = scenario == .swallowed ? "cat > /dev/null" : scenario == .closed ? "cat < /dev/null" : "echo \"$\(name)\""
        return "while IFS= read -r \(name)\(scenario == .accepted ? " || [ -n \"$\(name)\" ]" : ""); do\n  \(body)\ndone < \(file)"
    }

    init(_ scenario: Scenario, _ lang: AppLanguage) {
        self.scenario = scenario
        let text = Self.lines(lang).joined(separator: "\n") + (scenario == .noBreak || scenario == .accepted ? "" : "\n")
        self.text = text
        let letters = Array(text)
        var state = State(), states = [state]
        while !state.over {
            let start = state.position, stop = letters[start...].firstIndex(of: "\n")
            let end = stop.map { $0 + 1 } ?? letters.count
            state.line = String(letters[start..<(stop ?? end)])
            state.position = end
            state.taken = start..<end
            state.takenByBody = false
            // Sem a quebra de linha, o `read` falha, já com o texto na variável.
            state.over = stop == nil && !(scenario == .accepted && end > start)
            if !state.over { state.passes += 1 }
            states.append(state)
            if scenario == .swallowed, !state.over {
                (state.taken, state.takenByBody, state.position) = (state.position..<letters.count, true, letters.count)
                states.append(state)
            }
        }
        self.states = states
    }
}

private struct CursorFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @State private var scenario = CursorSketch.Scenario.swallowed

    var body: some View {
        let sketch = CursorSketch(scenario, lang)
        VStack(spacing: 14) {
            FigurePicker(label: lang.t("Scenario", "Cenário"), selection: $scenario, options: [
                (.normal, "normal"), (.swallowed, lang.t("the body reads", "o corpo lê")), (.closed, "< /dev/null"), (.noBreak, lang.t("no final break", "sem quebra no fim")), (.accepted, "|| [ -n … ]"),
            ])
            ScriptText(sketch.code(lang), size: 12.5)
            FigureSteps(notes: sketch.states.indices.map { note(sketch, $0) }, pace: .milliseconds(1900)) { step in
                let state = sketch.states[step]
                VStack(spacing: 14) {
                    WithWidth { width in strip(sketch, state, min(width, 460 * scale.figureScale)) }
                    FlowLayout(spacing: 8) {
                        ValueChip(name: lang.t("line", "linha"), value: state.line.map { $0.isEmpty ? lang.t("(empty)", "(vazia)") : $0 } ?? "…", tint: ShellInk.value)
                        ValueChip(name: lang.t("passes", "voltas"), value: "\(state.passes)", tint: !state.over ? Theme.secondary : state.passes == 3 ? Theme.pass : Theme.fail)
                    }
                }
            }
            .id(scenario)
        }
    }

    private func strip(_ sketch: CursorSketch, _ state: CursorSketch.State, _ width: CGFloat) -> some View {
        let letters = Array(sketch.text), unit = scale.figureScale, margin = 20 * unit, cell = min((width - margin * 2) / CGFloat(letters.count), 30 * unit), tall = 28 * unit
        return PinBoard(cell * CGFloat(letters.count) + margin * 2, tall + 30 * unit) {
            ForEach(letters.indices, id: \.self) { index in
                let taken = state.taken?.contains(index) == true, tint = state.takenByBody ? ShellInk.error : ShellInk.program
                Mono(visibleGlyph(letters[index]), color: letters[index] == "\n" ? Theme.tertiary : index < state.position && !taken ? Theme.tertiary : Theme.text, size: 13, weight: .medium)
                    .frame(width: cell - 2, height: tall)
                    .inkBox(taken ? tint : Theme.tertiary, lit: taken, radius: 4)
                    .pin(margin + cell * CGFloat(index) + 1, 0)
            }
            VStack(spacing: 0) {
                Image(systemName: "arrowtriangle.up.fill").font(Theme.scaled(9, scale: scale, maxFactor: 1.4)).foregroundStyle(ShellInk.now)
                SmallText("cursor", color: ShellInk.now, strong: true)
            }
            .pin(margin + cell * CGFloat(state.position), tall + 3, .top)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(lang.t("Cursor at position \(state.position) of \(letters.count)", "Cursor na posição \(state.position) de \(letters.count)"))
    }

    private func note(_ sketch: CursorSketch, _ step: Int) -> String {
        let state = sketch.states[step], last = CursorSketch.lines(lang)[2]
        if step == 0 { return lang.t("The file is open once for the whole loop, and there is a single reading position: the cursor.", "O arquivo é aberto uma vez para o laço inteiro, e há uma posição de leitura só: o cursor.") }
        if state.takenByBody { return lang.t("The `cat` in the body has no file of its own. It reads from the same place as `read`, and takes everything to the end.", "O `cat` do corpo não tem arquivo próprio. Ele lê do mesmo lugar que o `read`, e leva tudo até o fim.") }
        if state.over {
            return switch scenario {
            case .swallowed: lang.t("`read` finds the end and fails. One pass, and two lines that nobody saw, with no error message.", "O `read` encontra o fim e falha. Uma volta só, e duas linhas que ninguém viu, sem mensagem de erro.")
            case .noBreak: lang.t("The end came before a line break: `read` fails. `\(last)` is in the variable, but the loop has already ended.", "O fim chegou antes de uma quebra de linha: o `read` falha. `\(last)` está na variável, mas o laço já acabou.")
            default: lang.t("Nothing left to read: `read` fails, and the loop ends. Three passes.", "Nada mais para ler: o `read` falha, e o laço termina. Três voltas.")
            }
        }
        if scenario == .accepted, step == 3 { return lang.t("`read` failed, but `[ -n … ]` sees that there is text in the variable, and the pass happens.", "O `read` falhou, mas o `[ -n … ]` vê que há texto na variável, e a volta acontece.") }
        if scenario == .closed { return lang.t("`read` takes one line. The `cat` reads from `/dev/null`, which is empty, and leaves the cursor alone.", "O `read` leva uma linha. O `cat` lê de `/dev/null`, que é vazio, e não mexe no cursor.") }
        return lang.t("`read` takes one line, up to the break, and the cursor stops right after it.", "O `read` leva uma linha, até a quebra, e o cursor para logo depois dela.")
    }
}

// MARK: O cano que perde a soma

/// A soma das vendas do Sul com o laço no cano e com o laço no script.
nonisolated struct PipeSumSketch: Sendable {
    static let amounts = [12, 7, 22, 2]
    let piped: Bool
    /// O `total` do script e o da cópia; nulo se ela não existe.
    let states: [(script: Int, copy: Int?)]

    init(piped: Bool) {
        self.piped = piped
        let sums = Self.amounts.reduce(into: [0]) { $0.append($0.last! + $1) }
        states = piped ? [(0, nil)] + sums.map { (0, $0) } + [(0, nil)] : [(0, nil)] + sums.map { ($0, nil) } + [(sums.last!, nil)]
    }
}

private struct PipeSumFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @State private var piped = true

    var body: some View {
        let sketch = PipeSumSketch(piped: piped)
        VStack(spacing: 14) {
            FigurePicker(label: lang.t("Input", "Entrada"), selection: $piped, options: [(true, lang.t("cat sales.csv | while", "cat vendas.csv | while")), (false, lang.t("done < sales.csv", "done < vendas.csv"))])
            FigureSteps(notes: notes, pace: .milliseconds(1600)) { step in
                VStack(spacing: 14) {
                    rows(step - 1)
                    boxes(sketch, step)
                    ScriptText("echo \"$total\"", size: 12.5)
                    ValueChip(name: lang.t("prints", "imprime"), value: step == 6 ? "\(sketch.states[6].script)" : "…", tint: step < 6 ? Theme.secondary : piped ? Theme.fail : Theme.pass)
                }
            }
            .id(piped)
        }
    }

    /// As quatro vendas do Sul, com a da vez acesa.
    private func rows(_ done: Int) -> some View {
        HStack(spacing: 6) {
            SmallText(lang.t("South:", "Sul:"))
            ForEach(PipeSumSketch.amounts.indices, id: \.self) { index in
                let lit = done == index + 1
                Mono("\(PipeSumSketch.amounts[index])", color: done > index + 1 ? Theme.tertiary : Theme.text, size: 12.5, weight: .semibold)
                    .frame(width: 34 * scale.figureScale, height: 24 * scale.figureScale)
                    .inkBox(lit ? ShellInk.now : Theme.tertiary, lit: lit)
            }
        }
        .accessibilityElement(children: .combine)
    }

    private func boxes(_ sketch: PipeSumSketch, _ step: Int) -> some View {
        let unit = scale.figureScale, wide = 150 * unit, gap = 24 * unit, tall = 78 * unit, state = sketch.states[step]
        return PinBoard(wide * 2 + gap, tall) {
            house(lang.t("the script", "o script"), ShellInk.program, alive: true, busy: !piped && (1...5).contains(step)).pin(CGRect(x: 0, y: 0, width: wide, height: tall))
            house(piped ? "subshell" : lang.t("no copy", "nenhuma cópia"), ShellInk.copy, alive: state.copy != nil, busy: state.copy != nil)
                .pin(CGRect(x: wide + gap, y: 0, width: wide, height: tall))
            if piped, step < 6 {
                // A cópia do `total` sai de cima do original.
                total(state.copy ?? 0, ShellInk.copy).opacity(state.copy == nil ? 0 : 1).pin((state.copy == nil ? 0 : wide + gap) + wide / 2, tall * 0.62, .center)
            }
            total(state.script, ShellInk.value).pin(wide / 2, tall * 0.62, .center)
        }
    }

    private func house(_ title: String, _ tint: Color, alive: Bool, busy: Bool) -> some View {
        VStack { SmallText(title, color: tint, strong: true).padding(.top, 7); Spacer(minLength: 0) }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .inkBox(tint, lit: busy, dashed: !alive, radius: Theme.innerRadius)
            .opacity(alive ? 1 : 0.35)
    }

    private func total(_ value: Int, _ tint: Color) -> some View {
        HStack(spacing: 5) {
            Mono("total", color: Theme.secondary, size: 12)
            Mono("\(value)", size: 14, weight: .bold).contentTransition(.numericText(value: Double(value)))
        }
        .padding(.horizontal, 10)
        .frame(height: 28 * scale.figureScale)
        .background(Theme.panel, in: RoundedRectangle(cornerRadius: Theme.chipRadius, style: .continuous))
        .inkBox(tint, radius: Theme.chipRadius)
    }

    private var notes: [String] {
        let sums = PipeSumSketch(piped: false).states
        let adding = (1...4).map { index in lang.t("The loop adds \(PipeSumSketch.amounts[index - 1]), in \(piped ? "the copy" : "the script"): \(sums[index + 1].script).", "O laço soma \(PipeSumSketch.amounts[index - 1]), \(piped ? "na cópia" : "no script"): \(sums[index + 1].script).") }
        return piped ? [
            lang.t("`total=0` in the script.", "`total=0` no script."),
            lang.t("The `|` creates a subshell for the loop, born with a copy of `total`.", "O `|` cria um subshell para o laço, que nasce com uma cópia de `total`."),
        ] + adding + [lang.t("The loop ended, and the subshell with it. The sum was right, in the wrong box. The script's `total` never moved.", "O laço acabou, e o subshell acabou junto. A soma estava certa, na caixa errada. O `total` do script nunca se mexeu.")]
            : [
                lang.t("`total=0` in the script.", "`total=0` no script."),
                lang.t("With `<`, no process is created. The loop runs right here.", "Com o `<`, nenhum processo é criado. O laço roda aqui mesmo."),
            ] + adding + [lang.t("The loop ended, and `total` is where it was: in the script.", "O laço acabou, e `total` está onde sempre esteve: no script.")]
    }
}
