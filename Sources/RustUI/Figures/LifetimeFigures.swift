import CodeUI
import LearnCore
import LearnUI
import SwiftUI

/// How far the `'a` of a signature reaches, and the rules that write it for you.
enum LifetimeFigures: String, FigureGroup {
    case overlap = "lifetime-overlap"
    case elision = "elision-rules"

    var body: some View {
        switch self {
        case .overlap: OverlapFigure()
        case .elision: ElisionFigure()
        }
    }
}

// MARK: The stretch where both are valid

/// One of the two functions from the chapter, called from inside a block, with the result used
/// inside or outside.
nonisolated struct Overlap: Hashable, Sendable {
    enum Function: Hashable, Sendable { case longest, before }

    let function: Function
    let usedOutside: Bool

    /// Only `mais_longo` ties the result to the text inside.
    var tiesBoth: Bool { function == .longest }
    var compiles: Bool { !(tiesBoth && usedOutside) }

    static let call = 5
    static let last = 7
    var blockEnd: Int { usedOutside ? 6 : 7 }
    var use: Int { usedOutside ? 7 : 6 }
    /// Where `'a` ends: together with the text that dies first, among those it covers.
    var limit: Int { tiesBoth ? blockEnd : Self.last }

    struct Names: Sendable {
        let function, outer, inner, result: String
        let signature: String
        let outerText, innerText: String
    }

    func names(_ lang: AppLanguage) -> Names {
        switch function {
        case .longest:
            return Names(function: "longest", outer: "fruit", inner: "other", result: "result",
                         signature: "fn longest<'a>(a: &'a str, b: &'a str) -> &'a str",
                         outerText: lang.t("pineapple", "abacaxi"), innerText: lang.t("fig", "uva"))
        case .before:
            return Names(function: "before", outer: "line", inner: "sep", result: "key",
                         signature: "fn before<'a>(text: &'a str, separator: &str) -> &'a str",
                         outerText: "name=Ana", innerText: "=")
        }
    }

    func program(_ lang: AppLanguage) -> String {
        let n = names(lang), use = "println!(\"{\(n.result)}\");"
        return ([
            "let \(n.outer) = String::from(\"\(n.outerText)\");",
            "let \(n.result);",
            "{",
            "    let \(n.inner) = String::from(\"\(n.innerText)\");",
            "    \(n.result) = \(n.function)(&\(n.outer), &\(n.inner));",
        ] + (usedOutside ? ["}", use] : ["    " + use, "}"])).joined(separator: "\n")
    }
}

private struct OverlapFigure: View {
    @Environment(\.appLanguage) private var lang
    @State private var overlap = Overlap(function: .longest, usedOutside: false)

    var body: some View {
        let names = overlap.names(lang)
        VStack(spacing: 14) {
            FlowLayout(spacing: 12) {
                FigurePicker(label: lang.t("Function", "Função"), selection: Binding(get: { overlap.function }, set: { overlap = Overlap(function: $0, usedOutside: overlap.usedOutside) }), options: [
                    (.longest, Overlap(function: .longest, usedOutside: false).names(lang).function), (.before, Overlap(function: .before, usedOutside: false).names(lang).function),
                ])
                FigurePicker(label: "println!", selection: Binding(get: { overlap.usedOutside }, set: { overlap = Overlap(function: overlap.function, usedOutside: $0) }), options: [
                    (false, lang.t("println! inside the block", "println! dentro do bloco")), (true, lang.t("outside", "fora")),
                ])
            }
            ViewThatFits(in: .horizontal) {
                CodeText(names.signature)
                CodeText(names.signature.replacingOccurrences(of: ") -> ", with: ")\n    -> "))
                CodeText(names.signature.replacingOccurrences(of: ", ", with: ",\n    ").replacingOccurrences(of: ") -> ", with: ")\n    -> "))
            }
            Lifelines(overlap.program(lang), lives: [
                Lifeline(names.outer, from: 1, to: Overlap.last, kind: .owner),
                Lifeline(names.inner, from: 4, to: overlap.blockEnd, kind: .owner),
                Lifeline("'a", from: Overlap.call, to: overlap.limit, kind: .limit),
                Lifeline(names.result, from: Overlap.call, to: overlap.use, kind: .shared),
            ], clash: overlap.compiles ? nil : (Overlap.call, "E0597"))
            FigureNote(note(overlap), color: overlap.compiles ? Theme.secondary : Theme.fail, reserving: all.map(note), lines: .center).frame(maxWidth: 560)
        }
    }

    private var all: [Overlap] {
        [Overlap.Function.longest, .before].flatMap { function in [false, true].map { Overlap(function: function, usedOutside: $0) } }
    }

    private func note(_ overlap: Overlap) -> String {
        let n = overlap.names(lang)
        return switch (overlap.function, overlap.usedOutside) {
        case (.longest, false):
            lang.t("`'a` covers both parameters, so it ends with `\(n.inner)`, the first to die. The last use of `\(n.result)` comes before that, and it compiles.",
                   "O `'a` cobre os dois parâmetros, e por isso acaba junto de `\(n.inner)`, que morre primeiro. O último uso de `\(n.result)` vem antes disso, e compila.")
        case (.longest, true):
            lang.t("`\(n.result)` is used after the end of `'a`. It doesn't matter that the longer text is `\(n.outer)`: the signature says it could be either.",
                   "`\(n.result)` é usado depois do fim do `'a`. Não importa que o mais longo seja `\(n.outer)`: a assinatura diz que podia ser qualquer um dos dois.")
        case (.before, false):
            lang.t("Here `'a` covers only `\(n.outer)`, and it lasts until the end. There is room to spare.",
                   "Aqui o `'a` cobre só `\(n.outer)`, e vai até o fim. Sobra espaço.")
        case (.before, true):
            lang.t("`\(n.inner)` dies at the `}` and nobody minds: the signature says the result never comes from it.",
                   "`\(n.inner)` morre no `}` e ninguém se importa: a assinatura diz que o resultado nunca vem dele.")
        }
    }
}

// MARK: The three rules

/// A signature without lifetimes and what each elision rule writes in it.
nonisolated struct Elision: Hashable, Sendable {
    enum Example: String, CaseIterable, Sendable { case one, two, method }

    let example: Example

    /// What comes before and after the `&` of each parameter that is a reference.
    var parameters: [(before: String, after: String)] {
        switch example {
        case .one: [("text: ", "str")]
        case .two: [("a: ", "str"), ("b: ", "str")]
        case .method: [("", "self"), ("separator: ", "str")]
        }
    }

    var name: String {
        switch example {
        case .one: "first"
        case .two: "longest"
        case .method: "word"
        }
    }

    /// The rule that gives the output a lifetime, or none: that is E0106.
    var decides: Int? {
        switch example {
        case .one: 2
        case .two: nil
        case .method: 3
        }
    }

    /// The signature written out by hand, with what the rules added.
    var explicit: String? {
        guard decides != nil else { return nil }
        let names = parameters.indices.map { "'r\($0 + 1)" }
        let list = zip(parameters, names).map { "\($0.before)&\($1) \($0.after)" }.joined(separator: ", ")
        return "fn \(name)<\(names.joined(separator: ", "))>(\(list)) -> &'r1 str"
    }

    var short: String {
        "fn \(name)(\(parameters.map { "\($0.before)&\($0.after)" }.joined(separator: ", "))) -> &str"
    }
}

private struct ElisionFigure: View {
    @Environment(\.appLanguage) private var lang
    @State private var example = Elision.Example.one

    var body: some View {
        VStack(spacing: 14) {
            FigurePicker(label: lang.t("Signature", "Assinatura"), selection: $example, options: Elision.Example.allCases.map { ($0, Elision(example: $0).name) })
            SameHeight(example, among: Elision.Example.allCases) { example in
                let elision = Elision(example: example)
                FigureSteps(notes: notes(elision)) { ElisionStage(elision: elision, step: $0) }
            }
        }
    }

    private func notes(_ elision: Elision) -> [String] {
        let first = lang.t("The signature as you wrote it, with no lifetime anywhere.", "A assinatura como você a escreveu, sem lifetime nenhum.")
        let one = elision.parameters.count == 1
            ? lang.t("Rule 1: each input reference gets its own lifetime. Here there is one.", "Regra 1: cada referência de entrada ganha o seu lifetime. Aqui há uma.")
            : lang.t("Rule 1: each input reference gets its own lifetime. Here there are two, and they are different.", "Regra 1: cada referência de entrada ganha o seu lifetime. Aqui há duas, e eles são diferentes.")
        let two = elision.decides == 2
            ? lang.t("Rule 2: with a single input lifetime, the output can only come from it.", "Regra 2: com um lifetime só na entrada, a saída só pode vir dele.")
            : lang.t("Rule 2 asks for a single input lifetime, and there are two. It doesn't apply.", "A regra 2 pede um lifetime só na entrada, e há dois. Ela não se aplica.")
        let three = switch elision.example {
        case .one: lang.t("Rule 3 is for methods. It wasn't needed: the signature is complete.", "A regra 3 é dos métodos. Não foi preciso: a assinatura está completa.")
        case .two: lang.t("Rule 3 asks for a `self`, and there is none. The output has no lifetime: E0106, and you have to say it.", "A regra 3 pede um `self`, e não há. A saída ficou sem lifetime: é o E0106, e você precisa dizer.")
        case .method: lang.t("Rule 3: with `&self`, the output gets its lifetime. The separator can die right after the call.", "Regra 3: com `&self`, a saída ganha o lifetime dele. O separador pode morrer logo depois da chamada.")
        }
        return [first, one, two, three]
    }
}

private struct ElisionStage: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    let elision: Elision
    let step: Int

    private var tints: [Color] { [RoleInk.shared, RoleInk.exclusive] }
    private var isDecided: Bool { elision.decides.map { step >= $0 } ?? false }
    private var isError: Bool { step == 3 && elision.decides == nil }

    var body: some View {
        VStack(spacing: 18) {
            FlowLayout(spacing: 0) {
                Mono("fn \(elision.name)(", size: 14).padding(.vertical, 4)
                ForEach(Array(elision.parameters.enumerated()), id: \.offset) { index, parameter in
                    reference(before: parameter.before, after: parameter.after + (index < elision.parameters.count - 1 ? ", " : ""), number: step >= 1 ? index : nil)
                }
                Mono(") -> ", size: 14).padding(.vertical, 4)
                reference(before: "", after: "str", number: isDecided ? 0 : nil, missing: isError)
            }
            .frame(minHeight: 34 * scale.figureScale)
            VStack(alignment: .leading, spacing: 6) {
                rule(1, lang.t("each `&` in the input gets its own", "cada `&` da entrada ganha o seu"), applies: true)
                rule(2, lang.t("only one in the input: it goes to the output", "um só na entrada: ele vai para a saída"), applies: elision.decides == 2)
                rule(3, lang.t("there is `&self`: its lifetime goes to the output", "há `&self`: o dele vai para a saída"), applies: elision.decides == 3)
            }
        }
        .accessibilityElement(children: .combine)
    }

    private func reference(before: String, after: String, number: Int?, missing: Bool = false) -> some View {
        HStack(spacing: 0) {
            Mono(before + "&", size: 14)
            if let number {
                Mono("'\(number + 1)", size: 14, color: tints[number], weight: .bold)
                    .padding(.horizontal, 4).padding(.vertical, 1)
                    .background(tints[number].opacity(0.2), in: RoundedRectangle(cornerRadius: 4))
                    .padding(.horizontal, 2)
                    .transition(.scale.combined(with: .opacity))
            } else if missing {
                Mono("'?", size: 14, color: Theme.fail, weight: .bold)
                    .padding(.horizontal, 4).padding(.vertical, 1)
                    .background(Theme.fail.opacity(0.2), in: RoundedRectangle(cornerRadius: 4))
                    .padding(.horizontal, 2)
            }
            Mono(after, size: 14)
        }
        .padding(.vertical, 3)
    }

    private func rule(_ number: Int, _ text: String, applies: Bool) -> some View {
        let reached = step >= number, needed = elision.decides != 2 || number < 3
        return HStack(spacing: 8) {
            Image(systemName: !reached || !needed ? "circle" : applies ? "checkmark.circle.fill" : "xmark.circle")
                .font(Theme.scaled(12, scale: scale, maxFactor: 1.4))
                .foregroundStyle(!reached || !needed ? Theme.tertiary : applies ? Theme.pass : Theme.warn)
                .accessibilityLabel(applies ? lang.t("applies", "vale") : lang.t("doesn't apply", "não vale")).accessibilityRemoveTraits(.isSelected)
                .accessibilityHidden(!reached || !needed)
            Mono("\(number)", weight: .bold)
            Text(MarkdownText.attributed(text, size: 12 * scale.figureScale))
                .foregroundStyle(step == number ? Theme.text : Theme.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}
