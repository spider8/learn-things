import GoCore
import LearnCore
import LearnUI
import SwiftUI

/// Quem roda, quem espera e quem fica para trás.
enum GoroutineFigures: String, FigureGroup {
    case scheduler = "goroutine-scheduler"
    case leak = "goroutine-leak"
    case waitGroup = "waitgroup-counter"

    var body: some View {
        switch self {
        case .scheduler: SchedulerFigure()
        case .leak: LeakFigure()
        case .waitGroup: WaitGroupFigure()
        }
    }
}

// MARK: O agendador

private struct SchedulerFigure: View {
    @Environment(\.appLanguage) private var lang
    @State private var slots = 2

    var body: some View {
        VStack(spacing: 16) {
            HStack(spacing: 8) {
                FigureNote("`GOMAXPROCS`").fixedSize()
                FigurePicker(label: "GOMAXPROCS", selection: $slots, options: [(1, "1"), (2, "2")])
            }
            SchedulerSteps(steps: SchedulerSketch.steps(slots: slots)).id(slots)
        }
    }
}

private struct SchedulerSteps: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @Namespace private var places
    let steps: [SchedulerSketch.Step]

    var body: some View {
        FigureSteps(notes: steps.map(note), pace: .milliseconds(2600)) { index in
            let step = steps[index]
            VStack(spacing: 12) {
                TileGrid(minimum: 230) {
                    ForEach(step.running.indices, id: \.self) { slot(step, $0) }
                }
                .frame(maxWidth: step.running.count == 1 ? 360 : 700)
                TileGrid(minimum: 150) {
                    room(lang.t("shared queue", "fila geral"), step.global, .ready, lang.t("empty", "vazia"))
                    room(lang.t("stopped, waiting", "paradas, esperando"), step.parked, .parked(""), lang.t("none", "nenhuma"))
                    room(lang.t("finished", "terminadas"), step.done, .done, lang.t("none", "nenhuma"))
                }
                .frame(maxWidth: 700)
            }
        }
    }

    private func name(_ goroutine: Int) -> String { goroutine == 0 ? "main" : "g\(goroutine)" }

    private func chip(_ goroutine: Int, _ state: GoroutineState, wide: Bool = false) -> some View {
        GoroutineChip(name: name(goroutine), state: state, wide: wide)
            .matchedGeometryEffect(id: goroutine, in: places)
    }

    private func slot(_ step: SchedulerSketch.Step, _ index: Int) -> some View {
        let running = step.running[index], queue = step.queues[index]
        return FigureTile(tint: running == nil ? nil : Theme.pass) {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 6) {
                    Text(verbatim: "P\(index)")
                        .font(Theme.scaled(13, scale: scale, maxFactor: 1.4, weight: .bold, design: .monospaced))
                        .foregroundStyle(Theme.text)
                    Label(lang.t("thread \(index + 1)", "thread \(index + 1)"), systemImage: "cpu")
                        .font(Theme.scaled(11, scale: scale, maxFactor: 1.4))
                        .foregroundStyle(Theme.secondary)
                }
                ZStack {
                    RoundedRectangle(cornerRadius: Theme.innerRadius, style: .continuous)
                        .strokeBorder(Theme.pass.opacity(0.5), style: StrokeStyle(lineWidth: 1, dash: running == nil ? [4, 3] : []))
                    if let running {
                        chip(running, .running, wide: true)
                    } else {
                        FigureNote(lang.t("no work", "sem trabalho")).fixedSize()
                    }
                }
                .frame(height: 46 * scale.figureScale)
                LabelText(lang.t("its queue", "a fila dela"))
                // Duas linhas de fichas cabem sempre: a caixa não muda de altura quando a fila anda.
                FlowLayout(spacing: 5) {
                    ForEach(queue, id: \.self) { chip($0, .ready) }
                    if queue.isEmpty { FigureNote(lang.t("empty", "vazia")).fixedSize() }
                }
                .frame(maxWidth: .infinity, minHeight: 58 * scale.figureScale, alignment: .topLeading)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(lang.t("Slot P\(index)", "Vaga P\(index)"))
        .accessibilityValue((running.map { lang.t("running \(name($0))", "rodando \(name($0))") } ?? lang.t("no work", "sem trabalho"))
            + lang.t("; queue: ", "; fila: ") + (queue.isEmpty ? lang.t("empty", "vazia") : queue.map(name).joined(separator: ", ")))
    }

    private func room(_ title: String, _ goroutines: [Int], _ state: GoroutineState, _ empty: String) -> some View {
        FigureTile(tint: goroutines.isEmpty ? nil : state.tint) {
            VStack(alignment: .leading, spacing: 6) {
                LabelText(title)
                FlowLayout(spacing: 5) {
                    ForEach(goroutines, id: \.self) { chip($0, state) }
                    if goroutines.isEmpty { FigureNote(empty).fixedSize() }
                }
                .frame(maxWidth: .infinity, minHeight: 58 * scale.figureScale, alignment: .topLeading)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(title)
        .accessibilityValue(goroutines.isEmpty ? empty : goroutines.map(name).joined(separator: ", "))
    }

    private func note(_ step: SchedulerSketch.Step) -> String {
        let one = step.running.count == 1
        switch step.move {
        case .start:
            return one
                ? lang.t("One slot, with one thread. `main` is running.", "Uma vaga, com uma thread. A `main` está rodando.")
                : lang.t("Two slots, each with its own thread. `main` is running in P0, and P1 has nothing to do.", "Duas vagas, cada uma com a sua thread. A `main` roda em P0, e P1 não tem o que fazer.")
        case .launchSix:
            return lang.t("`main` launches six. They go into its slot's queue, and `g6`, the last one, goes to the front.", "A `main` lança seis. Elas entram na fila da vaga dela, e a `g6`, a última, passa à frente.")
        case .steal:
            return lang.t("P1 had no work and stole half of the queue. Now two goroutines run at the same instant: that is parallelism.", "P1 estava sem trabalho e roubou metade da fila. Agora duas goroutines rodam no mesmo instante: isso é paralelismo.")
        case .mainWaits:
            return lang.t("`main` stops at a `Wait`. It leaves the slot, and the next in the queue takes over in the same thread.", "A `main` para num `Wait`. Ela sai da vaga, e a próxima da fila entra, na mesma thread.")
        case .receiveFromEmpty(let goroutine):
            return lang.t("`\(name(goroutine))` receives from an empty channel and leaves the slot. The thread doesn't stop: it runs the next one.", "A `\(name(goroutine))` recebe de um canal vazio e sai da vaga. A thread não para: ela roda a próxima.")
        case .sendWakes(let sender, let receiver):
            return lang.t("`\(name(sender))` sends on that channel, and `\(name(receiver))` goes back to a queue, ready to run.", "A `\(name(sender))` envia nesse canal, e a `\(name(receiver))` volta para uma fila, pronta para rodar.")
        case .preempt(let goroutine):
            return lang.t("`\(name(goroutine))` only does arithmetic and never stops by itself. After about 10 ms, Go interrupts it and sends it to the end of the shared queue.", "A `\(name(goroutine))` só faz conta e nunca para sozinha. Depois de uns 10 ms, o Go a interrompe e a manda para o fim da fila geral.")
        case .allDone:
            return one
                ? lang.t("All six finished, taking turns in the only slot, and `main` woke up. That was concurrency without parallelism.", "As seis terminaram, revezando na única vaga, e a `main` acordou. Houve concorrência, sem paralelismo.")
                : lang.t("All six finished, and `main` woke up. Six goroutines needed two threads.", "As seis terminaram, e a `main` acordou. Seis goroutines precisaram de duas threads.")
        }
    }
}

// MARK: Vazamento

private struct LeakFigure: View {
    @Environment(\.appLanguage) private var lang
    @State private var buffered = false

    var body: some View {
        VStack(spacing: 16) {
            FigurePicker(label: lang.t("The channel", "O canal"), selection: $buffered, options: [
                (false, "make(chan string)"), (true, "make(chan string, 1)"),
            ])
            LeakSteps(buffered: buffered).id(buffered)
        }
    }
}

private struct LeakSteps: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @Namespace private var balls
    let buffered: Bool

    /// Quantos pedidos já passaram em cada passo.
    private static let requests = [1, 1, 1, 1, 10, 100]

    var body: some View {
        FigureSteps(notes: notes, pace: .milliseconds(2400)) { step in
            VStack(spacing: 14) {
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 14) { main(step).frame(width: 210 * scale.figureScale); channel(step); worker(step).frame(width: 210 * scale.figureScale) }
                    VStack(spacing: 8) { main(step); channel(step); worker(step) }.frame(maxWidth: 260 * scale.figureScale)
                }
                crowd(step)
            }
        }
    }

    private func main(_ step: Int) -> some View {
        GoroutineCard(name: "main", line: step < 2 ? "r := <-c" : lang.t("next request", "próximo pedido"),
                      state: step == 1 ? .parked(waitsAnswer) : .running, reserving: [waitsAnswer])
    }

    private var waitsAnswer: String { lang.t("waits, up to 10 ms", "espera, até 10 ms") }
    private var waitsReader: String { lang.t("waits for a reader that won't come", "espera uma leitura que não vem") }

    private func worker(_ step: Int) -> some View {
        GoroutineCard(name: lang.t("the answer", "a resposta"), line: step < 3 ? lang.t("fetching…", "buscando…") : lang.t("c <- answer", "c <- resposta"),
                      state: step < 3 ? .running : buffered ? .done : .stuck(waitsReader), reserving: [waitsReader])
    }

    private func channel(_ step: Int) -> some View {
        let arrived = step >= 3
        return VStack(spacing: 5) {
            Text(verbatim: "c").font(Theme.scaled(12.5, scale: scale, maxFactor: 1.4, weight: .semibold, design: .monospaced)).foregroundStyle(TokenPalette.type)
            ZStack {
                if buffered {
                    if arrived { ValueBall(text: "r").matchedGeometryEffect(id: "r", in: balls) }
                } else {
                    Text(lang.t("no slots", "nenhuma casa")).font(Theme.scaled(11, scale: scale, maxFactor: 1.4)).foregroundStyle(Theme.secondary).fixedSize()
                }
            }
            .frame(width: 92 * scale.figureScale, height: 42 * scale.figureScale)
            .tintedBox(TokenPalette.type, lit: buffered && arrived, dashed: !(buffered && arrived), radius: 10)
            ZStack {
                if arrived, !buffered { ValueBall(text: "r", tint: Theme.fail).matchedGeometryEffect(id: "r", in: balls) }
            }
            .frame(height: 30 * scale.figureScale)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(lang.t("Channel c", "Canal c"))
        .accessibilityValue(!arrived ? lang.t("empty", "vazio") : buffered ? lang.t("holds the answer", "guarda a resposta") : lang.t("the answer has nowhere to go", "a resposta não tem para onde ir"))
    }

    /// Uma marca por goroutine presa.
    private func crowd(_ step: Int) -> some View {
        let requests = Self.requests[step], stuck = buffered || step < 3 ? 0 : requests
        // Antes da resposta, a goroutine ainda trabalha.
        let alive = 1 + (step < 3 ? 1 : stuck)
        return VStack(spacing: 8) {
            HStack(spacing: 28) {
                CountLabel(value: "\(requests)", name: lang.t("requests so far", "pedidos até aqui"))
                CountLabel(value: "\(alive)", name: lang.t("goroutines alive", "goroutines vivas"), tint: stuck > 0 ? Theme.fail : Theme.text)
            }
            Canvas { context, size in
                let columns = 25, cell = size.width / CGFloat(columns)
                for index in 0..<100 {
                    let side = min(cell, 14) - 4
                    let box = CGRect(x: CGFloat(index % columns) * cell + (cell - side) / 2, y: CGFloat(index / columns) * 14 + 2, width: side, height: side)
                    let dot = Path(roundedRect: box, cornerRadius: 3)
                    context.fill(dot, with: .color(index < stuck ? Theme.fail.opacity(0.75) : Theme.tertiary.opacity(0.18)))
                }
            }
            .frame(width: 25 * 14, height: 4 * 14)
            .accessibilityHidden(true)
        }
    }

    private var notes: [String] {
        [lang.t("`main` starts a goroutine to fetch the answer and will wait for at most 10 ms.", "A `main` dispara uma goroutine para buscar a resposta e vai esperar no máximo 10 ms."),
         lang.t("The answer takes 50 ms. `main` waits in the `select`.", "A resposta demora 50 ms. A `main` espera no `select`."),
         lang.t("The deadline came first. `main` gave up and moved on: nobody will ever read `c` again.", "O prazo venceu antes. A `main` desistiu e seguiu: ninguém mais vai ler `c`."),
         buffered
            ? lang.t("The answer is ready, and it fits in the slot. The goroutine finishes, and the collector takes the channel later.", "A resposta ficou pronta e coube na casa. A goroutine termina, e o coletor leva o canal depois.")
            : lang.t("The answer is ready, and there is nobody to hand it to. The goroutine stays stuck on the send.", "A resposta ficou pronta, e não há a quem entregar. A goroutine fica presa no envio."),
         buffered
            ? lang.t("Ten requests later, there is still only `main`.", "Dez pedidos depois, continua só a `main`.")
            : lang.t("Every slow request leaves one more behind. After ten, there are eleven alive.", "Cada pedido lento deixa mais uma para trás. Depois de dez, são onze vivas."),
         buffered
            ? lang.t("A hundred requests, and one goroutine alive. The buffer of 1 was enough.", "Cem pedidos, e uma goroutine viva. O buffer de 1 bastou.")
            : lang.t("A hundred requests, a hundred and one alive. No error shows up: just memory going up.", "Cem pedidos, cento e uma vivas. Nenhum erro aparece: só a memória subindo.")]
    }
}

// MARK: WaitGroup

private struct WaitGroupFigure: View {
    @Environment(\.appLanguage) private var lang
    @State private var inside = false

    var body: some View {
        VStack(spacing: 16) {
            FigurePicker(label: lang.t("Where Add is", "Onde fica o Add"), selection: $inside, options: [
                (false, lang.t("Add before go", "Add antes do go")), (true, lang.t("Add inside the goroutine", "Add dentro da goroutine")),
            ])
            WaitGroupSteps(inside: inside).id(inside)
        }
    }
}

private struct WaitGroupSteps: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    let inside: Bool

    private struct Moment {
        let count: Int
        let launched: Int
        let finished: Set<Int>
        let main: GoroutineState
        let line: String
    }

    var body: some View {
        FigureSteps(notes: notes, pace: .milliseconds(2200)) { step in
            let moment = moments[step]
            VStack(spacing: 14) {
                HStack(spacing: 20) {
                    GoroutineCard(name: "main", line: moment.line, state: moment.main, reserving: [atWait])
                        .frame(width: 190 * scale.figureScale)
                    VStack(spacing: 0) {
                        Text(verbatim: "\(moment.count)")
                            .font(Theme.scaled(34, scale: scale, maxFactor: 1.4, weight: .bold, design: .rounded).monospacedDigit())
                            .foregroundStyle(moment.count == 0 ? Theme.pass : TokenPalette.number)
                            .contentTransition(.numericText(value: Double(moment.count)))
                        Text(lang.t("counter", "contador"))
                            .font(Theme.scaled(11, scale: scale, maxFactor: 1.4))
                            .foregroundStyle(Theme.secondary)
                    }
                    .frame(width: 84 * scale.figureScale)
                    .padding(.vertical, 6)
                    .tintedBox(moment.count == 0 ? Theme.pass : TokenPalette.number)
                    .accessibilityElement(children: .combine)
                }
                TileGrid(minimum: 98) {
                    ForEach(0..<5, id: \.self) { index in
                        GoroutineCard(name: "g\(index)", state: moment.finished.contains(index) ? .done : moment.main == .running ? .ready : .running)
                            .opacity(index < moment.launched ? 1 : 0.15)
                            .accessibilityHidden(index >= moment.launched)
                    }
                }
                .frame(maxWidth: 600)
            }
        }
    }

    private var atWait: String { lang.t("stopped at the `Wait`", "parada no `Wait`") }

    private var moments: [Moment] {
        inside ? [
            Moment(count: 0, launched: 0, finished: [], main: .running, line: "var wg WaitGroup"),
            Moment(count: 0, launched: 5, finished: [], main: .running, line: "go func() { … }"),
            Moment(count: 0, launched: 5, finished: [], main: .running, line: "wg.Wait()"),
            Moment(count: 0, launched: 5, finished: [], main: .running, line: "Println(…)"),
        ] : [
            Moment(count: 0, launched: 0, finished: [], main: .running, line: "var wg WaitGroup"),
            Moment(count: 3, launched: 3, finished: [], main: .running, line: "wg.Add(1); go …"),
            Moment(count: 5, launched: 5, finished: [], main: .running, line: "wg.Add(1); go …"),
            Moment(count: 5, launched: 5, finished: [], main: .parked(atWait), line: "wg.Wait()"),
            Moment(count: 3, launched: 5, finished: [4, 0], main: .parked(atWait), line: "wg.Wait()"),
            Moment(count: 1, launched: 5, finished: [4, 0, 1, 2], main: .parked(atWait), line: "wg.Wait()"),
            Moment(count: 0, launched: 5, finished: [0, 1, 2, 3, 4], main: .running, line: "Println(…)"),
        ]
    }

    private var notes: [String] {
        inside ? [
            lang.t("The counter starts at zero.", "O contador começa em zero."),
            lang.t("`main` launches five. Each one will call `Add` itself, but only when its turn to run comes.", "A `main` lança cinco. Cada uma vai chamar o `Add`, mas só quando chegar a vez dela de rodar."),
            lang.t("`main` gets to the `Wait` first. The counter is still 0, and 0 means there is nobody to wait for.", "A `main` chega ao `Wait` antes. O contador ainda está em 0, e 0 quer dizer que não há quem esperar."),
            lang.t("`main` went straight through and printed results nobody had written. With `Add` before the `go`, the counter would be at 5.", "A `main` passou direto e imprimiu resultados que ninguém tinha escrito. Com o `Add` antes do `go`, o contador estaria em 5."),
        ] : [
            lang.t("The counter starts at zero.", "O contador começa em zero."),
            lang.t("Each launch adds 1 **before** the goroutine exists. `wg.Go` does both in one call.", "Cada lançamento soma 1 **antes** de a goroutine existir. O `wg.Go` faz as duas coisas numa chamada."),
            lang.t("Five launched, and the counter is at 5, even if none of them has run yet.", "Cinco lançadas, e o contador está em 5, mesmo que nenhuma tenha rodado ainda."),
            lang.t("`Wait` only lets `main` through at zero. `main` leaves the slot and waits.", "O `Wait` só deixa a `main` passar no zero. A `main` sai da vaga e espera."),
            lang.t("Each goroutine that finishes subtracts 1, in whatever order they finish.", "Cada goroutine que termina tira 1, na ordem em que terminarem."),
            lang.t("One is left. `main` keeps waiting.", "Falta uma. A `main` continua esperando."),
            lang.t("Zero: `main` wakes up, and everything the five wrote is visible to it.", "Zero: a `main` acorda, e tudo que as cinco escreveram está visível para ela."),
        ]
    }
}
