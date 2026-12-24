import EditorCore
import LearnCore
import LearnUI
import PieceUI
import SwiftUI

// Parte 2: o laço, o estado e os modos.

/// O laço do editor, um passo por clique, com a tela e o estado de cada momento.
struct EditorLoopFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    /// Conta os passos sem parar: o resto por três é a fase, e cada volta gasta uma tecla.
    @State private var step = 0

    private static let turns: [EditExample] = [.l, .x]

    var body: some View {
        let phase = step % 3
        let turn = Self.turns[step / 3 % Self.turns.count]
        let changed = phase == 2
        let stale = lang.t("The state changed, and the screen still shows the old one.", "O estado mudou, e a tela ainda mostra o antigo.")
        let phases = [
            ("display", lang.t("Paint", "Pintar"), lang.t("the screen, from the state", "a tela, a partir do estado")),
            ("keyboard", lang.t("Wait", "Esperar"), lang.t("for a key", "uma tecla")),
            ("arrow.triangle.2.circlepath", lang.t("Change", "Mudar"), lang.t("the state with the key", "o estado com a tecla")),
        ]
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                ForEach(phases.indices, id: \.self) { i in
                    if i > 0 { FigureArrow() }
                    FigureTile(tint: i == phase ? FigureInk.verb : nil) {
                        VStack(alignment: .leading, spacing: 5) {
                            Image(systemName: phases[i].0)
                                .font(Theme.scaled(16, scale: scale, maxFactor: 1.4, weight: .medium))
                                .foregroundStyle(i == phase ? FigureInk.verb : Theme.secondary)
                                .frame(height: 20 * scale.figureScale)
                                .accessibilityHidden(true)
                            FigureTitle(phases[i].1)
                            FigureNote(phases[i].2)
                        }
                    }
                }
            }
            .fixedSize(horizontal: false, vertical: true)
            ReturnArrow()
                .stroke(Theme.tertiary, style: StrokeStyle(lineWidth: 1.5, lineCap: .round, lineJoin: .round))
                .frame(height: 16)
                .padding(.horizontal, 40)
                .accessibilityHidden(true)
            HStack(alignment: .top, spacing: 12) {
                panel(lang.t("Screen", "Tela")) {
                    EditorSnippet(lines: turn.before, cursor: turn.cursor)
                }
                panel(lang.t("Key", "Tecla")) {
                    if phase == 0 { FigureNote(lang.t("none yet", "nenhuma ainda")).padding(.vertical, 6) } else { Keycap(key: turn.keys, tint: FigureInk.verb, size: 15) }
                }
                panel(lang.t("State", "Estado")) {
                    let text = changed ? turn.after[0] : turn.before[0]
                    let col = changed ? turn.landing.col : turn.cursor.col
                    FigureNote(lang.t("text `\(text)`", "texto `\(text)`"))
                    FigureNote(lang.t("column `\(col)`", "coluna `\(col)`"))
                }
            }
            HStack(spacing: 10) {
                Button { step += 1 } label: { Label(lang.t("Next step", "Próximo passo"), systemImage: "arrow.right") }
                    .controlSize(.small)
                FigureNote(changed ? stale : "", reserving: [stale])
            }
        }
        .motionSafeAnimation(.easeOut(duration: 0.2), value: step)
    }

    private func panel(_ title: String, @ViewBuilder content: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            LabelText(title)
            content()
        }
        .frame(maxWidth: .infinity, alignment: .topLeading)
    }
}

/// A volta do laço: da última caixa para a primeira, por baixo.
private struct ReturnArrow: Shape {
    func path(in rect: CGRect) -> Path {
        Path { path in
            path.move(to: CGPoint(x: rect.maxX, y: rect.minY))
            path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY - 6))
            path.addQuadCurve(to: CGPoint(x: rect.maxX - 6, y: rect.maxY), control: CGPoint(x: rect.maxX, y: rect.maxY))
            path.addLine(to: CGPoint(x: rect.minX + 6, y: rect.maxY))
            path.addQuadCurve(to: CGPoint(x: rect.minX, y: rect.maxY - 6), control: CGPoint(x: rect.minX, y: rect.maxY))
            path.addLine(to: CGPoint(x: rect.minX, y: rect.minY))
            path.move(to: CGPoint(x: rect.minX - 5, y: rect.minY + 5))
            path.addLine(to: CGPoint(x: rect.minX, y: rect.minY))
            path.addLine(to: CGPoint(x: rect.minX + 5, y: rect.minY + 5))
        }
    }
}

/// Tudo o que o editor lembra entre uma tecla e a outra, com um valor de exemplo.
struct EditorStateFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale

    var body: some View {
        TileGrid(minimum: 200) {
            tile("text.alignleft", lang.t("Text", "Texto"), "um↵dois", lang.t("the buffer of part 1, with the line index", "o buffer da parte 1, com o índice das linhas"), 1)
            tile("character.cursor.ibeam", "Cursor", lang.t("line 0, column 1", "linha 0, coluna 1"), lang.t("where the next command acts", "onde o próximo comando age"), 2)
            tile("arrow.up.and.down", "want", "3", lang.t("the column `j` and `k` aim for: the `k` came from column 3 to a shorter line", "a coluna que o `j` e o `k` buscam: o `k` veio da coluna 3 para uma linha mais curta"), 2)
            tile("switch.2", lang.t("Mode", "Modo"), "normal", lang.t("normal or insert", "normal ou inserção"), 2)
            tile("ellipsis.rectangle", lang.t("Pending", "Pendente"), "d2", lang.t("the keys of an unfinished command", "as teclas de um comando não terminado"), 3)
            tile("doc.on.clipboard", lang.t("Register", "Registrador"), "dois·", lang.t("what the last `d`, `c` or `y` took", "o que o último `d`, `c` ou `y` levou"), 3)
            tile("magnifyingglass", lang.t("Last search", "Última busca"), "f,", lang.t("the last `f t F T`, for `;` and `,`", "o último `f t F T`, para o `;` e a `,`"), 3)
            tile("repeat", lang.t("Last change", "Última mudança"), "cw azul", lang.t("the command and what it typed, for `.`", "o comando e o que ele digitou, para o `.`"), 4)
            tile("arrow.uturn.backward", lang.t("History", "Histórico"), "↶ 3   ↷ 1", lang.t("the changes to undo and redo", "as mudanças para desfazer e refazer"), 4)
        }
    }

    private func tile(_ symbol: String, _ name: String, _ sample: String, _ note: String, _ part: Int) -> some View {
        FigureTile {
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 7) {
                    Image(systemName: symbol)
                        .foregroundStyle(FigureInk.verb)
                        .frame(width: 18 * scale.figureScale)
                        .accessibilityHidden(true)
                    FigureTitle(name)
                    Spacer(minLength: 4)
                    LabelText(lang.t("part \(part)", "parte \(part)"), tracking: 0)
                }
                .font(Theme.scaled(13, scale: scale, maxFactor: 1.4))
                Text(sample)
                    .font(Theme.scaled(14, scale: scale, maxFactor: 1.4, weight: .medium, design: .monospaced))
                    .foregroundStyle(FigureInk.motion)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                FigureNote(note)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

/// O laço do Kilo e o deste curso, passo a passo.
struct KiloLoopFigure: View {
    @Environment(\.appLanguage) private var lang

    var body: some View {
        let steps = [
            (lang.t("Read a key", "Ler uma tecla"), "keyboard", lang.t("`read()` in raw mode", "`read()` em modo bruto"), lang.t("`keydown`, then `keyName`", "`keydown`, depois `keyName`")),
            (lang.t("Change the state", "Mudar o estado"), "arrow.triangle.2.circlepath", "`editorProcessKeypress()`", "`Editor.key(k)`"),
            (lang.t("Work out the rows", "Calcular as linhas"), "square.stack.3d.up", "`editorRefreshScreen()`", "`layoutScreen`"),
            (lang.t("Paint", "Pintar"), "display", "`write(\"\\x1b[H...\")`", "`<pre>.textContent`"),
        ]
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 10) {
                heading("terminal", lang.t("Kilo, in a terminal", "Kilo, num terminal"), FigureInk.count)
                heading("safari", lang.t("This course, in a page", "Este curso, numa página"), FigureInk.verb)
            }
            ForEach(steps.indices, id: \.self) { i in
                if i > 0 {
                    HStack(spacing: 10) {
                        FigureArrow(symbol: "arrow.down").frame(maxWidth: .infinity)
                        FigureArrow(symbol: "arrow.down").frame(maxWidth: .infinity)
                    }
                }
                HStack(spacing: 10) {
                    step(steps[i].0, steps[i].1, steps[i].2, FigureInk.count)
                    step(steps[i].0, steps[i].1, steps[i].3, FigureInk.verb)
                }
                .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private func heading(_ symbol: String, _ text: String, _ tint: Color) -> some View {
        HStack(spacing: 7) {
            Image(systemName: symbol).foregroundStyle(tint).accessibilityHidden(true)
            FigureTitle(text)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.bottom, 2)
    }

    private func step(_ title: String, _ symbol: String, _ call: String, _ tint: Color) -> some View {
        FigureTile {
            VStack(alignment: .leading, spacing: 5) {
                HStack(spacing: 6) {
                    Image(systemName: symbol).font(.caption).foregroundStyle(tint).accessibilityHidden(true)
                    FigureNote(title)
                }
                FigureNote(call, color: Theme.text)
            }
        }
    }
}

/// A mesma coluna nos dois modos: um bloco sobre o caractere, uma barra antes dele.
struct CursorModesFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @State private var column = 2
    private let word = Array("dois")

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            TileGrid(minimum: 290) {
                mode("Normal", inserting: false, note: column < word.count
                    ? lang.t("on a character: column \(column) is the `\(word[column])`", "sobre um caractere: a coluna \(column) é o `\(word[column])`")
                    : lang.t("there is no character here: the cursor stops at column 3", "não há caractere aqui: o cursor para na coluna 3"))
                mode(lang.t("Insert", "Inserção"), inserting: true, note: column < word.count
                    ? lang.t("between characters: column \(column) is before the `\(word[column])`", "entre caracteres: a coluna \(column) é antes do `\(word[column])`")
                    : lang.t("column 4 is the end of the line, where `a` puts the bar", "a coluna 4 é o fim da linha, onde o `a` põe a barra"))
            }
            HStack(spacing: 8) {
                Button { column -= 1 } label: { Label(lang.t("Column to the left", "Coluna à esquerda"), systemImage: "arrow.left") }
                    .disabled(column == 0)
                Button { column += 1 } label: { Label(lang.t("Column to the right", "Coluna à direita"), systemImage: "arrow.right") }
                    .disabled(column == word.count)
                FigureNote(lang.t("column **\(column)**", "coluna **\(column)**")).monospacedDigit()
            }
            .labelStyle(.iconOnly)
            .controlSize(.small)
        }
        .motionSafeAnimation(.easeOut(duration: 0.15), value: column)
    }

    private func mode(_ name: String, inserting: Bool, note: String) -> some View {
        let side = 34 * scale.figureScale
        let past = !inserting && column == word.count
        return FigureTile {
            VStack(alignment: .leading, spacing: 10) {
                FigureTitle(name)
                HStack(spacing: 0) {
                    ForEach(0...word.count, id: \.self) { i in
                        let block = !inserting && i == min(column, word.count - 1)
                        VStack(spacing: 4) {
                            Text(i < word.count ? String(word[i]) : " ")
                                .font(Theme.scaled(20, scale: scale, maxFactor: 1.4, weight: .medium, design: .monospaced))
                                .foregroundStyle(block ? Color.white : Theme.text)
                                .frame(width: side, height: side * 1.1)
                                .background(block ? CourseID.editor.color.opacity(past ? 0.6 : 1) : .clear, in: RoundedRectangle(cornerRadius: 3))
                                .overlay(alignment: .leading) {
                                    if inserting, i == column {
                                        Capsule().fill(FigureInk.verb).frame(width: 3).offset(x: -1.5)
                                    }
                                }
                            Text("\(i)")
                                .font(Theme.scaled(11, scale: scale, maxFactor: 1.4, weight: i == column ? .bold : .regular).monospacedDigit())
                                .foregroundStyle(i == column ? (past ? Theme.fail : FigureInk.verb) : Theme.secondary)
                                .strikethrough(!inserting && i == word.count)
                        }
                    }
                }
                .accessibilityHidden(true)
                FigureNote(note)
            }
        }
    }
}
