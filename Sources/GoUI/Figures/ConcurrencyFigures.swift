import GoCore
import LearnCore
import LearnUI
import SwiftUI

/// Dividir o trabalho e mandar parar.
enum ConcurrencyFigures: String, FigureGroup {
    case workerPool = "worker-pool"
    case contextTree = "context-tree"

    var body: some View {
        switch self {
        case .workerPool: WorkerPoolFigure()
        case .contextTree: ContextTreeFigure()
        }
    }
}

// MARK: Trabalhadores

private struct WorkerPoolFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @Environment(\.accessibilityReduceMotion) private var still
    @State private var workers = 2
    @State private var lopsided = false

    private static let tints = [TokenPalette.identifier, TokenPalette.string, TokenPalette.keyword, TokenPalette.type, TokenPalette.number, Theme.pass]

    private var durations: [Int] { lopsided ? WorkerSketch.lopsided : WorkerSketch.similar }

    var body: some View {
        let sketch = WorkerSketch(workers: workers, durations: durations)
        VStack(spacing: 14) {
            FlowLayout(spacing: 16) {
                HStack(spacing: 8) {
                    FigureNote(lang.t("workers", "trabalhadores")).fixedSize()
                    FigurePicker(label: lang.t("Workers", "Trabalhadores"), selection: $workers, options: (1...4).map { ($0, "\($0)") })
                }
                FigurePicker(label: lang.t("Tasks", "Tarefas"), selection: $lopsided, options: [
                    (false, lang.t("similar tasks", "tarefas parecidas")), (true, lang.t("one long task", "uma tarefa longa")),
                ])
            }
            queue
            SpanChart(rows: (0..<4).map { index in
                (name: lang.t("worker \(index + 1)", "trabalhador \(index + 1)"),
                 spans: index < workers ? sketch.rows[index].map { job in
                    .init(id: "\(job.task)", start: job.start, end: job.end, title: letter(job.task), tint: Self.tints[job.task])
                 } : [])
            }, end: 16, finish: sketch.end, tick: { "\($0 * 10)" }, every: 4)
                .frame(maxWidth: 620)
            HStack(spacing: 30) {
                CountLabel(value: "\(sketch.end * 10) ms", name: lang.t("until the last task ends", "até a última tarefa acabar"))
                CountLabel(value: "\((sketch.end * workers - durations.reduce(0, +)) * 10) ms", name: lang.t("workers with nothing to do", "de trabalhador sem tarefa"), tint: Theme.warn)
            }
            FigureNote(note, reserving: [false, true].flatMap { long in (1...4).map { text($0, lopsided: long) } }, lines: .center).frame(maxWidth: 560)
        }
        .animation(still ? nil : .smooth(duration: 0.4), value: sketch)
    }

    private func letter(_ task: Int) -> String { String(UnicodeScalar(UInt8(65 + task))) }

    /// A fila, na ordem em que as tarefas entram, com a largura da duração.
    private var queue: some View {
        HStack(spacing: 8) {
            FigureNote(lang.t("queue", "fila")).fixedSize()
            HStack(spacing: 3) {
                ForEach(durations.indices, id: \.self) { task in
                    let shape = RoundedRectangle(cornerRadius: 5, style: .continuous)
                    Text(verbatim: "\(letter(task)) \(durations[task] * 10)")
                        .font(Theme.scaled(11, scale: scale, maxFactor: 1.4, weight: .semibold).monospacedDigit())
                        .foregroundStyle(Self.tints[task])
                        .fixedSize()
                        .padding(.horizontal, 5)
                        .padding(.vertical, 4)
                        .background(Self.tints[task].opacity(0.18), in: shape)
                        .overlay(shape.strokeBorder(Self.tints[task].opacity(0.6)))
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(lang.t("Queue of tasks, in milliseconds: ", "Fila de tarefas, em milissegundos: ") + durations.map { "\($0 * 10)" }.joined(separator: ", "))
    }

    private var note: String { text(workers, lopsided: lopsided) }

    private func text(_ workers: Int, lopsided: Bool) -> String {
        if lopsided {
            return workers == 1
                ? lang.t("The same 160 ms of work, but one task takes 110.", "Os mesmos 160 ms de trabalho, mas uma tarefa leva 110.")
                : lang.t("Nobody can finish before the long task does. The other workers run out of work and wait.", "Ninguém acaba antes da tarefa longa. Os outros trabalhadores ficam sem serviço e esperam.")
        }
        return switch workers {
        case 1: lang.t("One worker does everything in order: 160 ms, the sum of all six.", "Um trabalhador faz tudo em ordem: 160 ms, a soma das seis.")
        case 2: lang.t("Two workers almost halve the time. Each one takes the next task as soon as it is free.", "Dois trabalhadores quase cortam o tempo pela metade. Cada um pega a próxima assim que fica livre.")
        case 3: lang.t("The third one saves only 20 ms.", "O terceiro só economiza 20 ms.")
        default: lang.t("Doubling from 2 to 4 went from 90 to 60 ms, and not to 45: F was the last to start, and it takes 40.", "Dobrar de 2 para 4 foi de 90 para 60 ms, e não para 45: a F foi a última a começar, e ela leva 40.")
        }
    }
}

// MARK: Contextos

private struct ContextTreeFigure: View {
    typealias Node = ContextSketch.Node

    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @Environment(\.accessibilityReduceMotion) private var still
    @State private var tree = ContextSketch()
    @State private var now = 0
    @State private var running = false

    /// O centro de cada caixa, em frações da largura e em andares.
    private static let places: [Node: (x: CGFloat, floor: CGFloat)] = [
        .background: (0.5, 0), .request: (0.5, 1), .database: (0.17, 2), .cache: (0.5, 2), .log: (0.83, 2), .query: (0.17, 3),
    ]

    var body: some View {
        let s = scale.figureScale, floor = 80 * s
        VStack(spacing: 14) {
            GeometryReader { box in
                let size = CGSize(width: min(box.size.width * 0.315, 170 * s), height: 60 * s)
                ZStack {
                    ForEach(Node.allCases, id: \.self) { node in
                        if let parent = ContextSketch.parent(node) {
                            let stopped = tree.reason(node, at: now) != nil
                            // O aviso desce pela linha: ela se pinta do pai para o filho.
                            let line = StraightArrow(from: boxEdge(center(parent, box.size, floor), size, toward: center(node, box.size, floor), gap: 1),
                                                     to: boxEdge(center(node, box.size, floor), size, toward: center(parent, box.size, floor), gap: 3), head: 6 * s)
                            line.stroke(Theme.tertiary.opacity(0.7), style: StrokeStyle(lineWidth: 1.3, lineCap: .round))
                            line.trim(from: 0, to: stopped && tree.reason(parent, at: now) != nil ? 1 : 0)
                                .stroke(Theme.fail, style: StrokeStyle(lineWidth: 2.2, lineCap: .round))
                        }
                    }
                    ForEach(Node.allCases, id: \.self) { node in
                        card(node).frame(width: size.width, height: size.height).position(center(node, box.size, floor))
                    }
                }
            }
            .frame(maxWidth: 580 * s)
            .frame(height: floor * 3 + 62 * s)
            FlowLayout(spacing: 12) {
                Button { running.toggle() } label: { Image(systemName: running ? "pause.fill" : "play.fill") }
                    .help(running ? lang.t("Stop the clock", "Parar o relógio") : lang.t("Run the clock", "Soltar o relógio"))
                    .accessibilityLabel(running ? lang.t("Stop the clock", "Parar o relógio") : lang.t("Run the clock", "Soltar o relógio"))
                StepSlider(label: lang.t("clock", "relógio"), value: $now, range: 0...ContextSketch.end, text: clock(now), widest: clock(ContextSketch.end), unit: 10)
                Button { restart() } label: { Image(systemName: "arrow.counterclockwise") }
                    .help(lang.t("Start over", "Recomeçar"))
                    .accessibilityLabel(lang.t("Start over", "Recomeçar"))
            }
            .figureControls()
            FigureNote(note(tree.story(at: now)), reserving: notes, lines: .center).frame(maxWidth: 560)
        }
        .animation(still ? nil : .smooth(duration: 0.4), value: Node.allCases.map { tree.reason($0, at: now) })
        .task(id: running) {
            guard running else { return }
            if now >= ContextSketch.end { now = 0 }
            while running, now < ContextSketch.end, !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(100))
                if running, !Task.isCancelled { now += 1 }
            }
            running = false
        }
    }

    private func center(_ node: Node, _ size: CGSize, _ floor: CGFloat) -> CGPoint {
        let place = Self.places[node]!
        return CGPoint(x: size.width * place.x, y: floor * place.floor + 31 * scale.figureScale)
    }

    private func clock(_ time: Int) -> String {
        let text = "\(time / 10).\(time % 10) s"
        return lang == .pt ? text.replacingOccurrences(of: ".", with: ",") : text
    }

    private func name(_ node: Node) -> String {
        switch node {
        case .background: "Background()"
        case .request: lang.t("request", "pedido")
        case .database: lang.t("database", "banco")
        case .query: lang.t("query", "consulta")
        case .cache: "cache"
        case .log: lang.t("log", "registro")
        }
    }

    private func tint(_ node: Node) -> Color {
        if node == .background { return Theme.tertiary }
        guard tree.reason(node, at: now) != nil else { return Theme.pass }
        return ContextSketch.listens(node) ? Theme.fail : Theme.warn
    }

    private func card(_ node: Node) -> some View {
        let reason = tree.reason(node, at: now), tint = tint(node)
        return Button { cancel(node) } label: {
            VStack(spacing: 2) {
                Text(verbatim: name(node))
                    .font(Theme.scaled(12.5, scale: scale, maxFactor: 1.4, weight: .semibold, design: .monospaced))
                    .foregroundStyle(Theme.text)
                Text(status(node, reason))
                    .font(Theme.scaled(11, scale: scale, maxFactor: 1.4, weight: .medium))
                    .foregroundStyle(node == .background ? Theme.secondary : tint)
                if let asked = ContextSketch.asked(node) {
                    Text(lang.t("timeout \(asked >= 10 ? "\(asked / 10)" : "0.\(asked)") s", "prazo \(asked >= 10 ? "\(asked / 10)" : "0,\(asked)") s"))
                        .font(Theme.scaled(10.5, scale: scale, maxFactor: 1.4).monospacedDigit())
                        .foregroundStyle(Theme.secondary)
                }
            }
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            .padding(.horizontal, 6)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Theme.panel, in: RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous))
            .tintedBox(tint, dashed: node == .background)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        // Sem `disabled`, que apagaria justamente o texto do motivo.
        .allowsHitTesting(node != .background && reason == nil)
        .help(node == .background ? "" : lang.t("Cancel \(name(node))", "Cancelar \(name(node))"))
        .accessibilityLabel(name(node))
        .accessibilityValue(status(node, reason))
        .accessibilityHint(node == .background || reason != nil ? "" : lang.t("Cancels it and everything below", "Cancela ele e todos os de baixo"))
    }

    private func status(_ node: Node, _ reason: ContextSketch.Reason?) -> String {
        if node == .background { return lang.t("never canceled", "nunca é cancelado") }
        guard let reason else { return lang.t("running", "rodando") }
        guard ContextSketch.listens(node) else { return lang.t("told, didn't look", "avisado, não olhou") }
        return reason == .canceled ? "canceled" : "deadline exceeded"
    }

    private func cancel(_ node: Node) {
        guard node != .background, tree.reason(node, at: now) == nil else { return }
        tree.cancel(node, at: now)
    }

    private func restart() {
        running = false
        tree = ContextSketch()
        now = 0
    }

    private var notes: [String] {
        [.nothingYet, .cacheDeadline, .requestDeadline, .requestCanceled, .databaseCanceled(tookQuery: true), .databaseCanceled(tookQuery: false), .logTold, .leafCanceled(.query)].map(note)
    }

    private func note(_ story: ContextSketch.Story) -> String {
        switch story {
        case .nothingYet:
            lang.t("Click a context to cancel it, or let the clock run and see the deadlines arrive.", "Clique num contexto para cancelá-lo, ou solte o relógio e veja os prazos vencerem.")
        case .cacheDeadline:
            lang.t("The 0.5 s of `cache` are up, and it stops. Its deadline doesn't touch the request or its siblings.", "Venceram os 0,5 s do `cache`, e ele para. O prazo dele não mexe no pedido nem nos irmãos.")
        case .requestDeadline:
            lang.t("The 2 s of the request are up, and everyone below is told. `database` had asked for 10 s: a child never gets more time than its parent.", "Venceram os 2 s do pedido, e todos os de baixo são avisados. O `banco` tinha pedido 10 s: um filho nunca tem mais tempo que o pai.")
        case .requestCanceled:
            lang.t("Canceling the request reaches everyone below at once. `log` was told too, but it never looks at `Done`, and keeps running.", "Cancelar o pedido alcança todos os de baixo de uma vez. O `registro` também foi avisado, mas nunca olha o `Done`, e segue rodando.")
        case .databaseCanceled(tookQuery: true):
            lang.t("`database` stopped and took `query` with it. The request, above, didn't even notice.", "O `banco` parou e levou a `consulta` junto. O pedido, acima, nem percebeu.")
        case .databaseCanceled(tookQuery: false):
            lang.t("`database` stopped. `query`, below it, had already stopped, and the request, above, didn't even notice.", "O `banco` parou. A `consulta`, embaixo dele, já tinha parado, e o pedido, acima, nem percebeu.")
        case .logTold:
            lang.t("`log` was told and keeps running: its goroutine never looks at `Done`. Canceling is a notice, and whoever receives it has to stop on its own.", "O `registro` foi avisado e segue rodando: a goroutine dele nunca olha o `Done`. Cancelar é um aviso, e quem o recebe é que tem de parar.")
        case .leafCanceled(let node):
            lang.t("`\(name(node))` stopped, and nobody else because of it: canceling goes down the tree, never up or sideways.", "\(node == .query ? "A" : "O") `\(name(node))` parou, e mais ninguém por causa disso: o cancelamento desce pela árvore, e nunca sobe nem vai para o lado.")
        }
    }
}
