import LearnCore
import LearnUI
import SwiftUI

enum ProcessFigures: String, FigureGroup {
    case forkExecWait = "fork-exec-wait"
    case subshellOrChild = "subshell-or-child"
    case backgroundWait = "background-wait"
    case jobControl = "job-control"

    var body: some View {
        switch self {
        case .forkExecWait: ForkFigure()
        case .subshellOrChild: SubshellFigure()
        case .backgroundWait: BackgroundFigure()
        case .jobControl: JobFigure()
        }
    }
}

// MARK: fork, exec, wait

/// O que acontece com cada comando. O teste roda o trecho e confere o código.
nonisolated enum ForkCase: Int, CaseIterable, Sendable {
    case works, missing, forbidden, killed, builtin, exec

    var command: String {
        switch self {
        case .works: "ls /bin/bash"
        case .missing: "ehco"
        case .forbidden: "./x.sh"
        case .killed: "sleep 60"
        case .builtin: "cd /tmp"
        case .exec: "exec ls"
        }
    }

    /// O `$?` que o script vê depois; nulo se não há depois.
    var status: Int? {
        switch self {
        case .works, .builtin: 0
        case .missing: 127
        case .forbidden: 126
        case .killed: 137
        case .exec: nil
        }
    }

    func timeline(_ lang: AppLanguage) -> ProcessTimeline {
        let copy = lang.t("copy of bash", "cópia do bash"), waits = "wait", child = lang.t("child", "filho")
        let good = status == 0
        switch self {
        case .builtin:
            return ProcessTimeline(rows: ["bash", child], bars: [
                .init(row: 0, from: 0, to: 3, kind: .shell, label: "bash"), .init(row: 0, from: 3, to: 6, kind: .trap, label: "cd"), .init(row: 0, from: 6, to: 10, kind: .shell, label: "bash"),
            ], length: 10, stops: [2, 6, 9.9])
        case .exec:
            return ProcessTimeline(rows: ["bash", child], bars: [
                .init(row: 0, from: 0, to: 3, kind: .shell, label: "bash"), .init(row: 0, from: 3, to: 8, kind: .program, label: "/bin/ls"),
            ], ends: [.init(row: 0, at: 8, label: "0", good: true)], length: 10, stops: [2, 5, 8.2])
        case .works, .killed, .missing, .forbidden:
            let runs = self == .works || self == .killed
            let end = runs ? 7.6 : 5.6
            var arrows: [ProcessTimeline.Arrow] = [.init(from: 0, to: 1, at: 2, label: "fork")]
            arrows.append(.init(from: 1, to: 0, at: end, label: self == .killed ? lang.t("signal 9", "sinal 9") : lang.t("status \(status!)", "código \(status!)"), isSignal: self == .killed))
            return ProcessTimeline(rows: ["bash", child], bars: [
                .init(row: 0, from: 0, to: 2, kind: .shell, label: "bash"), .init(row: 0, from: 2, to: end, kind: .waiting, label: waits), .init(row: 0, from: end, to: 10, kind: .shell, label: "$? = \(status!)"),
                .init(row: 1, from: 2, to: runs ? 4.4 : end, kind: .copy, label: copy),
            ] + (runs ? [.init(row: 1, from: 4.4, to: end, kind: .program, label: self == .works ? "/bin/ls" : "/bin/sleep")] : []),
            arrows: arrows, ends: [.init(row: 1, at: end, label: "", good: good)], length: 10, stops: runs ? [1.6, 3.9, 6.4, end + 0.05, 9.9] : [1.6, 3.9, end + 0.05, 9.9])
        }
    }

    func notes(_ lang: AppLanguage) -> [String] {
        let fork = lang.t("**fork**: bash makes a copy of itself, with the same variables, folder and descriptors, and starts waiting for it. The redirections are done now, in the copy.",
                          "**fork**: o bash faz uma cópia de si mesmo, com as mesmas variáveis, a mesma pasta e os mesmos descritores, e passa a esperar por ela. Os redirecionamentos são feitos agora, na cópia.")
        return switch self {
        case .works: [
            lang.t("Bash has read the line and knows that `ls` is `/bin/ls`.", "O bash leu a linha e sabe que `ls` é `/bin/ls`."), fork,
            lang.t("**exec**: the copy becomes `/bin/ls`. The process is the same, with the same number; the program inside it changed.", "**exec**: a cópia vira o `/bin/ls`. O processo é o mesmo, com o mesmo número; o programa dentro dele é que mudou."),
            lang.t("`ls` ends and leaves behind a number, 0. The process is gone, and its memory with it.", "O `ls` termina e deixa um número, 0. O processo acabou, e a memória dele também."),
            lang.t("**wait** collects the number, bash puts it in `$?` and goes to the next line.", "O **wait** recolhe o número, o bash o põe em `$?` e segue para a próxima linha."),
        ]
        case .missing: [
            lang.t("Bash looked for `ehco` in every folder of `PATH` and did not find it.", "O bash procurou `ehco` em todas as pastas do `PATH` e não achou."), fork,
            lang.t("There is no program to become. The copy writes `command not found` and ends with 127.", "Não há programa para virar. A cópia escreve `command not found` e termina com 127."),
            lang.t("Bash collects the 127 like any other status, and moves on.", "O bash recolhe o 127 como qualquer outro código, e segue em frente."),
        ]
        case .forbidden: [
            lang.t("The name has a `/`: bash goes straight to the file.", "O nome tem uma `/`: o bash vai direto ao arquivo."), fork,
            lang.t("**exec** is refused by the system, because the file has no `x`. The copy writes `Permission denied` and ends with 126.", "O **exec** é recusado pelo sistema, porque o arquivo não tem o `x`. A cópia escreve `Permission denied` e termina com 126."),
            lang.t("The 126 did not come from the program. It never got to run.", "O 126 não veio do programa. Ele nem chegou a rodar."),
        ]
        case .killed: [
            lang.t("Bash is about to run a program that takes a minute.", "O bash vai rodar um programa que leva um minuto."), fork,
            lang.t("**exec**: the copy becomes `/bin/sleep`.", "**exec**: a cópia vira o `/bin/sleep`."),
            lang.t("Someone sends it `kill -9`. It does not get to choose a status: the system ends it and notes the signal.", "Alguém manda um `kill -9`. Ele não chega a escolher um código: o sistema o encerra e anota o sinal."),
            lang.t("**wait** learns it was killed by signal 9. A status only has room for a number, so bash adds 128: 137.", "O **wait** fica sabendo que ele foi morto pelo sinal 9. No código só cabe um número, e o bash soma 128: 137."),
        ]
        case .builtin: [
            lang.t("Bash has read the line and knows that `cd` is a builtin.", "O bash leu a linha e sabe que o `cd` é um embutido."),
            lang.t("Bash itself changes its folder. There is no fork and no child.", "O próprio bash muda a pasta dele. Não há fork nem filho."),
            lang.t("In a child, the change would be made to the child's folder and would end with it.", "Num filho, a mudança seria na pasta do filho e acabaria com ele."),
        ]
        case .exec: [
            lang.t("With `exec` in front, bash skips the fork.", "Com `exec` na frente, o bash pula o fork."),
            lang.t("It is bash itself that becomes `/bin/ls`. The script is no longer in memory.", "É o próprio bash que vira o `/bin/ls`. O script não está mais na memória."),
            lang.t("When `ls` ends, there is nobody to go back to: the lines after `exec` never run.", "Quando o `ls` termina, não há para quem voltar: as linhas depois do `exec` nunca rodam."),
        ]
        }
    }
}

private struct ForkFigure: View {
    @Environment(\.appLanguage) private var lang
    @State private var choice = ForkCase.works

    var body: some View {
        let timeline = choice.timeline(lang)
        VStack(spacing: 14) {
            FigurePicker(label: lang.t("Command", "Comando"), selection: $choice, options: ForkCase.allCases.map { ($0, $0.command) })
            FigureSteps(notes: choice.notes(lang), pace: .milliseconds(2300)) { step in
                WithWidth { width in TimelineBoard(timeline: timeline, step: step, width: width) }
            }
            .id(choice)
        }
    }
}

// MARK: Subshell ou processo filho

/// As seis formas de rodar os mesmos três comandos. O teste roda cada uma.
nonisolated enum SubshellForm: Int, CaseIterable, Sendable {
    case braces, parentheses, pipe, background, script, source

    /// O que roda dentro da forma; o `s.sh` tem o mesmo.
    func code(_ inside: String) -> String {
        switch self {
        case .braces: "{ \(inside); }"
        case .parentheses: "( \(inside) )"
        case .pipe: "true | { \(inside); }"
        case .background: "{ \(inside); } & wait"
        case .script: "bash s.sh"
        case .source: "source ./s.sh"
        }
    }

    func title(_ lang: AppLanguage) -> String {
        switch self {
        case .braces: "{ …; }"
        case .parentheses: "( … )"
        case .pipe: "… | …"
        case .background: "… &"
        case .script: "bash s.sh"
        case .source: "source s.sh"
        }
    }

    /// Roda no seu shell, sem criar processo.
    var isYourShell: Bool { self == .braces || self == .source }
    /// O filho é uma cópia do shell, com tudo o que ele tem na memória.
    var isCopy: Bool { !isYourShell && self != .script }

    struct Shell: Equatable, Sendable { var x: String, folder: String, city: String }
    /// O que quem roda os comandos tem ao começar.
    var born: Shell { Shell(x: self == .script ? "" : "1", folder: "/tmp", city: "Recife") }
    /// Como o seu shell fica no fim.
    var after: Shell { isYourShell ? Shell(x: "2", folder: "/", city: "Recife") : Shell(x: "1", folder: "/tmp", city: "Recife") }
}

private struct SubshellFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @State private var form = SubshellForm.parentheses

    var body: some View {
        VStack(spacing: 14) {
            FigurePicker(label: lang.t("Form", "Forma"), selection: $form, options: SubshellForm.allCases.map { ($0, $0.title(lang)) })
            FigureSteps(notes: notes, pace: .milliseconds(2100)) { step in
                VStack(spacing: 12) {
                    VStack(alignment: .leading, spacing: 3) {
                        ScriptText("x=1; export city=Recife; cd /tmp".replacingOccurrences(of: "city", with: city), size: 12)
                        ScriptText(form.code("x=2; cd /"), size: 12)
                    }
                    .fixedSize()
                    board(step)
                }
            }
            .id(form)
        }
    }

    private var city: String { lang == .pt ? "cidade" : "city" }

    private func board(_ step: Int) -> some View {
        let unit = scale.figureScale, wide = 156 * unit, gap = 22 * unit, line = 27 * unit, top = 30 * unit, tall = top + line * 3 + 8 * unit
        let hasChild = !form.isYourShell, alive = hasChild && step >= 1 && step <= 3
        let mine = form.isYourShell && step >= 2 ? form.after : SubshellForm.Shell(x: "1", folder: "/tmp", city: "Recife")
        let theirs = step >= 2 ? SubshellForm.Shell(x: "2", folder: "/", city: "Recife") : form.born
        return PinBoard(wide * 2 + gap, tall) {
            house(lang.t("your shell", "o seu shell"), ShellInk.program, alive: true, busy: form.isYourShell && (step == 1 || step == 2)).pin(CGRect(x: 0, y: 0, width: wide, height: tall))
            house(!hasChild ? lang.t("no child", "nenhum filho") : form.isCopy ? "subshell" : lang.t("another bash", "outro bash"), ShellInk.copy, alive: alive, busy: alive && step == 2)
                .pin(CGRect(x: wide + gap, y: 0, width: wide, height: tall))
            ForEach(0..<3, id: \.self) { row in
                // A cópia nasce em cima da original e anda até o filho.
                if hasChild, step <= 3, !(form == .script && row == 0) || alive {
                    chip(row, theirs, tint: ShellInk.copy)
                        .opacity(alive ? 1 : 0)
                        .pin((alive || form == .script && row == 0 ? wide + gap : 0) + 9 * unit, top + line * CGFloat(row))
                }
                chip(row, mine, tint: ShellInk.value).pin(9 * unit, top + line * CGFloat(row))
            }
        }
    }

    private func house(_ title: String, _ tint: Color, alive: Bool, busy: Bool) -> some View {
        VStack { SmallText(title, color: tint, strong: true).padding(.top, 7); Spacer(minLength: 0) }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .inkBox(tint, lit: busy, dashed: !alive, radius: Theme.innerRadius)
            .opacity(alive ? 1 : 0.35)
    }

    private func chip(_ row: Int, _ shell: SubshellForm.Shell, tint: Color) -> some View {
        let name = ["x", lang.t("folder", "pasta"), city][row], value = [shell.x, shell.folder, shell.city][row]
        return HStack(spacing: 4) {
            Mono(name, color: Theme.secondary, size: 11)
            if value.isEmpty { SmallText(lang.t("(does not exist)", "(não existe)"), color: Theme.tertiary) } else { Mono(value, size: 11.5, weight: .semibold) }
        }
        .padding(.horizontal, 7)
        .frame(height: 23 * scale.figureScale)
        .background(Theme.panel, in: RoundedRectangle(cornerRadius: Theme.chipRadius, style: .continuous))
        .inkBox(tint, lit: !value.isEmpty, dashed: value.isEmpty, radius: Theme.chipRadius)
    }

    private var notes: [String] {
        let start = lang.t("Your shell has `x`, which was not exported, a current folder and `\(city)`, which was.", "O seu shell tem `x`, que não foi exportada, uma pasta atual e `\(city)`, que foi.")
        if form.isYourShell {
            return [
                start,
                form == .braces ? lang.t("Braces only group. No process is created.", "As chaves só agrupam. Nenhum processo é criado.") : lang.t("`source` reads the file and runs its lines right here. No process is created.", "O `source` lê o arquivo e roda as linhas dele aqui mesmo. Nenhum processo é criado."),
                lang.t("`x=2` and `cd /` change your shell.", "`x=2` e `cd /` mudam o seu shell."),
                lang.t("There is no box to disappear.", "Não há caixa nenhuma para sumir."),
                lang.t("In the end, `x` is 2 and the folder is `/`. What comes next in the script feels it.", "No fim, `x` vale 2 e a pasta é `/`. O resto do script sente a mudança."),
            ]
        }
        return [
            start,
            form.isCopy
                ? lang.t("A **fork** with no exec: the child is a full copy of your shell, and it has even `x`.", "Um **fork** sem exec: o filho é uma cópia inteira do seu shell, e tem até o `x`.")
                : lang.t("**fork** and **exec**: the child starts over as a new bash. It gets the folder and the environment, and has never heard of `x`.", "**fork** e **exec**: o filho recomeça como um bash novo. Ele recebe a pasta e o ambiente, e de `x` nunca ouviu falar."),
            lang.t("`x=2` and `cd /` change the child.", "`x=2` e `cd /` mudam o filho."),
            form == .pipe ? lang.t("Each part of a pipeline is a child like this one, the last one included.", "Cada parte de um pipeline é um filho assim, inclusive a última.") : lang.t("The child is about to end. All it can hand over is its output and a number, the exit status.", "O filho vai terminar. Tudo o que ele pode entregar é a saída dele e um número, o código."),
            lang.t("The box is gone, and what changed in it is gone too. Your shell is as it was.", "A caixa sumiu, e o que mudou nela sumiu junto. O seu shell está como estava."),
        ]
    }
}

// MARK: & e wait

nonisolated struct BackgroundSketch: Sendable {
    let parallel: Bool
    let each: Bool

    /// Os tempos são os do script do teste, em décimos de segundo.
    func timeline(_ lang: AppLanguage) -> ProcessTimeline {
        let names = (1...3).map { lang.t("task \($0)", "tarefa \($0)") }
        let starts: [Double] = parallel ? [0, 0, 0] : [0, 2, 4]
        let end = parallel ? 2.0 : 6
        var bars: [ProcessTimeline.Bar] = [.init(row: 0, from: 0, to: end, kind: .waiting, label: parallel ? "wait" : lang.t("waits for each one", "espera uma de cada vez"))]
        for index in 0..<3 { bars.append(.init(row: index + 1, from: starts[index], to: starts[index] + 2, kind: .program, label: "sleep 0.2")) }
        return ProcessTimeline(rows: ["script"] + names, bars: bars,
                               ends: (0..<3).map { .init(row: $0 + 1, at: starts[$0] + 2, label: $0 == 1 ? "1" : "0", good: $0 != 1) },
                               length: 7, stops: parallel ? [0.15, 1.1, 2, 2.05] : [1.1, 2, 4, 6],
                               marks: [(0, "0"), (2, lang.t("0.2 s", "0,2 s")), (4, lang.t("0.4 s", "0,4 s")), (6, lang.t("0.6 s", "0,6 s"))])
    }

    func code(_ lang: AppLanguage) -> String {
        let task = lang.t("task", "tarefa"), failed = lang.t("failed", "falhou")
        if !parallel { return "for n in 1 2 3; do\n  \(task) $n || \(failed)=$((\(failed) + 1))\ndone" }
        return each
            ? "for n in 1 2 3; do \(task) $n & pids=\"$pids $!\"; done\nfor pid in $pids; do\n  wait $pid || \(failed)=$((\(failed) + 1))\ndone"
            : "for n in 1 2 3; do \(task) $n & done\nwait || \(failed)=$((\(failed) + 1))"
    }

    var failures: Int { parallel && !each ? 0 : 1 }
}

private struct BackgroundFigure: View {
    @Environment(\.appLanguage) private var lang
    @State private var mode = 1

    var body: some View {
        let sketch = BackgroundSketch(parallel: mode > 0, each: mode == 2)
        VStack(spacing: 14) {
            FigurePicker(label: lang.t("How to run", "Como rodar"), selection: $mode, options: [
                (0, lang.t("one by one", "uma por vez")), (1, lang.t("together, bare wait", "juntas, wait sozinho")), (2, lang.t("together, wait $pid", "juntas, wait $pid")),
            ])
            ScriptText(sketch.code(lang), size: 12)
            FigureSteps(notes: notes(sketch), pace: .milliseconds(1900)) { step in
                VStack(spacing: 10) {
                    WithWidth { width in TimelineBoard(timeline: sketch.timeline(lang), step: step, width: width) }
                    FlowLayout(spacing: 8) {
                        ValueChip(name: lang.t("time", "tempo"), value: step < 3 ? "…" : sketch.parallel ? lang.t("0.2 s", "0,2 s") : lang.t("0.6 s", "0,6 s"), tint: ShellInk.value)
                        ValueChip(name: lang.t("failed", "falhou"), value: step < 3 ? "…" : "\(sketch.failures)", tint: step < 3 ? Theme.secondary : sketch.failures == 1 ? Theme.pass : Theme.fail)
                    }
                }
            }
            .id(mode)
        }
    }

    private func notes(_ sketch: BackgroundSketch) -> [String] {
        if !sketch.parallel {
            return [
                lang.t("With no `&`, the script waits for each task before starting the next.", "Sem o `&`, o script espera cada tarefa antes de começar a próxima."),
                lang.t("Task 1 ended with 0. Only now does task 2 start.", "A tarefa 1 terminou com 0. Só agora a 2 começa."),
                lang.t("Task 2 failed, and the `||` counted it: the status arrived right away.", "A tarefa 2 falhou, e o `||` contou: o código chegou na hora."),
                lang.t("Three times 0.2 seconds, one after another.", "Três vezes 0,2 segundo, uma depois da outra."),
            ]
        }
        return [
            lang.t("Each `&` starts a child and the script moves on without waiting. All three started in the same instant.", "Cada `&` cria um filho, e o script segue sem esperar. As três começaram no mesmo instante."),
            sketch.each ? lang.t("The script kept each number in `pids`, and waits for them one by one. They go on running at the same time.", "O script guardou cada número em `pids` e espera por eles um a um. As tarefas continuam rodando ao mesmo tempo.")
                : lang.t("A bare `wait` stops here until every child has ended.", "O `wait` sozinho para aqui até todos os filhos terminarem."),
            lang.t("The three end together. The second one failed, with status 1.", "As três terminam juntas. A segunda falhou, com o código 1."),
            sketch.each ? lang.t("Each `wait $pid` returns the status of that child, even if it ended long ago. The failure was counted.", "Cada `wait $pid` devolve o código daquele filho, mesmo que ele já tenha terminado faz tempo. A falha foi contada.")
                : lang.t("A bare `wait` always returns 0. The failure of task 2 is lost, and the script thinks all went well.", "O `wait` sozinho devolve sempre 0. A falha da tarefa 2 se perdeu, e o script acha que deu tudo certo."),
        ]
    }
}

// MARK: Sinais e trap

/// O mesmo script com seis finais. O teste roda cada um, manda o sinal e mede quando o trap rodou.
nonisolated enum TrapCase: Int, CaseIterable, Sendable {
    case interrupt, terminate, deferred, waiting, swallowed, kill

    /// O que o script tem antes do `sleep`, e como ele dorme.
    var code: [String] {
        let exit = "trap 'rm -f \"$tmp\"' EXIT"
        return switch self {
        case .interrupt, .terminate, .kill: [exit, "sleep 2"]
        case .deferred: [exit, "trap 'exit 143' TERM", "sleep 2"]
        case .waiting: [exit, "trap 'exit 143' TERM", "sleep 2 & wait $!"]
        case .swallowed: [exit, "trap 'echo oi' INT", "sleep 2"]
        }
    }

    var signal: String { self == .interrupt || self == .swallowed ? "INT" : self == .kill ? "KILL" : "TERM" }
    /// O Ctrl-C vai para o grupo todo; o `kill`, para um processo só.
    var hitsEveryone: Bool { signal == "INT" }
    var status: Int { [130, 143, 143, 143, 0, 137][rawValue] }
    /// O temporário foi apagado?
    var cleans: Bool { self != .kill }
    /// O sinal é atendido na hora?
    var isPrompt: Bool { self != .deferred }

    func timeline(_ lang: AppLanguage) -> ProcessTimeline {
        let sleeps = "sleep 2", waits = lang.t("waiting", "esperando"), clean = lang.t("EXIT: cleans", "EXIT: limpa")
        let label = hitsEveryone ? "Ctrl-C: INT" : self == .kill ? "kill -9" : "kill: TERM"
        var bars: [ProcessTimeline.Bar], ends: [ProcessTimeline.End], arrows = [ProcessTimeline.Arrow(from: nil, to: 0, at: 3, label: label, isSignal: true)]
        if hitsEveryone { arrows.append(.init(from: 0, to: 1, at: 3, label: "INT", isSignal: true)) }
        switch self {
        case .interrupt:
            bars = [.init(row: 0, from: 0, to: 3, kind: .waiting, label: waits), .init(row: 0, from: 3, to: 5.6, kind: .trap, label: clean), .init(row: 1, from: 0, to: 3, kind: .program, label: sleeps)]
            ends = [.init(row: 0, at: 5.6, label: "130", good: false), .init(row: 1, at: 3, label: "", good: false)]
        case .terminate:
            bars = [.init(row: 0, from: 0, to: 3, kind: .waiting, label: waits), .init(row: 0, from: 3, to: 5.6, kind: .trap, label: clean),
                    .init(row: 1, from: 0, to: 3, kind: .program, label: sleeps), .init(row: 1, from: 3, to: 8, kind: .orphan, label: lang.t("orphaned", "órfão"))]
            ends = [.init(row: 0, at: 5.6, label: "143", good: false), .init(row: 1, at: 8, label: "", good: true)]
        case .deferred:
            bars = [.init(row: 0, from: 0, to: 3, kind: .waiting, label: waits), .init(row: 0, from: 3, to: 8, kind: .waiting, label: lang.t("signal kept for later", "sinal guardado")), .init(row: 0, from: 8, to: 10.6, kind: .trap, label: clean), .init(row: 1, from: 0, to: 8, kind: .program, label: sleeps)]
            ends = [.init(row: 0, at: 10.6, label: "143", good: false), .init(row: 1, at: 8, label: "", good: true)]
        case .waiting:
            bars = [.init(row: 0, from: 0, to: 3, kind: .waiting, label: "wait"), .init(row: 0, from: 3, to: 5.6, kind: .trap, label: clean),
                    .init(row: 1, from: 0, to: 3, kind: .program, label: sleeps), .init(row: 1, from: 3, to: 8, kind: .orphan, label: lang.t("orphaned", "órfão"))]
            ends = [.init(row: 0, at: 5.6, label: "143", good: false), .init(row: 1, at: 8, label: "", good: true)]
        case .swallowed:
            bars = [.init(row: 0, from: 0, to: 3, kind: .waiting, label: waits), .init(row: 0, from: 3, to: 4.8, kind: .trap, label: "echo oi"), .init(row: 0, from: 4.8, to: 8, kind: .shell, label: lang.t("goes on!", "continua!")), .init(row: 0, from: 8, to: 10.6, kind: .trap, label: clean), .init(row: 1, from: 0, to: 3, kind: .program, label: sleeps)]
            ends = [.init(row: 0, at: 10.6, label: "0", good: true), .init(row: 1, at: 3, label: "", good: false)]
        case .kill:
            bars = [.init(row: 0, from: 0, to: 3, kind: .waiting, label: waits), .init(row: 1, from: 0, to: 3, kind: .program, label: sleeps), .init(row: 1, from: 3, to: 8, kind: .orphan, label: lang.t("orphaned", "órfão"))]
            ends = [.init(row: 0, at: 3, label: "137", good: false), .init(row: 1, at: 8, label: "", good: true)]
        }
        let stops: [Double] = switch self {
        case .deferred: [2.4, 3.1, 7, 10.6]
        case .swallowed: [2.4, 3.1, 6.6, 10.6]
        default: [2.4, 3.1, 5.6, 8]
        }
        return ProcessTimeline(rows: ["script", "sleep"], bars: bars, arrows: arrows, ends: ends, length: 11, stops: stops)
    }

    func notes(_ lang: AppLanguage) -> [String] {
        let start = lang.t("The script created a temporary file, set the `trap` and is waiting for `sleep`.", "O script criou um temporário, armou o `trap` e está esperando o `sleep`.")
        let group = lang.t("Ctrl-C sends INT to **everyone** in front: the script and `sleep`.", "O Ctrl-C manda INT para **todos** os que estão na frente: o script e o `sleep`.")
        let alone = lang.t("`kill` with the script's number sends TERM to it **alone**. `sleep` never finds out.", "O `kill` com o número do script manda TERM **só** para ele. O `sleep` nem fica sabendo.")
        return switch self {
        case .interrupt: [start, group,
            lang.t("`sleep` died, the script is leaving, and on its way out it runs the EXIT `trap`.", "O `sleep` morreu, o script está saindo, e na saída roda o `trap` de EXIT."),
            lang.t("File deleted, status 130. Nobody was left behind.", "Arquivo apagado, código 130. Não sobrou ninguém.")]
        case .terminate: [start, alone,
            lang.t("With no `trap` for TERM, bash leaves right away, and the EXIT `trap` runs on the way out.", "Sem um `trap` para TERM, o bash sai na hora, e o `trap` de EXIT roda na saída."),
            lang.t("File deleted, status 143. But `sleep` went on by itself until the end.", "Arquivo apagado, código 143. Mas o `sleep` continuou sozinho até o fim.")]
        case .deferred: [start, alone,
            lang.t("There is a `trap` for TERM, and bash only runs a `trap` between commands. The signal is kept until `sleep` ends.", "Há um `trap` para TERM, e o bash só roda um `trap` entre um comando e outro. O sinal fica guardado até o `sleep` terminar."),
            lang.t("Only then does it answer. Whoever sent the `kill` waited for the whole `sleep`.", "Só então ele atende. Quem mandou o `kill` esperou o `sleep` inteiro.")]
        case .waiting: [
            lang.t("Now `sleep` is in the background, and what the script is running is `wait`.", "Agora o `sleep` está em segundo plano, e o que o script roda é o `wait`."), alone,
            lang.t("`wait` is the exception: a signal interrupts it. The `trap` runs right away.", "O `wait` é a exceção: um sinal o interrompe. O `trap` roda na hora."),
            lang.t("Status 143, without waiting. For `sleep` not to be left behind, the `trap` would have to `kill` it too.", "Código 143, sem espera. Para o `sleep` não ficar para trás, o `trap` teria de dar um `kill` nele também.")]
        case .swallowed: [start, group,
            lang.t("`sleep` died, the `trap` printed its message and said nothing about leaving. The script moves on to the next line.", "O `sleep` morreu, o `trap` imprimiu a mensagem e não disse nada sobre sair. O script segue para a próxima linha."),
            lang.t("It ran to the end, with status 0. Ctrl-C no longer stops this script.", "Ele foi até o fim, com código 0. O Ctrl-C não para mais este script.")]
        case .kill: [start,
            lang.t("Signal 9 is not delivered to the program: the system ends the process.", "O sinal 9 não é entregue ao programa: o sistema encerra o processo."),
            lang.t("No `trap` runs. The temporary file stays on the disk.", "Nenhum `trap` roda. O temporário fica no disco."),
            lang.t("Status 137, and `sleep` went on by itself. This is why `-9` is the last resort.", "Código 137, e o `sleep` continuou sozinho. É por isso que o `-9` é o último recurso.")]
        }
    }
}

struct TrapFigure: View {
    @Environment(\.appLanguage) private var lang
    @State private var choice = TrapCase.interrupt

    var body: some View {
        let timeline = choice.timeline(lang)
        VStack(spacing: 14) {
            FigurePicker(label: lang.t("Ending", "Final"), selection: $choice, options: [
                (.interrupt, "Ctrl-C"), (.terminate, "kill"), (.deferred, lang.t("kill, trap TERM", "kill, trap TERM")), (.waiting, lang.t("kill, wait", "kill, wait")), (.swallowed, lang.t("Ctrl-C, trap INT", "Ctrl-C, trap INT")), (.kill, "kill -9"),
            ])
            ZStack(alignment: .topLeading) {
                ScriptText("a\nb\nc", size: 12).hidden()
                ScriptText(choice.code.joined(separator: "\n"), size: 12)
            }
            FigureSteps(notes: choice.notes(lang), pace: .milliseconds(2300)) { step in
                VStack(spacing: 10) {
                    WithWidth { width in TimelineBoard(timeline: timeline, step: step, width: width) }
                    FlowLayout(spacing: 8) {
                        ValueChip(name: lang.t("temporary file", "temporário"), value: step < 3 && !(step == 2 && choice.isPrompt && choice != .swallowed && choice.cleans) ? lang.t("on the disk", "no disco") : choice.cleans ? lang.t("deleted", "apagado") : lang.t("on the disk", "no disco"), tint: step == 3 ? (choice.cleans ? Theme.pass : Theme.fail) : Theme.secondary)
                        ValueChip(name: "$?", value: step == 3 ? "\(choice.status)" : "…", tint: step < 3 ? Theme.secondary : choice.status == 0 ? Theme.warn : ShellInk.value)
                    }
                }
            }
            .id(choice)
        }
    }
}

// MARK: Jobs

/// Um job no Terminal e as teclas que mudam o estado dele, com o que o bash escreve. O teste faz o mesmo
/// num terminal de verdade.
nonisolated struct JobSession: Equatable, Sendable {
    enum State: Sendable { case front, stopped, back, over }
    enum Action: String, CaseIterable, Sendable { case ctrlZ = "Ctrl-Z", bg, fg, ctrlC = "Ctrl-C", kill = "kill %1", close }

    private(set) var state = State.front
    private(set) var lines = ["$ sleep 60"]
    private(set) var note = Note.started

    enum Note: Sendable { case started, stopped, resumed, back, front, interrupted, missed, killed, closed }

    func allows(_ action: Action) -> Bool {
        switch action {
        case .ctrlZ: state == .front
        case .bg: state == .stopped
        case .fg: state == .stopped || state == .back
        case .ctrlC: state == .front || state == .back
        case .kill: state == .stopped || state == .back
        case .close: state != .over
        }
    }

    mutating func apply(_ action: Action) {
        guard allows(action) else { return }
        switch action {
        case .ctrlZ:
            lines += ["^Z", "[1]+  Stopped                 sleep 60"]
            (state, note) = (.stopped, .stopped)
        case .bg:
            lines += ["$ bg", "[1]+ sleep 60 &"]
            (state, note) = (.back, .back)
        case .fg:
            lines += ["$ fg", "sleep 60"]
            (state, note) = (.front, state == .stopped ? .resumed : .front)
        case .ctrlC where state == .front:
            lines += ["^C", "$ echo $?", "130"]
            (state, note) = (.over, .interrupted)
        case .ctrlC:
            lines += ["$ "]
            note = .missed
        case .kill:
            // Num job parado, o bash mostra de novo o estado antes de o aviso do sinal chegar.
            lines += ["$ kill %1"] + (state == .stopped ? ["", "[1]+  Stopped                 sleep 60"] : []) + ["$ ", "[1]+  Terminated: 15          sleep 60"]
            (state, note) = (.over, .killed)
        case .close: (state, note) = (.over, .closed)
        }
    }
}

private struct JobFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @Environment(\.figureStep) private var photographed
    @Namespace private var space
    @State private var session = JobSession()

    var body: some View {
        let session = shown
        VStack(spacing: 14) {
            HStack(spacing: 8) {
                ForEach([JobSession.State.front, .stopped, .back, .over], id: \.self) { place($0, session) }
            }
            .moves(session.state, .snappy(duration: 0.3))
            FlowLayout(spacing: 7) {
                ForEach(JobSession.Action.allCases, id: \.self) { action in
                    Button { self.session.apply(action) } label: { Mono(title(action), size: 11.5).opacity(session.allows(action) ? 1 : 0.35) }
                        .disabled(!session.allows(action))
                }
                Button { self.session = JobSession() } label: { Label(lang.t("Start over", "Recomeçar"), systemImage: "arrow.counterclockwise") }
            }
            .controlSize(.small)
            transcript(session)
            FigureNote(note(session), reserving: [String(repeating: "a", count: 150)], lines: .center)
        }
    }

    /// Nas fotos, o passo repete a sequência do texto.
    private var shown: JobSession {
        guard let photographed else { return session }
        var session = JobSession()
        for action in [JobSession.Action.ctrlZ, .bg, .ctrlC, .fg, .ctrlC].prefix(photographed) { session.apply(action) }
        return session
    }

    private func title(_ action: JobSession.Action) -> String { action == .close ? lang.t("close the window", "fechar a janela") : action.rawValue }

    private func place(_ state: JobSession.State, _ session: JobSession) -> some View {
        let here = session.state == state
        let tint: Color = switch state { case .front: ShellInk.program; case .stopped: ShellInk.now; case .back: ShellInk.copy; case .over: Theme.secondary }
        return VStack(spacing: 4) {
            SmallText(name(state), color: here ? tint : Theme.secondary, strong: here)
            ZStack {
                Color.clear
                if here {
                    Mono("sleep 60", size: 11, weight: .semibold)
                        .opacity(state == .over ? 0.5 : 1)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 4)
                        .background(tint.opacity(0.25), in: Capsule())
                        .matchedGeometryEffect(id: "job", in: space)
                }
            }
            .frame(height: 26 * scale.figureScale)
        }
        .padding(.vertical, 8)
        .frame(minWidth: 74 * scale.figureScale, maxWidth: 150 * scale.figureScale)
        .inkBox(tint, lit: here, dashed: !here, radius: Theme.innerRadius)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(here ? .isSelected : [])
    }

    private func name(_ state: JobSession.State) -> String {
        switch state {
        case .front: lang.t("in front", "na frente")
        case .stopped: lang.t("stopped", "parado")
        case .back: lang.t("behind", "atrás")
        case .over: lang.t("ended", "terminado")
        }
    }

    private func transcript(_ session: JobSession) -> some View {
        let count = 9, lines = session.lines.suffix(count)
        return VStack(alignment: .leading, spacing: 2) {
            ForEach(Array(lines.enumerated()), id: \.offset) { Mono($1.isEmpty ? " " : $1, size: 11.5) }
            if session.note != .closed, session.state != .front, lines.count < count { Mono("$ ▏", color: Theme.secondary, size: 11.5) }
            Spacer(minLength: 0)
        }
        .frame(width: min(330, 330) * scale.figureScale, height: CGFloat(count) * 17 * scale.figureScale, alignment: .topLeading)
        .padding(9)
        .background(Theme.fill, in: RoundedRectangle(cornerRadius: Theme.innerRadius, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: Theme.innerRadius, style: .continuous).strokeBorder(Theme.hairline))
        .opacity(session.note == .closed ? 0.35 : 1)
    }

    private func note(_ session: JobSession) -> String {
        switch session.note {
        case .started: lang.t("`sleep 60` is in front: the keyboard is its own, and the prompt has not come back. Only Ctrl-Z and Ctrl-C get there.", "O `sleep 60` está na frente: o teclado é dele, e o prompt não voltou. Só o Ctrl-Z e o Ctrl-C chegam lá.")
        case .stopped: lang.t("Ctrl-Z stops it without killing it. It takes no processor time, and the prompt is back.", "O Ctrl-Z para o job sem matá-lo. Ele não gasta processador, e o prompt voltou.")
        case .back: lang.t("`bg` lets it run again, behind. The prompt is yours, and so is the keyboard.", "O `bg` o põe para rodar de novo, atrás. O prompt é seu, e o teclado também.")
        case .resumed: lang.t("`fg` wakes it up and puts it in front again.", "O `fg` acorda o job e o põe na frente outra vez.")
        case .front: lang.t("`fg` brings it to the front. The keyboard is its own again.", "O `fg` traz o job para a frente. O teclado é dele outra vez.")
        case .missed: lang.t("Ctrl-C did not reach it. The key goes to whoever is in front, which is now the shell, and `sleep` goes on.", "O Ctrl-C não o alcançou. A tecla vai para quem está na frente, que agora é o shell, e o `sleep` continua.")
        case .interrupted: lang.t("In front, Ctrl-C gets there: INT is signal 2, and 128 + 2 = 130.", "Na frente, o Ctrl-C chega: INT é o sinal 2, e 128 + 2 = 130.")
        case .killed: lang.t("`kill` reaches any job by its number. Bash tells you about it at the next prompt.", "O `kill` alcança qualquer job pelo número. O bash avisa no prompt seguinte.")
        case .closed: lang.t("Closing the window sends HUP to all of its jobs, in front, stopped or behind. This one died with it.", "Fechar a janela manda HUP a todos os jobs dela, na frente, parados ou atrás. Este morreu junto.")
        }
    }
}
