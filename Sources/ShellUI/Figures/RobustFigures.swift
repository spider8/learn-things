import LearnCore
import LearnUI
import SwiftUI

enum RobustFigures: String, FigureGroup {
    case errexitOrNot = "errexit-or-not"
    case trapTimeline = "trap-timeline"
    case tempThenRename = "temp-then-rename"

    var body: some View {
        switch self {
        case .errexitOrNot: ErrexitFigure()
        case .trapTimeline: TrapFigure()
        case .tempThenRename: RenameFigure()
        }
    }
}

// MARK: set -e para ou não para?

/// Doze linhas com `set -e` em cima e um `echo` embaixo. O teste roda as doze, com e sem `pipefail`.
nonisolated struct ErrexitCase: Sendable {
    let code: String
    let stops: Bool
    /// Só a terceira muda com o `pipefail`.
    var stopsWithPipefail: Bool?
    let why: String

    func stops(pipefail: Bool) -> Bool { pipefail ? stopsWithPipefail ?? stops : stops }

    static func all(_ lang: AppLanguage) -> [ErrexitCase] {
        let find = lang.t("find_it", "procura"), found = lang.t("found", "achou"), after = lang.t("after", "depois"), inside = lang.t("inside", "dentro"), none = lang.t("nothing", "nada")
        let function = "\(find)() { [ -f \(none) ] && echo \(found); }"
        return [
            .init(code: "false", stops: true, why: lang.t("It failed, and nobody was looking at the status.", "Falhou, e ninguém estava olhando o código.")),
            .init(code: "if false; then :; fi", stops: false, why: lang.t("The `if` asked for the status. Failing here is an answer.", "O `if` pediu o código. Falhar aqui é uma resposta.")),
            .init(code: "false | true", stops: false, stopsWithPipefail: true, why: lang.t("A pipeline's status is that of its last part, and `true` worked. With `pipefail`, it is that of the one that failed.", "O código do pipeline é o da última parte, e o `true` deu certo. Com `pipefail`, passa a ser o de quem falhou.")),
            .init(code: "true | false", stops: true, why: lang.t("The last part failed, so the pipeline failed.", "A última parte falhou, e o pipeline falhou com ela.")),
            .init(code: "[ -f \(none) ] && echo \(found)", stops: false, why: lang.t("What failed is on the left of `&&`, and that is a test.", "Quem falhou está à esquerda do `&&`, e isso é um teste.")),
            .init(code: "\(function)\n\(find)", stops: true, why: lang.t("Inside the function, the line got through. But it was the last one, so the function returned 1, and out here nobody looked.", "Dentro da função, a linha passou. Mas era a última, a função devolveu 1, e aqui fora ninguém olhou.")),
            .init(code: "\(function)\n\(find) || true", stops: false, why: lang.t("The same function, now with a `||` looking at its status.", "A mesma função, agora com um `||` olhando o código.")),
            .init(code: "x=$(false)", stops: true, why: lang.t("An assignment alone on the line has the status of its `$( )`.", "Uma atribuição sozinha na linha tem o código do `$( )` dela.")),
            .init(code: "f() { local x=$(false); }\nf", stops: false, why: lang.t("`local` is a command, and it worked. Its status covers that of the `$( )`.", "O `local` é um comando, e deu certo. O código dele cobre o do `$( )`.")),
            .init(code: "x=$(false; echo \(after))", stops: false, why: lang.t("`$( )` does not inherit `set -e`. It went past `false` and ended with the `echo`, with 0.", "O `$( )` não herda o `set -e`. Ele passou pelo `false` e terminou no `echo`, com 0.")),
            .init(code: "while read -r l; do :; done < <(ls \(none))", stops: false, why: lang.t("Nobody collects the status of a `<( )`. The `ls` complained, the loop read nothing and ended well.", "Ninguém recolhe o código de um `<( )`. O `ls` reclamou, o laço não leu nada e terminou bem.")),
            .init(code: "( false; echo \(inside) )", stops: true, why: lang.t("A subshell in parentheses does inherit `set -e`: it stops at `false`, returns 1 and brings the script down.", "O subshell dos parênteses herda o `set -e`: para no `false`, devolve 1 e derruba o script.")),
        ]
    }
}

private struct ErrexitFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @Environment(\.figureStep) private var photographed
    @State private var index = 0
    @State private var pipefail = false
    /// A aposta em cada linha: o script para?
    @State private var bets: [Int: Bool] = [:]

    var body: some View {
        let cases = ErrexitCase.all(lang), index = photographed.map { min($0, cases.count - 1) } ?? index
        let bets = photographed == nil ? bets : Dictionary(uniqueKeysWithValues: (0...index).map { ($0, $0 != 5) })
        let item = cases[index], stops = item.stops(pipefail: pipefail)
        VStack(spacing: 14) {
            dots(cases, bets, at: index)
            ZStack(alignment: .topLeading) {
                ScriptText("set -e\na\nb\necho a", size: 12.5).hidden()
                ScriptText((pipefail ? "set -e -o pipefail" : "set -e") + "\n\(item.code)\necho \"\(lang.t("got here", "chegou aqui"))\"", size: 12.5)
            }
            HStack(spacing: 10) {
                bet(true, bets[index], stops)
                bet(false, bets[index], stops)
            }
            FigureNote(bets[index] == nil ? lang.t("Does the script reach the `echo`?", "O script chega ao `echo`?") : item.why, reserving: cases.map(\.why), lines: .center)
            FlowLayout(spacing: 10) {
                Button { self.index = max(index - 1, 0) } label: { Label(lang.t("Previous", "Anterior"), systemImage: "chevron.left") }.disabled(index == 0)
                Button { self.index = min(index + 1, cases.count - 1) } label: { Label(lang.t("Next", "Próxima"), systemImage: "chevron.right").labelStyle(.titleAndIcon) }.disabled(index == cases.count - 1)
                SmallSwitch(label: "pipefail", isOn: $pipefail)
                Button(lang.t("Start over", "Recomeçar")) { self.bets = [:]; self.index = 0 }.disabled(bets.isEmpty)
            }
            .controlSize(.small)
        }
        // Mudar o `pipefail` muda a resposta da terceira: a aposta dela volta a ficar aberta.
        .onChange(of: pipefail) { self.bets[2] = nil }
    }

    private func dots(_ cases: [ErrexitCase], _ bets: [Int: Bool], at index: Int) -> some View {
        let right = bets.count { cases[$0.key].stops(pipefail: pipefail) == $0.value }
        return VStack(spacing: 6) {
            HStack(spacing: 5) {
                ForEach(cases.indices, id: \.self) { number in
                    let hit = bets[number].map { $0 == cases[number].stops(pipefail: pipefail) }
                    Button { self.index = number } label: {
                        Circle()
                            .fill(hit.map { $0 ? Theme.pass : Theme.fail } ?? Theme.fill)
                            .overlay(Circle().strokeBorder(number == index ? Theme.text : Theme.hairline, lineWidth: number == index ? 1.5 : 1))
                            .frame(width: 13 * scale.figureScale, height: 13 * scale.figureScale)
                            .padding(3)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(lang.t("Line \(number + 1)", "Linha \(number + 1)") + (hit.map { $0 ? lang.t(", right", ", acertou") : lang.t(", wrong", ", errou") } ?? ""))
                }
            }
            SmallText(lang.t("line \(index + 1) of \(cases.count) · \(right) right out of \(bets.count)", "linha \(index + 1) de \(cases.count) · acertou \(right) de \(bets.count)"))
        }
    }

    private func bet(_ stop: Bool, _ made: Bool?, _ stops: Bool) -> some View {
        let answered = made != nil, isAnswer = stop == stops
        let tint = !answered ? Theme.secondary : isAnswer ? Theme.pass : made == stop ? Theme.fail : Theme.tertiary
        return Button { bets[index] = stop } label: {
            HStack(spacing: 6) {
                Image(systemName: stop ? "stop.fill" : "arrow.down")
                Text(stop ? lang.t("it stops", "para") : lang.t("it goes on", "continua"))
                Image(systemName: isAnswer ? "checkmark" : "xmark").opacity(answered && (isAnswer || made == stop) ? 1 : 0)
            }
            .font(Theme.scaled(12, scale: scale, maxFactor: 1.4, weight: .medium))
            .foregroundStyle(answered ? tint : Theme.text)
            .padding(.horizontal, 13)
            .padding(.vertical, 7)
            .inkBox(tint, lit: answered && isAnswer)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        // `disabled` apagaria a resposta certa junto.
        .allowsHitTesting(!answered)
    }
}

// MARK: Temporário e mv

/// O que um leitor de fora vê enquanto o script grava. O teste roda o mesmo script com um leitor em
/// cada passo.
nonisolated struct RenameSketch: Sendable {
    struct State: Equatable, Sendable {
        var target: [String]
        /// O temporário; nulo se ele não existe.
        var temp: [String]?
        /// O alvo já é o arquivo novo, o que nasceu temporário.
        var renamed = false
    }

    static func versions(_ lang: AppLanguage) -> (old: [String], new: [String]) {
        (["\(lang.t("port", "porta")) = 8080", "\(lang.t("limit", "limite")) = 20"], ["\(lang.t("port", "porta")) = 9090", "\(lang.t("limit", "limite")) = 50"])
    }

    let states: [State]

    init(safe: Bool, fails: Bool, _ lang: AppLanguage) {
        let (old, new) = Self.versions(lang), half = [new[0]]
        states = safe
            ? [State(target: old), State(target: old, temp: []), State(target: old, temp: half)] + (fails ? [State(target: old)] : [State(target: old, temp: new), State(target: new, renamed: true)])
            : [State(target: old), State(target: []), State(target: half), State(target: fails ? half : new)]
    }

    static func code(safe: Bool, _ lang: AppLanguage) -> String {
        let target = lang.t("server.conf", "servidor.conf"), make = lang.t("generate", "gera")
        return safe ? "tmp=$(mktemp \(target).XXXXXX)\ntrap 'rm -f \"$tmp\"' EXIT\n\(make) > \"$tmp\"\nmv \"$tmp\" \(target)" : "\(make) > \(target)"
    }
}

private struct RenameFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @State private var safe = false
    @State private var fails = false

    var body: some View {
        let sketch = RenameSketch(safe: safe, fails: fails, lang)
        VStack(spacing: 14) {
            FlowLayout(spacing: 12) {
                FigurePicker(label: lang.t("How to write", "Como gravar"), selection: $safe, options: [(false, lang.t("over it", "por cima")), (true, lang.t("temporary and mv", "temporário e mv"))])
                SmallSwitch(label: lang.t("fails halfway", "falha no meio"), isOn: $fails)
            }
            ZStack(alignment: .topLeading) {
                ScriptText(RenameSketch.code(safe: true, lang), size: 12).hidden()
                ScriptText(RenameSketch.code(safe: safe, lang), size: 12)
            }
            FigureSteps(notes: notes, pace: .milliseconds(2100)) { step in board(sketch.states[step]) }
                .id("\(safe)\(fails)")
        }
    }

    private func board(_ state: RenameSketch.State) -> some View {
        let unit = scale.figureScale, wide = 340 * unit, card = CGSize(width: 150 * unit, height: 62 * unit), line = 22 * unit
        let low = card.height + line + 12 * unit
        return PinBoard(wide, low + card.height + line) {
            SmallText(lang.t("on the disk", "no disco"), strong: true).pin(card.width / 2, 0, .top)
            SmallText(lang.t("who reads it now sees", "quem lê agora vê"), strong: true).pin(wide - card.width / 2, 0, .top)
            // O arquivo velho; quando o novo toma o nome dele, ele some.
            if !state.renamed { file(name, state.target, tint: ShellInk.program).pin(CGRect(origin: CGPoint(x: 0, y: line), size: card)) }
            // O temporário nasce embaixo e sobe para o lugar do alvo no `mv`.
            file(state.renamed ? name : name + ".q7Xw2L", state.renamed ? state.target : state.temp ?? [], tint: state.renamed ? ShellInk.program : ShellInk.value)
                .opacity(state.renamed || state.temp != nil ? 1 : 0)
                .pin(CGRect(origin: CGPoint(x: 0, y: state.renamed ? line : low + line), size: card))
            WireArrow(from: CGPoint(x: wide - card.width - 4, y: line + card.height / 2), to: CGPoint(x: card.width + 4, y: line + card.height / 2), head: 6)
                .stroke(Theme.secondary, style: StrokeStyle(lineWidth: 1.5, lineCap: .round))
                .frame(width: wide, height: low)
                .pin(0, 0)
            reader(state.target).pin(CGRect(origin: CGPoint(x: wide - card.width, y: line), size: card))
        }
    }

    private var name: String { lang.t("server.conf", "servidor.conf") }

    private func file(_ name: String, _ lines: [String], tint: Color) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Mono(name, color: tint, size: 11, weight: .semibold)
            contents(lines)
            Spacer(minLength: 0)
        }
        .padding(8)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(Theme.panel, in: RoundedRectangle(cornerRadius: Theme.innerRadius, style: .continuous))
        .inkBox(tint, radius: Theme.innerRadius)
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder private func contents(_ lines: [String]) -> some View {
        if lines.isEmpty { SmallText(lang.t("(empty)", "(vazio)"), color: Theme.tertiary) }
        ForEach(lines, id: \.self) { Mono($0, size: 11) }
    }

    /// Inteiro, vazio ou pela metade: o veredito de quem está lendo.
    private func reader(_ lines: [String]) -> some View {
        let (old, new) = RenameSketch.versions(lang)
        let word = lines == old ? lang.t("the old one, whole", "a velha, inteira") : lines == new ? lang.t("the new one, whole", "a nova, inteira") : lines.isEmpty ? lang.t("nothing", "nada") : lang.t("half a file", "meio arquivo")
        let good = lines == old || lines == new
        return VStack(alignment: .leading, spacing: 3) {
            HStack(spacing: 4) {
                Image(systemName: good ? "checkmark.circle.fill" : "xmark.circle.fill").font(Theme.scaled(11, scale: scale, maxFactor: 1.4))
                SmallText(word, color: good ? Theme.pass : Theme.fail, strong: true)
            }
            .foregroundStyle(good ? Theme.pass : Theme.fail)
            contents(lines)
            Spacer(minLength: 0)
        }
        .padding(8)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .inkBox(good ? Theme.pass : Theme.fail, lit: !good, radius: Theme.innerRadius)
        .accessibilityElement(children: .combine)
    }

    private var notes: [String] {
        let start = lang.t("A server reads this file whenever it feels like it. The script is about to change it.", "Um servidor lê este arquivo quando bem entende. O script vai mudá-lo.")
        if safe {
            return [
                start,
                lang.t("`mktemp` creates another file, empty, in the same folder. The original was not touched.", "O `mktemp` cria outro arquivo, vazio, na mesma pasta. O original não foi tocado."),
                lang.t("The writing happens there. Whoever reads `\(name)` still sees the old version, whole.", "A escrita acontece ali. Quem lê `\(name)` continua vendo a versão velha, inteira."),
            ] + (fails ? [
                lang.t("It failed halfway. The `trap` deleted the temporary file, and the old version is still there, whole.", "Falhou no meio. O `trap` apagou o temporário, e a versão velha continua lá, inteira."),
            ] : [
                lang.t("The new one is ready, and still nobody has seen it.", "A nova está pronta, e ninguém a viu ainda."),
                lang.t("`mv` swaps the name in a single move. There is no moment with half a file.", "O `mv` troca o nome de uma vez. Não existe um instante com meio arquivo."),
            ])
        }
        return [
            start,
            lang.t("`>` empties the file before the command starts. Whoever reads now sees nothing.", "O `>` esvazia o arquivo antes de o comando começar. Quem lê agora não vê nada."),
            lang.t("The lines come in bit by bit. Whoever reads now sees half a file, and has no way to know it.", "As linhas entram aos poucos. Quem lê agora vê meio arquivo, e não tem como saber disso."),
            fails ? lang.t("It failed halfway, and that is how it stays. The old version no longer exists.", "Falhou no meio, e assim ficou. A versão velha não existe mais.")
                : lang.t("The writing is over. It worked, as long as nobody looked in between.", "A escrita terminou. Deu certo, desde que ninguém tenha olhado no meio."),
        ]
    }
}
