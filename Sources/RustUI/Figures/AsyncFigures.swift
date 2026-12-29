import CodeUI
import LearnCore
import LearnUI
import SwiftUI

/// Um futuro por dentro, o que ele guarda, quem o acorda e o que faz duas esperas correrem juntas.
enum AsyncFigures: String, FigureGroup {
    case machine = "async-state-machine"
    case size = "future-size"
    case waker = "executor-and-waker"
    case join = "join-timeline"

    var body: some View {
        switch self {
        case .machine: ParkedCallFigure()
        case .size: FutureSizeFigure()
        case .waker: WakerFigure()
        case .join: JoinFigure()
        }
    }
}

// MARK: A função que para no meio

/// O programa de `dobrar`, do capítulo, e o que cada linha muda no futuro, na pilha e na saída.
nonisolated struct ParkedCall: Sendable {
    /// As variantes do enum que o compilador monta para a `async fn`.
    enum Stage: Int, CaseIterable, Sendable { case start, parked, done }

    struct Step: Sendable {
        let line: Int
        let inside: Bool
        let stage: Stage
        let output: [String]
        let note: String
    }

    let program: String
    let steps: [Step]
    /// O tamanho de `dobrar(3)`, que o teste mede com o rustc.
    static let bytes = 12

    init(_ lang: AppLanguage) {
        let (name, begins, resumes) = lang == .pt ? ("dobrar", "começa com", "retoma com") : ("double", "starts with", "resumes with")
        program = """
        async fn \(name)(n: i32) -> i32 {
            println!("\(begins) {n}");
            Pausa(false).await;
            println!("\(resumes) {n}");
            n * 2
        }

        fn main() {
            let mut fut = pin!(\(name)(3));
            let waker = Waker::noop();
            let mut cx = Context::from_waker(waker);
            let r = fut.as_mut().poll(&mut cx);
            println!("{r:?}");
            let r = fut.as_mut().poll(&mut cx);
            println!("{r:?}");
        }
        """.replacingOccurrences(of: "Pausa", with: lang.t("Pause", "Pausa"))
        let a = "\(begins) 3", b = "\(resumes) 3"
        func step(_ line: Int, _ inside: Bool, _ stage: Stage, _ output: [String], _ en: String, _ pt: String) -> Step {
            Step(line: line, inside: inside, stage: stage, output: output, note: lang.t(en, pt))
        }
        steps = [
            step(9, false, .start, [], "Calling `double(3)` only builds the value. No line of its body has run.",
                 "Chamar `dobrar(3)` só monta o valor. Nenhuma linha do corpo rodou."),
            step(12, false, .start, [], "The first `poll` starts the body. It gets a frame on the stack, like any call.",
                 "O primeiro `poll` põe o corpo para andar. Ele ganha um quadro na pilha, como qualquer chamada."),
            step(2, true, .start, [a], "The body runs as usual until the first `.await`.",
                 "O corpo roda normalmente até o primeiro `.await`."),
            step(3, true, .parked, [a], "`Pause` answers `Pending`. What the body still needs, `n` and the pause itself, stays inside `fut`, with the place where it stopped.",
                 "A `Pausa` responde `Pending`. O que o corpo ainda precisa, o `n` e a própria pausa, fica dentro de `fut`, com o lugar em que ele parou."),
            step(13, false, .parked, [a, "Pending"], "The frame is gone and `main` has its thread back. It could do anything else here.",
                 "O quadro saiu da pilha e o `main` tem a thread de volta. Ele poderia fazer qualquer outra coisa aqui."),
            step(14, false, .parked, [a, "Pending"], "The second `poll` does not start over: it reads in `fut` where the body stopped.",
                 "O segundo `poll` não recomeça do início: ele lê em `fut` onde o corpo parou."),
            step(3, true, .parked, [a, "Pending"], "Back at the same `.await`. This time the pause answers `Ready`, and the body goes on.",
                 "De volta ao mesmo `.await`. Desta vez a pausa responde `Ready`, e o corpo segue."),
            step(4, true, .parked, [a, "Pending", b], "`n` is still 3: it was kept inside the future, not on the stack.",
                 "`n` ainda é 3: ele ficou guardado no futuro, e não na pilha."),
            step(15, false, .done, [a, "Pending", b, "Ready(6)"], "The body reached the end, and `poll` returned `Ready(6)`. A third `poll` would panic: there is nothing left to resume.",
                 "O corpo chegou ao fim, e o `poll` devolveu `Ready(6)`. Um terceiro `poll` entraria em pânico: não há mais o que retomar."),
        ]
    }

    /// O que vem antes do programa: os nomes usados e a pausa que espera uma vez.
    static func preamble(_ lang: AppLanguage) -> String {
        let name = lang.t("Pause", "Pausa")
        return """
        use std::future::Future;
        use std::pin::{Pin, pin};
        use std::task::{Context, Poll, Waker};

        struct \(name)(bool);

        impl Future for \(name) {
            type Output = ();

            fn poll(mut self: Pin<&mut Self>, cx: &mut Context<'_>) -> Poll<()> {
                if self.0 {
                    return Poll::Ready(());
                }
                self.0 = true;
                cx.waker().wake_by_ref();
                Poll::Pending
            }
        }
        """
    }
}

private struct ParkedCallFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale

    var body: some View {
        let call = ParkedCall(lang)
        FigureSteps(notes: call.steps.map(\.note)) { index in
            let step = call.steps[index]
            CodeStage(call.program, line: step.line) {
                VStack(alignment: .leading, spacing: 14) {
                    ZStack(alignment: .bottomLeading) {
                        CallStack(frames(inside: true)).hidden().accessibilityHidden(true)
                        CallStack(frames(inside: step.inside))
                    }
                    FutureBox(stage: step.stage)
                    ZStack(alignment: .topLeading) {
                        FigureOutput(call.steps.last!.output.joined(separator: "\n")).hidden().accessibilityHidden(true)
                        FigureOutput(step.output.joined(separator: "\n"))
                    }
                }
            }
        }
    }

    private func frames(inside: Bool) -> [CallFrame] {
        let name = lang.t("double", "dobrar")
        return [CallFrame("main", slots: [("fut", lang.t("the box below", "a caixa abaixo"))], state: inside ? .waiting("poll") : .running)]
            + (inside ? [CallFrame(name, id: "body", slots: [], state: .running)] : [])
    }
}

/// O valor de uma `async fn`: um enum com uma variante por lugar em que ela pode estar parada.
private struct FutureBox: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @Namespace private var band
    let stage: ParkedCall.Stage

    var body: some View {
        NamedBox("fut", detail: "\(ParkedCall.bytes) bytes", tint: RoleInk.owner) {
            VStack(alignment: .leading, spacing: 3) {
                ForEach(ParkedCall.Stage.allCases, id: \.self) { row($0) }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("fut: \(name(stage)), \(fields(stage).joined(separator: ", "))")
    }

    private func row(_ row: ParkedCall.Stage) -> some View {
        let lit = row == stage
        return HStack(spacing: 7) {
            Mono(name(row), color: lit ? RoleInk.owner : Theme.secondary, weight: lit ? .semibold : .regular)
                .frame(width: 62 * scale.figureScale, alignment: .leading)
            ForEach(fields(row), id: \.self) { FieldChip($0, tint: RoleInk.value, lit: lit) }
            Spacer(minLength: 0)
        }
        .frame(height: 26 * scale.figureScale)
        .opacity(lit ? 1 : 0.5)
        .padding(.horizontal, 6)
        .frame(width: 210 * scale.figureScale)
        .background {
            if lit {
                RoundedRectangle(cornerRadius: 5, style: .continuous).fill(RoleInk.owner.opacity(0.2)).matchedGeometryEffect(id: "band", in: band)
            }
        }
    }

    private func name(_ stage: ParkedCall.Stage) -> String {
        switch stage {
        case .start: lang.t("Start", "Início")
        case .parked: lang.t("AtPause", "NaPausa")
        case .done: lang.t("Done", "Fim")
        }
    }

    private func fields(_ stage: ParkedCall.Stage) -> [String] {
        switch stage {
        case .start: ["n: 3"]
        case .parked: ["n: 3", lang.t("pause", "pausa")]
        case .done: []
        }
    }
}

// MARK: O que atravessa o .await

/// Quatro corpos quase iguais e o tamanho do futuro de cada um, que o teste mede com o rustc.
nonisolated enum FutureSize: String, CaseIterable, Sendable {
    case small, across, closed, heap

    /// 64 bits, com o rustc que o curso usa.
    var bytes: Int {
        switch self {
        case .small, .closed: 12
        case .across: 1012
        case .heap: 40
        }
    }

    func code(_ lang: AppLanguage) -> String {
        let name = lang.t("work", "tarefa"), pause = lang.t("Pause", "Pausa"), big = lang.t("big", "grande")
        let lines = switch self {
        case .small: ["\(pause)(false).await;", "n"]
        case .across: ["let \(big) = [1u8; 1000];", "\(pause)(false).await;", "n + i32::from(\(big)[0])"]
        case .closed: ["{", "    let \(big) = [1u8; 1000];", "    println!(\"{}\", \(big).len());", "}", "\(pause)(false).await;", "n"]
        case .heap: ["let \(big) = vec![1u8; 1000];", "\(pause)(false).await;", "n + i32::from(\(big)[0])"]
        }
        return (["async fn \(name)(n: i32) -> i32 {"] + lines.map { "    " + $0 } + ["}"]).joined(separator: "\n")
    }

    /// A linha do `.await`, a contar de 1.
    var awaitLine: Int { code(.en).components(separatedBy: "\n").firstIndex { $0.contains(".await") }! + 1 }
}

private struct FutureSizeFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @Environment(\.accessibilityReduceMotion) private var still
    @State private var kind = FutureSize.small

    var body: some View {
        VStack(spacing: 14) {
            FigurePicker(label: lang.t("What crosses the pause", "O que atravessa a pausa"), selection: $kind, options: [
                (.small, lang.t("Only n", "Só o n")),
                (.across, lang.t("Array used later", "Array usado depois")),
                (.closed, lang.t("Array in a block", "Array num bloco")),
                (.heap, lang.t("In a Vec", "Num Vec")),
            ])
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 30) { code; bars }
                VStack(spacing: 14) { code; bars }
            }
            FigureNote(note(kind), reserving: FutureSize.allCases.map(note), lines: .center).frame(maxWidth: 560)
        }
        .animation(still ? nil : .smooth(duration: 0.4), value: kind)
    }

    private var code: some View {
        ZStack(alignment: .leading) {
            CodeLines(FutureSize.closed.code(lang), line: nil).hidden().accessibilityHidden(true)
            CodeLines(kind.code(lang), line: kind.awaitLine)
        }
    }

    private var bars: some View {
        VStack(alignment: .leading, spacing: 10) {
            bar(lang.t("inside the future", "dentro do futuro"), kind.bytes, RoleInk.owner)
            bar(lang.t("on the heap", "no heap"), kind == .heap ? 1000 : 0, RoleInk.value)
        }
    }

    /// Uma barra em escala: 1.000 bytes ocupam a largura inteira.
    private func bar(_ name: String, _ bytes: Int, _ tint: Color) -> some View {
        let full = 300 * scale.figureScale
        return VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 8) {
                Caption(name)
                Mono(lang.many(bytes, "byte", "bytes", "byte", "bytes"), color: bytes > 0 ? tint : Theme.secondary, weight: .semibold).contentTransition(.numericText())
            }
            ZStack(alignment: .leading) {
                RoundedRectangle(cornerRadius: 4).fill(Theme.fill).overlay(RoundedRectangle(cornerRadius: 4).strokeBorder(Theme.hairline))
                RoundedRectangle(cornerRadius: 3).fill(tint.opacity(0.75)).frame(width: bytes == 0 ? 0 : max(full * CGFloat(min(bytes, 1000)) / 1000, 3))
            }
            .frame(width: full, height: 14 * scale.figureScale)
        }
        .accessibilityElement(children: .combine)
    }

    private func note(_ kind: FutureSize) -> String {
        switch kind {
        case .small: lang.t("12 bytes: `n`, the pause and the place where the body stopped, with some padding.",
                            "12 bytes: o `n`, a pausa e o lugar em que o corpo parou, com um pouco de folga.")
        case .across: lang.t("The array is used after the pause, so its thousand bytes have to wait inside the future. Moving this future moves them all.",
                             "O array é usado depois da pausa, e os mil bytes dele têm de esperar dentro do futuro. Mover esse futuro move todos eles.")
        case .closed: lang.t("The array dies at the `}`, before the pause. It lived on the stack and never went into the future.",
                             "O array morre no `}`, antes da pausa. Ele viveu na pilha e nunca entrou no futuro.")
        case .heap: lang.t("Only the 24 bytes of the `Vec` cross the pause: pointer, length and capacity. The thousand bytes are on the heap.",
                           "Só os 24 bytes do `Vec` atravessam a pausa: ponteiro, comprimento e capacidade. Os mil bytes estão no heap.")
        }
    }
}

// MARK: Quem acorda a tarefa

/// Duas tarefas que esperam 120 e 80 ms numa thread só, com o aviso do sistema ou sem ele.
nonisolated struct WakerRun: Sendable {
    enum Mode: String, CaseIterable, Sendable { case woken, spinning }
    enum Lane: Int, Sendable { case executor, a, b, system }

    struct Event: Sendable {
        let ms: Int?
        let from: Lane
        let to: Lane
        let title: String
        var detail: String?
        var bad = false
    }

    struct Step: Sendable {
        /// Quantos acontecimentos já passaram.
        let reached: Int
        let queue: [String]
        let running: Bool
        let note: String
    }

    let events: [Event]
    let steps: [Step]
    /// Quantos acontecimentos vêm antes do primeiro que passa dos 0 ms.
    var firstPart: Int { events.firstIndex { ($0.ms ?? 0) > 0 } ?? events.count }

    init(_ mode: Mode, _ lang: AppLanguage) {
        func poll(_ ms: Int?, _ lane: Lane) -> Event { Event(ms: ms, from: .executor, to: lane, title: "poll(\(lane == .a ? "A" : "B"))") }
        func answer(_ lane: Lane, ready: Bool, _ ms: Int? = nil) -> Event { Event(ms: ms, from: lane, to: .executor, title: ready ? "Ready" : "Pending") }
        func ask(_ lane: Lane, _ wait: Int) -> Event {
            Event(ms: nil, from: lane, to: .system, title: lang.t("wake me in \(wait) ms", "me acorde em \(wait) ms"), detail: lang.t("and hands over its `Waker`", "e entrega o seu `Waker`"))
        }
        func wake(_ ms: Int, _ name: String) -> Event { Event(ms: ms, from: .system, to: .executor, title: "wake()", detail: lang.t("the `Waker` of \(name)", "o `Waker` de \(name)")) }
        func step(_ reached: Int, _ queue: [String], _ running: Bool, _ en: String, _ pt: String) -> Step {
            Step(reached: reached, queue: queue, running: running, note: lang.t(en, pt))
        }
        switch mode {
        case .woken:
            events = [
                poll(0, .a), ask(.a, 120), answer(.a, ready: false),
                poll(0, .b), ask(.b, 80), answer(.b, ready: false),
                wake(80, "B"), poll(80, .b), answer(.b, ready: true),
                wake(120, "A"), poll(120, .a), answer(.a, ready: true),
            ]
            steps = [
                step(1, ["B"], true, "The executor takes A from the queue and calls `poll`.", "O executor tira A da fila e chama `poll`."),
                step(2, ["B"], true, "A has to wait. Before answering, it leaves its `Waker` with whoever will know when the time is up.",
                     "A precisa esperar. Antes de responder, ela deixa o `Waker` dela com quem vai saber que a hora chegou."),
                step(3, ["B"], true, "`Pending` means \"not yet, I'll let you know\". A leaves the queue.", "`Pending` quer dizer \"ainda não, eu aviso\". A sai da fila."),
                step(6, [], true, "The same with B, on the same thread. Nobody waited for A.", "O mesmo com B, na mesma thread. Ninguém esperou por A."),
                step(6, [], false, "The queue is empty, so the thread sleeps. Two tasks are waiting and no CPU is spent.",
                     "A fila está vazia, e a thread dorme. Duas tarefas esperam, e nenhuma CPU é gasta."),
                step(7, ["B"], true, "80 ms: the system calls `wake()`. All it does is put B back in the queue.", "80 ms: o sistema chama `wake()`. Tudo o que ele faz é pôr B de volta na fila."),
                step(9, [], true, "The executor polls B again, and now it is `Ready`.", "O executor consulta B de novo, e agora ela está `Ready`."),
                step(9, [], false, "Empty again: back to sleep.", "Vazia de novo: volta a dormir."),
                step(12, [], true, "120 ms: the same with A. Four polls in all, two for each task.", "120 ms: o mesmo com A. Quatro consultas no total, duas para cada tarefa."),
            ]
        case .spinning:
            events = [
                poll(0, .a), answer(.a, ready: false), poll(0, .b), answer(.b, ready: false),
                Event(ms: nil, from: .executor, to: .executor, title: lang.t("again, and again…", "de novo, e de novo…"), detail: lang.t("millions of times", "milhões de vezes"), bad: true),
                poll(80, .b), answer(.b, ready: true),
                Event(ms: nil, from: .executor, to: .executor, title: lang.t("again, and again…", "de novo, e de novo…"), detail: lang.t("only A now", "agora só A"), bad: true),
                poll(120, .a), answer(.a, ready: true),
            ]
            steps = [
                step(2, ["A", "B"], true, "Without anyone to warn it, the executor of this page keeps the task in the queue.", "Sem ninguém que avise, o executor desta página deixa a tarefa na fila."),
                step(4, ["A", "B"], true, "B is not ready either.", "B também não está pronta."),
                step(5, ["A", "B"], true, "All that is left is to ask again. In one run, there were 5 million polls in 120 ms, with one core at 100%.",
                     "Só resta perguntar de novo. Numa execução, foram 5 milhões de consultas em 120 ms, com um núcleo a 100%."),
                step(7, ["A"], true, "80 ms: one of those polls finds B ready.", "80 ms: uma dessas consultas acha B pronta."),
                step(8, ["A"], true, "And the asking goes on, for A alone.", "E a pergunta continua, só para A."),
                step(10, [], true, "The result is the same, at the same time. The difference is the CPU spent to get it.",
                     "O resultado é o mesmo, na mesma hora. A diferença é a CPU gasta para chegar a ele."),
            ]
        }
    }

    /// Cada consulta com a hora e a resposta dela, como o programa do teste as escreve.
    var polls: [String] {
        var now = 0
        return events.indices.compactMap { index in
            now = events[index].ms ?? now
            guard events[index].title.hasPrefix("poll") else { return nil }
            let answer = events[(index + 1)...].first { $0.from == events[index].to && $0.to == .executor }
            return "\(now) \(events[index].title) \(answer?.title ?? "")"
        }
    }
}

private struct WakerFigure: View {
    @Environment(\.appLanguage) private var lang
    @State private var mode = WakerRun.Mode.woken

    var body: some View {
        VStack(spacing: 14) {
            FigurePicker(label: lang.t("Executor", "Executor"), selection: $mode, options: [
                (.woken, lang.t("Waits for the Waker", "Espera o Waker")),
                (.spinning, lang.t("Polls without stopping", "Consulta sem parar")),
            ])
            SameHeight(mode, among: WakerRun.Mode.allCases) { mode in
                let run = WakerRun(mode, lang)
                FigureSteps(notes: run.steps.map(\.note)) { index in
                    let step = run.steps[index]
                    VStack(spacing: 14) {
                        ExecutorState(queue: step.queue, running: step.running, busy: mode == .spinning)
                        // Os doze acontecimentos de uma vez não cabem na janela: primeiro as primeiras consultas, depois o resto.
                        let later = step.reached > run.firstPart
                        ZStack(alignment: .top) {
                            diagram(run, later: !later, reached: 0).hidden().accessibilityHidden(true)
                            diagram(run, later: later, reached: step.reached).id(later).transition(.opacity)
                        }
                    }
                }
            }
        }
    }

    private func diagram(_ run: WakerRun, later: Bool, reached: Int) -> some View {
        let events = lanes(run)
        return LaneDiagram(lanes: ["executor", "A", "B", lang.t("system", "sistema")], events: Array(later ? events[run.firstPart...] : events[..<run.firstPart]),
                           reached: reached - 1 - (later ? run.firstPart : 0))
    }

    private func lanes(_ run: WakerRun) -> [LaneEvent] {
        run.events.enumerated().map { index, event in
            let tint = event.bad ? Theme.warn : event.title == "Ready" ? Theme.pass : event.title == "Pending" ? Theme.secondary
                : event.from == .system || event.to == .system ? RoleInk.exclusive : nil
            // A hora vai no título, e não numa coluna: numa janela estreita as raias precisam da largura.
            let title = event.ms.map { $0 > 0 ? "\($0) ms · \(event.title)" : event.title } ?? event.title
            return event.from == event.to
                ? .note(index, at: event.from.rawValue, title, detail: event.detail, tint: tint)
                : .message(index, from: event.from.rawValue, to: event.to.rawValue, title, detail: event.detail, tint: tint)
        }
    }
}

/// A fila do executor e o que a thread dele está fazendo.
private struct ExecutorState: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    let queue: [String]
    let running: Bool
    let busy: Bool

    var body: some View {
        let s = scale.figureScale
        HStack(alignment: .top, spacing: 22) {
            VStack(alignment: .leading, spacing: 5) {
                LabelText(lang.t("Ready to poll", "Prontas para consultar"))
                HStack(spacing: 5) {
                    ForEach(queue, id: \.self) { FieldChip($0, tint: RoleInk.shared, lit: true, width: 26).transition(.scale.combined(with: .opacity)) }
                    if queue.isEmpty { Caption(lang.t("empty", "vazia"), size: 12) }
                }
                .frame(minWidth: 110 * s, minHeight: 26 * s, alignment: .leading)
            }
            VStack(alignment: .leading, spacing: 5) {
                LabelText("Thread")
                HStack(spacing: 6) {
                    Image(systemName: running ? (busy ? "flame.fill" : "bolt.fill") : "moon.zzz.fill")
                        .font(Theme.scaled(12, scale: scale, maxFactor: 1.4))
                        .foregroundStyle(running ? (busy ? Theme.warn : Theme.pass) : Theme.secondary)
                        .accessibilityHidden(true)
                    Caption(running ? (busy ? lang.t("running nonstop", "roda sem parar") : lang.t("running", "rodando")) : lang.t("asleep", "dorme"), size: 12, color: Theme.text)
                }
                .frame(minWidth: 110 * s, minHeight: 26 * s, alignment: .leading)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

// MARK: Esperar junto

/// Quando cada espera começa e acaba, em milissegundos, conforme o jeito de esperar as duas.
nonisolated struct JoinPlan: Equatable, Sendable {
    enum Mode: String, CaseIterable, Sendable { case sequence, created, join, spawn }

    let mode: Mode
    let a: Int
    let b: Int

    /// Um futuro só começa a contar no primeiro `poll`.
    var startOfB: Int { mode == .sequence || mode == .created ? a : 0 }
    var total: Int { startOfB == 0 ? max(a, b) : a + b }

    func code(_ lang: AppLanguage) -> String {
        let wait = lang.t("wait", "esperar")
        return switch mode {
        case .sequence: "\(wait)(\(a)).await;\n\(wait)(\(b)).await;"
        case .created: "let a = \(wait)(\(a));\nlet b = \(wait)(\(b));\na.await;\nb.await;"
        case .join: "tokio::join!(\(wait)(\(a)), \(wait)(\(b)));"
        case .spawn: "let b = tokio::spawn(\(wait)(\(b)));\n\(wait)(\(a)).await;\nb.await?;"
        }
    }
}

private struct JoinFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @Environment(\.accessibilityReduceMotion) private var still
    @State private var mode = JoinPlan.Mode.sequence
    @State private var a = 120
    @State private var b = 80

    var body: some View {
        let plan = JoinPlan(mode: mode, a: a, b: b)
        VStack(spacing: 14) {
            FigurePicker(label: lang.t("How to wait", "Como esperar"), selection: $mode, options: [
                (.sequence, lang.t("One, then the other", "Uma, depois a outra")),
                (.created, lang.t("Both created first", "As duas criadas antes")),
                (.join, "join!"),
                (.spawn, "spawn"),
            ])
            ZStack {
                CodeText(JoinPlan(mode: .created, a: 200, b: 200).code(lang)).hidden().accessibilityHidden(true)
                CodeText(plan.code(lang))
            }
            VStack(alignment: .leading, spacing: 8) {
                row("A", start: 0, length: a, plan, tint: RoleInk.shared)
                row("B", start: plan.startOfB, length: b, plan, tint: RoleInk.exclusive)
                HStack(spacing: 8) {
                    Caption("total").frame(width: 34 * scale.figureScale, alignment: .leading)
                    Mono("\(plan.total) ms", size: 13, color: plan.startOfB == 0 ? Theme.pass : Theme.warn, weight: .semibold).contentTransition(.numericText())
                }
            }
            HStack(spacing: 20) {
                slider("A", $a, RoleInk.shared)
                slider("B", $b, RoleInk.exclusive)
            }
            FigureNote(note(mode), reserving: JoinPlan.Mode.allCases.map(note), lines: .center).frame(maxWidth: 560)
        }
        .animation(still ? nil : .smooth(duration: 0.4), value: plan)
    }

    /// 400 ms ocupam a pista inteira, e um passo do controle é sempre o mesmo pedaço dela.
    private func row(_ name: String, start: Int, length: Int, _ plan: JoinPlan, tint: Color) -> some View {
        let track = 296 * scale.figureScale, unit = track / 400, height = 26 * scale.figureScale
        return HStack(spacing: 8) {
            Mono(name, weight: .semibold).frame(width: 34 * scale.figureScale, alignment: .leading)
            ZStack(alignment: .leading) {
                RoundedRectangle(cornerRadius: 5).fill(Theme.fill).overlay(RoundedRectangle(cornerRadius: 5).strokeBorder(Theme.hairline))
                if start > 0, plan.mode == .created {
                    RoundedRectangle(cornerRadius: 5).strokeBorder(tint.opacity(0.7), style: StrokeStyle(lineWidth: 1, dash: [4, 3]))
                        .overlay { Caption(lang.t("stopped", "parado"), size: 10.5).opacity(start >= 100 ? 1 : 0) }
                        .frame(width: CGFloat(start) * unit)
                        .transition(.opacity)
                }
                RoundedRectangle(cornerRadius: 5).fill(tint.opacity(0.28))
                    .overlay(RoundedRectangle(cornerRadius: 5).strokeBorder(tint.opacity(0.8)))
                    .overlay { Mono("\(length)", size: 11, color: Theme.text, weight: .semibold) }
                    .frame(width: CGFloat(length) * unit)
                    .offset(x: CGFloat(start) * unit)
            }
            .frame(width: track, height: height)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(lang.t("\(name) waits from \(start) to \(start + length) ms", "\(name) espera de \(start) a \(start + length) ms"))
    }

    private func slider(_ name: String, _ value: Binding<Int>, _ tint: Color) -> some View {
        HStack(spacing: 6) {
            Mono(name, color: tint, weight: .semibold)
            Slider(value: Binding(get: { Double(value.wrappedValue) }, set: { value.wrappedValue = Int($0.rounded()) }), in: 40...200, step: 20)
                .labelsHidden().controlSize(.small).frame(width: 110)
                .accessibilityLabel(lang.t("Time of \(name)", "Tempo de \(name)"))
        }
    }

    private func note(_ mode: JoinPlan.Mode) -> String {
        switch mode {
        case .sequence: lang.t("The second wait is only created after the first one ends: the times add up.", "A segunda espera só é criada depois que a primeira acaba: os tempos se somam.")
        case .created: lang.t("Creating both first changes nothing. Nobody polls `b` while `a.await` runs, and a future nobody polls does not move.",
                              "Criar as duas antes não muda nada. Ninguém consulta `b` durante o `a.await`, e um futuro que ninguém consulta não anda.")
        case .join: lang.t("`join!` polls both from the same task, and the two waits run together. The total is the longer one.",
                           "O `join!` consulta as duas na mesma tarefa, e as duas esperas correm juntas. O total é o da mais longa.")
        case .spawn: lang.t("`spawn` gives B a task of its own, which the executor polls without waiting for `b.await`.",
                            "O `spawn` dá a B uma tarefa só dela, que o executor consulta sem esperar pelo `b.await`.")
        }
    }
}
