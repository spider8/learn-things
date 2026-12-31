import EditorCore
import LearnCore
import LearnUI
import PieceUI
import SwiftUI

// Part 4: the change as the unit of undo and repeat.

/// `cwazul<Esc>` key by key: the text changes several times, and the stack gains a single change, at the end.
struct ChangeRecorderFigure: View {
    @Environment(\.appLanguage) private var lang
    /// How many keys have been pressed.
    @State private var pressed = 0

    private static let keys = Keycaps.split("cwazul<Esc>")
    private static let start = EditExample.recorded[0]

    /// The example after `pressed` keys; the first two together make the `cw`.
    private var current: EditExample? { pressed < 2 ? nil : EditExample.recorded[pressed - 2] }

    var body: some View {
        let finished = pressed == Self.keys.count
        VStack(alignment: .leading, spacing: 14) {
            FlowLayout(spacing: 5) {
                ForEach(Self.keys.indices, id: \.self) { i in
                    Button { pressed = i + 1 } label: { Keycap(key: Self.keys[i], tint: i < pressed ? FigureInk.verb : nil, size: 15) }
                        .buttonStyle(.plain)
                }
            }
            TileGrid(minimum: 200) {
                step(1, lang.t("Before the command", "Antes do comando"), lang.t("remember the text and the cursor", "lembrar o texto e o cursor"), lit: pressed == 0) {
                    EditorSnippet(lines: Self.start.before, cursor: Self.start.cursor)
                }
                step(2, lang.t("Run it", "Rodar"), running(after: pressed),
                     reserving: (0...Self.keys.count).map(running), lit: pressed > 0 && !finished) {
                    EditorSnippet(lines: current?.after ?? Self.start.before, cursor: current?.landing ?? Self.start.cursor,
                                  inserting: current?.inserting ?? false)
                }
                step(3, lang.t("After it", "Depois dele"), lang.t("the text is different: push one change", "o texto mudou: empilhar uma mudança"), lit: finished) {
                    Pill(text: finished ? lang.t("1 change", "1 mudança") : lang.t("0 changes", "0 mudanças"),
                         color: finished ? Theme.pass : Theme.secondary, symbol: "square.stack.3d.up")
                }
            }
            HStack(spacing: 8) {
                Button { pressed += 1 } label: { Label(lang.t("Press the next key", "Apertar a próxima tecla"), systemImage: "keyboard") }
                    .disabled(finished)
                Button { pressed = 0 } label: { Label(lang.t("Restart", "Recomeçar"), systemImage: "arrow.counterclockwise") }
                    .disabled(pressed == 0)
            }
            .figureControls()
        }
        .motionSafeAnimation(.easeOut(duration: 0.15), value: pressed)
    }

    private func running(after count: Int) -> String {
        switch count {
        case 0: lang.t("no key yet", "nenhuma tecla ainda")
        case 1: lang.t("`c` waits for a motion", "o `c` espera um movimento")
        case Self.keys.count: lang.t("`<Esc>` ends the command", "o `<Esc>` termina o comando")
        default: lang.t("Insert mode: the command is not over", "modo Inserção: o comando não acabou")
        }
    }

    private func step(_ number: Int, _ title: String, _ note: String, reserving: [String] = [], lit: Bool,
                      @ViewBuilder content: () -> some View) -> some View {
        FigureTile(tint: lit ? FigureInk.verb : nil) {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 8) {
                    StageNumber(number: number)
                    FigureTitle(title)
                }
                content()
                FigureNote(note, reserving: reserving)
            }
        }
    }
}

/// What the editor keeps of a change: texts for `u`, keys for the dot.
struct UndoDotFigure: View {
    @Environment(\.appLanguage) private var lang

    var body: some View {
        let change = EditExample.recorded[EditExample.recorded.count - 1]
        TileGrid(minimum: 280) {
            card("u", lang.t("the text before and after", "o texto antes e depois")) {
                field(lang.t("before", "antes")) { EditorSnippet(lines: change.before) }
                field(lang.t("after", "depois")) { EditorSnippet(lines: change.after) }
                field("cursor") { ValueChip(name: lang.t("column", "coluna"), value: "\(change.cursor.col)") }
            }
            card(".", lang.t("the keys that made it", "as teclas que a fizeram")) {
                field(lang.t("command", "comando")) { Keycaps(keys: "cw") }
                field(lang.t("typed", "digitado")) { Keycaps(keys: "azul<Esc>", tint: FigureInk.added) }
            }
        }
    }

    private func card(_ key: String, _ note: String, @ViewBuilder fields: () -> some View) -> some View {
        FigureTile {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 9) {
                    Keycap(key: key, tint: FigureInk.verb, size: 16)
                    FigureTitle(note)
                }
                fields()
            }
        }
    }

    private func field(_ name: String, @ViewBuilder value: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            LabelText(name, tracking: 0)
            value()
        }
    }
}
