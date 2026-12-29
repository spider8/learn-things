import EditorCore
import LearnCore
import LearnUI
import SwiftUI

// Parte 2, leitura da tela: a janela sobre o texto, as tabulações e o que precisa ser repintado.

enum ScreenFigure: String, FigureGroup {
    case viewport, tabStops = "tab-stops", repaintDiff = "repaint-diff"

    var body: some View {
        switch self {
        case .viewport: ViewportFigure()
        case .tabStops: TabStopsFigure()
        case .repaintDiff: RepaintDiffFigure()
        }
    }
}

// MARK: - viewport

/// Doze linhas e uma janela de quatro, que só anda quando o cursor sai dela.
private struct ViewportFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @State private var editor = MiniEditor((0..<12).map { "\($0)" }, cursor: TextPos(4, 0), height: 4)
    @State private var before = MiniEditor((0..<12).map { "\($0)" }, cursor: TextPos(3, 0), height: 4)
    @State private var key: String?

    private static let row: CGFloat = 20

    var body: some View {
        let s = scale.figureScale
        VStack(spacing: 16) {
            HStack(alignment: .center, spacing: 18) {
                VStack(alignment: .leading, spacing: 6) {
                    LabelText(lang.t("The text", "O texto"))
                    text(s)
                }
                FigureArrow()
                VStack(alignment: .leading, spacing: 6) {
                    LabelText(lang.t("The screen", "A tela"))
                    TerminalRows(rows: editor.rows.map(name), cursor: TextPos(editor.cursor.row - editor.top, 0), columns: 9)
                    VStack(alignment: .leading, spacing: 5) {
                        ValueChip(name: "cursor.row", value: "\(editor.cursor.row)", tint: FigureInk.verb)
                        ValueChip(name: "top", value: "\(editor.top)", tint: FigureInk.motion)
                    }
                    .padding(.top, 6)
                }
            }
            HStack(spacing: 10) {
                ForEach(["j", "k", "gg", "G"], id: \.self) { key in
                    KeyButton(key: key, tint: FigureInk.motion) { move(key) { $0.press(key) } }
                }
            }
            FigureNote(note, reserving: [longest], lines: .center).frame(maxWidth: 560)
        }
        .motionSafeAnimation(.snappy, value: editor)
    }

    private func name(_ line: String) -> String { lang.t("line ", "linha ") + line }

    private func move(_ key: String? = nil, _ change: (inout MiniEditor) -> Void) {
        self.key = key
        before = editor
        change(&editor)
    }

    private func text(_ s: CGFloat) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(editor.lines.indices, id: \.self) { i in
                let here = i == editor.cursor.row
                HStack(spacing: 8) {
                    Tag("\(i)", color: here ? FigureInk.verb : Theme.tertiary, weight: here ? .bold : .regular).frame(width: 18 * s, alignment: .trailing)
                    Tag(name(editor.lines[i]), color: (editor.top..<editor.top + editor.height).contains(i) ? Theme.text : Theme.tertiary, size: 13, mono: true)
                    Spacer(minLength: 0)
                }
                .frame(width: 118 * s, height: Self.row * s)
                .background(here ? FigureInk.verb.opacity(0.2) : .clear)
                .contentShape(.rect)
                .onTapGesture { move { $0.jump(to: i) } }
                .accessibilityAddTraits(here ? [.isButton, .isSelected] : .isButton)
            }
        }
        .overlay(alignment: .top) {
            RoundedRectangle(cornerRadius: 5, style: .continuous)
                .strokeBorder(FigureInk.motion, lineWidth: 2)
                .background(FigureInk.motion.opacity(0.08), in: RoundedRectangle(cornerRadius: 5, style: .continuous))
                .frame(width: 126 * s, height: CGFloat(editor.height) * Self.row * s)
                .offset(y: CGFloat(editor.top) * Self.row * s)
                .allowsHitTesting(false)
        }
        .padding(.horizontal, 4)
    }

    private var note: String {
        let row = editor.cursor.row, height = editor.height
        if editor == before {
            switch key {
            case "j": return lang.t("There is no line below line \(row): `j` does not move the cursor.", "Não há linha abaixo da \(row): o `j` não anda.")
            case "k": return lang.t("There is no line above line \(row): `k` does not move the cursor.", "Não há linha acima da \(row): o `k` não anda.")
            default: return lang.t("The cursor is already on line \(row): nothing changes.", "O cursor já está na linha \(row): nada muda.")
            }
        }
        if editor.top > before.top {
            return lang.t("Line \(row) is below the window, so it moves until that line is the last one: `top` = \(row) − \(height) + 1 = **\(editor.top)**.",
                          "A linha \(row) está abaixo da janela, que desce até essa linha ser a última: `top` = \(row) − \(height) + 1 = **\(editor.top)**.")
        }
        if editor.top < before.top {
            return lang.t("Line \(row) is above the window, so it moves until that line is the first one: `top` = **\(row)**.",
                          "A linha \(row) está acima da janela, que sobe até essa linha ser a primeira: `top` = **\(row)**.")
        }
        return lang.t("Line \(row) is already in the window: `top` stays at **\(editor.top)**, and only the cursor moves.",
                      "A linha \(row) já está na janela: `top` fica em **\(editor.top)**, e só o cursor anda.")
    }

    private var longest: String {
        lang.t("Line 11 is below the window, so it moves until that line is the last one: `top` = 11 − 4 + 1 = **8**.",
               "A linha 11 está abaixo da janela, que desce até essa linha ser a última: `top` = 11 − 4 + 1 = **8**.")
    }
}

// MARK: - tab-stops

/// Uma linha com duas tabulações: cada caractere do texto e as colunas da tela que ele ocupa.
private struct TabStopsFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @State private var letters = 1
    @State private var cursor = 2

    private static let columns = 16
    private static let tab = Theme.warn

    var body: some View {
        let sketch = TabSketch(TabSketch.line(letters: letters))
        let here = min(cursor, sketch.cells.count - 1)
        VStack(spacing: 14) {
            HStack(spacing: 8) {
                Button { retype(1) } label: { Label(lang.t("Type a letter before the tab", "Pôr uma letra antes da tabulação"), systemImage: "plus") }.disabled(letters == 5)
                Button { retype(-1) } label: { Label(lang.t("Take one off", "Tirar uma"), systemImage: "minus") }.disabled(letters == 0)
            }
            .controlSize(.small)
            Measured { width in drawing(sketch, here: here, unit: min(width / CGFloat(Self.columns), 46 * scale.figureScale)) }
            FigureNote(note(sketch, here), reserving: [longest], lines: .center).frame(maxWidth: 560)
        }
        .motionSafeAnimation(.snappy, value: letters)
        .motionSafeAnimation(.snappy, value: cursor)
    }

    /// As letras entram e saem antes da tabulação: o caractere escolhido é empurrado junto.
    private func retype(_ by: Int) {
        if cursor >= letters { cursor += by }
        letters += by
    }

    private func drawing(_ sketch: TabSketch, here: Int, unit: CGFloat) -> some View {
        let s = scale.figureScale, side = min(unit - 3, 34 * s), high = 34 * s
        let top = 20 * s, gap = 52 * s, below = top + high + gap
        let ids = (0..<sketch.cells.count).map { $0 < letters ? $0 : 10 + $0 - letters }
        let textX = { (i: Int) in CGFloat(i) * (side + 3) + side / 2 }
        return VStack(alignment: .leading, spacing: 6) {
            LabelText(lang.t("In the text: one cell each", "No texto: uma célula cada um"))
            ZStack(alignment: .topLeading) {
                // As paradas: de 4 em 4 colunas.
                ForEach(0...Self.columns, id: \.self) { column in
                    let stop = column % TabSketch.stop == 0
                    Rectangle().fill(stop ? FigureInk.motion.opacity(0.7) : Theme.hairline)
                        .frame(width: stop ? 1.5 : 1, height: high + (stop ? 8 : 0))
                        .offset(x: CGFloat(column) * unit - 0.5, y: below)
                    if stop, column < Self.columns { Tag("\(column)", color: FigureInk.motion, weight: .bold).offset(x: CGFloat(column) * unit + 3, y: below + high + 1) }
                }
                ForEach(Array(zip(ids, sketch.cells.indices)), id: \.0) { _, i in
                    let cell = sketch.cells[i], isTab = cell.char == "\t", on = i == here
                    let tint = isTab ? Self.tab : on ? FigureInk.verb : FigureInk.original
                    Wire(from: CGPoint(x: textX(i), y: top + high + 2), to: CGPoint(x: (CGFloat(cell.column) + CGFloat(cell.width) / 2) * unit, y: below - 2))
                        .stroke(tint.opacity(on ? 1 : 0.4), lineWidth: on ? 2 : 1)
                    Tag("\(i)", color: on ? FigureInk.verb : Theme.tertiary, weight: on ? .bold : .regular).frame(width: side).offset(x: textX(i) - side / 2)
                    block(isTab ? "⇥" : String(cell.char), tint: tint, on: on, width: side, height: high)
                        .offset(x: textX(i) - side / 2, y: top)
                        .onTapGesture { cursor = i }
                    block(isTab ? (unit * CGFloat(cell.width) > 34 ? "⇥ \(cell.width)" : "⇥") : String(cell.char), tint: tint, on: on, width: unit * CGFloat(cell.width) - 2, height: high)
                        .offset(x: CGFloat(cell.column) * unit + 1, y: below)
                        .onTapGesture { cursor = i }
                }
            }
            .frame(width: unit * CGFloat(Self.columns), height: below + high + 18 * s, alignment: .topLeading)
            LabelText(lang.t("On the screen: a stop every 4 columns", "Na tela: uma parada a cada 4 colunas"))
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(sketch.cells.map { cell in
            lang.t("\(cell.char == "\t" ? "tab" : String(cell.char)): screen column \(cell.column), width \(cell.width)", "\(cell.char == "\t" ? "tabulação" : String(cell.char)): coluna \(cell.column) da tela, largura \(cell.width)")
        }.joined(separator: ". "))
        .accessibilityAdjustableAction { cursor = min(max(here + ($0 == .increment ? 1 : -1), 0), sketch.cells.count - 1) }
    }

    private func block(_ text: String, tint: Color, on: Bool, width: CGFloat, height: CGFloat) -> some View {
        let shape = RoundedRectangle(cornerRadius: Theme.chipRadius, style: .continuous)
        return shape.fill(tint.opacity(on ? 0.36 : 0.15))
            .overlay(shape.strokeBorder(tint.opacity(on ? 1 : 0.4), lineWidth: on ? 1.75 : 1))
            .overlay { Tag(text, color: Theme.text, size: 13, weight: .medium, mono: true) }
            .frame(width: max(width, 1), height: height)
            .contentShape(.rect)
    }

    private func note(_ sketch: TabSketch, _ here: Int) -> String {
        let cell = sketch.cells[here]
        guard cell.char == "\t" else {
            return lang.t("The `\(cell.char)` is in column **\(here)** of the text and in column **\(cell.column)** of the screen. Click a tab to see its sum.",
                          "O `\(cell.char)` está na coluna **\(here)** do texto e na coluna **\(cell.column)** da tela. Clique numa tabulação para ver a conta dela.")
        }
        return lang.t("This tab starts at screen column \(cell.column). The next multiple of 4 is \(cell.column + cell.width), so it takes \(cell.column + cell.width) − \(cell.column) = **\(cell.width)** \(cell.width == 1 ? "column" : "columns").",
                      "Esta tabulação começa na coluna \(cell.column) da tela. O próximo múltiplo de 4 é \(cell.column + cell.width), então ela ocupa \(cell.column + cell.width) − \(cell.column) = **\(cell.width)** \(cell.width == 1 ? "coluna" : "colunas").")
    }

    private var longest: String {
        lang.t("This tab starts at screen column 10. The next multiple of 4 is 12, so it takes 12 − 10 = **2** columns.",
               "Esta tabulação começa na coluna 10 da tela. O próximo múltiplo de 4 é 12, então ela ocupa 12 − 10 = **2** colunas.")
    }
}

// MARK: - repaint-diff

/// A tela que está lá e a que deveria estar, com as linhas que precisam ser escritas.
private struct RepaintDiffFigure: View {
    @Environment(\.appLanguage) private var lang
    @State private var before = Self.start
    @State private var editor = Self.after
    @State private var key: String? = "dd"

    private static let start = MiniEditor(["um", "dois", "tres", "quatro", "cinco", "seis", "sete", "oito", "nove", "dez"], cursor: TextPos(1, 0), height: 5)
    private static let after = { var editor = start; editor.press("dd"); return editor }()

    var body: some View {
        let paint = RepaintSketch(from: before.rows, to: editor.rows)
        VStack(spacing: 16) {
            FlowLayout(spacing: 10) {
                ForEach(["l", "j", "k", "x", "dd", "G", "gg"], id: \.self) { key in
                    KeyButton(key: key) { press(key) }
                }
                Button {
                    before = Self.start
                    editor = Self.start
                    key = nil
                } label: { Label(lang.t("Restart", "Recomeçar"), systemImage: "arrow.counterclockwise") }
                    .controlSize(.small)
                    .disabled(key == nil)
            }
            HStack(alignment: .top, spacing: 14) {
                screen(lang.t("Already there", "A que já está lá"), before, lit: [])
                VStack(spacing: 4) {
                    if let key { Keycap(key: key, tint: FigureInk.verb, size: 12) }
                    FigureArrow()
                }
                .frame(minWidth: 30, minHeight: 60)
                .padding(.top, 48)
                screen(lang.t("What it should be", "A que deveria estar"), editor, lit: Set(paint.changed))
            }
            FlowLayout(spacing: 8) {
                ValueChip(name: lang.t("rows that differ", "linhas que diferem"), value: lang.t("\(paint.changed.count) of 5", "\(paint.changed.count) de 5"), tint: Theme.warn)
                ValueChip(name: lang.t("if the terminal can scroll", "se o terminal sabe rolar"), value: "\(paint.written.count)", tint: Theme.pass)
            }
            FigureNote(note(paint), reserving: [longest], lines: .center).frame(maxWidth: 560)
        }
        .motionSafeAnimation(.snappy, value: editor)
    }

    private func press(_ key: String) {
        before = editor
        editor.press(key)
        self.key = key
    }

    private func screen(_ title: String, _ editor: MiniEditor, lit: Set<Int>) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            FigureNote(title)
            TerminalRows(rows: editor.rows, cursor: TextPos(editor.cursor.row - editor.top, editor.cursor.col), lit: lit, columns: 11)
        }
    }

    private func note(_ paint: RepaintSketch) -> String {
        if key == nil { return lang.t("Press a key: the rows that light up are the ones to write.", "Aperte uma tecla: as linhas que acenderem são as que precisam ser escritas.") }
        if paint.changed.isEmpty {
            return before == editor
                ? lang.t("Nothing changed: there is nothing to write.", "Nada mudou: não há o que escrever.")
                : lang.t("No row changed. Only the cursor moves, which is one short sequence.", "Nenhuma linha mudou. Só o cursor anda, e isso é uma sequência curta.")
        }
        guard let move = paint.scrolled else {
            return paint.changed.count == 1
                ? lang.t("One row differs, and only it is written.", "Uma linha difere, e só ela é escrita.")
                : lang.t("No row can be reused from another place: \(paint.changed.count) are written.", "Nenhuma linha serve em outro lugar: \(paint.changed.count) são escritas.")
        }
        let first = move.region.lowerBound, last = move.region.upperBound, by = abs(move.by)
        let rows = lang.t(paint.written.count == 1 ? "row " : "rows ", paint.written.count == 1 ? "a " : "as ") + paint.written.map { "\($0)" }.formatted(.list(type: .and).locale(lang.locale))
        return move.by > 0
            ? lang.t("Rows \(first) to \(last) are pushed \(by) up by the terminal itself, and only \(rows) \(paint.written.count == 1 ? "is" : "are") left to write.", "O próprio terminal empurra as linhas \(first) a \(last) para cima em \(by), e falta escrever só \(rows).")
            : lang.t("Rows \(first) to \(last) are pushed \(by) down by the terminal itself, and only \(rows) \(paint.written.count == 1 ? "is" : "are") left to write.", "O próprio terminal empurra as linhas \(first) a \(last) para baixo em \(by), e falta escrever só \(rows).")
    }

    private var longest: String {
        lang.t("Rows 0 to 4 are pushed 3 down by the terminal itself, and only rows 0, 1, and 2 are left to write.",
               "O próprio terminal empurra as linhas 0 a 4 para baixo em 3, e falta escrever só as 0, 1 e 2.")
    }
}
