import EditorCore
import LearnCore
import LearnUI
import PieceCore
import PieceUI
import SwiftUI

/// O painel do Editor de bolso: o estado do editor depois da última tecla. O modo e as teclas
/// pendentes, o cursor, o registrador, a estrutura do buffer por dentro, o desfazer e a fita das
/// últimas teclas.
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
        .scrollEdgeEffectStyle(.soft, for: .top)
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

    /// O trecho que o último operador levou, como o operatorRange o devolveu: linhas inteiras ou
    /// caracteres do começo até antes do fim.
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

/// Mostra o que não se vê no texto: quebra de linha, tabulação e espaço no fim.
func visible(_ text: String) -> String {
    text.replacingOccurrences(of: "\n", with: "↵").replacingOccurrences(of: "\t", with: "→")
}

/// A estrutura do buffer em uso, com o que ela guarda agora.
private struct BufferSection: View {
    @Environment(PocketLab.self) private var lab
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    let state: PageState

    var body: some View {
        let buffer = state.buffer
        VStack(alignment: .leading, spacing: 8) {
            LabelText(lab.buffer.title(lang))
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
    }

    private func text(_ string: String) -> some View {
        Text(string)
            .font(Theme.scaled(12.5, scale: scale, maxFactor: 1.4))
            .foregroundStyle(Theme.secondary)
            .fixedSize(horizontal: false, vertical: true)
    }

    @ViewBuilder private func gap(_ buffer: PageState.Buffer) -> some View {
        let start = buffer.gapStart ?? 0
        let end = buffer.gapEnd ?? 0
        text(lang.t("\(buffer.size ?? 0) cells; the gap goes from \(start) to \(end), \(end - start) free. Typing fills it; moving the cursor and typing elsewhere moves it.",
                    "\(buffer.size ?? 0) células; o buraco vai de \(start) a \(end), \(end - start) livres. Digitar o preenche; digitar noutro lugar o move."))
        HStack(spacing: 0) {
            Text(visible(buffer.before ?? ""))
            Text(String(repeating: "·", count: min(max(end - start, 0), 12)))
                .foregroundStyle(CourseID.editor.accessibleColor)
                .background(CourseID.editor.color.opacity(0.15))
            Text(visible(buffer.after ?? ""))
        }
        .font(Theme.scaled(12.5, scale: scale, maxFactor: 1.4, design: .monospaced))
        .lineLimit(1)
        .truncationMode(.head)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(lang.t("Gap from \(start) to \(end)", "Buraco de \(start) a \(end)"))
    }

    @ViewBuilder private func pieces(_ buffer: PageState.Buffer) -> some View {
        let list = buffer.pieces ?? []
        let count = list.count == 1 ? lang.t("1 piece", "1 pedaço") : lang.t("\(list.count) pieces", "\(list.count) pedaços")
        text(lang.t("\(count) over two texts: the original file (\(buffer.original ?? 0) characters) and everything typed since (\(buffer.added ?? 0)), which only grows.",
                    "\(count) sobre dois textos: o arquivo original (\(buffer.original ?? 0) caracteres) e tudo o que foi digitado depois (\(buffer.added ?? 0)), que só cresce."))
        VStack(alignment: .leading, spacing: 3) {
            ForEach(Array(list.prefix(40).enumerated()), id: \.offset) { _, piece in
                HStack(spacing: 8) {
                    Text(piece.source == "added" ? lang.t("added", "acresc.") : "original")
                        .font(Theme.label(9.5, scale: scale))
                        .foregroundStyle(piece.source == "added" ? TokenPalette.string : TokenPalette.identifier)
                        .frame(width: 58 * min(scale, 1.3), alignment: .leading)
                    Text("\(piece.start)+\(piece.length)")
                        .foregroundStyle(Theme.secondary)
                        .frame(width: 64 * min(scale, 1.3), alignment: .leading)
                    Text(visible(piece.text))
                        .foregroundStyle(Theme.text)
                        .lineLimit(1)
                }
                .font(Theme.scaled(11.5, scale: scale, maxFactor: 1.35, design: .monospaced).monospacedDigit())
            }
            if list.count > 40 {
                Text(lang.t("and \(list.count - 40) more", "e mais \(list.count - 40)"))
                    .font(Theme.scaled(11.5, scale: scale, maxFactor: 1.35))
                    .foregroundStyle(Theme.tertiary)
            }
        }
    }
}

/// As últimas teclas, da mais recente para trás, com o modo em que o editor ficou e os apitos.
/// Clicar numa mostra no editor a tela logo depois dela.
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
                        .controlSize(.small)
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
                Button { lab.peek(peek == index ? nil : index) } label: {
                    HStack(spacing: 8) {
                        Text(key.key)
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
                .accessibilityLabel(lang.t("Key \(key.key), \(describe(key))", "Tecla \(key.key), \(describe(key))"))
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
