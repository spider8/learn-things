import GoCore
import LearnCore
import LearnUI
import SwiftUI

/// O que uma trava evita, o que ela não evita e o que ela custa.
enum MutexFigures: String, FigureGroup {
    case lostUpdate = "lost-update"
    case checkThenAct = "check-then-act"
    case lockOrder = "lock-order"
    case queue = "mutex-queue"

    var body: some View {
        switch self {
        case .lostUpdate: LostUpdateFigure()
        case .checkThenAct: CheckThenActFigure()
        case .lockOrder: LockOrderFigure()
        case .queue: MutexQueueFigure()
        }
    }
}

/// Uma goroutine de cada lado do dado que as duas usam; na coluna estreita, o dado vai para cima.
private struct SharedBench<Side: View, Middle: View>: View {
    @Environment(\.textScale) private var scale
    @ViewBuilder let side: (Int) -> Side
    @ViewBuilder let middle: Middle

    var body: some View {
        let s = scale.figureScale
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .center, spacing: 16) {
                side(0).frame(width: 214 * s)
                middle.frame(width: 130 * s)
                side(1).frame(width: 214 * s)
            }
            VStack(spacing: 12) {
                middle
                HStack(alignment: .top, spacing: 10) { side(0); side(1) }
            }
        }
    }
}

/// O dado compartilhado, com o cadeado dizendo quem está com a trava.
private struct SharedValue: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    let name: String
    let value: String
    let tint: Color
    /// Nulo quando não há trava; vazio quando ela está livre.
    var holder: String?

    var body: some View {
        VStack(spacing: 6) {
            Text(verbatim: name)
                .font(Theme.scaled(12.5, scale: scale, maxFactor: 1.4, weight: .semibold, design: .monospaced))
                .foregroundStyle(Theme.secondary)
            Text(verbatim: value)
                .font(Theme.scaled(30, scale: scale, maxFactor: 1.4, weight: .bold, design: .rounded).monospacedDigit())
                .foregroundStyle(tint)
                .contentTransition(.numericText())
            if let holder {
                Label {
                    ZStack {
                        Text(lang.t("held by A", "com A")).hidden()
                        Text(holder.isEmpty ? lang.t("free", "livre") : lang.t("held by \(holder)", "com \(holder)"))
                    }
                } icon: {
                    Image(systemName: holder.isEmpty ? "lock.open" : "lock.fill").contentTransition(.symbolEffect(.replace))
                }
                .font(Theme.scaled(11.5, scale: scale, maxFactor: 1.4, weight: .medium))
                .foregroundStyle(holder.isEmpty ? Theme.secondary : Theme.warn)
                .fixedSize()
            }
        }
        .frame(minWidth: 106 * scale.figureScale)
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .tintedBox(tint)
        .accessibilityElement(children: .combine)
    }
}

// MARK: O incremento que some

private struct LostUpdateFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @Environment(\.accessibilityReduceMotion) private var still
    @State private var locked = false
    @State private var sketch = IncrementSketch(locked: false)
    /// As ordens completas que o aluno já experimentou, sem trava.
    @State private var tried: Set<[Int]> = []

    private static let outcomes = IncrementSketch.outcomes(locked: false)
    private static let orders = outcomes.keys.sorted { $0.lexicographicallyPrecedes($1) }

    var body: some View {
        VStack(spacing: 14) {
            FigurePicker(label: lang.t("Lock", "Trava"), selection: $locked, options: [
                (false, lang.t("no lock", "sem trava")), (true, lang.t("with a mutex", "com mutex")),
            ])
            SharedBench { side in
                VStack(spacing: 8) {
                    worker(side)
                    Button(lang.t("Next step of \(name(side))", "Próximo passo de \(name(side))")) { move(side) }
                        .controlSize(.small)
                        .disabled(!sketch.canMove(side))
                }
            } middle: {
                SharedValue(name: "total", value: "\(sketch.total)", tint: !sketch.isOver ? TokenPalette.number : sketch.total == 43 ? Theme.pass : Theme.fail,
                            holder: locked ? (0...1).first { [.add, .write].contains(sketch.stages[$0]) }.map(name) ?? "" : nil)
            }
            if !locked { tally }
            HStack(alignment: .center, spacing: 10) {
                OutcomeNote(kind: kind, text: note, reserving: notes).frame(maxWidth: 480)
                Button { restart() } label: { Image(systemName: "arrow.counterclockwise") }
                    .controlSize(.small)
                    .help(lang.t("Start over", "Recomeçar"))
                    .accessibilityLabel(lang.t("Start over", "Recomeçar"))
                    .disabled(sketch.order.isEmpty)
            }
        }
        .onChange(of: locked) { restart() }
    }

    private func name(_ side: Int) -> String { ["A", "B"][side] }

    private func worker(_ side: Int) -> some View {
        let stage = sketch.stages[side], stale = sketch.isStale(side)
        return VStack(spacing: 6) {
            HStack(spacing: 8) {
                Text(verbatim: name(side))
                    .font(Theme.scaled(14, scale: scale, maxFactor: 1.4, weight: .bold, design: .monospaced))
                Text(verbatim: "total++").font(Theme.scaled(12, scale: scale, maxFactor: 1.4, design: .monospaced)).foregroundStyle(Theme.secondary)
                Spacer(minLength: 0)
                ZStack {
                    if let hand = sketch.hands[side] {
                        ValueBall(text: "\(hand)", tint: stale ? Theme.fail : TokenPalette.number, side: 28).transition(.scale.combined(with: .opacity))
                    }
                }
                .frame(width: 28 * scale.figureScale, height: 28 * scale.figureScale)
                .accessibilityLabel(sketch.hands[side].map { lang.t("in hand: \($0)", "na mão: \($0)") } ?? lang.t("empty hand", "mão vazia"))
            }
            ForEach([(IncrementSketch.Stage.read, lang.t("read", "ler")), (.add, lang.t("add 1", "somar 1")), (.write, lang.t("write", "gravar"))], id: \.0) { step, title in
                let past = stage.rawValue > step.rawValue, now = stage == step
                HStack(spacing: 6) {
                    Image(systemName: past ? "checkmark" : now && sketch.waits(side) ? "lock.fill" : now ? "arrowtriangle.right.fill" : "circle")
                        .font(Theme.scaled(10, scale: scale, maxFactor: 1.4, weight: .bold))
                        .frame(width: 14 * scale.figureScale)
                    Text(now && sketch.waits(side) ? lang.t("\(title): waits for the lock", "\(title): espera a trava") : title)
                        .font(Theme.scaled(12, scale: scale, maxFactor: 1.4, weight: now ? .semibold : .regular))
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                    Spacer(minLength: 0)
                }
                .foregroundStyle(past ? Theme.secondary : now ? (sketch.waits(side) ? Theme.warn : Theme.text) : Theme.tertiary)
                .padding(.horizontal, 7)
                .padding(.vertical, 4)
                .tintedBox(now ? (sketch.waits(side) ? Theme.warn : Theme.pass) : Theme.tertiary, lit: now, radius: 5)
            }
        }
        .padding(9)
        .tintedBox(TokenPalette.identifier, lit: false)
    }

    /// Uma casa por ordem possível, acesa quando ela já foi vista.
    private var tally: some View {
        VStack(spacing: 5) {
            LazyVGrid(columns: Array(repeating: GridItem(.fixed(15), spacing: 3), count: 20), spacing: 3) {
                ForEach(Self.orders, id: \.self) { order in
                    let good = Self.outcomes[order] == 43, seen = tried.contains(order)
                    RoundedRectangle(cornerRadius: 3)
                        .fill(seen ? (good ? Theme.pass : Theme.fail).opacity(0.75) : Theme.tertiary.opacity(0.2))
                        .frame(width: 15, height: 15)
                        .help(seen ? order.map(name).joined(separator: " ") : lang.t("not tried yet", "ainda não vista"))
                }
            }
            .frame(width: 20 * 18)
            .accessibilityHidden(true)
            FigureNote(lang.t("orders seen: \(tried.count) of 20 · right total in \(tried.count { Self.outcomes[$0] == 43 })",
                              "ordens vistas: \(tried.count) de 20 · total certo em \(tried.count { Self.outcomes[$0] == 43 })"), lines: .center)
        }
    }

    private func move(_ side: Int) {
        withAnimation(still ? nil : .smooth(duration: 0.35)) {
            sketch.move(side)
            if sketch.isOver, !locked { tried.insert(sketch.order) }
        }
    }

    private func restart() {
        withAnimation(still ? nil : .smooth(duration: 0.3)) { sketch = IncrementSketch(locked: locked) }
    }

    private var kind: OutcomeNote.Kind {
        if sketch.isOver { return sketch.total == 43 ? .good : .bad }
        return (0...1).contains(where: sketch.waits) ? .wait : .plain
    }

    private var note: String {
        if sketch.isOver { return sketch.total == 43 ? notes[locked ? 5 : 3] : notes[2] }
        if (0...1).contains(where: sketch.waits) { return notes[4] }
        return (0...1).contains(where: sketch.isStale) ? notes[1] : notes[0]
    }

    private var notes: [String] {
        [lang.t("Two increments starting from 41. Choose who moves at each step.", "Dois incrementos a partir de 41. Escolha quem anda a cada passo."),
         lang.t("The value in hand is old: the other one has already written.", "O valor na mão está velho: a outra já gravou."),
         lang.t("Two increments, and the total only went up by 1. The last write covered the other one.", "Dois incrementos, e o total só subiu 1. A última gravação cobriu a outra."),
         lang.t("43: one did all three steps before the other read. Only 2 of the 20 orders do this.", "43: uma fez os três passos antes de a outra ler. Só 2 das 20 ordens fazem isso."),
         lang.t("The lock is taken. The other one waits at the door and will read the new value.", "A trava está ocupada. A outra espera na porta e vai ler o valor novo."),
         lang.t("43. With the lock, only the two good orders can happen.", "43. Com a trava, só as duas ordens boas podem acontecer.")]
    }
}

// MARK: Conferir e depois mudar

private struct CheckThenActFigure: View {
    @Environment(\.appLanguage) private var lang
    @State private var whole = false

    var body: some View {
        VStack(spacing: 14) {
            FigurePicker(label: lang.t("Where the lock is", "Onde fica a trava"), selection: $whole, options: [
                (false, lang.t("lock in each method", "trava em cada método")), (true, lang.t("lock around the whole withdrawal", "trava no saque inteiro")),
            ])
            CheckThenActSteps(whole: whole).id(whole)
        }
    }
}

private struct CheckThenActSteps: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    let whole: Bool

    private struct Moment {
        let balance: Int
        let holder: String
        /// Por lado: a linha da vez, o estado e o saldo em que ela acredita.
        let lines: [String]
        let states: [GoroutineState]
        let believes: [Int?]
        let note: String
    }

    var body: some View {
        let moments = moments
        FigureSteps(notes: moments.map(\.note), pace: .milliseconds(2600)) { step in
            let moment = moments[step]
            SharedBench { side in
                VStack(spacing: 6) {
                    GoroutineCard(name: lang.t("\(["A", "B"][side]) withdraws 80", "\(["A", "B"][side]) saca 80"), line: moment.lines[side], state: moment.states[side], reserving: [waits, refused])
                    ZStack {
                        if let believed = moment.believes[side] {
                            ValueChip(name: lang.t("it saw", "ela viu"), value: "\(believed)", tint: believed == moment.balance ? TokenPalette.number : Theme.fail)
                        }
                    }
                    .frame(height: 28 * scale.figureScale)
                }
            } middle: {
                SharedValue(name: lang.t("balance", "saldo"), value: "\(moment.balance)", tint: moment.balance < 0 ? Theme.fail : TokenPalette.number, holder: moment.holder)
            }
        }
    }

    private var waits: String { lang.t("waits for the lock", "espera a trava") }
    private var refused: String { lang.t("refused", "recusado") }
    private var check: String { lang.t("balance >= 80 ?", "saldo >= 80 ?") }
    private var take: String { lang.t("balance -= 80", "saldo -= 80") }

    private var moments: [Moment] {
        whole ? [
            Moment(balance: 100, holder: "", lines: ["Lock()", "Lock()"], states: [.running, .running], believes: [nil, nil],
                   note: lang.t("The balance is 100. Two withdrawals of 80 arrive together, and only one of them fits.", "O saldo é 100. Dois saques de 80 chegam juntos, e só um cabe.")),
            Moment(balance: 100, holder: "A", lines: [check, "Lock()"], states: [.running, .parked(waits)], believes: [100, nil],
                   note: lang.t("A took the lock and checks. B is stopped before it can even look at the balance.", "A pegou a trava e confere. B fica parada antes mesmo de olhar o saldo.")),
            Moment(balance: 20, holder: "A", lines: [take, "Lock()"], states: [.running, .parked(waits)], believes: [nil, nil],
                   note: lang.t("A withdraws with the same lock still in hand.", "A tira o dinheiro ainda com a mesma trava na mão.")),
            Moment(balance: 20, holder: "B", lines: ["return true", check], states: [.done, .running], believes: [nil, 20],
                   note: lang.t("A lets go, and B comes in. It sees 20, the real balance.", "A solta, e B entra. Ela vê 20, o saldo de verdade.")),
            Moment(balance: 20, holder: "", lines: ["return true", "return false"], states: [.done, .done], believes: [nil, nil],
                   note: lang.t("B refuses. The check and the change happened under one lock, and nobody got in between.", "B recusa. A conferência e a mudança ficaram sob uma trava só, e ninguém entrou no meio.")),
        ] : [
            Moment(balance: 100, holder: "", lines: ["Saldo()", "Saldo()"].map(method), states: [.running, .running], believes: [nil, nil],
                   note: lang.t("The balance is 100. Two withdrawals of 80 arrive together, and only one of them fits.", "O saldo é 100. Dois saques de 80 chegam juntos, e só um cabe.")),
            Moment(balance: 100, holder: "", lines: [check, method("Saldo()")], states: [.running, .running], believes: [100, nil],
                   note: lang.t("A reads the balance with the lock and lets it go. It saw 100: there is enough.", "A lê o saldo com a trava e a solta. Ela viu 100: dá.")),
            Moment(balance: 100, holder: "", lines: [check, check], states: [.running, .running], believes: [100, 100],
                   note: lang.t("B does the same, also with the lock. It saw 100 too.", "B faz o mesmo, também com a trava. Ela também viu 100.")),
            Moment(balance: 20, holder: "A", lines: [take, check], states: [.running, .running], believes: [nil, 100],
                   note: lang.t("A takes the lock again and withdraws. What B saw is no longer true.", "A pega a trava de novo e tira. O que B viu já não é verdade.")),
            Moment(balance: -60, holder: "B", lines: ["return true", take], states: [.done, .running], believes: [nil, nil],
                   note: lang.t("B withdraws based on what it saw: the balance is -60. Every access had the lock, and `-race` says nothing.", "B tira pelo que tinha visto: o saldo fica em -60. Todo acesso teve a trava, e o `-race` não diz nada.")),
        ]
    }

    private func method(_ name: String) -> String { lang == .pt ? name : "Balance()" }
}

// MARK: Duas travas

private struct LockOrderFigure: View {
    @Environment(\.appLanguage) private var lang
    @State private var ordered = false

    var body: some View {
        VStack(spacing: 14) {
            FigurePicker(label: lang.t("Order of the locks", "Ordem das travas"), selection: $ordered, options: [
                (false, lang.t("source account first", "primeiro a conta de origem")), (true, lang.t("lowest account first", "primeiro a menor conta")),
            ])
            LockOrderSteps(ordered: ordered).id(ordered)
        }
    }
}

private struct LockOrderSteps: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    let ordered: Bool

    /// Quem está com cada conta, e o que cada goroutine espera.
    private struct Moment {
        var owners: [Int?] = [nil, nil]
        var wants: [Int?] = [nil, nil]
        var done: Set<Int> = []
        let note: String
        var isCircle: Bool { wants == [1, 0] && owners == [0, 1] }
    }

    var body: some View {
        let moments = moments
        FigureSteps(notes: moments.map(\.note), pace: .milliseconds(2600)) { step in
            let moment = moments[step], s = scale.figureScale
            VStack(spacing: 10) {
                // As goroutines ficam dos lados, e as contas, em cima e embaixo: cada seta liga dois vizinhos,
                // e a espera em círculo é um círculo no desenho.
                GeometryReader { box in
                    let size = box.size
                    let goroutine = [CGPoint(x: 64 * s, y: size.height / 2), CGPoint(x: size.width - 64 * s, y: size.height / 2)]
                    let account = [CGPoint(x: size.width / 2, y: 28 * s), CGPoint(x: size.width / 2, y: size.height - 28 * s)]
                    ZStack {
                        ForEach(0..<2, id: \.self) { index in
                            link(from: account[index], accountSize, to: goroutine[moment.owners[index] ?? index], goroutineSize,
                                 shown: moment.owners[index] != nil, tint: moment.isCircle ? Theme.fail : Theme.pass, dashed: false)
                            link(from: goroutine[index], goroutineSize, to: account[moment.wants[index] ?? 1 - index], accountSize,
                                 shown: moment.wants[index] != nil, tint: moment.isCircle ? Theme.fail : Theme.warn, dashed: true)
                        }
                        ForEach(0..<2, id: \.self) { index in
                            accountBox(index, owner: moment.owners[index]).position(account[index])
                            goroutineBox(index, moment).position(goroutine[index])
                        }
                    }
                }
                .frame(maxWidth: 520 * s)
                .frame(height: 232 * s)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(spoken(moment))
                HStack(spacing: 18) {
                    legend(lang.t("held by", "está com"), Theme.pass, dashed: false)
                    legend(lang.t("waits for", "espera"), Theme.warn, dashed: true)
                }
                .accessibilityHidden(true)
            }
        }
    }

    private var goroutineSize: CGSize { CGSize(width: 122 * scale.figureScale, height: 74 * scale.figureScale) }
    private var accountSize: CGSize { CGSize(width: 104 * scale.figureScale, height: 36 * scale.figureScale) }

    /// Uma seta de borda a borda.
    private func link(from: CGPoint, _ source: CGSize, to: CGPoint, _ target: CGSize, shown: Bool, tint: Color, dashed: Bool) -> some View {
        StraightArrow(from: boxEdge(from, source, toward: to), to: boxEdge(to, target, toward: from), head: 9 * scale.figureScale)
            .trim(from: 0, to: shown ? 1 : 0)
            .stroke(tint, style: StrokeStyle(lineWidth: 2.4, lineCap: .round, dash: dashed ? [5, 5] : []))
            .opacity(shown ? 1 : 0)
    }

    private func accountBox(_ index: Int, owner: Int?) -> some View {
        Label {
            Text(lang.t("account \(index + 1)", "conta \(index + 1)"))
        } icon: {
            Image(systemName: owner == nil ? "lock.open" : "lock.fill").contentTransition(.symbolEffect(.replace))
        }
        .font(Theme.scaled(12.5, scale: scale, maxFactor: 1.4, weight: .semibold))
        .foregroundStyle(owner == nil ? Theme.secondary : Theme.text)
        .fixedSize()
        .frame(width: accountSize.width, height: accountSize.height)
        .background(Theme.panel, in: RoundedRectangle(cornerRadius: Theme.rowRadius))
        .tintedBox(TokenPalette.type, lit: owner != nil)
    }

    private func goroutineBox(_ index: Int, _ moment: Moment) -> some View {
        let state: GoroutineState = moment.done.contains(index) ? .done
            : moment.isCircle ? .stuck(lang.t("stuck", "presa"))
            : moment.wants[index] != nil ? .parked(lang.t("waits", "espera")) : .running
        return GoroutineCard(name: ["A", "B"][index], line: [lang.t("1 to 2", "de 1 para 2"), lang.t("2 to 1", "de 2 para 1")][index], state: state)
            .background(Theme.panel, in: RoundedRectangle(cornerRadius: Theme.innerRadius))
            .frame(width: goroutineSize.width)
    }

    private func legend(_ text: String, _ tint: Color, dashed: Bool) -> some View {
        HStack(spacing: 6) {
            StraightArrow(from: CGPoint(x: 0, y: 6), to: CGPoint(x: 26, y: 6), head: 6)
                .stroke(tint, style: StrokeStyle(lineWidth: 2, lineCap: .round, dash: dashed ? [4, 4] : []))
                .frame(width: 28, height: 12)
            FigureNote(text).fixedSize()
        }
    }

    private func spoken(_ moment: Moment) -> String {
        let names = ["A", "B"]
        let held = moment.owners.enumerated().compactMap { index, owner in owner.map { lang.t("account \(index + 1) is held by \(names[$0])", "a conta \(index + 1) está com \(names[$0])") } }
        let waits = moment.wants.enumerated().compactMap { index, account in account.map { lang.t("\(names[index]) waits for account \($0 + 1)", "\(names[index]) espera a conta \($0 + 1)") } }
        return (held + waits).isEmpty ? lang.t("both accounts are free", "as duas contas estão livres") : (held + waits).joined(separator: "; ")
    }

    private var moments: [Moment] {
        ordered ? [
            Moment(note: lang.t("A sends money from 1 to 2, and B, from 2 to 1. Both will lock account 1 first.", "A manda dinheiro de 1 para 2, e B, de 2 para 1. As duas vão travar a conta 1 primeiro.")),
            Moment(owners: [0, nil], note: lang.t("A locks account 1.", "A trava a conta 1.")),
            Moment(owners: [0, nil], wants: [nil, 0], note: lang.t("B wants the same account 1 and waits, without holding anything.", "B quer a mesma conta 1 e espera, sem segurar nada.")),
            Moment(owners: [0, 0], wants: [nil, 0], note: lang.t("Account 2 is free: A takes it and makes the transfer.", "A conta 2 está livre: A a pega e faz a transferência.")),
            Moment(owners: [1, nil], done: [0], note: lang.t("A lets go of both. B wakes up with account 1.", "A solta as duas. B acorda com a conta 1.")),
            Moment(owners: [1, 1], done: [0], note: lang.t("B takes account 2 and finishes. With a single order, the circle never closes.", "B pega a conta 2 e termina. Com uma ordem só, o círculo não fecha.")),
        ] : [
            Moment(note: lang.t("A sends money from 1 to 2, and B, from 2 to 1. Each one locks the source account first.", "A manda dinheiro de 1 para 2, e B, de 2 para 1. Cada uma trava primeiro a conta de origem.")),
            Moment(owners: [0, nil], note: lang.t("A locks account 1.", "A trava a conta 1.")),
            Moment(owners: [0, 1], note: lang.t("B locks account 2 at the same time. So far, no conflict.", "B trava a conta 2 ao mesmo tempo. Até aqui, nenhum conflito.")),
            Moment(owners: [0, 1], wants: [1, nil], note: lang.t("A needs account 2, which is with B, and stops.", "A precisa da conta 2, que está com B, e para.")),
            Moment(owners: [0, 1], wants: [1, 0], note: lang.t("B needs account 1, which is with A. Each one holds what the other is waiting for, and neither will let go.", "B precisa da conta 1, que está com A. Cada uma segura o que a outra espera, e nenhuma vai soltar.")),
        ]
    }
}

// MARK: A fila

private struct MutexQueueFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.accessibilityReduceMotion) private var still
    @State private var lock = LockQueueSketch.Lock.mutex
    @State private var inside = 3

    private static let longest = 6

    var body: some View {
        let queue = LockQueueSketch(lock, inside: inside)
        VStack(spacing: 14) {
            FlowLayout(spacing: 16) {
                FigurePicker(label: lang.t("Kind of lock", "Tipo de trava"), selection: $lock, options: [(.mutex, "Mutex"), (.readWrite, "RWMutex")])
                StepSlider(label: lang.t("time inside", "tempo dentro"), value: $inside, range: 1...Self.longest, text: "\(inside) ms", widest: "6 ms")
            }
            SpanChart(rows: queue.rows.enumerated().map { index, spans in
                let writes = index == LockQueueSketch.writer
                return (name: writes ? lang.t("g\(index + 1) writes", "g\(index + 1) escreve") : lang.t("g\(index + 1) reads", "g\(index + 1) lê"),
                        spans: spans.map { span in
                            .init(id: "\(index)-\(span.waiting)", start: span.start, end: span.end,
                                  title: span.waiting ? lang.t("waits", "espera") : lang.t("inside", "dentro"),
                                  tint: span.waiting ? Theme.warn : writes ? TokenPalette.keyword : Theme.pass, hollow: span.waiting)
                        })
            }, end: LockQueueSketch(.mutex, inside: Self.longest).end, finish: queue.end, tick: { "\($0)" }, every: 5)
                .frame(maxWidth: 620)
            HStack(spacing: 30) {
                CountLabel(value: "\(queue.end) ms", name: lang.t("until the last one leaves", "até a última sair"))
                CountLabel(value: "\(queue.waited) ms", name: lang.t("waiting, all added up", "de espera, somando todas"), tint: queue.waited > 0 ? Theme.warn : Theme.text)
            }
            FigureNote(note(queue.story), reserving: [.nobodyMeets, .oneAtATime, .readersTogether].map(note), lines: .center).frame(maxWidth: 560)
        }
        .animation(still ? nil : .smooth(duration: 0.35), value: queue)
    }

    private func note(_ story: LockQueueSketch.Story) -> String {
        switch story {
        case .nobodyMeets:
            lang.t("One arrives every millisecond and stays only 1 ms: each one leaves as the next arrives. Nobody waits, and here a `Mutex` and an `RWMutex` give the same result.", "Chega uma a cada milissegundo e fica só 1 ms: cada uma sai quando a próxima chega. Ninguém espera, e aqui o `Mutex` e o `RWMutex` dão no mesmo.")
        case .oneAtATime:
            lang.t("One arrives every millisecond. With a `Mutex`, readers also go in one at a time, and each extra millisecond inside is paid by everyone in line.", "Chega uma a cada milissegundo. Com o `Mutex`, quem lê também entra um por vez, e cada milissegundo a mais lá dentro é pago por toda a fila.")
        case .readersTogether:
            lang.t("g1 and g2 read together. g3 wants to write and waits for them to leave, and g4 and g5, which arrived later, wait for g3.", "g1 e g2 leem juntas. A g3 quer escrever e espera as duas saírem, e a g4 e a g5, que chegaram depois, esperam a g3.")
        }
    }
}
