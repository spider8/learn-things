import EditorCore
import LearnCore
import LearnUI
import SwiftUI

// Parte 1: o gap buffer, a piece table e o índice das linhas, para mexer.

/// Um gap buffer para mexer: digitar e apagar mudam o buraco, e clicar no texto leva o buraco até lá.
struct GapBufferFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @State private var sketch = Self.start
    @State private var typed = 0
    @State private var action = Action.none

    private enum Action { case none, type, grow, erase, move }

    private static let start = GapSketch(before: "um ", gap: 4, after: "dois tres")
    private static let letters = Array("e meio ")
    private static let side: CGFloat = 30

    var body: some View {
        let over = typed == Self.letters.count
        VStack(spacing: 14) {
            FlowLayout(spacing: 8) {
                Button(action: type) { Label(lang.t("Type a letter", "Digitar uma letra"), systemImage: "keyboard") }
                    .disabled(over)
                Button {
                    sketch.erase()
                    action = .erase
                } label: { Label(lang.t("Delete", "Apagar"), systemImage: "delete.left") }
                    .disabled(sketch.gapStart == 0)
                Button {
                    sketch = Self.start
                    typed = 0
                    action = .none
                } label: { Label(lang.t("Restart", "Recomeçar"), systemImage: "arrow.counterclockwise") }
                    .disabled(action == .none)
            }
            .controlSize(.small)
            FlowLayout(spacing: 3) {
                ForEach(Array(sketch.cells.enumerated()), id: \.element.id) { index, cell in
                    slot(index) { self.cell(cell, at: index) }
                }
                // O buraco no fim do array: o `gapEnd` aponta para depois da última célula.
                if sketch.gapEnd == sketch.cells.count { slot(sketch.cells.count) { Color.clear.frame(width: Self.side * scale.figureScale, height: 1) } }
            }
            .accessibilityElement(children: .contain)
            .accessibilityLabel(lang.t("Text “\(sketch.text)”, gap from \(sketch.gapStart) to \(sketch.gapEnd)",
                                       "Texto “\(sketch.text)”, buraco de \(sketch.gapStart) a \(sketch.gapEnd)"))
            VStack(spacing: 8) {
                FigureNote(status + (over ? " " + lang.t("The example text is over: Restart to type again.", "O texto de exemplo acabou: use Recomeçar para digitar de novo.") : ""),
                           reserving: [longest], lines: .center)
                    .frame(maxWidth: 560)
                ValueChip(name: lang.t("copied so far", "copiados até agora"), value: lang.number(sketch.total), tint: Theme.warn)
                    .contentTransition(.numericText())
            }
            .monospacedDigit()
        }
        .motionSafeAnimation(.snappy, value: sketch.cells)
    }

    private func type() {
        action = sketch.isFull ? .grow : .type
        sketch.type(Self.letters[typed])
        typed += 1
    }

    private func cell(_ cell: GapSketch.Cell, at index: Int) -> some View {
        let moved = sketch.moved.contains(cell.id) && cell.char != nil
        return GlyphCell(char: cell.char, tint: cell.char == nil ? FigureInk.verb : moved ? Theme.warn : nil, strong: moved, side: Self.side)
            .contentShape(.rect)
            .onTapGesture {
                guard cell.char != nil else { return }
                // A letra clicada é atravessada: assim o buraco chega às duas pontas do texto.
                sketch.move(to: index < sketch.gapStart ? index : index - (sketch.gapEnd - sketch.gapStart) + 1)
                action = .move
            }
            .accessibilityAddTraits(cell.char == nil ? [] : .isButton)
    }

    private var status: String {
        switch action {
        case .none: return lang.t("The gap is where the next letters go. Click a letter and the gap crosses to the other side of it.",
                                  "O buraco é onde as próximas letras entram. Clique numa letra, e o buraco passa para o outro lado dela.")
        case .type: return lang.t("**0 characters** copied: the letter went into the gap.", "**0 caracteres** copiados: a letra entrou no buraco.")
        case .erase: return lang.t("**0 characters** copied: the cell of the letter became part of the gap.",
                                   "**0 caracteres** copiados: a célula da letra passou a ser do buraco.")
        case .grow: return longest
        case .move: return sketch.copied == 1
            ? lang.t("**1 character** copied to the other side of the gap.", "**1 caractere** copiado para o outro lado do buraco.")
            : lang.t("**\(sketch.copied) characters** copied to the other side of the gap, one by one.",
                     "**\(sketch.copied) caracteres** copiados para o outro lado do buraco, um por um.")
        }
    }

    private var longest: String {
        lang.t("The gap was full: the array doubled, and all **\(sketch.copied) characters** moved to the new one. Only then did the letter go in.",
               "O buraco estava cheio: o array dobrou, e os **\(sketch.copied) caracteres** foram para o novo. Só depois a letra entrou.")
    }

    /// Uma casa do array, com o `gapStart` escrito em cima e o `gapEnd` embaixo.
    private func slot(_ index: Int, @ViewBuilder cell: () -> some View) -> some View {
        VStack(spacing: 2) {
            pointer("gapStart", symbol: "arrowtriangle.down.fill", above: true, shown: index == sketch.gapStart)
            cell()
            pointer("gapEnd", symbol: "arrowtriangle.up.fill", above: false, shown: index == sketch.gapEnd)
        }
        .frame(width: Self.side * scale.figureScale)
    }

    private func pointer(_ name: String, symbol: String, above: Bool, shown: Bool) -> some View {
        let text = Tag(name, color: FigureInk.verb, size: 11.5, weight: .semibold, mono: true)
        let arrow = Image(systemName: symbol).font(.system(size: 7)).foregroundStyle(FigureInk.verb)
        return VStack(spacing: 1) {
            if above { text; arrow } else { arrow; text }
        }
        .frame(width: 1, height: 24 * scale.figureScale, alignment: above ? .bottom : .top)
        .opacity(shown ? 1 : 0)
        .accessibilityHidden(true)
    }
}

/// O texto de uma piece table para editar em qualquer lugar, com as duas strings e os pedaços embaixo.
struct PieceTableFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @State private var sketch = PieceSketch.moments[1]
    @State private var cursor = 4
    @State private var moment: Int? = 1
    @State private var typed = 0

    private static let letters = Array("ainda ")
    /// Onde o cursor fica em cada momento.
    private static let cursors = [2, 4, 9, 10]
    private static let room = 26

    var body: some View {
        VStack(spacing: 16) {
            FigurePicker(label: lang.t("Moment", "Momento"), selection: Binding(get: { moment }, set: { show($0 ?? 0) }), options: [
                (0, lang.t("Open", "Abrir")),
                (1, lang.t("Insert “ e”", "Inserir “ e”")),
                (2, lang.t("Type “ mais”", "Digitar “ mais”")),
                (3, lang.t("Delete “dois ”", "Apagar “dois ”")),
            ])
            VStack(alignment: .leading, spacing: 16) {
                VStack(alignment: .leading, spacing: 6) {
                    LabelText(lang.t("The text: click to place the cursor", "O texto: clique para pôr o cursor"))
                    text
                    HStack(spacing: 8) {
                        Button(action: type) { Label(lang.t("Type a letter", "Digitar uma letra"), systemImage: "keyboard") }
                            .disabled(sketch.added.count >= Self.room)
                        Button(action: erase) { Label(lang.t("Delete", "Apagar"), systemImage: "delete.left") }
                            .disabled(cursor == 0)
                    }
                    .controlSize(.small)
                    .padding(.top, 4)
                }
                VStack(alignment: .leading, spacing: 6) {
                    LabelText(lang.t("Pieces, in order", "Pedaços, em ordem"))
                    FlowLayout(spacing: 6) {
                        ForEach(sketch.pieces) { block($0).transition(.scale(scale: 0.8).combined(with: .opacity)) }
                    }
                    .frame(minHeight: 48 * scale.figureScale, alignment: .topLeading)
                }
                source("original", PieceSketch.original, added: false)
                source("added", sketch.added, added: true)
            }
            FigureNote(note(sketch.outcome), reserving: [.opened, .split, .border, .grew, .removed(cut: 1, gone: 1)].map(note), lines: .center)
                .frame(maxWidth: 560)
        }
        .motionSafeAnimation(.snappy, value: sketch)
    }

    private func show(_ index: Int) {
        moment = index
        sketch = PieceSketch.moments[index]
        cursor = Self.cursors[index]
        typed = 0
    }

    private func type() {
        sketch.insert(cursor, String(Self.letters[typed % Self.letters.count]))
        typed += 1
        cursor += 1
        moment = nil
    }

    private func erase() {
        sketch.delete(cursor - 1, cursor)
        cursor -= 1
        moment = nil
    }

    private func note(_ outcome: PieceSketch.Outcome) -> String {
        switch outcome {
        case .opened: lang.t("One piece covers the whole file, and `added` is empty.", "Um pedaço cobre o arquivo inteiro, e `added` está vazia.")
        case .split: lang.t("In the middle of a piece: it was split in two, and a new one points at `added`. No character of the text was copied.",
                            "No meio de um pedaço: ele foi dividido em dois, e um novo aponta para `added`. Nenhum caractere do texto foi copiado.")
        case .border: lang.t("On a border between pieces: nobody is split, and one piece enters the list.",
                             "Na divisa entre dois pedaços: ninguém é dividido, e um pedaço entra na lista.")
        case .grew: lang.t("Right after what was typed last: the same piece only gets longer.", "Logo depois do último texto digitado: o mesmo pedaço só fica mais comprido.")
        case .removed(_, 0): lang.t("A piece lost a bit of its range. The deleted text is still in its string: no piece points at it.",
                                    "Um pedaço perdeu um trecho. O texto apagado continua na string dele: só que nenhum pedaço aponta para ele.")
        case .removed: lang.t("The piece had no text left and went out of the list. Its characters are still in the string: no piece points at them.",
                              "O pedaço ficou sem texto e saiu da lista. Os caracteres dele continuam na string: só que nenhum pedaço aponta para eles.")
        }
    }

    private func ink(_ added: Bool) -> Color { added ? FigureInk.added : FigureInk.original }

    /// O pedaço que o cursor toca: o que termina nele, e no começo do texto o primeiro.
    private var touched: PieceSketch.Piece? {
        var end = 0
        return sketch.pieces.first { piece in
            end += piece.length
            return cursor <= end
        }
    }

    private var text: some View {
        let owners = sketch.pieces.flatMap { piece in Array(repeating: piece, count: piece.length) }
        let chars = Array(sketch.text)
        return FlowLayout(spacing: 0) {
            ForEach(0...chars.count, id: \.self) { i in
                HStack(spacing: 0) {
                    Capsule().fill(FigureInk.verb).frame(width: 2.5, height: 30 * scale.figureScale).opacity(i == cursor ? 1 : 0)
                        .padding(.horizontal, 0.5)
                    if i < chars.count {
                        GlyphCell(char: chars[i], tint: ink(owners[i].added), strong: owners[i] == touched, side: 25)
                    }
                }
                .contentShape(.rect)
                .onTapGesture { point in cursor = min(point.x > 14 * scale.figureScale ? i + 1 : i, chars.count) }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(lang.t("Text “\(sketch.text)”, cursor at \(cursor)", "Texto “\(sketch.text)”, cursor em \(cursor)"))
        .accessibilityAdjustableAction { cursor = min(max(cursor + ($0 == .increment ? 1 : -1), 0), chars.count) }
    }

    private func source(_ name: String, _ text: String, added: Bool) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            LabelText(name, color: ink(added), tracking: 0)
            if text.isEmpty {
                FigureNote(lang.t("empty", "vazia")).frame(height: 25 * scale.figureScale)
            } else {
                FlowLayout(spacing: 2) {
                    ForEach(Array(text.enumerated()), id: \.offset) { i, char in
                        let owner = sketch.pieces.first { $0.added == added && ($0.start..<$0.end).contains(i) }
                        GlyphCell(char: char, tint: owner == nil ? nil : ink(added), strong: owner != nil && owner == touched, side: 23)
                            .opacity(owner == nil ? 0.45 : 1)
                    }
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(visibleText(text))
            }
        }
    }

    private func block(_ piece: PieceSketch.Piece) -> some View {
        let tint = ink(piece.added), here = piece == touched
        let shape = RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous)
        return VStack(alignment: .leading, spacing: 3) {
            Tag(visibleText(sketch.text(of: piece)), color: Theme.text, size: 14, weight: .medium, mono: true)
            Tag("\(piece.added ? "added" : "original") \(piece.start)..\(piece.end)", color: tint, mono: true)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .background(tint.opacity(here ? 0.24 : 0.1), in: shape)
        .overlay(shape.strokeBorder(tint.opacity(here ? 0.9 : 0.4), lineWidth: here ? 1.5 : 1))
        .accessibilityElement(children: .combine)
    }
}

/// Os começos das linhas antes e depois de uma edição, e a linha de uma posição escolhida.
struct LineIndexFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @State private var moment = Moment.letter
    @State private var chosen = 5

    private enum Moment: CaseIterable { case text, letter, newline, delete }

    private static let text = LineIndexSketch.example
    private static let edits: [Moment: LineIndexEdit] = [
        .letter: LineIndexEdit(text, insert: "a", at: 2),
        .newline: LineIndexEdit(text, insert: "\n", at: 5),
        .delete: LineIndexEdit(text, deleteFrom: 1, to: 5),
    ]

    var body: some View {
        let edit = Self.edits[moment], sketch = edit?.after ?? LineIndexSketch(Self.text)
        let position = min(chosen, sketch.text.count - 1), row = sketch.row(of: position)
        VStack(spacing: 14) {
            FigurePicker(label: lang.t("Moment", "Momento"), selection: $moment, options: [
                (.text, lang.t("The text", "O texto")),
                (.letter, lang.t("An “a” in line 0", "Um “a” na linha 0")),
                (.newline, lang.t("A newline inside “dois”", "Quebra no meio de “dois”")),
                (.delete, lang.t("Delete from 1 to 5", "Apagar de 1 a 5")),
            ])
            FlowLayout(spacing: 3) {
                ForEach(Array(sketch.text.enumerated()), id: \.offset) { index, char in
                    Button { chosen = index } label: {
                        VStack(spacing: 3) {
                            GlyphCell(char: char, tint: sketch.row(of: index) == row ? FigureInk.motion : nil, strong: index == position, side: 30)
                            Tag("\(index)", color: sketch.starts.contains(index) ? FigureInk.motion : Theme.secondary, weight: sketch.starts.contains(index) ? .bold : .regular)
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(lang.t("Position \(index), \(visibleGlyph(char))", "Posição \(index), \(visibleGlyph(char))"))
                }
            }
            VStack(alignment: .leading, spacing: 10) {
                starts(lang.t("before", "antes"), (edit?.old ?? []).map { .init(value: $0.value, fate: $0.fate == .gone ? .gone : .kept) }, row: nil)
                starts(edit == nil ? "starts" : lang.t("after", "depois"), edit?.new ?? sketch.starts.map { .init(value: $0, fate: .kept) }, row: row)
            }
            VStack(spacing: 6) {
                FigureNote(note(moment), color: Theme.text, reserving: Moment.allCases.map(note), lines: .center)
                FigureNote(lang.t(
                    "Position **\(position)** is in line **\(row)**, column **\(position - sketch.starts[row])**: the last start that is not after it is \(sketch.starts[row]).",
                    "A posição **\(position)** está na linha **\(row)**, coluna **\(position - sketch.starts[row])**: o último começo que não passa dela é \(sketch.starts[row])."
                ), lines: .center)
            }
            .frame(maxWidth: 560)
        }
        .motionSafeAnimation(.snappy, value: moment)
    }

    private func note(_ moment: Moment) -> String {
        switch moment {
        case .text: lang.t("Three lines, three starts. The index holds only these numbers.", "Três linhas, três começos. O índice só tem esses números.")
        case .letter: lang.t("No line was born and none went: the starts after the letter gain 1.", "Nenhuma linha nasceu nem sumiu: os começos depois da letra ganham 1.")
        case .newline: lang.t("The newline gives birth to the start 6, and the start after it gains 1.", "A quebra faz nascer o começo 6, e o começo que vem depois ganha 1.")
        case .delete: lang.t("The newline at 2 went away, and the start 3 with it. The start after the cut loses 4.", "A quebra da posição 2 saiu, e o começo 3 foi junto. O começo depois do corte perde 4.")
        }
    }

    private func starts(_ name: String, _ starts: [LineIndexEdit.Start], row: Int?) -> some View {
        HStack(spacing: 6) {
            Tag(name, color: Theme.text, size: 12.5, weight: .semibold, mono: name == "starts")
                .frame(width: 52 * scale.figureScale, alignment: .trailing)
            if starts.isEmpty {
                Color.clear.frame(width: 1, height: 46 * scale.figureScale)
            }
            ForEach(Array(starts.enumerated()), id: \.offset) { line, start in
                VStack(spacing: 3) {
                    Text(verbatim: "\(start.value)")
                        .font(Theme.scaled(15, scale: scale, maxFactor: 1.4, weight: .semibold, design: .monospaced))
                        .foregroundStyle(color(start.fate))
                        .strikethrough(start.fate == .gone)
                    Tag(label(start.fate, line: line), color: start.fate == .kept ? Theme.secondary : color(start.fate))
                }
                .frame(width: 58 * scale.figureScale, height: 46 * scale.figureScale)
                .card(radius: Theme.rowRadius, fill: line == row ? FigureInk.motion.opacity(0.14) : Theme.fill)
                .accessibilityElement(children: .combine)
            }
        }
        .opacity(row == nil && starts.isEmpty ? 0 : 1)
    }

    private func color(_ fate: LineIndexEdit.Start.Fate) -> Color {
        switch fate {
        case .kept: Theme.text
        case .shifted: Theme.warn
        case .gone: Theme.fail
        case .born: Theme.pass
        }
    }

    private func label(_ fate: LineIndexEdit.Start.Fate, line: Int) -> String {
        switch fate {
        case .kept: lang.t("line \(line)", "linha \(line)")
        case .shifted(let by): by > 0 ? "+\(by)" : "−\(-by)"
        case .gone: lang.t("gone", "sai")
        case .born: lang.t("new", "nasce")
        }
    }
}
