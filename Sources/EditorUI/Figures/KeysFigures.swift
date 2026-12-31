import EditorCore
import LearnCore
import LearnUI
import PieceUI
import SwiftUI

// Part 2: the loop, the state and the modes.

/// The editor's loop, one step per click, with the screen and the state at each moment.
struct EditorLoopFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    /// The remainder by three is the phase, and each turn spends one key.
    @State private var step = 0

    private static let turns: [EditExample] = [.l, .x]

    var body: some View {
        // After the last change it still has to be painted: that's the step in which the erased
        // letter disappears from the screen.
        let closing = step == Self.turns.count * 3
        let phase = step % 3
        let turn = Self.turns[min(step / 3, Self.turns.count - 1)]
        let changed = phase == 2 || closing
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
                    EditorSnippet(lines: closing ? turn.after : turn.before, cursor: closing ? turn.landing : turn.cursor)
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
                Button { step = closing ? 0 : step + 1 } label: {
                    closing ? Label(lang.t("Restart", "Recomeçar"), systemImage: "arrow.counterclockwise") : Label(lang.t("Next step", "Próximo passo"), systemImage: "arrow.right")
                }
                .figureControls()
                FigureNote(phase == 2 ? stale : "", reserving: [stale])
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

/// The loop's return: from the last box to the first, underneath.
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

/// The same column in both modes: a block over the character, a bar before it.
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
            .figureControls()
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
