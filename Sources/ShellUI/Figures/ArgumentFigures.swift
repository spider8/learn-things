import LearnCore
import LearnUI
import CodeUI
import SwiftUI

enum ArgumentFigures: String, FigureGroup {
    case atVersusStar = "at-versus-star"
    case optionsLoop = "options-loop"

    var body: some View {
        switch self {
        case .atVersusStar: StarFigure()
        case .optionsLoop: OptionsFigure()
        }
    }
}

// MARK: "$@" e $*

/// As quatro formas de repassar os argumentos. O teste compara com o bash, com e sem o `IFS` trocado.
nonisolated struct StarSketch: Sendable {
    enum Form: String, CaseIterable, Sendable { case quotedAt = "\"$@\"", quotedStar = "\"$*\"", at = "$@", star = "$*" }

    let args: [String]
    let files: [String]
    let comma: Bool

    func result(_ form: Form) -> [String] {
        switch form {
        case .quotedAt: args
        case .quotedStar: [args.joined(separator: comma ? "," : " ")]
        case .at, .star:
            args.flatMap { $0.split(separator: comma ? "," : " ").map(String.init) }.flatMap { word in
                let names = files.filter { GlobPattern(word).matchesFile($0) }.sorted()
                return word.contains { "*?[".contains($0) } && !names.isEmpty ? names : [word]
            }
        }
    }

    static func samples(_ lang: AppLanguage) -> [[String]] {
        [[lang.t("summer trip.jpg", "minhas férias.jpg"), lang.t("notes.txt", "notas.txt")], ["*.txt", "b"], []]
    }
    static let files = ["a.txt", "b.txt"]
}

private struct StarFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @State private var sample = 0
    @State private var comma = false

    var body: some View {
        let samples = StarSketch.samples(lang), sketch = StarSketch(args: samples[sample], files: StarSketch.files, comma: comma)
        VStack(spacing: 14) {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 12) { controls }
                VStack(spacing: 10) { controls }
            }
            VStack(spacing: 6) {
                SmallText(lang.t("what the script received", "o que o script recebeu"))
                ArgvBoxes(ArgBox.list(sketch.args), first: 1)
                SmallText(lang.t("in the folder: a.txt and b.txt", "na pasta: a.txt e b.txt")).opacity(sample == 1 ? 1 : 0)
            }
            WithWidth { width in
                VStack(spacing: 6) {
                    ForEach(StarSketch.Form.allCases, id: \.self) { row($0, sketch, narrow: width < 440 * scale.figureScale) }
                }
            }
            .frame(maxWidth: 560 * scale.figureScale)
            FigureNote(note, reserving: [String(repeating: "a", count: 140)], lines: .center)
        }
        .moves(sample)
        .moves(comma)
    }

    @ViewBuilder private var controls: some View {
        FigurePicker(label: lang.t("Arguments", "Argumentos"), selection: $sample, options: [
            (0, lang.t("a name with a space", "nome com espaço")), (1, lang.t("an asterisk", "um asterisco")), (2, lang.t("none", "nenhum")),
        ])
        SmallSwitch(label: "IFS=,", isOn: $comma)
    }

    private func row(_ form: StarSketch.Form, _ sketch: StarSketch, narrow: Bool) -> some View {
        let result = sketch.result(form), same = result == sketch.args, unit = scale.figureScale
        let label = Mono(form.rawValue, color: ShellInk.quoted, size: 13, weight: .semibold)
        let boxes = ArgvBoxes(ArgBox.list(result, tint: same ? ShellInk.argument : ShellInk.now), counts: false, alignment: .leading)
        let verdict = HStack(spacing: 5) {
            Mono("\(result.count)", color: same ? Theme.pass : ShellInk.now, size: 13, weight: .semibold)
            Image(systemName: same ? "equal.circle.fill" : "exclamationmark.triangle.fill").foregroundStyle(same ? Theme.pass : ShellInk.now)
                .font(Theme.scaled(12, scale: scale, maxFactor: 1.4))
                .accessibilityLabel(same ? lang.t("same list", "a mesma lista") : lang.t("another list", "outra lista"))
        }
        return Group {
            if narrow {
                VStack(alignment: .leading, spacing: 6) {
                    HStack { label; Spacer(minLength: 8); verdict }
                    boxes
                }
            } else {
                HStack(spacing: 12) {
                    label.frame(width: 48 * unit, alignment: .leading)
                    boxes.frame(maxWidth: .infinity, alignment: .leading)
                    verdict
                }
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .frame(maxWidth: .infinity, minHeight: 42 * unit, alignment: .leading)
        .background(Theme.fill, in: RoundedRectangle(cornerRadius: Theme.innerRadius, style: .continuous))
        .accessibilityElement(children: .combine)
    }

    private var note: String {
        switch (sample, comma) {
        case (0, false): lang.t("Without quotes, the name was cut at its space. With `\"$*\"`, the two became one.", "Sem aspas, o nome foi cortado no espaço. Com `\"$*\"`, os dois viraram um.")
        case (0, true): lang.t("The space no longer separates, and the unquoted forms got lucky. `\"$*\"` now glues with a comma, which is its real use.", "O espaço deixou de separar, e as formas sem aspas deram sorte. O `\"$*\"` agora cola com vírgula, e esse é o uso dele.")
        case (1, _): lang.t("Without quotes, the asterisk that came as an argument turned into the names in the folder.", "Sem aspas, o asterisco que veio como argumento virou os nomes da pasta.")
        default: lang.t("With no arguments, `\"$@\"` disappears, and `\"$*\"` becomes one empty argument. A command receiving it would look for a file with no name.", "Sem argumentos, `\"$@\"` some, e `\"$*\"` vira um argumento vazio. Um comando que o recebesse procuraria um arquivo sem nome.")
        }
    }
}

// MARK: O laço das opções

/// O laço `while`, `case` e `shift` sobre uma lista de argumentos. O teste roda o mesmo código.
nonisolated struct OptionsSketch: Sendable {
    enum Branch: Int, Sendable { case number = 4, detail = 6, dashes = 7, unknown = 8, other = 9 }
    struct State: Sendable {
        /// Quantos argumentos já foram consumidos.
        var consumed = 0
        var lines = "10"
        var detail = "0"
        /// A linha do código que está rodando.
        var line = 1
        var branch: Branch?
        /// O argumento que o ramo olhou.
        var looked: Int?
        var exit = false
    }

    let args: [String]
    let states: [State]
    /// O código de saída, quando o laço desiste.
    let failed: Bool

    static func program(_ lang: AppLanguage) -> String {
        let lines = lang.t("lines", "linhas"), detail = lang.t("verbose", "detalhe")
        return """
        \(lines)=10 \(detail)=0
        while [ $# -gt 0 ]; do
          case $1 in
            -n) [ $# -ge 2 ] || exit 2
                \(lines)=$2; shift 2 ;;
            -v) \(detail)=1; shift ;;
            --) shift; break ;;
            -*) exit 2 ;;
            *) break ;;
          esac
        done
        """
    }

    static func samples(_ lang: AppLanguage) -> [[String]] {
        [["-v", "-n", "3", "--", lang.t("-odd.txt", "-estranho.txt")], ["-n", "3", "a.txt", "-v"], ["-v", "-x", "a.txt"], ["-n"]]
    }

    init(_ args: [String]) {
        self.args = args
        var state = State(), states = [state], failed = false
        while state.consumed < args.count {
            let word = args[state.consumed], left = args.count - state.consumed
            state.looked = state.consumed
            var stop = false
            switch word {
            case "-n":
                state.branch = .number
                if left < 2 { (failed, stop) = (true, true) } else {
                    state.lines = args[state.consumed + 1]
                    state.consumed += 2
                }
            case "-v": (state.branch, state.detail, state.consumed) = (.detail, "1", state.consumed + 1)
            case "--": (state.branch, state.consumed, stop) = (.dashes, state.consumed + 1, true)
            case let word where word.hasPrefix("-") && word != "-": (state.branch, failed, stop) = (.unknown, true, true)
            default: (state.branch, stop) = (.other, true)
            }
            state.line = state.branch!.rawValue
            state.exit = failed
            states.append(state)
            if stop { break }
        }
        if !failed {
            (state.line, state.branch, state.looked) = (11, nil, nil)
            states.append(state)
        }
        self.states = states
        self.failed = failed
    }
}

private struct OptionsFigure: View {
    @Environment(\.appLanguage) private var lang
    @State private var sample = 0

    var body: some View {
        let samples = OptionsSketch.samples(lang), sketch = OptionsSketch(samples[sample])
        VStack(spacing: 14) {
            FigurePicker(label: lang.t("Arguments", "Argumentos"), selection: $sample, options: samples.enumerated().map { ($0, $1.joined(separator: " ")) })
            FigureSteps(notes: notes(sketch), pace: .milliseconds(2200)) { step in
                let state = sketch.states[step]
                VStack(spacing: 14) {
                    strip(sketch, state)
                    CodeStage(OptionsSketch.program(lang), line: state.line, fails: state.exit) {
                        VStack(alignment: .leading, spacing: 8) {
                            ValueChip(name: lang.t("lines", "linhas"), value: state.lines, tint: ShellInk.value)
                            ValueChip(name: lang.t("verbose", "detalhe"), value: state.detail, tint: ShellInk.value)
                            ValueChip(name: "$#", value: "\(sketch.args.count - state.consumed)", tint: ShellInk.argument)
                        }
                    }
                }
            }
            .id(sample)
        }
    }

    /// Todos os argumentos, com os já consumidos apagados e o `$1` marcado.
    private func strip(_ sketch: OptionsSketch, _ state: OptionsSketch.State) -> some View {
        FlowLayout(spacing: 6) {
            ForEach(Array(sketch.args.enumerated()), id: \.offset) { index, arg in
                VStack(spacing: 3) {
                    SmallText(index == state.consumed ? "$1" : " ", color: ShellInk.now, strong: true)
                    ArgText(ArgBox(arg, tint: index == state.looked ? ShellInk.now : ShellInk.argument, faded: index < state.consumed))
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(lang.t("Left: ", "Restam: ") + sketch.args.dropFirst(state.consumed).joined(separator: ", "))
    }

    private func notes(_ sketch: OptionsSketch) -> [String] {
        sketch.states.enumerated().map { index, state in
            let left = sketch.args.count - state.consumed
            if index == 0 { return lang.t("The starting values are set before the loop. An option that does not come leaves them as they are.", "Os valores iniciais vêm antes do laço. Uma opção que não vier os deixa como estão.") }
            guard let branch = state.branch else {
                let rest = sketch.args.dropFirst(state.consumed).joined(separator: " ")
                return left == 0 ? lang.t("The loop is over, and there is nothing left.", "O laço acabou, e não sobrou nada.")
                    : lang.t("The loop is over. What is left in `\"$@\"` is file names: `\(rest)`.", "O laço acabou. O que sobrou em `\"$@\"` são nomes de arquivo: `\(rest)`.")
            }
            return switch branch {
            case .number where state.exit: lang.t("`-n` came alone, with no number after it. Without this check, `shift 2` would fail without moving anything, and the loop would never end.", "O `-n` veio sozinho, sem o número. Sem esta conferência, o `shift 2` falharia sem andar, e o laço não acabaria nunca.")
            case .number: lang.t("`-n` takes the next argument along, so it consumes two.", "O `-n` leva junto o argumento seguinte, e por isso consome dois.")
            case .detail: lang.t("`-v` is a switch: it sets the variable and consumes one.", "O `-v` é uma chave: liga a variável e consome um.")
            case .dashes: lang.t("`--` means \"no more options\". It is consumed, and the loop ends.", "`--` quer dizer \"acabaram as opções\". Ele é consumido, e o laço termina.")
            case .unknown: lang.t("It starts with a hyphen and nobody knows it: the script gives up with status 2.", "Começa com hífen e ninguém o conhece: o script desiste com o código 2.")
            case .other: lang.t("It does not start with a hyphen: it is the first file. The loop ends here, and does not look at what comes later.", "Não começa com hífen: é o primeiro arquivo. O laço termina aqui, e não olha o que vem depois.")
            }
        }
    }
}
