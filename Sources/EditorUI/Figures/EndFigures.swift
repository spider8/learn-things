import EditorCore
import LearnCore
import LearnUI
import PieceUI
import SwiftUI

// Part 3, "Where a command ends": the ranges, the register and the cursor.

/// What `d` takes with each motion, from the same cursor: the ends of the range, and whether the
/// cursor goes along.
struct RangeKindsFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @Environment(\.figureStep) private var photographed
    @State private var picked = 0

    private var chosen: Int { photographed.map { $0 % RangeExample.all.count } ?? picked }

    var body: some View {
        let example = RangeExample.all[chosen]
        VStack(spacing: 14) {
            FlowLayout(spacing: 5) {
                Keycap(key: "d", tint: FigureInk.verb, size: 15).padding(.trailing, 6)
                ForEach(RangeExample.all.indices, id: \.self) { i in
                    KeyChoice(key: RangeExample.all[i].motion, tint: i == chosen ? FigureInk.motion : nil) { picked = i }
                }
            }
            FittingCells(widths: [34, 26]) { width in
                VStack(alignment: .leading, spacing: 4) {
                    line(0, example, width: width)
                    ends(example, width: width)
                    line(1, example, width: width)
                }
                .fixedSize()
            }
            FlowLayout(spacing: 6) {
                ValueChip(name: "kind", value: example.kind.rawValue, tint: FigureInk.object)
                if case .chars(let start, let end) = example.edit.taken {
                    ValueChip(name: lang.t("start", "começo"), value: "\(start.col)", tint: FigureInk.motion)
                    ValueChip(name: lang.t("end", "fim"), value: "\(end.col)", tint: FigureInk.motion)
                    ValueChip(name: lang.t("size", "tamanho"), value: "\(end.col) − \(start.col) = \(end.col - start.col)", tint: FigureInk.count)
                } else {
                    ValueChip(name: lang.t("lines", "linhas"), value: "0, 1", tint: FigureInk.motion)
                }
                RegisterChip(text: example.edit.register)
            }
            FigureNote(told(example), color: Theme.text, reserving: RangeExample.all.map(told), lines: .center).frame(maxWidth: 560)
        }
        .motionSafeAnimation(.smooth(duration: 0.25), value: chosen)
    }

    private func line(_ row: Int, _ example: RangeExample, width: CGFloat) -> some View {
        let chars = Array(example.edit.before[row])
        return HStack(spacing: 1) {
            ForEach(chars.indices, id: \.self) { col in
                let taken = example.edit.taken?.contains(row: row, col: col) == true
                let here = example.edit.cursor == TextPos(row, col)
                LetterCell(char: chars[col], tint: taken ? FigureInk.verb : nil, cursor: here ? (taken ? .solid : .hollow) : .none, width: width)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(visibleText(example.edit.before[row]))
    }

    /// The two ends under the letters: the start one filled, the end one hollow, because it is excluded.
    private func ends(_ example: RangeExample, width: CGFloat) -> some View {
        let pitch = width + 1, height = 12 * scale.figureScale
        var from = 0, to = example.edit.before[0].count
        if case .chars(let start, let end) = example.edit.taken { (from, to) = (start.col, end.col) }
        return ZStack(alignment: .leading) {
            Capsule().fill(FigureInk.verb.opacity(0.6)).frame(width: CGFloat(to - from) * pitch - 1, height: 3).offset(x: CGFloat(from) * pitch)
            Circle().fill(FigureInk.verb).frame(width: 9, height: 9).offset(x: CGFloat(from) * pitch)
            Circle().fill(Theme.panel).stroke(FigureInk.verb, lineWidth: 2).frame(width: 9, height: 9).offset(x: CGFloat(to) * pitch - 5)
        }
        .frame(height: height)
        .opacity(example.kind == .linewise ? 0 : 1)
        .accessibilityHidden(true)
    }

    private func told(_ example: RangeExample) -> String {
        let motion = example.motion
        switch example.kind {
        case .linewise:
            return lang.t("`\(motion)` goes to another line, and both lines go whole.", "O `\(motion)` vai a outra linha, e as duas vão inteiras.")
        case .exclusive:
            return example.backward
                ? lang.t("`\(motion)` walks back. The one left out is the character under the cursor.", "O `\(motion)` anda para trás. Quem fica de fora é o caractere sob o cursor.")
                : lang.t("`\(motion)` walks forward. The one left out is the character it stops on.", "O `\(motion)` anda para a frente. Quem fica de fora é o caractere em que ele para.")
        case .inclusive:
            return example.backward
                ? lang.t("`\(motion)` walks back and leaves nothing out: the character under the cursor goes too.", "O `\(motion)` anda para trás e não deixa ninguém de fora: o caractere sob o cursor vai junto.")
                : lang.t("`\(motion)` walks forward and takes the character it stops on.", "O `\(motion)` anda para a frente e leva o caractere em que ele para.")
        }
    }
}

/// One Vim exception at a time: the range the motion gives, what the rule does with it, and the result.
struct RangeExceptionsFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.figureStep) private var photographed
    @State private var picked = 0

    private static let all = RangeException.all
    private var chosen: Int { photographed.map { $0 % Self.all.count } ?? picked }

    var body: some View {
        let exception = Self.all[chosen], edit = exception.edit
        VStack(spacing: 14) {
            FlowLayout(spacing: 10) {
                ForEach(Self.all.indices, id: \.self) { i in
                    Button { picked = i } label: { Keycaps(keys: Self.all[i].edit.keys, tint: i == chosen ? FigureInk.verb : nil, size: 15).contentShape(Rectangle()) }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(i == chosen ? .isSelected : [])
                }
            }
            TileGrid(minimum: 190) {
                stage(1, lang.t("What the motion gives", "O que o movimento dá"), plain, chosen) {
                    EditorSnippet(lines: edit.before, cursor: edit.cursor, marked: exception.plain, markTint: FigureInk.motion, rows: 3)
                }
                stage(2, lang.t("What the rule changes", "O que a regra muda"), rule, chosen) {
                    EditorSnippet(lines: edit.before, cursor: edit.cursor, marked: edit.taken, rows: 3)
                }
                stage(3, lang.t("The result", "O resultado"), result, chosen) {
                    EditorSnippet(lines: edit.after, cursor: edit.landing, inserting: edit.inserting, rows: 3)
                }
            }
        }
        .motionSafeAnimation(.easeOut(duration: 0.18), value: chosen)
    }

    private func stage(_ number: Int, _ title: String, _ notes: [String], _ index: Int, @ViewBuilder drawing: () -> some View) -> some View {
        FigureTile {
            VStack(alignment: .leading, spacing: 9) {
                HStack(spacing: 8) {
                    StageNumber(number: number)
                    FigureTitle(title)
                }
                drawing()
                FigureNote(notes[index], reserving: notes)
            }
        }
    }

    private var plain: [String] {
        [
            lang.t("`w`, exclusive: up to the `t`, with the space.", "O `w`, exclusivo: até o `t`, com o espaço."),
            lang.t("`w` goes to the `t` of the line below: the newline is in the range.", "O `w` vai ao `t` da linha de baixo: a quebra está no trecho."),
            lang.t("`b` goes to the `d` of the line above: the newline is in the range.", "O `b` vai ao `d` da linha de cima: a quebra está no trecho."),
            lang.t("Three words, from the indent to the last `s`: `w` already stops at the end of the line.", "Três palavras, do recuo até o último `s`: o `w` já para no fim da linha."),
            lang.t("`h` has nowhere to go and fails.", "O `h` não tem para onde ir e falha."),
            lang.t("`l` has nowhere to go and fails.", "O `l` não tem para onde ir e falha."),
        ]
    }

    private var rule: [String] {
        [
            lang.t("On a word, `cw` goes to its end, like `ce`: the space stays.", "Numa palavra, o `cw` vai até o fim dela, como o `ce`: o espaço fica."),
            lang.t("With an operator waiting, `w` stops at the end of the line.", "Com um operador esperando, o `w` para no fim da linha."),
            lang.t("An exclusive range that ends in column 0 stops at the end of the line above.", "Um trecho exclusivo que termina na coluna 0 para no fim da linha de cima."),
            lang.t("From the indent to the end of another line, `d` takes whole lines.", "Do recuo até o fim de outra linha, o `d` leva linhas inteiras."),
            lang.t("With an operator waiting, it covers nothing and does not fail.", "Com um operador esperando, não cobre nada e não falha."),
            lang.t("With an operator waiting, it takes the last character.", "Com um operador esperando, leva o último caractere."),
        ]
    }

    private var result: [String] {
        [
            lang.t("You type the new word, and the space is already there.", "Você digita a palavra nova, e o espaço já está lá."),
            lang.t("The two lines stay apart.", "As duas linhas continuam separadas."),
            lang.t("The two lines stay apart.", "As duas linhas continuam separadas."),
            lang.t("No line with only the indent is left.", "Não sobra uma linha só com o recuo."),
            lang.t("The text stays, without a beep.", "O texto fica, sem apito."),
            lang.t("`x` works on the last character: it is `dl`.", "O `x` funciona no último caractere: ele é o `dl`."),
        ]
    }
}

/// The same `p` with a linewise register and with a characterwise one.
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

/// Where the cursor goes after each operator, one command at a time.
struct CursorLandingFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @Environment(\.figureStep) private var photographed
    @State private var picked = 0

    private static let all: [EditExample] = [.dw, .dd, .yiw, .yy, .ywp, .y2wp, .yypIndented]
    private var chosen: Int { photographed.map { $0 % Self.all.count } ?? picked }

    var body: some View {
        let example = Self.all[chosen]
        VStack(spacing: 14) {
            FlowLayout(spacing: 10) {
                ForEach(Self.all.indices, id: \.self) { i in
                    Button { picked = i } label: { Keycaps(keys: Self.all[i].keys, tint: i == chosen ? FigureInk.verb : nil, size: 15).contentShape(Rectangle()) }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(i == chosen ? .isSelected : [])
                }
            }
            HStack(spacing: 10) {
                EditorSnippet(lines: example.before, cursor: example.cursor, rows: 3)
                FigureArrow()
                EditorSnippet(lines: example.after, cursor: example.landing, marked: example.added, markTint: FigureInk.added, rows: 3)
            }
            .frame(maxWidth: 460 * scale.figureScale)
            FigureNote(notes[chosen], color: Theme.text, reserving: notes, lines: .center).frame(maxWidth: 560)
        }
        .motionSafeAnimation(.easeOut(duration: 0.18), value: chosen)
    }

    private var notes: [String] {
        [
            lang.t("`d` and `c` over characters: the start of the range.", "`d` e `c` sobre caracteres: o começo do trecho."),
            lang.t("`d` of lines: the first non-blank of the line that moved up.", "`d` de linhas: o primeiro não branco da linha que subiu."),
            lang.t("`y` over characters: the start of the range.", "`y` sobre caracteres: o começo do trecho."),
            lang.t("`yy`: the cursor stays in its column.", "`yy`: o cursor fica na coluna em que estava."),
            lang.t("`p` of characters: the last character put.", "`p` de caracteres: o último caractere colado."),
            lang.t("`p` of characters that span lines: the first character put.", "`p` de caracteres que passam de uma linha: o primeiro caractere colado."),
            lang.t("`p` of lines: the first non-blank of the first line put.", "`p` de linhas: o primeiro não branco da primeira linha colada."),
        ]
    }
}
