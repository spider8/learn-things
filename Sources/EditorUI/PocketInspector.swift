import EditorCore
import LearnCore
import LearnUI
import PieceCore
import PieceUI
import SwiftUI

/// The pocket editor panel: the editor state after the last key. The mode and pending keys, the
/// cursor, the register, the buffer structure from the inside, the undo and the tape of the latest
/// keys.
struct PocketInspector: View {
    @Environment(PocketLab.self) private var lab
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                if let state = lab.state {
                    modeSection(state)
                    registerSection(state)
                    if let range = state.range { rangeSection(range, keys: state.keys) }
                    BufferSection(state: state)
                    historySection(state)
                    KeyTape(keys: state.keys, peek: state.peek)
                } else {
                    Text(lang.t("Click the editor and press a key: what changes inside shows up here.",
                                "Clique no editor e aperte uma tecla: o que muda por dentro aparece aqui."))
                        .font(Theme.scaled(13, scale: scale, maxFactor: 1.4))
                        .foregroundStyle(Theme.secondary)
                }
            }
            .padding(20)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .scrollEdgeEffectStyle(.hard, for: .top)
    }

    private func modeSection(_ state: PageState) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            LabelText(lang.t("Editor", "Editor"))
            Grid(alignment: .leading, horizontalSpacing: 12, verticalSpacing: 6) {
                row(lang.t("Mode", "Modo"), modeName(state.mode))
                row(lang.t("Waiting for", "Esperando"), state.pending.isEmpty ? "—" : state.pending, mono: true)
                row(lang.t("Cursor", "Cursor"), lang.t("line \(state.cursor.row + 1), column \(state.cursor.col + 1)",
                                                       "linha \(state.cursor.row + 1), coluna \(state.cursor.col + 1)"))
                row(lang.t("Wanted column", "Coluna desejada"), state.want < 0 ? lang.t("end of line ($)", "fim da linha ($)") : "\(state.want + 1)")
                row(lang.t("Text", "Texto"), lang.t("\(state.lines) lines, \(state.length) characters", "\(state.lines) linhas, \(state.length) caracteres"))
            }
            .font(Theme.scaled(12.5, scale: scale, maxFactor: 1.4).monospacedDigit())
        }
    }

    private func registerSection(_ state: PageState) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            LabelText(lang.t("Unnamed register", "Registrador sem nome"))
            if let register = state.register {
                Text(register.linewise ? lang.t("whole lines", "linhas inteiras") : lang.t("characters", "caracteres"))
                    .font(Theme.scaled(11.5, scale: scale, maxFactor: 1.4))
                    .foregroundStyle(Theme.secondary)
                Text(visible(register.text))
                    .font(Theme.scaled(12.5, scale: scale, maxFactor: 1.4, design: .monospaced))
                    .foregroundStyle(Theme.text)
                    .lineLimit(6)
                    .padding(8)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Theme.fill, in: RoundedRectangle(cornerRadius: Theme.innerRadius, style: .continuous))
                    .textSelection(.enabled)
            } else {
                Text(lang.t("Empty: d, c and y put text here, p and P put a copy in the text.",
                            "Vazio: d, c e y põem texto aqui, p e P colam uma cópia no texto."))
                    .font(Theme.scaled(12.5, scale: scale, maxFactor: 1.4))
                    .foregroundStyle(Theme.secondary)
            }
        }
    }

    /// The range the last operator took, as operatorRange returned it: whole lines or characters
    /// from the start up to before the end.
    private func rangeSection(_ range: PageState.LastRange, keys: [PageState.Key]) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            LabelText(lang.t("Last range", "Último trecho"))
            Text(describe(range))
                .font(Theme.scaled(12.5, scale: scale, maxFactor: 1.4).monospacedDigit())
                .foregroundStyle(Theme.text)
                .fixedSize(horizontal: false, vertical: true)
            if range.at < keys.count {
                Text(lang.t("Closed by the key \(keys[range.at].key). After a y it lights up in the text for a moment.",
                            "Fechado pela tecla \(keys[range.at].key). Depois de um y ele acende no texto por um instante."))
                    .font(Theme.scaled(11.5, scale: scale, maxFactor: 1.4))
                    .foregroundStyle(Theme.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private func describe(_ range: PageState.LastRange) -> String {
        if range.kind == "lines", let first = range.first, let last = range.last {
            return first == last
                ? lang.t("Line \(first + 1), whole", "Linha \(first + 1), inteira")
                : lang.t("Lines \(first + 1) to \(last + 1), whole", "Linhas \(first + 1) a \(last + 1), inteiras")
        }
        let end = range.end ?? range.start
        return lang.t("Characters from \(range.start.row + 1),\(range.start.col + 1) up to \(end.row + 1),\(end.col + 1), which stays out",
                      "Caracteres de \(range.start.row + 1),\(range.start.col + 1) até \(end.row + 1),\(end.col + 1), que fica de fora")
    }

    private func historySection(_ state: PageState) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            LabelText(lang.t("Undo and repeat", "Desfazer e repetir"))
            Grid(alignment: .leading, horizontalSpacing: 12, verticalSpacing: 6) {
                row(lang.t("Can undo", "Dá para desfazer"), changes(state.undo))
                row(lang.t("Can redo", "Dá para refazer"), changes(state.redo))
                row(lang.t("The dot repeats", "O ponto repete"), state.dot.map(visible) ?? "—", mono: true)
            }
            .font(Theme.scaled(12.5, scale: scale, maxFactor: 1.4).monospacedDigit())
        }
    }

    private func changes(_ n: Int) -> String {
        n == 1 ? lang.t("1 change", "1 mudança") : lang.t("\(n) changes", "\(n) mudanças")
    }

    private func row(_ name: String, _ value: String, mono: Bool = false) -> some View {
        GridRow {
            Text(name).foregroundStyle(Theme.secondary)
            Text(value)
                .fontWeight(.semibold)
                .fontDesign(mono ? .monospaced : nil)
                .foregroundStyle(Theme.text)
                .lineLimit(2)
        }
    }

    private func modeName(_ mode: String) -> String {
        switch mode {
        case "insert": lang.t("Insert", "Inserção")
        case "command": lang.t("Command line", "Linha de comando")
        default: "Normal"
        }
    }
}

/// Shows what can't be seen in the text: line break, tab and the spaces at the ends of each line.
func visible(_ text: String) -> String {
    text.split(separator: "\n", omittingEmptySubsequences: false).map { line in
        let head = line.prefix { $0 == " " }, tail = line.dropFirst(head.count).reversed().prefix { $0 == " " }
        return visibleText(String(head)) + line.dropFirst(head.count).dropLast(tail.count) + visibleText(String(tail))
    }
    .joined(separator: "↵").replacingOccurrences(of: "\t", with: "→")
}

/// The same for the screen reader, which doesn't read a space: "cor =, with a space at the end".
func spokenLine(_ line: String, _ lang: AppLanguage) -> String {
    let spaces = line.reversed().prefix { $0 == " " }.count
    guard spaces > 0 else { return line }
    return line.dropLast(spaces) + lang.t(", with ", ", com ")
        + lang.many(spaces, "space", "spaces", "espaço", "espaços") + lang.t(" at the end", " no fim")
}

/// The structure of the buffer in use, with what it holds now.
private struct BufferSection: View {
    @Environment(PocketLab.self) private var lab
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    let state: PageState

    var body: some View {
        let buffer = state.buffer
        VStack(alignment: .leading, spacing: 8) {
            LabelText(lab.buffer.title(lang))
            if lab.isAskingForPieces {
                text(lang.t("The challenge asks about this. The pieces show up here after you answer.", "O desafio pergunta sobre isto. Os pedaços aparecem aqui depois da sua resposta."))
            } else {
                drawing(buffer)
            }
        }
    }

    @ViewBuilder private func drawing(_ buffer: PageState.Buffer) -> some View {
        switch buffer.kind {
        case "lines":
            text(lang.t("An array of \(buffer.lines ?? 0) strings, one per line. Typing a letter rebuilds the string of its line.",
                        "Um array de \(buffer.lines ?? 0) strings, uma por linha. Digitar uma letra refaz a string da linha dela."))
        case "gap":
            gap(buffer)
        case "pieces":
            pieces(buffer)
        default:
            text(lang.t("This buffer does not have the fields the panel reads.", "Este buffer não tem os campos que o painel lê."))
        }
    }

    private func text(_ string: String) -> some View {
        Text(string)
            .font(Theme.scaled(12.5, scale: scale, maxFactor: 1.4))
            .foregroundStyle(Theme.secondary)
            .fixedSize(horizontal: false, vertical: true)
    }

    @ViewBuilder private func gap(_ buffer: PageState.Buffer) -> some View {
        let free = (buffer.gapEnd ?? 0) - (buffer.gapStart ?? 0)
        text(lang.t("\(buffer.size ?? 0) cells, \(free) free in the gap. Typing fills it; typing elsewhere moves it.",
                    "\(buffer.size ?? 0) células, \(free) livres no buraco. Digitar o preenche; digitar noutro lugar o move."))
        GapDrawing(buffer: buffer)
    }

    @ViewBuilder private func pieces(_ buffer: PageState.Buffer) -> some View {
        let list = buffer.pieces ?? []
        let count = list.count == 1 ? lang.t("1 piece", "1 pedaço") : lang.t("\(list.count) pieces", "\(list.count) pedaços")
        text(lang.t("\(count) over two texts: the original file (\(buffer.original ?? 0) characters) and everything typed since (\(buffer.added ?? 0)), which only grows.",
                    "\(count) sobre dois textos: o arquivo original (\(buffer.original ?? 0) caracteres) e tudo o que foi digitado depois (\(buffer.added ?? 0)), que só cresce."))
        PieceBlocks(pieces: list)
    }
}

/// What fits of the gap buffer's array in one row: the text next to the gap, on each side. The side
/// with little text gives up slots to the other.
struct GapWindow {
    let before: [Character]
    let after: [Character]
    /// How many slots the gap takes in the drawing; bigger than that, it is a box with the number inside.
    let gapColumns: Int
    /// How many array cells were left out of the drawing, on each side.
    let hiddenBefore: Int
    let hiddenAfter: Int

    static let widestGap = 3

    init(_ buffer: PageState.Buffer, columns: Int) {
        let start = buffer.gapStart ?? 0, end = buffer.gapEnd ?? 0
        let left = Array(buffer.before ?? ""), right = Array(buffer.after ?? "")
        gapColumns = min(max(end - start, 0), Self.widestGap)
        // With no text after the gap, `gapEnd` points to an empty slot at the end.
        let room = max(columns - gapColumns - (right.isEmpty ? 1 : 0), 0)
        before = left.suffix(max(room / 2, room - right.count))
        after = Array(right.prefix(room - before.count))
        // The array holds UTF-16 units: an emoji is a single drawing, but takes two cells.
        hiddenBefore = max(start - String(before).utf16.count, 0)
        hiddenAfter = max((buffer.size ?? 0) - end - String(after).utf16.count, 0)
    }
}

/// The cells around the gap, with `gapStart` on top and `gapEnd` below, as in the chapter figure.
/// The height doesn't depend on the text, and the width is read in a single pass.
private struct GapDrawing: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    let buffer: PageState.Buffer

    private static let spacing: CGFloat = 2
    /// The cells grow less than the text: at 150% there are still letters on both sides of the gap.
    private var side: CGFloat { 22 * min(scale, 1.15) }

    var body: some View {
        let start = buffer.gapStart ?? 0, end = buffer.gapEnd ?? 0
        GeometryReader { geo in
            let step = side + Self.spacing
            let columns = Int((geo.size.width + Self.spacing) / step)
            let window = GapWindow(buffer, columns: columns)
            let first = window.before.count, last = first + window.gapColumns
            let used = last + max(window.after.count, 1)
            VStack(spacing: 0) {
                VStack(alignment: .leading, spacing: 2) {
                    pointer("gapStart \(start)", column: first, of: used, step: step, above: true)
                    HStack(spacing: Self.spacing) {
                        cells(window.before)
                        hole(end - start, columns: window.gapColumns, step: step)
                        cells(window.after)
                    }
                    pointer("gapEnd \(end)", column: last, of: used, step: step, above: false)
                }
                .frame(width: CGFloat(used) * step - Self.spacing, alignment: .leading)
                HStack {
                    Text(window.hiddenBefore > 0 ? lang.t("← \(window.hiddenBefore) more", "← mais \(window.hiddenBefore)") : lang.t("start of text", "início do texto"))
                    Spacer(minLength: 0)
                    Text(window.hiddenAfter > 0 ? lang.t("\(window.hiddenAfter) more →", "mais \(window.hiddenAfter) →") : lang.t("end of text", "fim do texto"))
                }
                .font(Theme.scaled(11, scale: scale, maxFactor: 1.4).monospacedDigit())
                .foregroundStyle(Theme.secondary)
                .lineLimit(1)
                .padding(.top, 4)
            }
            .frame(maxWidth: .infinity)
        }
        .frame(height: 72 * scale.figureScale + side * 1.1)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(lang.t("Gap from \(start) to \(end), \(end - start) free, between “\(visible(String((buffer.before ?? "").suffix(8))))” and “\(visible(String((buffer.after ?? "").prefix(8))))”",
                                   "Buraco de \(start) a \(end), \(end - start) livres, entre “\(visible(String((buffer.before ?? "").suffix(8))))” e “\(visible(String((buffer.after ?? "").prefix(8))))”"))
    }

    private func cells(_ chars: [Character]) -> some View {
        ForEach(chars.indices, id: \.self) { cell(chars[$0] == "\t" ? "→" : chars[$0]) }
    }

    private func cell(_ char: Character?) -> some View {
        GlyphCell(char: char, tint: char == nil ? FigureInk.verb : nil, side: side / scale.figureScale)
    }

    @ViewBuilder private func hole(_ free: Int, columns: Int, step: CGFloat) -> some View {
        if free > columns {
            let shape = RoundedRectangle(cornerRadius: Theme.chipRadius, style: .continuous)
            // When the word doesn't fit, only the number stays: the sentence above says they are free.
            ViewThatFits(in: .horizontal) {
                Text(lang.t("\(free) free", "\(free) livres"))
                Text(verbatim: "\(free)")
            }
            .font(Theme.scaled(11, scale: scale, maxFactor: 1.4, weight: .semibold).monospacedDigit())
            .foregroundStyle(FigureInk.verb)
            .lineLimit(1)
            .padding(.horizontal, 4)
            .frame(width: CGFloat(columns) * step - Self.spacing, height: side * 1.1)
            .background(FigureInk.verb.opacity(0.13), in: shape)
            .overlay(shape.strokeBorder(FigureInk.verb.opacity(0.7), style: StrokeStyle(lineWidth: 1, dash: [3, 3])))
        } else {
            ForEach(0..<columns, id: \.self) { _ in cell(nil) }
        }
    }

    /// The name and the position, with the arrow in the middle of the slot. In the right half the
    /// text grows leftward.
    private func pointer(_ name: String, column: Int, of used: Int, step: CGFloat, above: Bool) -> some View {
        let left = column * 2 < used
        let text = Text(name)
            .font(Theme.scaled(11, scale: scale, maxFactor: 1.4, weight: .semibold, design: .monospaced))
            .fixedSize()
        let arrow = Image(systemName: above ? "arrowtriangle.down.fill" : "arrowtriangle.up.fill")
            .font(.system(size: 7))
            .frame(width: step - Self.spacing)
        return VStack(alignment: left ? .leading : .trailing, spacing: 1) {
            if above { text; arrow } else { arrow; text }
        }
        .foregroundStyle(FigureInk.verb)
        .frame(width: step - Self.spacing, height: 24 * scale.figureScale,
               alignment: Alignment(horizontal: left ? .leading : .trailing, vertical: above ? .bottom : .top))
        .offset(x: CGFloat(column) * step)
    }
}

/// The pieces in order, as in the chapter figure: the start of each one's text, how many characters
/// were left out, and which span of which of the two texts it comes from.
private struct PieceBlocks: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    let pieces: [PageState.Piece]

    private static let shown = 40
    private static let letters = 12

    var body: some View {
        FlowLayout(spacing: 6) {
            ForEach(Array(pieces.prefix(Self.shown).enumerated()), id: \.offset) { _, piece in block(piece) }
        }
        if pieces.count > Self.shown {
            Text(lang.t("and \(pieces.count - Self.shown) more", "e mais \(pieces.count - Self.shown)"))
                .font(Theme.scaled(11.5, scale: scale, maxFactor: 1.35))
                .foregroundStyle(Theme.secondary)
        }
    }

    private func block(_ piece: PageState.Piece) -> some View {
        let tint = piece.source == "added" ? FigureInk.added : FigureInk.original
        let shape = RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous)
        let head = piece.text.prefix(Self.letters)
        let hidden = piece.length - head.utf16.count
        return VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 6) {
                Text(visibleText(String(head)).replacingOccurrences(of: "\t", with: "→"))
                    .font(Theme.scaled(12.5, scale: scale, maxFactor: 1.4, weight: .medium, design: .monospaced))
                    .foregroundStyle(Theme.text)
                if hidden > 0 {
                    Text(verbatim: "+\(hidden)")
                        .font(Theme.scaled(11, scale: scale, maxFactor: 1.4).monospacedDigit())
                        .foregroundStyle(Theme.secondary)
                        .accessibilityLabel(lang.t("and \(hidden) more characters", "e mais \(hidden) caracteres"))
                }
            }
            Text(verbatim: "\(piece.source) \(piece.start)..\(piece.start + piece.length)")
                .font(Theme.scaled(11, scale: scale, maxFactor: 1.4, design: .monospaced))
                .foregroundStyle(tint)
        }
        .lineLimit(1)
        .padding(.horizontal, 8)
        .padding(.vertical, 5)
        .background(tint.opacity(0.14), in: shape)
        .overlay(shape.strokeBorder(tint.opacity(0.5)))
        .accessibilityElement(children: .combine)
    }
}

/// The latest keys, from the most recent backward, with the mode the editor was left in and the
/// beeps. Clicking one shows in the editor the screen right after it.
private struct KeyTape: View {
    @Environment(PocketLab.self) private var lab
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    let keys: [PageState.Key]
    let peek: Int?

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                LabelText(lang.t("Last keys", "Últimas teclas"))
                Spacer()
                if peek != nil {
                    Button(lang.t("Back to Now", "Voltar para agora")) { lab.peek(nil) }
                        .figureControls()
                }
            }
            if keys.isEmpty {
                Text("—").foregroundStyle(Theme.tertiary)
            } else {
                Text(lang.t("Click a key to see the screen right after it.", "Clique numa tecla para ver a tela logo depois dela."))
                    .font(Theme.scaled(11.5, scale: scale, maxFactor: 1.35))
                    .foregroundStyle(Theme.tertiary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            ForEach(Array(keys.indices.suffix(14).reversed()), id: \.self) { index in
                let key = keys[index]
                let name = key.key == " " ? "<Space>" : key.key
                Button { lab.peek(peek == index ? nil : index) } label: {
                    HStack(spacing: 8) {
                        Text(name)
                            .font(Theme.scaled(12, scale: scale, maxFactor: 1.35, weight: .semibold, design: .monospaced))
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(peek == index ? Theme.accent.opacity(0.25) : Theme.fill,
                                        in: RoundedRectangle(cornerRadius: 4, style: .continuous))
                        Text(describe(key))
                            .font(Theme.scaled(11.5, scale: scale, maxFactor: 1.35))
                            .foregroundStyle(key.beep ? Theme.fail : Theme.secondary)
                            .lineLimit(1)
                        Spacer(minLength: 0)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(lang.t("Key \(name), \(describe(key))", "Tecla \(name), \(describe(key))"))
                .accessibilityAddTraits(peek == index ? .isSelected : [])
            }
        }
    }

    private func describe(_ key: PageState.Key) -> String {
        if key.beep { return lang.t("beep: the command could not run", "apito: o comando não pôde rodar") }
        if !key.pending.isEmpty { return lang.t("waiting: \(key.pending)", "esperando: \(key.pending)") }
        switch key.mode {
        case "insert": return lang.t("Insert mode", "modo Inserção")
        case "command": return lang.t("command line", "linha de comando")
        default: return lang.t("done", "feito")
        }
    }
}
