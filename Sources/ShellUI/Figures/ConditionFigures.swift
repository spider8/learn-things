import LearnCore
import LearnUI
import SwiftUI

enum ConditionFigures: String, FigureGroup {
    case testArguments = "test-arguments"
    case andOrChain = "and-or-chain"

    var body: some View {
        switch self {
        case .testArguments: BracketFigure()
        case .andOrChain: ChainFigure()
        }
    }
}

// MARK: What [ receives

/// `[` decides by the number of arguments. The test runs the twenty cases, with the code and the complaint.
nonisolated struct BracketSketch: Sendable {
    enum Form: String, CaseIterable, Sendable {
        case bareEqual = "[ $r = sim ]", quotedEqual = "[ \"$r\" = sim ]", double = "[[ $r = sim ]]", bareLength = "[ -n $r ]", quotedLength = "[ -n \"$r\" ]"

        func code(_ lang: AppLanguage) -> String { rawValue.replacingOccurrences(of: "sim", with: BracketSketch.yes(lang)) }
        var isEqual: Bool { self == .bareEqual || self == .quotedEqual || self == .double }
        var isBare: Bool { self == .bareEqual || self == .bareLength }
    }

    static func yes(_ lang: AppLanguage) -> String { lang.t("yes", "sim") }
    static func values(_ lang: AppLanguage) -> [String] { ["", yes(lang), lang.t("yes or no", "sim ou não"), "*"] }
    static let files = ["a.txt", "b.txt", "c.txt"]

    /// The arguments of `[`, without `]`. In `[[ ]]`, the three parts of the comparison.
    let args: [String]
    let status: Int
    let complaint: String?

    init(_ form: Form, _ value: String, _ lang: AppLanguage) {
        let words = !form.isBare ? [value] : value == "*" ? Self.files : value.split(separator: " ").map(String.init)
        let args = form.isEqual ? words + ["=", Self.yes(lang)] : ["-n"] + words
        self.args = args
        var complaint: String?
        let truth: Bool
        switch args.count {
        case 0: truth = false
        case 1: truth = !args[0].isEmpty
        case 2:
            truth = args[0] == "-n" && !args[1].isEmpty
            if args[0] != "-n" { complaint = "\(args[0]): unary operator expected" }
        case 3 where args[1] == "=": truth = args[0] == args[2]
        case 3:
            truth = false
            complaint = "\(args[1]): binary operator expected"
        default:
            truth = false
            complaint = "too many arguments"
        }
        self.complaint = complaint
        status = complaint != nil ? 2 : truth ? 0 : 1
    }
}

private struct BracketFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @State private var form = BracketSketch.Form.bareLength
    @State private var value = 0

    var body: some View {
        let values = BracketSketch.values(lang), sketch = BracketSketch(form, values[value], lang)
        VStack(spacing: 14) {
            FigurePicker(label: lang.t("Test", "Teste"), selection: $form, options: BracketSketch.Form.allCases.map { ($0, $0.code(lang)) })
            FigurePicker(label: lang.t("Value of r", "Valor de r"), selection: $value, options: values.enumerated().map { ($0, "r=" + ($1.isEmpty ? lang.t("(empty)", "(vazio)") : $1)) })
            VStack(spacing: 7) {
                SmallText(form == .double ? lang.t("[[ ]] is part of the language: r goes in whole", "o [[ ]] é parte da linguagem: r entra inteira") : lang.t("what [ receives, not counting the ]", "o que o [ recebe, sem contar o ]"))
                ArgvBoxes(ArgBox.list(sketch.args, tint: form == .double ? ShellInk.copy : ShellInk.argument), counts: form != .double)
                    .frame(minHeight: 62 * scale.figureScale, alignment: .top)
            }
            rules(sketch).opacity(form == .double ? 0.3 : 1)
            Verdict(sketch.status == 2 ? .bad : isWrong ? .warn : .good, verdict(sketch), reserving: [lang.t("true, status 0: with nothing in it, the answer is wrong", "verdadeiro, código 0: sem texto nenhum, a resposta está errada")])
        }
        .moves(form)
        .moves(value)
    }

    /// True for an empty variable: the question was "is there text?".
    private var isWrong: Bool { form == .bareLength && value == 0 }

    /// The POSIX rule, with the current one highlighted.
    private func rules(_ sketch: BracketSketch) -> some View {
        let rules = [("0", lang.t("false", "falso")), ("1", lang.t("not empty?", "não é vazio?")), ("2", lang.t("operator, value", "operador e valor")), ("3", lang.t("comparison", "comparação")), ("4+", lang.t("error", "erro"))]
        return FlowLayout(spacing: 4) {
            ForEach(Array(rules.enumerated()), id: \.offset) { index, rule in
                let lit = form != .double && min(sketch.args.count, 4) == index
                VStack(spacing: 1) {
                    Mono(rule.0, color: lit ? ShellInk.now : Theme.secondary, size: 12, weight: .semibold)
                    SmallText(rule.1, color: lit ? Theme.text : Theme.secondary, strong: lit)
                }
                .padding(.horizontal, 6)
                .padding(.vertical, 5)
                .inkBox(lit ? ShellInk.now : Theme.tertiary, lit: lit)
                .accessibilityElement(children: .combine)
                .accessibilityAddTraits(lit ? .isSelected : [])
            }
        }
    }

    private func verdict(_ sketch: BracketSketch) -> String {
        if let complaint = sketch.complaint { return lang.t("error, status 2: \(complaint)", "erro, código 2: \(complaint)") }
        if isWrong { return lang.t("true, status 0: with nothing in it, the answer is wrong", "verdadeiro, código 0: sem texto nenhum, a resposta está errada") }
        return sketch.status == 0 ? lang.t("true, status 0", "verdadeiro, código 0") : lang.t("false, status 1", "falso, código 1")
    }
}

// MARK: A && B || C

/// Who runs in `A && B || C` and in an `if` with `else`. The test runs the eight cases.
nonisolated struct ChainSketch: Sendable {
    let a: Bool, b: Bool
    var chain: [Bool] { [true, a, !(a && b)] }
    var branch: [Bool] { [true, a, !a] }
    /// `C` is an `echo`, and succeeds.
    var chainStatus: Int { 0 }
    var branchStatus: Int { a && !b ? 1 : 0 }
}

private struct ChainFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @State private var a = true
    @State private var b = false

    var body: some View {
        let sketch = ChainSketch(a: a, b: b)
        VStack(spacing: 16) {
            FlowLayout(spacing: 16) {
                SmallSwitch(label: lang.t("A succeeds", "A dá certo"), isOn: $a)
                SmallSwitch(label: lang.t("B succeeds", "B dá certo"), isOn: $b)
            }
            VStack(spacing: 12) {
                line("A && B || C", ["A", "&&", "B", "||", "C"], sketch.chain, sketch.chainStatus)
                line("if A; then B; else C; fi", ["A", "then", "B", "else", "C"], sketch.branch, sketch.branchStatus)
            }
            FigureNote(note, reserving: [String(repeating: "a", count: 130)], lines: .center)
        }
        .moves(a)
        .moves(b)
    }

    private func line(_ title: String, _ parts: [String], _ ran: [Bool], _ status: Int) -> some View {
        let unit = scale.figureScale
        return VStack(spacing: 8) {
            ScriptText(title, size: 12.5)
            HStack(spacing: 8) {
                ForEach(Array(parts.enumerated()), id: \.offset) { index, part in
                    if index % 2 == 0 { command(index / 2, part, ran: ran[index / 2]) } else { Mono(part, color: ran[(index + 1) / 2] ? Theme.text : Theme.tertiary, size: 12) }
                }
                Mono("$?=\(status)", color: Theme.secondary, size: 11.5).frame(width: 44 * unit, alignment: .trailing)
            }
        }
        .padding(.vertical, 10)
        .frame(width: 330 * unit)
        .background(Theme.fill, in: RoundedRectangle(cornerRadius: Theme.innerRadius, style: .continuous))
    }

    private func command(_ index: Int, _ name: String, ran: Bool) -> some View {
        let good = [a, b, true][index], unit = scale.figureScale
        let tint = !ran ? Theme.tertiary : good ? Theme.pass : Theme.fail
        return VStack(spacing: 1) {
            Mono(name, color: ran ? Theme.text : Theme.tertiary, size: 14, weight: .bold)
            SmallText(!ran ? lang.t("skipped", "não roda") : good ? lang.t("success", "certo") : lang.t("failure", "falha"), color: tint)
        }
        .frame(width: 58 * unit, height: 42 * unit)
        .inkBox(tint, lit: ran, dashed: !ran)
        .accessibilityElement(children: .combine)
    }

    private var note: String {
        switch (a, b) {
        case (true, true): lang.t("A and B succeeded. The two forms do the same.", "A e B deram certo. As duas formas fazem o mesmo.")
        case (true, false): lang.t("A succeeded and B failed. In the chain, `||` sees the failure of `A && B` and runs C as well. The `if` had already chosen its side.", "A deu certo e B falhou. Na corrente, o `||` vê a falha de `A && B` e roda o C também. O `if` já tinha escolhido o lado dele.")
        default: lang.t("A failed: B is skipped, and C runs in both.", "A falhou: o B é pulado, e o C roda nas duas.")
        }
    }
}
