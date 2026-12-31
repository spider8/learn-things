import EditorCore
import LearnCore
import LearnUI
import SwiftUI

// Part 2, the loop reading: the state key by key, the Control key and the two loops.

enum LoopFigure: String, FigureGroup {
    case controlBits = "control-bits"

    var body: some View {
        switch self {
        case .controlBits: ControlBitsFigure()
        }
    }
}

// MARK: - control-bits

/// The letter's code in seven bits, and what is left of it with the Control key held.
private struct ControlBitsFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @State private var letter: Character = "["
    @State private var held = true

    var body: some View {
        let sketch = ControlSketch(letter), byte = held ? sketch.sent : sketch.code
        VStack(spacing: 16) {
            FlowLayout(spacing: 10) {
                FigurePicker(label: lang.t("Letter", "Letra"), selection: $letter, options: ControlSketch.all.map { ($0.letter, String($0.letter)) })
                Toggle(lang.t("Control pressed", "Control apertada"), isOn: $held).toggleStyle(.checkbox).figureControls()
            }
            Measured { width in
                let side = min((width - 150 * scale.figureScale) / 7, 40 * scale.figureScale)
                VStack(spacing: 6) {
                    row(String(letter), sketch.code, side: side, cleared: false)
                    HStack(spacing: 4) {
                        Color.clear.frame(width: Self.name * scale.figureScale, height: 1)
                        ForEach(0..<7, id: \.self) { i in
                            Image(systemName: held && i < 2 ? "xmark" : "arrow.down")
                                .font(.system(size: 11 * scale.figureScale, weight: .semibold))
                                .foregroundStyle(held && i < 2 ? Theme.fail : Theme.tertiary)
                                .frame(width: side - 4, height: 18 * scale.figureScale)
                        }
                        Color.clear.frame(width: Self.value * scale.figureScale, height: 1)
                    }
                    .accessibilityHidden(true)
                    row(held ? "Ctrl-\(letter)" : String(letter), byte, side: side, cleared: held)
                }
            }
            .fixedSize(horizontal: false, vertical: true)
            FigureNote(note(sketch), reserving: ControlSketch.all.map { pair in note(ControlSketch(pair.letter), held: true) }, lines: .center).frame(maxWidth: 560)
        }
        .motionSafeAnimation(.snappy, value: letter)
        .motionSafeAnimation(.snappy, value: held)
    }

    private static let name: CGFloat = 62, value: CGFloat = 76

    private func row(_ name: String, _ byte: UInt8, side: CGFloat, cleared: Bool) -> some View {
        let s = scale.figureScale, bits = ControlSketch.bits(byte)
        return HStack(spacing: 4) {
            Keycap(key: name, tint: cleared ? FigureInk.verb : nil, size: 12).frame(width: Self.name * s, alignment: .leading)
            ForEach(0..<7, id: \.self) { i in
                let tint = i < 2 ? FigureInk.count : FigureInk.motion, off = cleared && i < 2
                let shape = RoundedRectangle(cornerRadius: Theme.chipRadius, style: .continuous)
                Tag(bits[i] ? "1" : "0", color: off ? Theme.tertiary : Theme.text, size: 14, weight: .medium, mono: true)
                    .frame(width: side - 4, height: 34 * s)
                    .background(off ? .clear : tint.opacity(0.17), in: shape)
                    .overlay(shape.strokeBorder(off ? Theme.tertiary : tint.opacity(0.5), style: StrokeStyle(lineWidth: 1, dash: off ? [3, 3] : [])))
            }
            VStack(alignment: .leading, spacing: 1) {
                Tag(String(format: "%02x", byte), color: cleared ? FigureInk.verb : Theme.text, size: 14, weight: .bold, mono: true)
                Tag("= \(byte)", color: Theme.secondary, size: 11)
            }
            .padding(.leading, 8)
            .frame(width: Self.value * s, alignment: .leading)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(name): \(bits.map { $0 ? "1" : "0" }.joined(separator: " ")), \(byte)")
    }

    private func note(_ sketch: ControlSketch, held: Bool? = nil) -> String {
        let hex = String(format: "%02x", sketch.sent)
        guard held ?? self.held else {
            return lang.t("Without Control, the terminal sends the letter's own code: \(sketch.code).", "Sem Control, o terminal manda o próprio código da letra: \(sketch.code).")
        }
        guard let twin = ControlSketch.all.first(where: { $0.letter == sketch.letter })?.twin else {
            return lang.t("`\(hex)` belongs to no other key: Vim reads it as `<C-r>`, redo.", "O `\(hex)` não é de nenhuma outra tecla: o Vim o lê como `<C-r>`, refazer.")
        }
        return lang.t("`\(hex)` is also what the **\(twin)** key sends. The program cannot tell the two apart.", "O `\(hex)` é também o que a tecla **\(twin)** manda. O programa não distingue as duas.")
    }
}

// MARK: - editor-state

/// The whole state, key by key, with what each one changed highlighted.
struct EditorStateFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale

    private static let tape = EditorMoment.tape

    var body: some View {
        FigureSteps(notes: notes) { step in
            let now = Self.tape[step], old = Self.tape[max(step - 1, 0)]
            VStack(spacing: 14) {
                keys(step)
                TerminalRows(rows: [now.line, EditorMoment.second], cursor: TextPos(0, now.column), inserting: now.inserting, lit: now.line == old.line ? [] : [0], litTint: FigureInk.verb, columns: 14)
                TileGrid(minimum: 150) {
                    tile("Cursor", "0:\(now.column)", now.column != old.column, 2)
                    tile("want", "\(now.want)", now.want != old.want, 2)
                    tile(lang.t("Mode", "Modo"), now.inserting ? lang.t("insert", "inserção") : "normal", now.inserting != old.inserting, 2)
                    tile(lang.t("Pending", "Pendente"), now.pending, now.pending != old.pending, 3)
                    tile(lang.t("Register", "Registrador"), now.register, now.register != old.register, 3)
                    tile(lang.t("Last search", "Última busca"), now.search, now.search != old.search, 3)
                    tile(lang.t("Last change", "Última mudança"), now.change, now.change != old.change, 4)
                    tile(lang.t("History", "Histórico"), "↶ \(now.undo)   ↷ \(now.redo)", (now.undo, now.redo) != (old.undo, old.redo), 4)
                }
            }
        }
    }

    private func keys(_ step: Int) -> some View {
        FlowLayout(spacing: 5) {
            ForEach(1..<Self.tape.count, id: \.self) { i in
                Keycap(key: Self.tape[i].key, tint: i == step ? FigureInk.verb : nil, size: 12).opacity(i <= step ? 1 : 0.4)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(step == 0 ? lang.t("No key yet", "Nenhuma tecla ainda") : lang.t("Key \(step): \(Self.tape[step].key)", "Tecla \(step): \(Self.tape[step].key)"))
    }

    private func tile(_ name: String, _ value: String, _ changed: Bool, _ part: Int) -> some View {
        FigureTile(tint: changed ? FigureInk.verb : nil) {
            VStack(alignment: .leading, spacing: 5) {
                HStack(spacing: 6) {
                    Tag(name, color: Theme.secondary, size: 11.5, weight: .medium)
                    Spacer(minLength: 2)
                    Tag(lang.t("part \(part)", "parte \(part)"), color: Theme.tertiary, size: 10)
                }
                Tag(value.isEmpty ? "–" : value, color: value.isEmpty ? Theme.tertiary : changed ? FigureInk.verb : Theme.text, size: 14, weight: .medium, mono: true)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(name): \(value.isEmpty ? lang.t("empty", "vazio") : value)")
        .accessibilityAddTraits(changed ? .isSelected : [])
    }

    private var notes: [String] {
        [
            lang.t("The text just opened: the cursor at the start, Normal mode, and nothing else to remember.", "O texto acabou de abrir: o cursor no começo, o modo Normal, e nada mais para lembrar."),
            lang.t("`f` needs the character to look for, so it only waits.", "O `f` precisa do caractere a procurar, então só espera."),
            lang.t("`:` completes the search. The cursor moves, and the search is kept for `;` and `,`.", "O `:` completa a busca. O cursor anda, e a busca fica guardada para o `;` e a `,`."),
            lang.t("`w` goes to the next word, and `want` goes along.", "O `w` vai à próxima palavra, e o `want` vai junto."),
            lang.t("`c` waits for a motion.", "O `c` espera um movimento."),
            lang.t("`cw` deletes the word, keeps it in the register, and enters Insert mode: four parts at once.", "O `cw` apaga a palavra, guarda-a no registrador e entra na Inserção: quatro partes de uma vez."),
            lang.t("In Insert mode the letter goes into the text. `want` stays where it was.", "Na Inserção, a letra entra no texto. O `want` fica onde estava."),
            lang.t("One more letter: text and cursor.", "Mais uma letra: texto e cursor."),
            lang.t("One more letter: text and cursor.", "Mais uma letra: texto e cursor."),
            lang.t("The last letter. The history still knows nothing of this change.", "A última letra. O histórico ainda não sabe desta mudança."),
            lang.t("`<Esc>` closes the change: it goes into the history as one, and `.` can repeat it.", "O `<Esc>` fecha a mudança: ela entra no histórico como uma só, e o `.` já pode repeti-la."),
            lang.t("`u` brings the text and the cursor back. The register and the last change stay.", "O `u` traz de volta o texto e o cursor. O registrador e a última mudança ficam."),
            lang.t("`<C-r>` redoes it: the text changes again, and the history moves one step.", "O `<C-r>` refaz: o texto muda de novo, e o histórico anda um passo."),
        ]
    }
}

// MARK: - kilo-loop

/// The steps of the two loops, side by side.
struct KiloLoopFigure: View {
    @Environment(\.appLanguage) private var lang

    var body: some View {
        FigureTable(
            header: [lang.t("Step", "Passo"), lang.t("Kilo, in a terminal", "Kilo, num terminal"), lang.t("This course, in a page", "Este curso, numa página")],
            rows: [
                [lang.t("Read a key", "Ler uma tecla"), lang.t("`read`, one byte at a time", "`read`, um byte por vez"), lang.t("`keydown`, and `keyName` gives it a name", "`keydown`, e o `keyName` dá o nome dela")],
                [lang.t("Change the state", "Mudar o estado"), "`editorProcessKeypress`", "`Editor.key(k)`"],
                [lang.t("Work out the rows", "Calcular as linhas"), "`editorRefreshScreen`", "`layoutScreen`"],
                [lang.t("Paint", "Pintar"), lang.t("one `write` with every row", "um `write` com todas as linhas"), lang.t("new rows inside the `<pre>`", "linhas novas dentro do `<pre>`")],
            ]
        )
    }
}
