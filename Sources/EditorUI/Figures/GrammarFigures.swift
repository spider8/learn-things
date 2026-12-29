import EditorCore
import LearnCore
import LearnUI
import PieceUI
import SwiftUI

// Parte 3: a gramática dos comandos.

/// Uma palavra de um comando, com o papel dela embaixo.
struct WordTile: View {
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

    private typealias Word = (text: String, role: String, tint: Color)

    var body: some View {
        let count = lang.t("count", "contagem"), verb = lang.t("verb", "verbo"), noun = lang.t("noun", "substantivo")
        let sentences: [(words: [Word], meaning: String)] = [
            ([("2", count, FigureInk.count), ("d", verb, FigureInk.verb), ("3", count, FigureInk.count), ("w", noun, FigureInk.motion)],
             lang.t("delete six words", "apagar seis palavras")),
            ([("c", verb, FigureInk.verb), ("i\"", noun, FigureInk.object)], lang.t("change inside the quotes", "mudar dentro das aspas")),
            ([("y", verb, FigureInk.verb), ("ap", noun, FigureInk.object)], lang.t("yank a paragraph", "copiar um parágrafo")),
        ]
        ViewThatFits(in: .horizontal) {
            Grid(alignment: .leading, horizontalSpacing: 14, verticalSpacing: 14) {
                ForEach(sentences.indices, id: \.self) { i in
                    if i > 0 { Divider().gridCellUnsizedAxes(.horizontal) }
                    GridRow {
                        tiles(sentences[i].words)
                        FigureArrow()
                        FigureTitle(sentences[i].meaning).fixedSize()
                    }
                }
            }
            VStack(alignment: .leading, spacing: 14) {
                ForEach(sentences.indices, id: \.self) { i in
                    if i > 0 { Divider() }
                    VStack(alignment: .leading, spacing: 8) {
                        tiles(sentences[i].words)
                        FigureTitle(sentences[i].meaning)
                    }
                }
            }
        }
    }

    private func tiles(_ words: [Word]) -> some View {
        HStack(spacing: 6) {
            ForEach(words.indices, id: \.self) { WordTile(word: words[$0].text, role: words[$0].role, tint: words[$0].tint) }
        }
        .fixedSize()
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
        // O cw numa palavra é a exceção que o capítulo "Onde um comando termina" explica.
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
