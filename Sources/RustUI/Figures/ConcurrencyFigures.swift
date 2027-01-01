import CodeUI
import LearnCore
import LearnUI
import SwiftUI

/// Two threads and a number, a channel, and two locks.
enum ConcurrencyFigures: String, FigureGroup {
    case channel = "channel-queue"
    case lost = "lost-update"
    case deadlock = "deadlock-two-locks"

    var body: some View {
        switch self {
        case .channel: ChannelFigure()
        case .lost: LostUpdateFigure()
        case .deadlock: DeadlockFigure()
        }
    }
}

private enum ThreadInk {
    static let a = RoleInk.shared
    static let b = RoleInk.exclusive
}

/// A thread waiting, alive, or finished, around what it has.
private struct ThreadBox<Content: View>: View {
    let name: String
    let tint: Color
    var waiting = false
    var done = false
    @ViewBuilder let content: Content

    var body: some View {
        NamedBox(name, tint: done ? nil : waiting ? Theme.warn : tint, dashed: waiting || done) { content }
            .accessibilityElement(children: .combine)
    }
}

// MARK: One addition is three steps

/// Two threads that add one to the same memory, in the order the learner chooses.
nonisolated struct SharedCount: Equatable, Sendable {
    enum Who: String, CaseIterable, Sendable { case a = "A", b = "B" }
    enum Move: String, Sendable { case lock, read, add, write, unlock }

    struct Worker: Equatable, Sendable {
        var done = 0
        /// The copy the thread keeps while it adds.
        var local: Int?
        var waiting = false
    }

    enum Event: Equatable, Sendable { case start, did(Who, Move), blocked(Who) }

    let locked: Bool
    private(set) var memory = 0
    private(set) var workers: [Who: Worker] = [.a: Worker(), .b: Worker()]
    private(set) var holder: Who?
    private(set) var order: [Who] = []
    private(set) var last = Event.start

    init(locked: Bool) { self.locked = locked }

    static let bare: [Move] = [.read, .add, .write]
    static let guarded: [Move] = [.lock] + bare + [.unlock]
    var program: [Move] { locked ? Self.guarded : Self.bare }

    func worker(_ who: Who) -> Worker { workers[who]! }
    func isDone(_ who: Who) -> Bool { worker(who).done == program.count }
    var isOver: Bool { Who.allCases.allSatisfy(isDone) }
    /// A thread waiting for the lock only moves again when the lock is released.
    func canStep(_ who: Who) -> Bool { !isDone(who) && !(worker(who).waiting && holder != nil) }

    mutating func step(_ who: Who) {
        guard canStep(who) else { return }
        let move = program[worker(who).done]
        if move == .lock, holder != nil {
            workers[who]!.waiting = true
            last = .blocked(who)
            return
        }
        switch move {
        case .lock: holder = who
        case .read: workers[who]!.local = memory
        case .add: workers[who]!.local! += 1
        case .write: memory = worker(who).local!
        case .unlock: holder = nil
        }
        workers[who]!.waiting = false
        workers[who]!.done += 1
        order.append(who)
        last = .did(who, move)
    }

    /// What ends up in memory for each possible order of the steps, without a lock.
    static func everyOrder() -> [(order: [Who], result: Int)] {
        func go(_ count: SharedCount) -> [(order: [Who], result: Int)] {
            count.isOver ? [(count.order, count.memory)] : Who.allCases.filter { !count.isDone($0) }.flatMap { who in
                var next = count
                next.step(who)
                return go(next)
            }
        }
        return go(SharedCount(locked: false))
    }
}

private struct LostUpdateFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @Environment(\.accessibilityReduceMotion) private var still
    @State private var count = SharedCount(locked: false)

    private static let orders = SharedCount.everyOrder()

    var body: some View {
        VStack(spacing: 14) {
            FigurePicker(label: lang.t("Protection", "Proteção"), selection: Binding(get: { count.locked }, set: { count = SharedCount(locked: $0) }), options: [
                (false, lang.t("Without a lock", "Sem trava")), (true, lang.t("With a Mutex", "Com Mutex")),
            ])
            HStack(alignment: .center, spacing: 14 * scale.figureScale) {
                worker(.a)
                memory
                worker(.b)
            }
            order
            HStack(spacing: 8) {
                stepper(.a)
                stepper(.b)
                Button { count = SharedCount(locked: count.locked) } label: { Image(systemName: "arrow.counterclockwise") }
                    .figureControls()
                    .disabled(count.last == .start)
                    .help(lang.t("Start over", "Recomeçar")).accessibilityLabel(lang.t("Start over", "Recomeçar"))
            }
            FigureNote(note, color: count.isOver ? (count.memory == 2 ? Theme.pass : Theme.fail) : Theme.secondary, reserving: allNotes, lines: .center)
                .frame(maxWidth: 560)
        }
        .animation(still ? nil : .smooth(duration: 0.35), value: count)
    }

    private func tint(_ who: SharedCount.Who) -> Color { who == .a ? ThreadInk.a : ThreadInk.b }

    private func stepper(_ who: SharedCount.Who) -> some View {
        Button { count.step(who) } label: {
            Caption(lang.t("Step \(who.rawValue)", "Passo de \(who.rawValue)"), size: 12.5, color: count.canStep(who) ? tint(who) : Theme.secondary, weight: .semibold)
        }
        .disabled(!count.canStep(who))
    }

    private func worker(_ who: SharedCount.Who) -> some View {
        let s = scale.figureScale, worker = count.worker(who)
        return ThreadBox(name: "thread \(who.rawValue)", tint: tint(who), waiting: worker.waiting, done: count.isDone(who)) {
            VStack(alignment: .leading, spacing: 4) {
                ForEach(Array(count.program.enumerated()), id: \.offset) { index, move in
                    HStack(spacing: 5) {
                        Image(systemName: index < worker.done ? "checkmark" : index == worker.done && worker.waiting ? "hourglass" : "arrowtriangle.right.fill")
                            .font(Theme.scaled(10, scale: scale, maxFactor: 1.4))
                            .foregroundStyle(index < worker.done ? Theme.pass : worker.waiting ? Theme.warn : tint(who))
                            .opacity(index <= worker.done ? 1 : 0)
                            .accessibilityLabel(index < worker.done ? lang.t("done", "feito") : worker.waiting ? lang.t("waiting", "esperando") : lang.t("next", "agora")).accessibilityRemoveTraits(.isSelected)
                            .accessibilityHidden(index > worker.done)
                            .frame(width: 12 * s)
                        Caption(name(move), size: 11.5, color: index == worker.done ? Theme.text : Theme.secondary, weight: index == worker.done ? .semibold : .regular)
                    }
                }
                HStack(spacing: 5) {
                    Caption(lang.t("copy", "cópia"))
                    FieldChip(worker.local.map(String.init) ?? "–", tint: worker.local == nil ? nil : tint(who), lit: worker.local != nil, width: 26)
                }
                .padding(.top, 3)
            }
            .frame(width: 92 * s, alignment: .leading)
        }
    }

    private var memory: some View {
        let s = scale.figureScale
        return VStack(spacing: 6) {
            Caption(lang.t("memory", "memória"))
            Mono("\(count.memory)", size: 24, color: RoleInk.value, weight: .bold)
                .contentTransition(.numericText())
                .frame(width: 50 * s, height: 46 * s)
                .background(RoleInk.value.opacity(0.14), in: RoundedRectangle(cornerRadius: Theme.rowRadius))
                .overlay(RoundedRectangle(cornerRadius: Theme.rowRadius).strokeBorder((count.holder.map(tint) ?? RoleInk.value).opacity(0.7), lineWidth: count.holder == nil ? 1 : 2))
            HStack(spacing: 4) {
                Image(systemName: count.holder == nil ? "lock.open" : "lock.fill").font(Theme.scaled(11, scale: scale, maxFactor: 1.4))
                Mono(count.holder?.rawValue ?? "", weight: .bold)
            }
            .foregroundStyle(count.holder.map(tint) ?? Theme.secondary)
            .opacity(count.locked ? 1 : 0)
            .accessibilityElement(children: .ignore)
            .accessibilityHidden(!count.locked)
            .accessibilityLabel(count.holder.map { lang.t("The lock is with \($0.rawValue)", "A trava está com \($0.rawValue)") } ?? lang.t("The lock is free", "A trava está livre"))
        }
        .frame(width: 52 * s)
    }

    /// The order the learner built, one step at a time.
    private var order: some View {
        HStack(spacing: 3) {
            ForEach(0..<(count.program.count * 2), id: \.self) { index in
                let who = index < count.order.count ? count.order[index] : nil
                Mono(who?.rawValue ?? " ", size: 11, color: who.map(tint) ?? Theme.tertiary, weight: .bold)
                    .frame(width: 22 * scale.figureScale, height: 20 * scale.figureScale)
                    .background((who.map(tint) ?? .clear).opacity(0.16), in: RoundedRectangle(cornerRadius: 4))
                    .overlay(RoundedRectangle(cornerRadius: 4).strokeBorder((who.map(tint) ?? Theme.tertiary).opacity(who == nil ? 0.35 : 0.7), style: StrokeStyle(lineWidth: 1, dash: who == nil ? [3, 3] : [])))
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(lang.t("Order so far: ", "Ordem até agora: ") + count.order.map(\.rawValue).joined(separator: " "))
    }

    private func name(_ move: SharedCount.Move) -> String {
        switch move {
        case .lock: lang.t("take lock", "pega a trava")
        case .read: lang.t("read", "lê")
        case .add: lang.t("add 1", "soma 1")
        case .write: lang.t("write", "escreve")
        case .unlock: lang.t("release", "solta")
        }
    }

    private var note: String { count.isOver ? ending(count.memory, locked: count.locked) : text(count.last) }

    private var allNotes: [String] {
        let moves: [SharedCount.Event] = [.start, .blocked(.b)] + [SharedCount.Move.lock, .read, .add, .write, .unlock].map { .did(.a, $0) }
        return moves.map(text) + [ending(1, locked: false), ending(2, locked: false), ending(2, locked: true)]
    }

    private func ending(_ memory: Int, locked: Bool) -> String {
        if locked { return lang.t("2, in any order you try: whoever has the lock does its three steps with nobody in between.", "2, em qualquer ordem que você tentar: quem tem a trava faz os seus três passos sem ninguém no meio.") }
        let lost = Self.orders.count { $0.result != 2 }, all = Self.orders.count
        return memory == 2
            ? lang.t("2: one thread finished before the other started. Only \(all - lost) of the \(all) possible orders give this. Try mixing them.", "2: uma thread terminou antes de a outra começar. Só \(all - lost) das \(all) ordens possíveis dão isso. Experimente misturar.")
            : lang.t("1, and two threads added. Both read the same number, and one of the sums was lost. That happens in \(lost) of the \(all) possible orders.", "1, e duas threads somaram. As duas leram o mesmo número, e uma das somas se perdeu. Acontece em \(lost) das \(all) ordens possíveis.")
    }

    private func text(_ event: SharedCount.Event) -> String {
        switch event {
        case .start: lang.t("Both threads want to add 1 to the same number. You decide who takes each step.", "As duas threads querem somar 1 ao mesmo número. Você decide quem dá cada passo.")
        case .blocked(let who): lang.t("The lock is taken. \(who.rawValue) waits, and only moves again when it is released.", "A trava está ocupada. \(who.rawValue) espera, e só volta a andar quando ela for solta.")
        case .did(let who, .lock): lang.t("\(who.rawValue) has the lock. Now try a step of the other one.", "\(who.rawValue) está com a trava. Experimente agora um passo da outra.")
        case .did(let who, .read): lang.t("\(who.rawValue) copied the number. From here on, it works on the copy.", "\(who.rawValue) copiou o número. Daqui em diante, trabalha na cópia.")
        case .did(let who, .add): lang.t("\(who.rawValue) added to its copy. The memory hasn't changed yet.", "\(who.rawValue) somou na cópia dela. A memória ainda não mudou.")
        case .did(let who, .write): lang.t("\(who.rawValue) wrote its copy over whatever was there.", "\(who.rawValue) escreveu a cópia por cima do que houvesse ali.")
        case .did(let who, .unlock): lang.t("\(who.rawValue) released the lock. Whoever was waiting can go in.", "\(who.rawValue) soltou a trava. Quem esperava pode entrar.")
        }
    }
}

// MARK: A channel and who can still send

/// The program with three threads sending to `main`, in one of the possible arrival orders.
nonisolated struct ChannelRun: Sendable {
    struct Step: Sendable {
        /// Who still has a `tx`: 0 is the original, in `main`; 1 to 3, the threads.
        var senders: Set<Int>
        /// The threads that have already finished.
        var finished: Set<Int> = []
        var queue: [Int] = []
        var received: [Int] = []
        /// The thread that just sent.
        var sent: Int?
        var takes = false
        let note: String
    }

    enum End: Sendable { case closed, waiting }

    static let arrivals = [2, 1, 3]
    static func value(_ thread: Int) -> Int { thread * 10 }

    let steps: [Step]
    let end: End

    init(dropsOriginal: Bool, _ lang: AppLanguage) {
        var step = Step(senders: [0], note: "")
        var steps: [Step] = []
        func add(sent: Int? = nil, takes: Bool = false, _ note: String) {
            steps.append(Step(senders: step.senders, finished: step.finished, queue: step.queue, received: step.received, sent: sent, takes: takes, note: note))
        }
        add(lang.t("`channel()` creates the queue and its two ends. `main` has both.", "O `channel()` cria a fila e as duas pontas dela. O `main` tem as duas."))
        step.senders = [0, 1, 2, 3]
        add(lang.t("Each thread took a clone of `tx`. With the original, 4 can send.", "Cada thread levou um clone do `tx`. Com o original, são 4 que podem mandar."))
        if dropsOriginal {
            step.senders.remove(0)
            add(lang.t("`drop(tx)` throws away the original, which nobody was going to use. 3 are left.", "O `drop(tx)` joga fora o original, que ninguém ia usar. Restam 3."))
        }
        func send(_ thread: Int) {
            step.queue.append(Self.value(thread)); step.senders.remove(thread); step.finished.insert(thread)
            add(sent: thread, lang.t("t\(thread) puts \(Self.value(thread)) in the queue and ends. Its `tx` goes with it.", "t\(thread) põe \(Self.value(thread)) na fila e termina. O `tx` dela vai junto."))
        }
        func receive() {
            step.received.append(step.queue.removeFirst())
            add(takes: true, lang.t("`main` takes the oldest one: \(step.received.last!). It is now the owner of that value.", "O `main` tira o mais antigo: \(step.received.last!). Agora ele é o dono desse valor."))
        }
        send(Self.arrivals[0]); send(Self.arrivals[1]); receive(); send(Self.arrivals[2]); receive(); receive()
        if dropsOriginal {
            add(lang.t("The queue is empty and nobody can send anymore. `iter` ends, the `sort` puts the list in order and the program goes on.", "A fila está vazia e ninguém mais pode mandar. O `iter` acaba, o `sort` põe a lista em ordem e o programa segue."))
        } else {
            add(lang.t("The queue is empty, but there is still 1 `tx`, in `main` itself. Someone could still send, so `iter` waits. Forever.", "A fila está vazia, mas ainda há 1 `tx`, no próprio `main`. Alguém ainda poderia mandar, e o `iter` espera. Para sempre."))
        }
        self.steps = steps
        end = step.senders.isEmpty ? .closed : .waiting
    }
}

private struct ChannelFigure: View {
    @Environment(\.appLanguage) private var lang
    @State private var drops = true

    var body: some View {
        let run = ChannelRun(dropsOriginal: drops, lang)
        VStack(spacing: 14) {
            FigurePicker(label: lang.t("The original tx", "O tx original"), selection: $drops, options: [
                (true, lang.t("With drop(tx)", "Com drop(tx)")), (false, lang.t("Without drop(tx)", "Sem drop(tx)")),
            ])
            FigureSteps(notes: run.steps.map(\.note)) { index in
                ChannelStage(step: run.steps[index], end: index == run.steps.count - 1 ? run.end : nil)
            }
            .id(drops)
        }
    }
}

private struct ChannelStage: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @Namespace private var items
    let step: ChannelRun.Step
    let end: ChannelRun.End?

    var body: some View {
        let s = scale.figureScale
        HStack(alignment: .center, spacing: 26 * s) {
            VStack(spacing: 8) { ForEach(1...3, id: \.self, content: thread) }
            queue
            receiver
        }
        .links(links)
    }

    private var links: [FigureLink] {
        if let sent = step.sent { return [FigureLink("t\(sent)", to: "queue", tint: RoleInk.value, id: "move")] }
        return step.takes ? [FigureLink("queue", to: "rx", tint: RoleInk.value, id: "move")] : []
    }

    private func thread(_ id: Int) -> some View {
        let done = step.finished.contains(id), alive = step.senders.contains(id)
        return ThreadBox(name: "t\(id)", tint: RoleInk.shared, done: done || !alive) {
            FieldChip(alive ? "tx" : done ? lang.t("ended", "fim") : "–", tint: alive ? RoleInk.owner : nil, lit: alive)
                .frame(width: 42 * scale.figureScale, height: 24 * scale.figureScale, alignment: .leading)
        }
        .linkEnd("t\(id)")
    }

    private var queue: some View {
        let s = scale.figureScale
        return VStack(spacing: 8) {
            VStack(spacing: 4) {
                Caption(lang.t("queue", "fila"))
                // Whoever arrives comes in from below; whoever leaves goes out the top.
                VStack(spacing: 4) {
                    ForEach(0..<2, id: \.self) { index in
                        ZStack {
                            RoundedRectangle(cornerRadius: Theme.chipRadius).strokeBorder(Theme.tertiary.opacity(0.5), style: StrokeStyle(lineWidth: 1, dash: [3, 3]))
                            if index < step.queue.count { item(step.queue[index]) }
                        }
                        .frame(width: 42 * s, height: 26 * s)
                    }
                }
                .padding(5)
                .background(Theme.fill, in: RoundedRectangle(cornerRadius: Theme.rowRadius))
                .linkEnd("queue")
            }
            VStack(spacing: 1) {
                Mono("\(step.senders.count)", size: 20, color: step.senders.isEmpty ? Theme.pass : RoleInk.owner, weight: .bold).contentTransition(.numericText())
                Caption(lang.t("live tx", "tx vivos"))
            }
            .accessibilityElement(children: .combine)
        }
    }

    private func item(_ value: Int) -> some View {
        FieldChip("\(value)", tint: RoleInk.value, lit: true, width: 32).matchedGeometryEffect(id: value, in: items)
    }

    private var receiver: some View {
        let s = scale.figureScale
        return ThreadBox(name: "main", tint: RoleInk.shared, waiting: end == .waiting) {
            VStack(alignment: .leading, spacing: 7) {
                HStack(spacing: 4) {
                    FieldChip("rx", tint: RoleInk.owner, lit: true)
                    if step.senders.contains(0) { FieldChip("tx", tint: RoleInk.owner, lit: true).transition(.opacity) }
                }
                .linkEnd("rx")
                HStack(spacing: 3) {
                    ForEach(end == .closed ? step.received.sorted() : step.received, id: \.self) { item($0) }
                }
                .frame(height: 24 * s)
                HStack(spacing: 5) {
                    if let end {
                        Image(systemName: end == .closed ? "checkmark" : "hourglass").font(Theme.scaled(11, scale: scale, maxFactor: 1.4)).accessibilityHidden(true)
                        Caption(end == .closed ? lang.t("iter ended", "o iter acabou") : lang.t("waiting", "esperando"), size: 12, color: end == .closed ? Theme.pass : Theme.warn, weight: .semibold)
                    }
                }
                .foregroundStyle(end == .closed ? Theme.pass : Theme.warn)
                .frame(height: 16 * s)
            }
            .frame(width: 106 * s, alignment: .leading)
        }
    }
}

// MARK: Two locks, two orders

/// Who holds and who waits for each lock, with A taking X and then Y.
nonisolated struct TwoLocks: Sendable {
    enum Node: String, Sendable { case a = "A", b = "B", x = "X", y = "Y" }

    struct Step: Sendable {
        /// For each lock, who holds it.
        var held: [Node: Node] = [:]
        /// For each thread, the lock it is waiting for.
        var wants: [Node: Node] = [:]
        var done: Set<Node> = []
        let note: String
        var stuck: Bool { wants.count == 2 }
    }

    let orderOfB: [Node]
    let steps: [Step]

    init(sameOrder: Bool, _ lang: AppLanguage) {
        orderOfB = sameOrder ? [.x, .y] : [.y, .x]
        let start = Step(note: lang.t("A will take X and then Y. B, \(sameOrder ? "the same" : "Y and then X"). Both locks are free.", "A vai pegar X e depois Y. B, \(sameOrder ? "o mesmo" : "Y e depois X"). As duas travas estão livres."))
        let first = Step(held: [.x: .a], note: lang.t("A takes X.", "A pega X."))
        steps = sameOrder ? [
            start, first,
            Step(held: [.x: .a], wants: [.b: .x], note: lang.t("B asks for X, which is taken, and waits. It holds nothing while it waits.", "B pede X, que está ocupada, e espera. Enquanto espera, não segura nada.")),
            Step(held: [.x: .a, .y: .a], wants: [.b: .x], note: lang.t("That is why Y is free, and A gets it. It has both and does its work.", "Por isso Y está livre, e A a pega. Está com as duas e faz o seu trabalho.")),
            Step(held: [.x: .b], done: [.a], note: lang.t("A releases both. The wait is over, and B gets X.", "A solta as duas. A espera acabou, e B pega X.")),
            Step(held: [.x: .b, .y: .b], done: [.a], note: lang.t("B takes Y and finishes. With the same order, the arrows never close a circle.", "B pega Y e termina. Na mesma ordem, as setas nunca fecham um círculo.")),
        ] : [
            start, first,
            Step(held: [.x: .a, .y: .b], note: lang.t("At the same time, B takes Y. So far, all good.", "Ao mesmo tempo, B pega Y. Até aqui, tudo certo.")),
            Step(held: [.x: .a, .y: .b], wants: [.a: .y], note: lang.t("A asks for Y, which is with B, and waits without releasing X.", "A pede Y, que está com B, e espera sem soltar X.")),
            Step(held: [.x: .a, .y: .b], wants: [.a: .y, .b: .x], note: lang.t("B asks for X, which is with A. Follow the arrows: they close a circle, and nobody in it can move again.", "B pede X, que está com A. Siga as setas: elas fecham um círculo, e ninguém dentro dele anda mais.")),
        ]
    }
}

private struct DeadlockFigure: View {
    @Environment(\.appLanguage) private var lang
    @State private var same = false

    var body: some View {
        VStack(spacing: 14) {
            FigurePicker(label: lang.t("Order of B", "Ordem de B"), selection: $same, options: [
                (false, lang.t("B: Y, then X", "B: Y e depois X")), (true, lang.t("B: X, then Y", "B: X e depois Y")),
            ])
            SameHeight(same, among: [false, true]) { same in
                let run = TwoLocks(sameOrder: same, lang)
                FigureSteps(notes: run.steps.map(\.note)) { DeadlockStage(run: run, step: run.steps[$0]) }
            }
        }
    }
}

private struct DeadlockStage: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    let run: TwoLocks
    let step: TwoLocks.Step

    var body: some View {
        let s = scale.figureScale
        VStack(spacing: 12) {
            HStack(alignment: .center, spacing: 34 * s) {
                thread(.a, order: [.x, .y])
                VStack(spacing: 56 * s) { lock(.x); lock(.y) }
                thread(.b, order: run.orderOfB)
            }
            .links(links)
            HStack(spacing: 18) {
                legend(lang.t("is with", "está com"), dashed: false)
                legend(lang.t("waits for", "espera"), dashed: true)
            }
        }
    }

    /// The lock points to its holder, and a waiter points to the lock.
    private var links: [FigureLink] {
        let ink = { (node: TwoLocks.Node) in step.stuck ? Theme.fail : node == .a ? ThreadInk.a : ThreadInk.b }
        return step.held.map { lock, owner in
            FigureLink(lock.rawValue, to: end(owner, lock), tint: ink(owner), route: owner == .a ? .back : .across, id: "held \(lock.rawValue)")
        } + step.wants.map { thread, lock in
            FigureLink(end(thread, lock), to: lock.rawValue, tint: step.stuck ? Theme.fail : Theme.warn, dashed: true, route: thread == .a ? .across : .back, id: "wants \(thread.rawValue)")
        }
    }

    private func end(_ thread: TwoLocks.Node, _ lock: TwoLocks.Node) -> String { "\(thread.rawValue).\(lock.rawValue)" }

    private func thread(_ id: TwoLocks.Node, order: [TwoLocks.Node]) -> some View {
        let s = scale.figureScale, waits = step.wants[id] != nil
        return ThreadBox(name: "thread \(id.rawValue)", tint: id == .a ? ThreadInk.a : ThreadInk.b, waiting: waits, done: step.done.contains(id)) {
            VStack(alignment: .leading, spacing: 5) {
                ForEach(order, id: \.self) { lock in
                    let has = step.held[lock] == id, wants = step.wants[id] == lock
                    HStack(spacing: 5) {
                        Mono("\(lock.rawValue.lowercased()).lock()", color: has || wants ? Theme.text : Theme.secondary, weight: has || wants ? .semibold : .regular)
                        Image(systemName: wants ? "hourglass" : "checkmark").font(Theme.scaled(10, scale: scale, maxFactor: 1.4))
                            .foregroundStyle(wants ? Theme.warn : Theme.pass)
                            .opacity(has || wants || step.done.contains(id) ? 1 : 0)
                            .accessibilityLabel(wants ? lang.t("waiting", "esperando") : lang.t("done", "feito")).accessibilityRemoveTraits(.isSelected)
                            .accessibilityHidden(!(has || wants || step.done.contains(id)))
                    }
                }
            }
            .frame(width: 78 * s, height: 62 * s, alignment: .leading)
        }
        // X goes on top and Y at the bottom, on both sides, so the arrows don't cross.
        .overlay(alignment: .top) { Color.clear.frame(height: 1).linkEnd("\(id.rawValue).X").padding(.top, 20 * s) }
        .overlay(alignment: .bottom) { Color.clear.frame(height: 1).linkEnd("\(id.rawValue).Y").padding(.bottom, 20 * s) }
    }

    private func lock(_ id: TwoLocks.Node) -> some View {
        let owner = step.held[id], tint = step.stuck ? Theme.fail : owner == .a ? ThreadInk.a : owner == .b ? ThreadInk.b : Theme.secondary
        return HStack(spacing: 5) {
            Image(systemName: owner == nil ? "lock.open" : "lock.fill").font(Theme.scaled(12, scale: scale, maxFactor: 1.4))
            Mono(id.rawValue, size: 14, color: tint, weight: .bold)
        }
        .foregroundStyle(tint)
        .frame(width: 54 * scale.figureScale, height: 34 * scale.figureScale)
        .background(tint.opacity(0.14), in: RoundedRectangle(cornerRadius: Theme.rowRadius))
        .overlay(RoundedRectangle(cornerRadius: Theme.rowRadius).strokeBorder(tint.opacity(0.7)))
        .linkEnd(id.rawValue)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(lang.t("Lock \(id.rawValue): ", "Trava \(id.rawValue): ") + (owner.map { lang.t("with \($0.rawValue)", "com \($0.rawValue)") } ?? lang.t("free", "livre")))
    }

    private func legend(_ text: String, dashed: Bool) -> some View {
        HStack(spacing: 6) {
            Path { $0.move(to: CGPoint(x: 0, y: 4)); $0.addLine(to: CGPoint(x: 22, y: 4)) }
                .stroke(Theme.secondary, style: StrokeStyle(lineWidth: 1.7, lineCap: .round, dash: dashed ? [4, 4] : []))
                .frame(width: 22, height: 8)
            Caption(text)
        }
    }
}
