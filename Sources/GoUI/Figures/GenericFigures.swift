import CodeUI
import GoCore
import LearnCore
import LearnUI
import SwiftUI

/// Os parâmetros de tipo: quem entra na restrição, e de onde sai o tipo que falta.
enum GenericFigures: String, FigureGroup {
    case typeSet = "type-set"
    case typeInference = "type-inference"

    var body: some View {
        switch self {
        case .typeSet: TypeSetFigure()
        case .typeInference: TypeInferenceFigure()
        }
    }
}

// MARK: O conjunto de tipos

private struct TypeSetFigure: View {
    typealias Sample = ConstraintSketch.Sample

    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @Environment(\.accessibilityReduceMotion) private var still
    @State private var constraint = ConstraintSketch.ordered

    var body: some View {
        VStack(spacing: 16) {
            FigurePicker(label: lang.t("Constraint", "Restrição"), selection: $constraint, options: ConstraintSketch.allCases.map { ($0, $0.rawValue) })
            VStack(spacing: 8) {
                FigureNote(lang.t("Types that `T` can be", "Tipos que `T` pode ser"), lines: .center)
                FlowLayout(spacing: 7) { ForEach(Sample.allCases, id: \.self) { chip($0) } }
                    .frame(maxWidth: 520 * scale.figureScale)
            }
            VStack(spacing: 8) {
                FigureNote(lang.t("What the function body can do with two of them", "O que o corpo da função pode fazer com dois deles"), lines: .center)
                HStack(spacing: 8) { ForEach(ConstraintSketch.Operation.allCases, id: \.self) { operation($0) } }
            }
            FigureNote(note(constraint), reserving: ConstraintSketch.allCases.map(note), lines: .center).frame(maxWidth: 560)
        }
        .animation(still ? nil : .smooth(duration: 0.35), value: constraint)
    }

    private func name(_ sample: Sample) -> String { sample == .reais ? lang.t("Dollars", "Reais") : sample.rawValue }

    private func chip(_ sample: Sample) -> some View {
        let isIn = constraint.admits(sample), shape = RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous)
        return HStack(spacing: 5) {
            Image(systemName: isIn ? "checkmark" : "xmark")
                .font(Theme.scaled(10, scale: scale, maxFactor: 1.4, weight: .bold))
                .foregroundStyle(isIn ? Theme.pass : Theme.tertiary)
            Text(verbatim: name(sample))
                .font(Theme.scaled(12.5, scale: scale, maxFactor: 1.4, weight: isIn ? .semibold : .regular, design: .monospaced))
                .foregroundStyle(isIn ? Theme.text : Theme.secondary)
        }
        .fixedSize()
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(Theme.pass.opacity(isIn ? 0.18 : 0), in: shape)
        .overlay(shape.strokeBorder(isIn ? Theme.pass.opacity(0.8) : Theme.hairline, style: StrokeStyle(lineWidth: 1, dash: isIn ? [] : [3, 3])))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(name(sample))
        .accessibilityValue(isIn ? lang.t("gets in", "entra") : lang.t("stays out", "fica de fora"))
    }

    private func operation(_ operation: ConstraintSketch.Operation) -> some View {
        let blocker = constraint.blocker(of: operation), tint = blocker == nil ? Theme.pass : Theme.fail
        let s = scale.figureScale
        return VStack(spacing: 4) {
            Text(verbatim: "a \(operation.rawValue) b")
                .font(Theme.scaled(13, scale: scale, maxFactor: 1.4, weight: .semibold, design: .monospaced))
                .foregroundStyle(blocker == nil ? Theme.text : Theme.secondary)
            Text(blocker.map { lang.t("\(name($0)) can't", "\(name($0)) não faz") } ?? lang.t("compiles", "compila"))
                .font(Theme.scaled(11, scale: scale, maxFactor: 1.4, weight: .medium))
                .foregroundStyle(tint)
                .lineLimit(2)
                .minimumScaleFactor(0.85)
                .multilineTextAlignment(.center)
        }
        .padding(.horizontal, 4)
        .frame(width: 80 * s, height: 52 * s)
        .tintedBox(tint, lit: blocker == nil)
        .accessibilityElement(children: .combine)
    }

    private func note(_ constraint: ConstraintSketch) -> String {
        switch constraint {
        case .any:
            lang.t("Everything gets in, and so almost nothing is guaranteed: not even `==`, because a slice doesn't have it.", "Entra tudo, e por isso quase nada é garantido: nem o `==`, que uma slice não tem.")
        case .comparable:
            lang.t("Slices and functions are out, and the body gains `==`. It is what a map key needs.", "Slices e funções ficam de fora, e o corpo ganha o `==`. É o que uma chave de mapa precisa ter.")
        case .ordered:
            lang.t("Everything left has an order. `+` works too, because strings can be joined; `*` doesn't, because of them.", "O que sobrou tem ordem. O `+` também vale, porque textos se juntam; o `*` não, por causa deles.")
        case .exact:
            lang.t("Only these two types, exactly. All the arithmetic is allowed, but `\(name(.reais))`, which is made from `float64`, stays out.", "Só esses dois tipos, exatos. Toda conta vale, mas o `\(name(.reais))`, que é feito de `float64`, fica de fora.")
        case .underlying:
            lang.t("The `~` lets in the types made from these two. Fewer types than `any`, and far more to do with them.", "O `~` deixa entrar os tipos feitos a partir desses dois. São menos tipos que em `any`, e muito mais para fazer com eles.")
        }
    }
}

// MARK: A dedução

private struct TypeInferenceFigure: View {
    @Environment(\.appLanguage) private var lang
    @State private var example = FigureProgram.Inference.arguments

    var body: some View {
        VStack(spacing: 14) {
            FigurePicker(label: lang.t("Example", "Exemplo"), selection: $example, options: [
                (.arguments, lang.t("from the arguments", "pelos argumentos")), (.assignment, lang.t("from a variable", "por uma variável")), (.nothing, lang.t("nothing to go by", "sem pista")),
            ])
            InferenceSteps(example: example).id(example)
        }
    }
}

private struct InferenceSteps: View {
    /// O tipo escrito na função, o que veio na chamada, e o que cada letra passa a valer.
    private struct Match {
        let parameter: String
        let argument: String
        let line: Int
    }

    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    let example: FigureProgram.Inference

    var body: some View {
        let program = example.program(lang)
        FigureSteps(notes: steps.map(\.note)) { index in
            let step = steps[index]
            VStack(spacing: 14) {
                CodeLines(example.signature(lang), line: nil)
                CodeStage(program.code, line: step.line, fails: step.fails) {
                    VStack(alignment: .leading, spacing: 12) {
                        if !matches.isEmpty { pairs(lit: step.match, filled: step.filled) }
                        HStack(spacing: 8) { ForEach(letters, id: \.name) { letter in box(letter, filled: step.filled.contains(letter.name), fails: step.fails) } }
                        if !program.output.isEmpty { FigureOutput(step.shows ? program.output : "") }
                        if let error = program.error { FigureOutput(step.fails ? error : "", title: lang.t("Compiler", "Compilador")) }
                    }
                }
            }
        }
    }

    private func pairs(lit: Int?, filled: Set<String>) -> some View {
        Grid(alignment: .leading, horizontalSpacing: 10, verticalSpacing: 6) {
            ForEach(matches.indices, id: \.self) { index in
                GridRow {
                    Text(Self.colored(matches[index].parameter, size: 12.5 * scale.figureScale))
                    Image(systemName: "equal").font(Theme.scaled(11, scale: scale, maxFactor: 1.4)).foregroundStyle(Theme.secondary)
                    Text(verbatim: matches[index].argument)
                        .font(Theme.scaled(12.5, scale: scale, maxFactor: 1.4, design: .monospaced))
                        .foregroundStyle(Theme.text)
                }
                .fixedSize()
                .padding(.vertical, 4)
                .opacity(lit == index ? 1 : 0.4)
            }
        }
        .accessibilityElement(children: .combine)
    }

    private struct Letter {
        let name: String
        let value: String
        let constraint: String
    }

    private static func tint(_ letter: String) -> Color { letter == "T" ? TokenPalette.type : TokenPalette.number }

    private static func colored(_ text: String, size: CGFloat) -> AttributedString {
        var result = AttributedString()
        for character in text {
            var piece = AttributedString(String(character))
            let isLetter = character == "T" || character == "K"
            piece.font = .system(size: size, weight: isLetter ? .bold : .regular, design: .monospaced)
            piece.foregroundColor = isLetter ? tint(String(character)) : Theme.text
            result += piece
        }
        return result
    }

    private func box(_ letter: Letter, filled: Bool, fails: Bool) -> some View {
        let tint = fails ? Theme.fail : Self.tint(letter.name), s = scale.figureScale
        return VStack(spacing: 2) {
            Text(verbatim: letter.name).font(Theme.scaled(12, scale: scale, maxFactor: 1.4, weight: .bold, design: .monospaced)).foregroundStyle(tint)
            Text(verbatim: filled ? letter.value : "?")
                .font(Theme.scaled(13, scale: scale, maxFactor: 1.4, weight: .semibold, design: .monospaced))
                .foregroundStyle(filled ? Theme.text : Theme.secondary)
                .contentTransition(.opacity)
            Text(verbatim: letter.constraint).font(Theme.scaled(10.5, scale: scale, maxFactor: 1.4, design: .monospaced)).foregroundStyle(Theme.secondary).lineLimit(1).minimumScaleFactor(0.8)
        }
        .padding(.horizontal, 6)
        .padding(.vertical, 6)
        .frame(width: 96 * s)
        .tintedBox(tint, lit: filled, dashed: !filled)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(letter.name)
        .accessibilityValue(filled ? letter.value : lang.t("unknown", "desconhecido"))
    }

    // MARK: Os três casos

    private var matches: [Match] {
        switch example {
        case .arguments: [Match(parameter: "[]T", argument: "[]string", line: 3), Match(parameter: "func(T) K", argument: "func(string) int", line: 4)]
        case .assignment: [Match(parameter: "func(T, T) T", argument: "func(int, int) int", line: 1)]
        case .nothing: []
        }
    }

    private var letters: [Letter] {
        switch example {
        case .arguments: [Letter(name: "T", value: "string", constraint: "any"), Letter(name: "K", value: "int", constraint: "comparable")]
        case .assignment: [Letter(name: "T", value: "int", constraint: "cmp.Ordered")]
        case .nothing: [Letter(name: "T", value: "", constraint: "any")]
        }
    }

    private var steps: [(line: Int, match: Int?, filled: Set<String>, fails: Bool, shows: Bool, note: String)] {
        switch example {
        case .arguments:
            [(2, nil, [], false, false, lang.t("The call doesn't say what `T` and `K` are. The compiler has to find out.", "A chamada não diz o que são `T` e `K`. O compilador precisa descobrir.")),
             (3, 0, ["T"], false, false, lang.t("The first argument is a `[]string`, and the parameter asks for `[]T`. They only match if `T` is `string`.", "O primeiro argumento é uma `[]string`, e o parâmetro pede `[]T`. Só combinam se `T` for `string`.")),
             (4, 1, ["T", "K"], false, false, lang.t("The second one is `func(string) int`, where `func(T) K` is asked for. `T` agrees with what was found, and `K` is `int`.", "O segundo é `func(string) int`, onde se pede `func(T) K`. O `T` confirma o que já se sabia, e `K` é `int`.")),
             (2, nil, ["T", "K"], false, false, lang.t("Now the constraints: `string` fits in `any`, and `int` is comparable. The result is a `map[int][]string`.", "Agora as restrições: `string` cabe em `any`, e `int` é comparável. O resultado é um `map[int][]string`.")),
             (6, nil, ["T", "K"], false, true, lang.t("It all happened at compile time. When the program runs, the types are already in place.", "Tudo isso aconteceu na compilação. Quando o programa roda, os tipos já estão no lugar."))]
        case .assignment:
            [(1, nil, [], false, false, lang.t("There is no call here, so there are no arguments: the function is only stored in a variable.", "Aqui não há chamada, e portanto não há argumentos: a função só é guardada numa variável.")),
             (1, 0, ["T"], false, false, lang.t("But the variable has a type. `func(T, T) T` only matches `func(int, int) int` if `T` is `int`.", "Mas a variável tem tipo. `func(T, T) T` só combina com `func(int, int) int` se `T` for `int`.")),
             (2, nil, ["T"], false, true, lang.t("From here on, `f` is an ordinary function of two integers.", "Daqui em diante, `f` é uma função comum de dois inteiros."))]
        case .nothing:
            [(1, nil, [], false, false, lang.t("`T` only shows up in the result, and the call has no arguments.", "O `T` só aparece no resultado, e a chamada não tem argumentos.")),
             (1, nil, [], true, false, lang.t("`Println` takes anything, so it gives no clue either. The type has to be written: `Zero[int]()`.", "O `Println` aceita qualquer coisa e não dá pista. O tipo tem de ser escrito: `Zero[int]()`."))]
        }
    }
}
