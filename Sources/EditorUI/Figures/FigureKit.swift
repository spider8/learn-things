import EditorCore
import LearnCore
import LearnUI
import PieceUI
import SwiftUI

// As peças de desenho que as figuras dos capítulos dividem. Uma cor quer dizer a mesma coisa em
// todas: a contagem, o verbo, o substantivo, o texto original e o acrescentado.

enum FigureInk {
    static let count = TokenPalette.number
    static let verb = CourseID.editor.accessibleColor
    static let motion = TokenPalette.identifier
    static let object = TokenPalette.type
    static let action = TokenPalette.keyword
    static let original = TokenPalette.identifier
    static let added = TokenPalette.string
}

extension CGFloat {
    /// Até onde as células e as fontes de uma figura acompanham o tamanho do texto.
    var figureScale: CGFloat { Swift.min(self, 1.4) }
}

/// Um caractere como ele aparece numa figura: a quebra e o espaço ficam visíveis.
func visibleGlyph(_ char: Character) -> String {
    switch char {
    case "\n": "↵"
    case " ": "·"
    default: String(char)
    }
}

func visibleText(_ text: String) -> String { String(text.map { visibleGlyph($0) }.joined()) }

/// Uma célula de memória com um caractere, ou vazia e tracejada.
struct GlyphCell: View {
    @Environment(\.textScale) private var scale
    let char: Character?
    var tint: Color?
    var strong = false
    var side: CGFloat = 32

    var body: some View {
        let s = scale.figureScale
        let shape = RoundedRectangle(cornerRadius: Theme.chipRadius, style: .continuous)
        let faint = char == "\n" || char == " "
        Text(char.map(visibleGlyph) ?? " ")
            .font(Theme.scaled(side * 0.47, scale: scale, maxFactor: 1.4, weight: .medium, design: .monospaced))
            .foregroundStyle(strong ? tint ?? Theme.text : faint ? Theme.secondary : Theme.text)
            .frame(width: side * s, height: side * 1.1 * s)
            .background((tint ?? .clear).opacity(strong ? 0.24 : 0.13), in: shape)
            .background(Theme.fill, in: shape)
            .overlay {
                if char == nil {
                    shape.strokeBorder((tint ?? Theme.tertiary).opacity(0.7), style: StrokeStyle(lineWidth: 1, dash: [3, 3]))
                } else {
                    shape.strokeBorder(strong ? (tint ?? Theme.tertiary).opacity(0.8) : Theme.hairline)
                }
            }
    }
}

/// Um texto em células pequenas, lado a lado.
struct GlyphStrip: View {
    let text: String
    var tint: (Int) -> Color? = { _ in nil }
    var side: CGFloat = 22

    var body: some View {
        HStack(spacing: 2) {
            ForEach(Array(text.enumerated()), id: \.offset) { i, char in
                let color = tint(i)
                GlyphCell(char: char, tint: color, strong: color != nil, side: side)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(visibleText(text))
    }
}

/// Uma tecla do teclado.
struct Keycap: View {
    @Environment(\.textScale) private var scale
    let key: String
    var tint: Color?
    var size: CGFloat = 13

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: Theme.chipRadius, style: .continuous)
        Text(key)
            .font(Theme.scaled(size, scale: scale, maxFactor: 1.4, weight: .semibold, design: .monospaced))
            .foregroundStyle(tint ?? Theme.text)
            .fixedSize()
            .padding(.horizontal, size * 0.5)
            .padding(.vertical, size * 0.26)
            .frame(minWidth: size * 1.95 * scale.figureScale)
            .background((tint ?? .clear).opacity(0.14), in: shape)
            .background(Theme.panel, in: shape)
            .overlay(shape.strokeBorder((tint ?? Theme.tertiary).opacity(0.45)))
            .padding(.bottom, 2)
            .background((tint ?? Theme.tertiary).opacity(0.45), in: shape)
    }
}

/// As teclas de um comando, uma por tecla, com `<Esc>` inteiro.
struct Keycaps: View {
    let keys: String
    var tint: Color? = FigureInk.verb
    var size: CGFloat = 13

    static func split(_ keys: String) -> [String] {
        keys.matches(of: /<\w+>|./).map { String($0.output) }
    }

    var body: some View {
        HStack(spacing: 3) {
            ForEach(Array(Self.split(keys).enumerated()), id: \.offset) { _, key in
                Keycap(key: key, tint: tint, size: size)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(keys)
    }
}

/// Um editor em miniatura: as linhas, o cursor na forma do modo, e um trecho marcado.
struct EditorSnippet: View {
    @Environment(\.textScale) private var scale
    let lines: [String]
    var cursor: TextPos?
    var inserting = false
    var marked: TextSpan?
    var markTint = FigureInk.verb
    /// Quantas linhas a caixa reserva, para o antes e o depois terem a mesma altura.
    var rows = 0

    var body: some View {
        let s = scale.figureScale
        VStack(alignment: .leading, spacing: 2) {
            ForEach(0..<max(lines.count, rows), id: \.self) { row in
                line(row, s: s)
            }
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 7)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.fill, in: RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(lines.map(visibleText).joined(separator: ", "))
    }

    private func line(_ row: Int, s: CGFloat) -> some View {
        let chars = row < lines.count ? Array(lines[row]) : []
        let whole = row < lines.count && marked?.isLines == true && marked?.contains(row: row, col: 0) == true
        let caret = cursor?.row == row ? cursor?.col : nil
        return HStack(spacing: 0) {
            ForEach(0..<max(chars.count, (caret ?? -1) + 1, 1), id: \.self) { col in
                let here = col == caret
                let taken = !whole && col < chars.count && marked?.contains(row: row, col: col) == true
                Text(col < chars.count ? String(chars[col]) : " ")
                    .foregroundStyle(here && !inserting ? Color.white : Theme.text)
                    // Largura inteira: numa fração de ponto, o trecho marcado mostra as emendas.
                    .frame(width: (8.8 * s).rounded(), height: 20 * s)
                    .background {
                        if here, !inserting {
                            RoundedRectangle(cornerRadius: 2).fill(CourseID.editor.color)
                        }
                    }
                    .background(taken ? markTint.opacity(0.28) : .clear)
                    .overlay(alignment: .leading) {
                        if here, inserting { Rectangle().fill(FigureInk.verb).frame(width: 2) }
                    }
            }
            Spacer(minLength: 0)
        }
        .font(Theme.scaled(13.5, scale: scale, maxFactor: 1.4, design: .monospaced))
        .background(whole ? markTint.opacity(0.28) : .clear, in: RoundedRectangle(cornerRadius: 2))
    }
}

/// O antes e o depois de um comando, com uma seta entre os dois.
struct BeforeAfter: View {
    let example: EditExample
    var marksTaken = true
    /// Só as primeiras linhas, quando as outras não mudam.
    var lines = Int.max

    var body: some View {
        let rows = min(max(example.before.count, example.after.count), lines)
        HStack(spacing: 8) {
            EditorSnippet(lines: Array(example.before.prefix(lines)), cursor: example.cursor, marked: marksTaken ? example.taken : nil, rows: rows)
            FigureArrow()
            EditorSnippet(lines: Array(example.after.prefix(lines)), cursor: example.landing, inserting: example.inserting,
                          marked: example.added, markTint: FigureInk.added, rows: rows)
        }
    }
}

struct FigureArrow: View {
    @Environment(\.textScale) private var scale
    var symbol = "arrow.right"

    var body: some View {
        Image(systemName: symbol)
            .font(Theme.scaled(12, scale: scale, maxFactor: 1.4, weight: .semibold))
            .foregroundStyle(Theme.tertiary)
            .accessibilityHidden(true)
    }
}

/// Texto de apoio dentro de uma figura.
struct FigureNote: View {
    @Environment(\.textScale) private var scale
    let text: String
    var color = Theme.secondary
    /// Os outros textos que podem aparecer no mesmo lugar: a nota já nasce com a altura do maior, e um
    /// botão embaixo dela não foge do ponteiro entre um clique e outro.
    var reserving: [String] = []

    init(_ text: String, color: Color = Theme.secondary, reserving: [String] = []) {
        self.text = text
        self.color = color
        self.reserving = reserving
    }

    var body: some View {
        ZStack(alignment: .topLeading) {
            ForEach(reserving, id: \.self) { line($0).hidden() }
            line(text)
        }
    }

    private func line(_ text: String) -> some View {
        Text(MarkdownText.attributed(text, size: max(12.5 * min(scale, 1.6), Theme.minimumSize)))
            .foregroundStyle(color)
            .multilineTextAlignment(.leading)
            .fixedSize(horizontal: false, vertical: true)
    }
}

struct FigureTitle: View {
    @Environment(\.textScale) private var scale
    let text: String
    var color = Theme.text
    var mono = false

    init(_ text: String, color: Color = Theme.text, mono: Bool = false) {
        self.text = text
        self.color = color
        self.mono = mono
    }

    var body: some View {
        Text(text)
            .font(Theme.scaled(13, scale: scale, maxFactor: 1.6, weight: .semibold, design: mono ? .monospaced : .default))
            .foregroundStyle(color)
            .fixedSize(horizontal: false, vertical: true)
    }
}

/// Uma caixa dentro do cartão da figura.
struct FigureTile<Content: View>: View {
    var tint: Color?
    @ViewBuilder let content: Content

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: Theme.innerRadius, style: .continuous)
        content
            .padding(12)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .background((tint ?? .clear).opacity(0.1), in: shape)
            .background(Theme.fill, in: shape)
            .overlay(shape.strokeBorder(tint?.opacity(0.5) ?? Theme.hairline))
    }
}

/// Caixas de mesma altura em colunas que cabem na largura.
struct TileGrid<Content: View>: View {
    @Environment(\.textScale) private var scale
    var minimum: CGFloat = 210
    @ViewBuilder let content: Content

    var body: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: minimum * scale.figureScale), spacing: 10)], spacing: 10) { content }
    }
}

/// A escolha de um momento ou exemplo da figura: segmentada, ou num menu quando não cabe.
struct FigurePicker<Value: Hashable>: View {
    let label: String
    @Binding var selection: Value
    let options: [(Value, String)]

    var body: some View {
        ViewThatFits(in: .horizontal) {
            picker.pickerStyle(.segmented).fixedSize()
            picker.pickerStyle(.menu).fixedSize()
        }
        .controlSize(.small)
    }

    private var picker: some View {
        Picker(label, selection: $selection) {
            ForEach(options, id: \.0) { Text($0.1).tag($0.0) }
        }
        .labelsHidden()
    }
}

/// O conteúdo do registrador, com o que ele lembra além do texto.
struct RegisterChip: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    let text: String

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: "doc.on.clipboard")
                .foregroundStyle(FigureInk.added)
                .accessibilityLabel(lang.t("Register", "Registrador"))
            Text(visibleText(text))
                .foregroundStyle(Theme.text)
                .lineLimit(2)
        }
        .font(Theme.scaled(12, scale: scale, maxFactor: 1.4, design: .monospaced))
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(FigureInk.added.opacity(0.12), in: RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous))
    }
}
