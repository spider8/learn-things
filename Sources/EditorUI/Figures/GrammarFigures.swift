import EditorCore
import LearnCore
import LearnUI
import PieceUI
import SwiftUI

// Parte 3: a gramática dos comandos, os trechos e o registrador.

/// Uma palavra de um comando, com o papel dela embaixo.
private struct WordTile: View {
    @Environment(\.textScale) private var scale
    let word: String
    let role: String
    let tint: Color
    var optional = false

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: Theme.innerRadius, style: .continuous)
        VStack(spacing: 2) {
            Text(word)
                .font(Theme.scaled(20, scale: scale, maxFactor: 1.4, weight: .bold, design: .monospaced))
                .foregroundStyle(tint)
            Text(role)
                .font(Theme.scaled(11, scale: scale, maxFactor: 1.4))
                .foregroundStyle(Theme.secondary)
                .fixedSize()
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 7)
        .frame(minWidth: 74 * scale.figureScale)
        .background(tint.opacity(0.12), in: shape)
        .overlay(shape.strokeBorder(tint.opacity(0.5), style: StrokeStyle(lineWidth: 1, dash: optional ? [4, 3] : [])))
        .accessibilityElement(children: .combine)
    }
}

/// Três comandos lidos como frases.
struct CommandSentenceFigure: View {
    @Environment(\.appLanguage) private var lang

    var body: some View {
        let count = lang.t("count", "contagem"), verb = lang.t("verb", "verbo"), noun = lang.t("noun", "substantivo")
        VStack(alignment: .leading, spacing: 14) {
            sentence(lang.t("delete six words", "apagar seis palavras")) {
                WordTile(word: "2", role: count, tint: FigureInk.count)
                WordTile(word: "d", role: verb, tint: FigureInk.verb)
                WordTile(word: "3", role: count, tint: FigureInk.count)
                WordTile(word: "w", role: noun, tint: FigureInk.motion)
            }
            Divider()
            sentence(lang.t("change inside the quotes", "mudar dentro das aspas")) {
                WordTile(word: "c", role: verb, tint: FigureInk.verb)
                WordTile(word: "i\"", role: noun, tint: FigureInk.object)
            }
            Divider()
            sentence(lang.t("yank a paragraph", "copiar um parágrafo")) {
                WordTile(word: "y", role: verb, tint: FigureInk.verb)
                WordTile(word: "ap", role: noun, tint: FigureInk.object)
            }
        }
    }

    private func sentence(_ meaning: String, @ViewBuilder words: () -> some View) -> some View {
        let tiles = HStack(spacing: 6) { words() }.fixedSize()
        return ViewThatFits(in: .horizontal) {
            HStack(spacing: 14) {
                tiles
                FigureArrow()
                FigureTitle(meaning).fixedSize()
                Spacer(minLength: 0)
            }
            VStack(alignment: .leading, spacing: 8) {
                tiles
                FigureTitle(meaning)
            }
        }
    }
}

/// Verbos vezes substantivos: cada casa é um comando, e a escolhida diz o que ele faz.
struct VerbNounFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @State private var verb = 0
    @State private var noun = 6

    private static let verbs = ["d", "c", "y"]
    private static let nouns = ["w", "e", "$", "j", "f,", "iw", "i\"", "ap"]

    private var meaning: String {
        let action = [lang.t("delete", "apagar"), lang.t("change", "mudar"), lang.t("yank", "copiar")][verb]
        let object = [
            lang.t("to the start of the next word", "até o começo da próxima palavra"),
            lang.t("to the end of the word", "até o fim da palavra"),
            lang.t("to the end of the line", "até o fim da linha"),
            lang.t("this line and the one below", "esta linha e a de baixo"),
            lang.t("up to the next comma, with it", "até a próxima vírgula, com ela"),
            lang.t("the word under the cursor", "a palavra sob o cursor"),
            lang.t("what is inside the quotes", "o que está dentro das aspas"),
            lang.t("the whole paragraph", "o parágrafo inteiro"),
        ][noun]
        // O cw numa palavra é a exceção que o próximo capítulo explica.
        if verb == 1, noun == 0 { return lang.t("change to the end of the word, like ce", "mudar até o fim da palavra, como o ce") }
        return "\(action) \(object)"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(spacing: 4) {
                HStack(spacing: 4) {
                    Color.clear.frame(maxWidth: .infinity, maxHeight: 1)
                    ForEach(Self.nouns.indices, id: \.self) { n in
                        label(Self.nouns[n], tint: nounTint(n), lit: n == noun)
                    }
                }
                ForEach(Self.verbs.indices, id: \.self) { v in
                    HStack(spacing: 4) {
                        label(Self.verbs[v], tint: FigureInk.verb, lit: v == verb)
                        ForEach(Self.nouns.indices, id: \.self) { n in cell(v, n) }
                    }
                }
            }
            HStack(spacing: 10) {
                Keycap(key: Self.verbs[verb], tint: FigureInk.verb, size: 15)
                Keycap(key: Self.nouns[noun], tint: nounTint(noun), size: 15)
                FigureTitle(meaning)
            }
            FigureNote(lang.t("3 verbs × 8 nouns = **24 commands**, from 11 things to learn.", "3 verbos × 8 substantivos = **24 comandos**, com 11 coisas para aprender."))
        }
        .motionSafeAnimation(.easeOut(duration: 0.12), value: [verb, noun])
    }

    private func nounTint(_ n: Int) -> Color { n < 5 ? FigureInk.motion : FigureInk.object }

    private func label(_ text: String, tint: Color, lit: Bool) -> some View {
        Text(text)
            .font(Theme.scaled(13.5, scale: scale, maxFactor: 1.3, weight: .bold, design: .monospaced))
            .foregroundStyle(tint)
            .frame(maxWidth: .infinity, minHeight: 28 * scale.figureScale)
            .background(tint.opacity(lit ? 0.18 : 0), in: RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous))
            .accessibilityHidden(true)
    }

    private func cell(_ v: Int, _ n: Int) -> some View {
        let chosen = v == verb && n == noun
        let line = v == verb || n == noun
        let shape = RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous)
        return Button {
            verb = v
            noun = n
        } label: {
            Text(Self.verbs[v] + Self.nouns[n])
                .font(Theme.scaled(13, scale: scale, maxFactor: 1.3, weight: chosen ? .bold : .regular, design: .monospaced))
                .foregroundStyle(chosen ? Color.white : Theme.text)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .frame(maxWidth: .infinity, minHeight: 28 * scale.figureScale)
                .background(chosen ? CourseID.editor.color : line ? Theme.selection : Theme.fill, in: shape)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(chosen ? .isSelected : [])
    }
}

/// Um comando pelas quatro peças que o rodam, com o valor que cada uma entrega.
struct CommandPipelineFigure: View {
    @Environment(\.appLanguage) private var lang
    @State private var chosen = "dw"

    private struct Run {
        let example: EditExample
        let motion: String
        var arg: String?
        let piece: String
        /// Onde o objeto de texto começa; um movimento começa no cursor.
        var start: String?
        let to: String
        let kind: String
    }

    private static let runs = [
        Run(example: .dw, motion: "w", piece: "wordMotion", to: "0:8", kind: "exclusive"),
        Run(example: .de, motion: "e", piece: "wordMotion", to: "0:6", kind: "inclusive"),
        Run(example: .dj, motion: "j", piece: "cursorMotion", to: "1:3", kind: "linewise"),
        Run(example: .dft, motion: "f", arg: "t", piece: "findMotion", to: "0:8", kind: "inclusive"),
        Run(example: .diw, motion: "iw", piece: "textObject", start: "0:3", to: "0:6", kind: "inclusive"),
    ]

    var body: some View {
        let run = Self.runs.first { $0.example.keys == chosen } ?? Self.runs[0]
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 10) {
                FigurePicker(label: lang.t("Command", "Comando"), selection: $chosen, options: Self.runs.map { ($0.example.keys, $0.example.keys) })
                FigureNote(lang.t("on this text:", "neste texto:"))
            }
            EditorSnippet(lines: run.example.before, cursor: run.example.cursor)
            VStack(alignment: .leading, spacing: 0) {
                stage(1, "parseCommand", lang.t("reads the keys", "lê as teclas")) {
                    values([("op", "d", FigureInk.verb), ("motion", run.motion, FigureInk.motion)] + (run.arg.map { [("arg", $0, FigureInk.motion)] } ?? []))
                }
                stage(2, run.piece, lang.t("finds where it goes", "acha aonde ele vai")) {
                    values((run.start.map { [("start", $0, FigureInk.motion)] } ?? []) + [("to", run.to, FigureInk.motion), ("kind", run.kind, FigureInk.object)])
                }
                stage(3, "operatorRange", lang.t("turns that into a range", "transforma isso num trecho")) {
                    EditorSnippet(lines: run.example.before, marked: run.example.taken)
                }
                stage(4, "applyOperator", lang.t("changes the text and fills the register", "muda o texto e enche o registrador"), last: true) {
                    EditorSnippet(lines: run.example.after, cursor: run.example.landing, rows: 3)
                    RegisterChip(text: run.example.register)
                }
            }
        }
        .motionSafeAnimation(.easeOut(duration: 0.18), value: chosen)
    }

    /// Um passo: o número na linha que desce, a peça, e o que ela devolve.
    private func stage(_ number: Int, _ piece: String, _ note: String, last: Bool = false, @ViewBuilder output: () -> some View) -> some View {
        HStack(alignment: .top, spacing: 12) {
            StageNumber(number: number)
            VStack(alignment: .leading, spacing: 6) {
                FlowLayout(spacing: 8) {
                    FigureTitle(piece, mono: true)
                    FigureNote(note)
                }
                output()
            }
            .padding(.bottom, last ? 0 : 18)
        }
        .background(alignment: .topLeading) { if !last { StageLine() } }
    }

    private func values(_ pairs: [(String, String, Color)]) -> some View {
        FlowLayout(spacing: 6) {
            ForEach(Array(pairs.enumerated()), id: \.offset) { _, pair in
                ValueChip(name: pair.0, value: pair.1, tint: pair.2)
            }
        }
    }
}

struct StageNumber: View {
    @Environment(\.textScale) private var scale
    let number: Int

    var body: some View {
        Text("\(number)")
            .font(Theme.scaled(12, scale: scale, maxFactor: 1.4, weight: .bold).monospacedDigit())
            .foregroundStyle(FigureInk.verb)
            .frame(width: 24 * scale.figureScale, height: 24 * scale.figureScale)
            .background(FigureInk.verb.opacity(0.16), in: .circle)
    }
}

/// A linha que liga o número de um passo ao do seguinte.
struct StageLine: View {
    @Environment(\.textScale) private var scale

    var body: some View {
        let side = 24 * scale.figureScale
        Rectangle().fill(FigureInk.verb.opacity(0.35)).frame(width: 2)
            .padding(.top, side + 3)
            .padding(.bottom, 3)
            .padding(.leading, side / 2 - 1)
    }
}

/// Um campo e o valor dele.
struct ValueChip: View {
    @Environment(\.textScale) private var scale
    let name: String
    let value: String
    var tint = FigureInk.motion

    var body: some View {
        HStack(spacing: 6) {
            Text(name).foregroundStyle(Theme.secondary)
            Text(value).foregroundStyle(tint).fontWeight(.semibold)
        }
        .font(Theme.scaled(12, scale: scale, maxFactor: 1.4, design: .monospaced))
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(tint.opacity(0.1), in: RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous))
        .accessibilityElement(children: .combine)
    }
}

/// Os três tipos de trecho, no mesmo texto e com o mesmo cursor.
struct RangeKindsFigure: View {
    @Environment(\.appLanguage) private var lang

    var body: some View {
        TileGrid(minimum: 210) {
            tile(.dw, lang.t("Exclusive", "Exclusivo"), lang.t("up to the `t`, without it", "até o `t`, sem ele"))
            tile(.de, lang.t("Inclusive", "Inclusivo"), lang.t("up to the `s`, with it", "até o `s`, com ele"))
            tile(.dj, lang.t("Linewise", "Por linha"), lang.t("this line and the next, whole", "esta linha e a próxima, inteiras"))
        }
    }

    private func tile(_ example: EditExample, _ kind: String, _ note: String) -> some View {
        FigureTile {
            VStack(alignment: .leading, spacing: 9) {
                HStack(spacing: 8) {
                    Keycaps(keys: example.keys)
                    FigureTitle(kind)
                }
                EditorSnippet(lines: example.before, cursor: example.cursor, marked: example.taken)
                FigureNote(note)
                RegisterChip(text: example.register)
            }
        }
    }
}

/// As exceções que o Vim documenta, cada uma com o antes e o depois.
struct RangeExceptionsFigure: View {
    @Environment(\.appLanguage) private var lang

    var body: some View {
        TileGrid(minimum: 290) {
            tile(.cw, lang.t("on a word goes to its end, like `ce`: the space stays", "numa palavra vai até o fim dela, como o `ce`: o espaço fica"))
            tile(.dwAtLineEnd, lang.t("on the last word stops at the end of the line", "na última palavra para no fim da linha"))
            tile(.dbAtLineStart, lang.t("in column 0 deletes the word above and leaves the newline", "na coluna 0 apaga a palavra de cima e deixa a quebra"))
            tile(.d3w, lang.t("from the indent to the end of another line takes whole lines", "do recuo até o fim de outra linha pega as linhas inteiras"))
            tile(.dh, lang.t("in column 0 does nothing, without an error", "na coluna 0 não faz nada, sem erro"))
            tile(.dl, lang.t("on the last character still takes it", "no último caractere ainda o pega"))
        }
    }

    private func tile(_ example: EditExample, _ note: String) -> some View {
        FigureTile {
            VStack(alignment: .leading, spacing: 9) {
                HStack(alignment: .firstTextBaseline, spacing: 9) {
                    Keycaps(keys: example.keys)
                    FigureNote(note)
                }
                BeforeAfter(example: example)
            }
        }
    }
}

/// O mesmo `p` com um registrador de linhas e com um de caracteres.
struct RegisterPutFigure: View {
    @Environment(\.appLanguage) private var lang

    var body: some View {
        TileGrid(minimum: 290) {
            tile(.yyp, "yy", linewise: true, lang.t("the line goes below the cursor's line, whole", "a linha vai para baixo da linha do cursor, inteira"))
            tile(.ywp, "yw", linewise: false, lang.t("the word goes after the cursor, inside the line", "a palavra vai depois do cursor, dentro da linha"))
        }
    }

    private func tile(_ example: EditExample, _ yank: String, linewise: Bool, _ note: String) -> some View {
        FigureTile {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 8) {
                    Keycaps(keys: yank)
                    FigureArrow()
                    RegisterChip(text: example.register)
                }
                ValueChip(name: "linewise", value: linewise ? "true" : "false", tint: linewise ? FigureInk.object : Theme.secondary)
                HStack(spacing: 8) {
                    Keycaps(keys: "p", tint: FigureInk.added)
                    BeforeAfter(example: example, marksTaken: false)
                }
                FigureNote(note)
            }
        }
    }
}

/// Aonde o cursor vai depois de cada operador.
struct CursorLandingFigure: View {
    @Environment(\.appLanguage) private var lang

    var body: some View {
        TileGrid(minimum: 290) {
            tile(.dw, lang.t("`d` and `c` over characters", "`d` e `c` sobre caracteres"), lang.t("the start of the range", "o começo do trecho"), lines: 1)
            tile(.dd, nil, lang.t("the first non-blank of the line that moved up", "o primeiro não branco da linha que subiu"))
            tile(.yiw, lang.t("`y` over characters", "`y` sobre caracteres"), lang.t("the start of the range", "o começo do trecho"))
            tile(.yy, nil, lang.t("stays in its column", "fica na coluna em que estava"))
            tile(.ywp, lang.t("`p` of characters", "`p` de caracteres"), lang.t("the last character put", "o último caractere colado"))
            tile(.y2wp, lang.t("`p` of characters over lines", "`p` de caracteres em várias linhas"), lang.t("the first character put", "o primeiro caractere colado"))
            tile(.yypIndented, lang.t("`p` of lines", "`p` de linhas"), lang.t("the first non-blank of the first line put", "o primeiro não branco da primeira linha colada"))
        }
    }

    private func tile(_ example: EditExample, _ title: String?, _ note: String, lines: Int = .max) -> some View {
        FigureTile {
            VStack(alignment: .leading, spacing: 9) {
                HStack(spacing: 9) {
                    Keycaps(keys: example.keys)
                    if let title { FigureNote(title, color: Theme.text) }
                }
                BeforeAfter(example: example, marksTaken: false, lines: lines)
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Image(systemName: "cursorarrow.rays").font(.caption).foregroundStyle(FigureInk.verb).accessibilityHidden(true)
                    FigureNote(note)
                }
            }
        }
    }
}

/// A forma de um comando do modo Normal: o tracejado pode faltar.
struct CommandGrammarFigure: View {
    @Environment(\.appLanguage) private var lang

    var body: some View {
        let count = lang.t("count", "contagem")
        VStack(alignment: .leading, spacing: 12) {
            lane(lang.t("With a motion or an object", "Com um movimento ou objeto")) {
                WordTile(word: "2", role: count, tint: FigureInk.count, optional: true)
                WordTile(word: "d", role: lang.t("operator", "operador"), tint: FigureInk.verb, optional: true)
                WordTile(word: "3", role: count, tint: FigureInk.count, optional: true)
                WordTile(word: "w", role: lang.t("motion or object", "movimento ou objeto"), tint: FigureInk.motion)
            }
            Divider()
            lane(lang.t("With an action", "Com uma ação")) {
                WordTile(word: "2", role: count, tint: FigureInk.count, optional: true)
                WordTile(word: "p", role: lang.t("action", "ação"), tint: FigureInk.action)
            }
        }
    }

    private func lane(_ title: String, @ViewBuilder words: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            LabelText(title, lines: 2, tracking: 0)
            FlowLayout(spacing: 6) { words() }
        }
    }
}

/// O vocabulário que o leitor de comandos conhece, por papel.
struct CommandWordsFigure: View {
    @Environment(\.appLanguage) private var lang

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            group(lang.t("Operators", "Operadores"), ["d", "c", "y"], FigureInk.verb)
            group(lang.t("Motions", "Movimentos"), ["h", "j", "k", "l", "0", "^", "$", "G", "gg", "w", "W", "b", "B", "e", "E", "ge", "gE", ";", ",", "%"], FigureInk.motion)
            group(lang.t("Motions that take a character", "Movimentos que levam um caractere"), ["f", "t", "F", "T"], FigureInk.motion)
            group(lang.t("Objects: `i` or `a`, then one of these", "Objetos: `i` ou `a`, e depois um destes"),
                  ["w", "W", "p", "\"", "'", "`", "(", ")", "b", "[", "]", "{", "}", "B", "<", ">"], FigureInk.object)
            group(lang.t("Actions", "Ações"), ["i", "a", "I", "A", "o", "O", "p", "P", "u", "<C-r>", ".", ":"], FigureInk.action)
            VStack(alignment: .leading, spacing: 6) {
                FigureNote(lang.t("Shortcuts", "Atalhos"))
                FlowLayout(spacing: 10) {
                    ForEach([("x", "dl"), ("X", "dh"), ("D", "d$"), ("C", "c$"), ("s", "cl"), ("S", "cc"), ("Y", "yy")], id: \.0) { key, full in
                        HStack(spacing: 5) {
                            Keycap(key: key, tint: FigureInk.count, size: 12)
                            FigureArrow()
                            FigureTitle(full, mono: true).fixedSize()
                        }
                        .accessibilityElement(children: .combine)
                    }
                }
            }
        }
    }

    private func group(_ title: String, _ keys: [String], _ tint: Color) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            FigureNote(title)
            FlowLayout(spacing: 4) {
                ForEach(keys, id: \.self) { Keycap(key: $0, tint: tint, size: 12) }
            }
        }
    }
}
