import EditorCore
import LearnCore
import LearnUI
import PieceUI
import SwiftUI

// Parte 1: o arquivo e as estruturas que guardam o texto.

/// Cada caractere de um arquivo sobre o byte dele; o escolhido mostra a conta do hexadecimal.
struct BytesFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @State private var selected = 0
    private let lines = ["um\n", "dois\n"]

    var body: some View {
        VStack(spacing: 14) {
            FlowLayout(spacing: 12) {
                ForEach(lines.indices, id: \.self) { row in
                    VStack(alignment: .leading, spacing: 6) {
                        LabelText(lang.t("Line \(row + 1)", "Linha \(row + 1)"))
                        HStack(spacing: 4) {
                            ForEach(Array(lines[row].enumerated()), id: \.offset) { col, char in
                                column(char, index: (row == 0 ? 0 : lines[0].count) + col)
                            }
                        }
                    }
                }
            }
            calculation
        }
    }

    private func column(_ char: Character, index: Int) -> some View {
        let byte = char.asciiValue ?? 0
        let chosen = index == selected
        let tint = char == "\n" ? FigureInk.verb : FigureInk.motion
        return Button { selected = index } label: {
            VStack(spacing: 4) {
                GlyphCell(char: char, tint: tint, strong: chosen, side: 36)
                Text(hex(byte))
                    .font(Theme.scaled(13, scale: scale, maxFactor: 1.4, weight: chosen ? .bold : .regular, design: .monospaced))
                    .foregroundStyle(chosen ? tint : Theme.secondary)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(visibleGlyph(char)), \(hex(byte))")
        .accessibilityAddTraits(chosen ? .isSelected : [])
    }

    private var calculation: some View {
        let char = Array(lines.joined())[selected]
        let byte = char.asciiValue ?? 0
        let name = char == "\n" ? lang.t("the newline", "a quebra de linha") : lang.t("the code of `\(char)`", "o código do `\(char)`")
        return FigureNote("`\(hex(byte))` = \(byte / 16) × 16 + \(byte % 16) = **\(byte)**, \(name)")
            .monospacedDigit()
    }

    private func hex(_ byte: UInt8) -> String { (byte < 16 ? "0" : "") + String(byte, radix: 16) }
}

/// Três arquivos e o que `openText` faz de cada um.
struct OpenTextFigure: View {
    @Environment(\.appLanguage) private var lang
    private let files = [("um\ndois\n", "um\ndois", true), ("um\ndois", "um\ndois", false), ("", "", false)]

    var body: some View {
        ViewThatFits(in: .horizontal) {
            Grid(alignment: .leading, horizontalSpacing: 16, verticalSpacing: 12) {
                GridRow {
                    LabelText(lang.t("File", "Arquivo"))
                    Color.clear.frame(width: 1, height: 1)
                    LabelText(lang.t("Text in the buffer", "Texto no buffer"))
                    LabelText("finalNewline", tracking: 0)
                }
                ForEach(files.indices, id: \.self) { i in
                    GridRow {
                        strip(files[i].0, last: files[i].2)
                        FigureArrow()
                        strip(files[i].1)
                        flag(files[i].2)
                    }
                }
            }
            VStack(alignment: .leading, spacing: 14) {
                ForEach(files.indices, id: \.self) { i in
                    VStack(alignment: .leading, spacing: 6) {
                        strip(files[i].0, last: files[i].2)
                        HStack(spacing: 8) {
                            FigureArrow(symbol: "arrow.turn.down.right")
                            strip(files[i].1)
                            flag(files[i].2)
                        }
                    }
                }
            }
        }
    }

    @ViewBuilder private func strip(_ text: String, last: Bool = false) -> some View {
        if text.isEmpty {
            FigureNote(lang.t("empty", "vazio")).padding(.vertical, 4)
        } else {
            GlyphStrip(text: text) { last && $0 == text.count - 1 ? FigureInk.verb : nil }
        }
    }

    private func flag(_ on: Bool) -> some View {
        Pill(text: on ? "true" : "false", color: on ? FigureInk.verb : Theme.secondary, symbol: on ? "checkmark" : "minus")
    }
}

/// As quatro perguntas que todo buffer responde, cada uma feita ao mesmo texto.
struct BufferContractFigure: View {
    @Environment(\.appLanguage) private var lang
    private let text = "um dois"

    var body: some View {
        TileGrid(minimum: 290) {
            tile("length", lang.t("how many characters the text has", "quantos caracteres o texto tem")) {
                GlyphStrip(text: text)
                result("7")
            }
            tile("slice(3, 7)", lang.t("the text between two positions", "o texto entre duas posições")) {
                GlyphStrip(text: text) { $0 >= 3 ? FigureInk.motion : nil }
                result("'dois'")
            }
            tile("insert(2, ' e')", lang.t("puts text at a position", "põe texto numa posição")) {
                GlyphStrip(text: "um e dois") { (2..<4).contains($0) ? FigureInk.added : nil }
            }
            tile("delete(0, 3)", lang.t("removes the text between two positions", "tira o texto entre duas posições")) {
                GlyphStrip(text: text) { $0 < 3 ? Theme.fail : nil }
                result("'dois'")
            }
        }
    }

    private func tile(_ call: String, _ note: String, @ViewBuilder demo: () -> some View) -> some View {
        FigureTile {
            VStack(alignment: .leading, spacing: 8) {
                FigureTitle(call, mono: true)
                FigureNote(note)
                VStack(alignment: .leading, spacing: 6) { demo() }.padding(.top, 2)
            }
        }
    }

    private func result(_ value: String) -> some View {
        HStack(spacing: 6) {
            FigureArrow()
            FigureTitle(value, mono: true)
        }
    }
}

/// O array de linhas: o que muda ao digitar uma letra e ao quebrar uma linha.
struct LineArrayFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @State private var moment = Moment.text

    private enum Moment: Hashable { case text, letter, split }
    private enum Change { case none, copied, moved }

    private var rows: [(id: Int, text: String, change: Change)] {
        switch moment {
        case .text: [(0, "um", .none), (1, "dois", .none), (2, "tres", .none), (3, "quatro", .none)]
        case .letter: [(0, "um", .none), (1, "doois", .copied), (2, "tres", .none), (3, "quatro", .none)]
        case .split: [(0, "um", .none), (1, "do", .copied), (4, "is", .copied), (2, "tres", .moved), (3, "quatro", .moved)]
        }
    }

    var body: some View {
        VStack(spacing: 14) {
            FigurePicker(label: lang.t("Edit", "Edição"), selection: $moment, options: [
                (.text, lang.t("The text", "O texto")),
                (.letter, lang.t("Type a letter", "Digitar uma letra")),
                (.split, lang.t("Split a line", "Quebrar uma linha")),
            ])
            VStack(alignment: .leading, spacing: 4) {
                ForEach(Array(rows.enumerated()), id: \.element.id) { index, row in
                    HStack(spacing: 10) {
                        Text("\(index)")
                            .font(Theme.scaled(11.5, scale: scale, maxFactor: 1.4, design: .monospaced))
                            .foregroundStyle(Theme.secondary)
                            .frame(width: 16 * scale.figureScale, alignment: .trailing)
                        GlyphStrip(text: row.text, tint: { _ in color(row.change) }, side: 26)
                        switch row.change {
                        case .none: EmptyView()
                        case .copied: Pill(text: lang.t("new string", "string nova"), color: Theme.warn)
                        case .moved: Pill(text: lang.t("moved down", "desceu uma casa"), color: FigureInk.motion)
                        }
                    }
                }
            }
            .frame(minHeight: 164 * scale.figureScale, alignment: .topLeading)
            FigureNote(note)
        }
        .motionSafeAnimation(.snappy, value: moment)
    }

    private var note: String {
        switch moment {
        case .text: lang.t("Four strings, one per line. The newlines are not stored: they are the gaps between the elements.",
                           "Quatro strings, uma por linha. As quebras não ficam guardadas: são o que separa um elemento do outro.")
        case .letter: lang.t("Only line 1 is copied. The others are not touched.", "Só a linha 1 é copiada. As outras ninguém toca.")
        case .split: lang.t("Two new strings, and every element below moves one place down the array.",
                            "Duas strings novas, e todo elemento de baixo desce uma casa no array.")
        }
    }

    private func color(_ change: Change) -> Color? {
        switch change {
        case .none: nil
        case .copied: Theme.warn
        case .moved: FigureInk.motion
        }
    }
}

/// Um gap buffer para mexer: digitar enche o buraco, e levar o ponto de edição copia caracteres.
struct GapBufferFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @State private var sketch = Self.start
    @State private var typed = 0
    @State private var acted = false

    private static let start = GapSketch(before: "um", gap: 4, after: "dois")
    private static let letters = Array(" e mais")
    private static let side: CGFloat = 32

    var body: some View {
        let canType = typed < Self.letters.count
        VStack(spacing: 14) {
            FlowLayout(spacing: 3) {
                ForEach(Array(sketch.cells.enumerated()), id: \.element.id) { index, cell in
                    slot(index) { GlyphCell(char: cell.char, tint: cell.char == nil ? FigureInk.verb : nil, side: Self.side) }
                }
                // O buraco no fim do array: o `gapEnd` aponta para depois da última célula.
                if sketch.gapEnd == sketch.cells.count { slot(sketch.cells.count) { Color.clear.frame(width: Self.side * scale.figureScale, height: 1) } }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(lang.t("Text “\(sketch.text)”, gap from \(sketch.gapStart) to \(sketch.gapEnd)",
                                       "Texto “\(sketch.text)”, buraco de \(sketch.gapStart) a \(sketch.gapEnd)"))
            FlowLayout(spacing: 8) {
                Button {
                    sketch.type(Self.letters[typed])
                    typed += 1
                    acted = true
                } label: { Label(lang.t("Type a letter", "Digitar uma letra"), systemImage: "keyboard") }
                    .disabled(!canType)
                Button { move(-1) } label: { Label(lang.t("Move left", "Ir para a esquerda"), systemImage: "arrow.left") }
                    .disabled(sketch.gapStart == 0)
                Button { move(1) } label: { Label(lang.t("Move right", "Ir para a direita"), systemImage: "arrow.right") }
                    .disabled(sketch.gapEnd == sketch.cells.count)
                Button {
                    sketch = Self.start
                    typed = 0
                    acted = false
                } label: { Label(lang.t("Restart", "Recomeçar"), systemImage: "arrow.counterclockwise") }
                    .disabled(!acted)
            }
            .controlSize(.small)
            FigureNote(canType ? status : status + " " + lang.t("The example text is over: Restart to type again.",
                                                               "O texto de exemplo acabou: use Recomeçar para digitar de novo."))
                .monospacedDigit()
        }
        .motionSafeAnimation(.snappy, value: sketch.cells)
    }

    private var status: String {
        guard acted else { return lang.t("The gap is where the next letters go.", "O buraco é onde as próximas letras entram.") }
        if sketch.copied > 1 {
            return lang.t("The gap was full: the array doubled, and **\(sketch.copied) characters** were copied.",
                          "O buraco estava cheio: o array dobrou, e **\(sketch.copied) caracteres** foram copiados.")
        }
        if sketch.copied == 1 {
            return lang.t("**1 character** copied to the other side of the gap.", "**1 caractere** copiado para o outro lado do buraco.")
        }
        return lang.t("**0 characters** copied: the letter went into the gap.", "**0 caracteres** copiados: a letra entrou no buraco.")
    }

    private func move(_ distance: Int) {
        sketch.move(distance)
        acted = true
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
        let text = Text(name).font(Theme.scaled(11.5, scale: scale, maxFactor: 1.4, weight: .semibold, design: .monospaced)).fixedSize()
        let arrow = Image(systemName: symbol).font(.system(size: 7))
        return VStack(spacing: 1) {
            if above { text; arrow } else { arrow; text }
        }
        .foregroundStyle(FigureInk.verb)
        .frame(width: 1, height: 24 * scale.figureScale, alignment: above ? .bottom : .top)
        .opacity(shown ? 1 : 0)
    }
}

/// As duas strings de uma piece table e a lista de pedaços, em quatro momentos de uma edição.
struct PieceTableFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @State private var moment = Moment.inserted

    private enum Moment: Hashable { case opened, inserted, typedOn, deleted }

    private var sketch: PieceSketch {
        switch moment {
        case .opened: .opened
        case .inserted: .inserted
        case .typedOn: .typedOn
        case .deleted: .deleted
        }
    }

    var body: some View {
        let sketch = sketch
        VStack(spacing: 16) {
            FigurePicker(label: lang.t("Moment", "Momento"), selection: $moment, options: [
                (.opened, lang.t("Open", "Abrir")),
                (.inserted, lang.t("Insert “ e”", "Inserir “ e”")),
                (.typedOn, lang.t("Type “ mais”", "Digitar “ mais”")),
                (.deleted, lang.t("Delete “dois ”", "Apagar “dois ”")),
            ])
            VStack(alignment: .leading, spacing: 16) {
                source("original", PieceSketch.original, added: false)
                source("added", sketch.added, added: true)
                VStack(alignment: .leading, spacing: 6) {
                    LabelText(lang.t("Pieces, in order", "Pedaços, em ordem"))
                    FlowLayout(spacing: 6) {
                        ForEach(Array(sketch.pieces.enumerated()), id: \.offset) { _, piece in block(piece) }
                    }
                }
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    FigureArrow()
                    FigureTitle(sketch.text, mono: true)
                }
            }
            FigureNote(note)
        }
        .motionSafeAnimation(.snappy, value: moment)
    }

    private var note: String {
        switch moment {
        case .opened: lang.t("One piece covers the whole file, and `added` is empty.", "Um pedaço cobre o arquivo inteiro, e `added` está vazia.")
        case .inserted: lang.t("The piece was split in two, and a new one points at `added`. No character of the original was copied.",
                               "O pedaço foi dividido em dois, e um novo aponta para `added`. Nenhum caractere do original foi copiado.")
        case .typedOn: lang.t("Typing on only makes the middle piece longer.", "Continuar digitando só aumenta o pedaço do meio.")
        case .deleted: lang.t("The last piece was cut in two. The deleted text is still in `original`: no piece points at it.",
                              "O último pedaço foi cortado em dois. O texto apagado continua em `original`: só que nenhum pedaço aponta para ele.")
        }
    }

    private func ink(_ added: Bool) -> Color { added ? FigureInk.added : FigureInk.original }

    private func source(_ name: String, _ text: String, added: Bool) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            LabelText(name, color: ink(added), tracking: 0)
            if text.isEmpty {
                FigureNote(lang.t("empty", "vazia")).frame(height: 24 * scale.figureScale)
            } else {
                GlyphStrip(text: text, tint: { i in
                    sketch.pieces.contains { $0.added == added && ($0.start..<$0.end).contains(i) } ? ink(added) : nil
                }, side: 24)
            }
        }
    }

    private func block(_ piece: PieceSketch.Piece) -> some View {
        let tint = ink(piece.added)
        let shape = RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous)
        return VStack(alignment: .leading, spacing: 3) {
            Text(visibleText(sketch.text(of: piece)))
                .font(Theme.scaled(14, scale: scale, maxFactor: 1.4, weight: .medium, design: .monospaced))
                .foregroundStyle(Theme.text)
            Text("\(piece.added ? "added" : "original") \(piece.start)..\(piece.end)")
                .font(Theme.scaled(11, scale: scale, maxFactor: 1.4, design: .monospaced))
                .foregroundStyle(tint)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .background(tint.opacity(0.14), in: shape)
        .overlay(shape.strokeBorder(tint.opacity(0.5)))
        .accessibilityElement(children: .combine)
    }
}

/// Os começos das linhas e a linha de uma posição escolhida, antes e depois de uma letra.
struct LineIndexFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @State private var edited = false
    @State private var position = 5

    private static let before = LineIndexSketch("um\ndois\ntres")
    private static let after = LineIndexSketch("uma\ndois\ntres")

    var body: some View {
        let sketch = edited ? Self.after : Self.before
        let row = sketch.row(of: position)
        VStack(spacing: 14) {
            FigurePicker(label: lang.t("Moment", "Momento"), selection: $edited, options: [
                (false, lang.t("The text", "O texto")), (true, lang.t("After typing an “a” in line 0", "Depois de um “a” na linha 0")),
            ])
            FlowLayout(spacing: 3) {
                ForEach(Array(sketch.text.enumerated()), id: \.offset) { index, char in
                    Button { position = index } label: {
                        VStack(spacing: 3) {
                            GlyphCell(char: char, tint: sketch.row(of: index) == row ? FigureInk.motion : nil, strong: index == position, side: 30)
                            number(index, strong: sketch.starts.contains(index))
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(lang.t("Position \(index), \(visibleGlyph(char))", "Posição \(index), \(visibleGlyph(char))"))
                }
            }
            HStack(spacing: 8) {
                Text("starts").font(Theme.scaled(13, scale: scale, maxFactor: 1.4, weight: .semibold, design: .monospaced)).foregroundStyle(Theme.text)
                ForEach(Array(sketch.starts.enumerated()), id: \.offset) { line, start in
                    let shifted = start != Self.before.starts[line]
                    VStack(spacing: 3) {
                        Text("\(start)")
                            .font(Theme.scaled(15, scale: scale, maxFactor: 1.4, weight: .semibold, design: .monospaced))
                            .foregroundStyle(line == row ? FigureInk.motion : Theme.text)
                            .contentTransition(.numericText())
                        Text(shifted ? "+1" : lang.t("line \(line)", "linha \(line)"))
                            .font(Theme.scaled(11, scale: scale, maxFactor: 1.4))
                            .foregroundStyle(shifted ? Theme.warn : Theme.secondary)
                    }
                    .frame(width: 58 * scale.figureScale)
                    .padding(.vertical, 6)
                    .card(radius: Theme.rowRadius, fill: line == row ? FigureInk.motion.opacity(0.14) : Theme.fill)
                }
            }
            FigureNote(lang.t(
                "Position **\(position)** is in line **\(row)**, column **\(position - sketch.starts[row])**: the last start that is not after it is \(sketch.starts[row]).",
                "A posição **\(position)** está na linha **\(row)**, coluna **\(position - sketch.starts[row])**: o último começo que não passa dela é \(sketch.starts[row])."
            ))
        }
        .motionSafeAnimation(.snappy, value: edited)
    }

    private func number(_ index: Int, strong: Bool) -> some View {
        Text("\(index)")
            .font(Theme.scaled(11, scale: scale, maxFactor: 1.4, weight: strong ? .bold : .regular).monospacedDigit())
            .foregroundStyle(strong ? FigureInk.motion : Theme.secondary)
    }
}

/// O custo de cada estrutura, com um medidor de três pontos ao lado das palavras.
struct CostsFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale

    private struct Cost {
        let level: Int
        let text: String
    }

    var body: some View {
        let count = Cost(level: 3, text: lang.t("count newlines", "contar quebras"))
        let read = Cost(level: 1, text: lang.t("array read", "ler o array"))
        let zero = Cost(level: 1, text: "0")
        let rows: [(String, [Cost])] = [
            (lang.t("One string", "Uma string"), [Cost(level: 3, text: "n"), zero, count]),
            (lang.t("Array of lines", "Array de linhas"), [Cost(level: 2, text: lang.t("length of the line", "tamanho da linha")), zero, read]),
            ("Gap buffer", [Cost(level: 1, text: lang.t("1, on average", "1, na média")), Cost(level: 2, text: lang.t("the distance", "a distância")), count]),
            ("Piece table", [Cost(level: 2, text: lang.t("find the piece", "achar o pedaço")), zero, count]),
            (lang.t("+ line index", "+ índice"), [Cost(level: 2, text: lang.t("+ lines after", "+ linhas depois")), Cost(level: 1, text: "+ 0"), read]),
        ]
        VStack(alignment: .leading, spacing: 14) {
            FlexTable(
                header: ["", lang.t("Type a letter", "Digitar letra"), lang.t("Move the edit point", "Mover o ponto"),
                         lang.t("Find line k", "Achar a linha k")].map(header),
                rows: rows.map { name, costs in [title(name)] + costs.map(cell) },
                insets: EdgeInsets(top: 7, leading: 6, bottom: 7, trailing: 6)
            ) { $0.isMultiple(of: 2) ? Theme.fill : .clear }
            FlowLayout(spacing: 16) {
                legend(1, lang.t("does not grow with the text", "não cresce com o texto"))
                legend(2, lang.t("grows with part of it", "cresce com uma parte dele"))
                legend(3, lang.t("goes through the whole text", "percorre o texto inteiro"))
            }
        }
    }

    private func minimum(_ text: String) -> CGFloat {
        FlexColumns.longestWord(text, font: .systemFont(ofSize: 12.5 * min(scale, 1.6), weight: .bold)) + 2
    }

    private func header(_ text: String) -> FlexCell {
        FlexCell(minWidth: minimum(text)) { FigureTitle(text, color: Theme.secondary) }
    }

    private func title(_ text: String) -> FlexCell {
        FlexCell(minWidth: minimum(text)) { FigureTitle(text) }
    }

    private func cell(_ cost: Cost) -> FlexCell {
        FlexCell(minWidth: minimum(cost.text) + 28) {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                meter(cost.level)
                FigureNote(cost.text, color: Theme.text)
            }
        }
    }

    private func meter(_ level: Int) -> some View {
        let color = [Theme.pass, Theme.warn, Theme.fail][level - 1]
        return HStack(spacing: 2) {
            ForEach(1...3, id: \.self) { i in
                Circle().fill(i <= level ? color : Theme.progressTrack).frame(width: 6, height: 6)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(lang.t("cost \(level) of 3", "custo \(level) de 3"))
    }

    private func legend(_ level: Int, _ text: String) -> some View {
        HStack(spacing: 7) {
            meter(level)
            FigureNote(text)
        }
    }
}
