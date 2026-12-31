import LearnCore
import LearnUI
import SwiftUI

enum TransactionFigures: String, FigureGroup {
    case transactionStates = "transaction-states"
    case lostUpdate = "lost-update"
    case writeSkew = "write-skew"

    var body: some View {
        switch self {
        case .transactionStates: TransactionStatesFigure()
        case .lostUpdate: LostUpdateFigure()
        case .writeSkew: WriteSkewFigure()
        }
    }
}

// MARK: A transfer, with and without a transaction

/// Ana's and Bia's balances after each command: those this connection sees and those in the file,
/// which are what the other connections see and what a crash leaves.
nonisolated struct TransferSteps: Sendable {
    enum Command: String, Sendable { case begin = "BEGIN", debit = "Ana − 30", credit = "Bia + 30", commit = "COMMIT" }
    struct Step: Sendable { let command: Command?, seen: [Int], kept: [Int] }

    static let total = 150
    let steps: [Step]

    init(guarded: Bool) {
        let before = [100, 50], middle = [70, 50], after = [70, 80]
        steps = guarded ? [
            Step(command: nil, seen: before, kept: before),
            Step(command: .begin, seen: before, kept: before),
            Step(command: .debit, seen: middle, kept: before),
            Step(command: .credit, seen: after, kept: before),
            Step(command: .commit, seen: after, kept: after),
        ] : [
            Step(command: nil, seen: before, kept: before),
            Step(command: .debit, seen: middle, kept: middle),
            Step(command: .credit, seen: after, kept: after),
        ]
    }
}

private struct TransactionStatesFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @Environment(\.figureAccent) private var accent
    @State private var guarded = false

    private static let ana = TokenPalette.identifier
    private static let bia = TokenPalette.type

    var body: some View {
        let steps = TransferSteps(guarded: guarded).steps
        VStack(spacing: 14) {
            FigurePicker(label: lang.t("Transaction", "Transação"), selection: $guarded, options: [
                (false, lang.t("two loose commands", "dois comandos soltos")),
                (true, lang.t("inside a transaction", "dentro de uma transação")),
            ])
            FigureSteps(notes: steps.map(note)) { i in
                VStack(spacing: 14) {
                    HStack(spacing: 6) {
                        ForEach(1..<steps.count, id: \.self) { n in
                            FigureTag(text: steps[n].command!.rawValue, tint: n == i ? accent : n < i ? Theme.secondary : nil, hollow: n > i)
                                .opacity(n > i ? 0.55 : 1)
                        }
                    }
                    ledger(lang.t("what this connection sees", "o que esta conexão vê"), steps[i].seen)
                    ledger(lang.t("what is in the file: what others see, and what a crash leaves", "o que está no arquivo: o que os outros veem e o que uma queda deixa"), steps[i].kept)
                    FigureVerdict(kind: whole(steps[i]) ? .good : .bad, text: crash(steps[i]), reserving: steps.map(crash))
                }
                .frame(maxWidth: 520 * scale.figureScale)
            }
            .id(guarded)
        }
    }

    private func whole(_ step: TransferSteps.Step) -> Bool { step.kept.reduce(0, +) == TransferSteps.total }

    /// The two balances in a bar of 150: what is missing to fill it is the money that vanished.
    private func ledger(_ title: String, _ balances: [Int]) -> some View {
        let missing = TransferSteps.total - balances.reduce(0, +)
        return VStack(alignment: .leading, spacing: 5) {
            FigureNote(title)
            GeometryReader { box in
                let unit = (box.size.width - 6) / CGFloat(TransferSteps.total)
                HStack(spacing: 3) {
                    part("Ana \(balances[0])", Self.ana).frame(width: unit * CGFloat(balances[0]))
                    part("Bia \(balances[1])", Self.bia).frame(width: unit * CGFloat(balances[1]))
                    part(lang.t("\(missing) missing", "faltam \(missing)"), Theme.fail, gone: true)
                        .frame(width: unit * CGFloat(missing))
                        .opacity(missing > 0 ? 1 : 0)
                }
            }
            .frame(height: 34 * scale.figureScale)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(title)
        .accessibilityValue("Ana \(balances[0]), Bia \(balances[1])" + (missing > 0 ? lang.t(", \(missing) missing", ", faltam \(missing)") : ""))
    }

    private func part(_ text: String, _ tint: Color, gone: Bool = false) -> some View {
        let shape = RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous)
        return Text(text)
            .font(Theme.scaled(12, scale: scale, maxFactor: 1.4, weight: .semibold).monospacedDigit())
            .foregroundStyle(tint)
            .contentTransition(.numericText())
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(tint.opacity(gone ? 0.08 : 0.2), in: shape)
            .overlay(shape.strokeBorder(tint.opacity(0.7), style: StrokeStyle(lineWidth: 1, dash: gone ? [4, 3] : [])))
    }

    private func crash(_ step: TransferSteps.Step) -> String {
        guard whole(step) else {
            return lang.t("A crash here loses 30: Ana has paid and Bia has not received.", "Uma queda aqui perde 30: Ana já pagou e Bia não recebeu.")
        }
        return step.kept[0] == 100
            ? lang.t("A crash here leaves the state before, 100 and 50.", "Uma queda aqui deixa o antes, 100 e 50.")
            : lang.t("A crash here leaves the state after, 70 and 80.", "Uma queda aqui deixa o depois, 70 e 80.")
    }

    private func note(_ step: TransferSteps.Step) -> String {
        switch step.command {
        case nil:
            guarded ? lang.t("The same two commands, now between a `BEGIN` and a `COMMIT`.", "Os mesmos dois comandos, agora entre um `BEGIN` e um `COMMIT`.")
                : lang.t("Ana pays Bia 30. The bar is 150 wide, all the money there is.", "Ana paga 30 a Bia. A barra tem 150 de largura, todo o dinheiro que existe.")
        case .begin:
            lang.t("`BEGIN` opens the group. Nothing changes until the first command.", "O `BEGIN` abre o grupo. Nada muda até o primeiro comando.")
        case .debit:
            guarded ? lang.t("The debit exists only for this connection. The file keeps Ana's 100.", "O débito só existe para esta conexão. O arquivo continua com os 100 de Ana.")
                : lang.t("Without a transaction, the debit goes to the file on its own. The state in the middle is there for anyone to see.",
                         "Sem transação, o débito vai para o arquivo sozinho. O estado do meio está lá para qualquer um ver.")
        case .credit:
            guarded ? lang.t("The sum closes here, but only here: for everybody else, nothing has happened yet.", "A soma fecha aqui, mas só aqui: para os outros nada aconteceu ainda.")
                : lang.t("The credit closes the sum. For a moment the money was nowhere.", "O crédito fecha a soma. Por um momento o dinheiro não esteve em lugar nenhum.")
        case .commit:
            lang.t("`COMMIT` turns the two changes into a single one. Nobody saw the middle.", "O `COMMIT` faz das duas mudanças uma só. Ninguém viu o meio.")
        }
    }
}

// MARK: Two connections at the same time

/// A script with two connections, A (0) and B (1), on the same value. The test runs each one in
/// SQLite, in WAL mode.
nonisolated struct Rivalry: Sendable {
    enum Move: String, Sendable { case begin = "BEGIN", immediate = "BEGIN IMMEDIATE", read = "SELECT", write = "UPDATE", commit = "COMMIT", rollback = "ROLLBACK" }
    struct Turn: Sendable {
        let side: Int
        let moves: [Move]
        /// The last command got `database is locked`.
        var refused = false
        /// The value in the database after the turn.
        let stored: Int
        /// What the connection read and is still going to use; nil before reading and after writing.
        let holds: [Int?]
    }

    let start: Int
    let turns: [Turn]

    /// The sums of 10 and 20 on a balance of 100.
    enum Sum: CaseIterable, Sendable { case loose, begin, immediate }
    static let adds = [10, 20]

    static func sum(_ way: Sum) -> Rivalry {
        switch way {
        case .loose: Rivalry(start: 100, turns: [
            Turn(side: 0, moves: [.read], stored: 100, holds: [100, nil]),
            Turn(side: 1, moves: [.read], stored: 100, holds: [100, 100]),
            Turn(side: 0, moves: [.write], stored: 110, holds: [nil, 100]),
            Turn(side: 1, moves: [.write], stored: 120, holds: [nil, nil]),
        ])
        case .begin: Rivalry(start: 100, turns: [
            Turn(side: 0, moves: [.begin, .read], stored: 100, holds: [100, nil]),
            Turn(side: 1, moves: [.begin, .read], stored: 100, holds: [100, 100]),
            Turn(side: 0, moves: [.write, .commit], stored: 110, holds: [nil, 100]),
            Turn(side: 1, moves: [.write], refused: true, stored: 110, holds: [nil, 100]),
            Turn(side: 1, moves: [.rollback, .begin, .read], stored: 110, holds: [nil, 110]),
            Turn(side: 1, moves: [.write, .commit], stored: 130, holds: [nil, nil]),
        ])
        case .immediate: Rivalry(start: 100, turns: [
            Turn(side: 0, moves: [.immediate, .read], stored: 100, holds: [100, nil]),
            Turn(side: 1, moves: [.immediate], refused: true, stored: 100, holds: [100, nil]),
            Turn(side: 0, moves: [.write, .commit], stored: 110, holds: [nil, nil]),
            Turn(side: 1, moves: [.immediate, .read], stored: 110, holds: [nil, 110]),
            Turn(side: 1, moves: [.write, .commit], stored: 130, holds: [nil, nil]),
        ])
        }
    }

    /// Two doctors go off call. The value is who is on it: 1 is A, 2 is B, 3 is both. The
    /// PostgreSQL script was run by hand on version 18, in REPEATABLE READ.
    static func shift(sqlite: Bool) -> Rivalry {
        let opening = [
            Turn(side: 0, moves: [.begin, .read], stored: 3, holds: [2, nil]),
            Turn(side: 1, moves: [.begin, .read], stored: 3, holds: [2, 2]),
            Turn(side: 0, moves: [.write, .commit], stored: 2, holds: [nil, 2]),
        ]
        return Rivalry(start: 3, turns: opening + (sqlite ? [
            Turn(side: 1, moves: [.write], refused: true, stored: 2, holds: [nil, 2]),
            Turn(side: 1, moves: [.rollback, .begin, .read], stored: 2, holds: [nil, 1]),
        ] : [
            Turn(side: 1, moves: [.write, .commit], stored: 0, holds: [nil, nil]),
        ]))
    }
}

/// The value in the middle, the two connections on the sides, and below what each one sent, from
/// top to bottom.
private struct RivalryFigure<Stored: View>: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    let rivalry: Rivalry
    let storedTitle: String
    /// What the connection does with what it read.
    let plan: (_ side: Int, _ value: Int) -> String
    /// What a turn that read brought from the database.
    let answer: (Rivalry.Turn) -> String?
    let notes: [String]
    let verdict: (kind: FigureVerdict.Kind, text: String)
    @ViewBuilder let stored: (Int) -> Stored

    private static var inks: [Color] { [TokenPalette.keyword, TokenPalette.type] }

    var body: some View {
        FigureSteps(notes: notes, pace: .milliseconds(2200)) { step in
            let turn = rivalry.turns[step]
            VStack(spacing: 8) {
                HStack(alignment: .top, spacing: 8) {
                    side(0, turn, step)
                    card(storedTitle, tint: TokenPalette.identifier, lit: turn.moves.contains(.write) && !turn.refused) { stored(turn.stored) }
                    side(1, turn, step)
                }
                LaneDiagram(lanes: ["A", lang.t("database", "banco"), "B"], events: events, reached: step)
                FigureVerdict(kind: verdict.kind, text: verdict.text)
                    .padding(.top, 6)
                    .opacity(step == rivalry.turns.count - 1 ? 1 : 0)
                    .accessibilityHidden(step < rivalry.turns.count - 1)
            }
            .frame(maxWidth: 560 * scale.figureScale)
        }
    }

    private func side(_ side: Int, _ turn: Rivalry.Turn, _ step: Int) -> some View {
        let held = turn.holds[side]
        let started = rivalry.turns.prefix(step + 1).contains { $0.side == side && $0.moves.contains(.read) }
        let stale = held != nil && rivalry.turns.prefix(step + 1).last { $0.side == side && $0.moves.contains(.read) }?.stored != turn.stored
        let text = held.map { plan(side, $0) } ?? (started ? lang.t("has written", "já gravou") : lang.t("nothing read", "nada lido"))
        return card(side == 0 ? lang.t("connection A", "conexão A") : lang.t("connection B", "conexão B"), tint: stale ? Theme.warn : Self.inks[side], lit: turn.side == side) {
            Text(text)
                .font(Theme.scaled(14, scale: scale, maxFactor: 1.4, weight: .semibold).monospacedDigit())
                .foregroundStyle(held == nil ? Theme.secondary : stale ? Theme.warn : Theme.text)
                .contentTransition(.numericText())
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .overlay(alignment: .topTrailing) {
            if stale {
                Text(lang.t("stale", "velha"))
                    .font(Theme.scaled(10.5, scale: scale, maxFactor: 1.4, weight: .bold))
                    .foregroundStyle(Theme.warn)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 2)
                    .background(Theme.warn.opacity(0.2), in: Capsule())
                    .background(Theme.panel, in: Capsule())
                    .offset(x: 4, y: -9)
                    .transition(.opacity)
            }
        }
    }

    private func card(_ title: String, tint: Color, lit: Bool, @ViewBuilder content: () -> some View) -> some View {
        let shape = RoundedRectangle(cornerRadius: Theme.innerRadius, style: .continuous)
        return VStack(spacing: 3) {
            FigureNote(title, lines: .center)
            content().frame(height: 26 * scale.figureScale)
        }
        .padding(.vertical, 8)
        .padding(.horizontal, 6)
        .frame(maxWidth: .infinity)
        .background(tint.opacity(lit ? 0.2 : 0.07), in: shape)
        .overlay(shape.strokeBorder(tint.opacity(lit ? 0.9 : 0.35), lineWidth: lit ? 1.5 : 1))
        .accessibilityElement(children: .combine)
    }

    /// The reader gets the arrow; the writer sends, and the arrow of a rejected command stops halfway.
    private var events: [LaneEvent] {
        rivalry.turns.enumerated().map { i, turn in
            let lane = turn.side == 0 ? 0 : 2
            let title = turn.moves.map(\.rawValue).joined(separator: " · ")
            let reads = turn.moves.last == .read
            return .message(i, from: reads ? 1 : lane, to: reads ? lane : 1, title,
                            detail: turn.refused ? "`database is locked`" : answer(turn),
                            tint: turn.refused ? Theme.fail : Self.inks[turn.side], lost: turn.refused)
        }
    }
}

private struct LostUpdateFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @State private var way = Rivalry.Sum.loose

    var body: some View {
        let rivalry = Rivalry.sum(way)
        VStack(spacing: 18) {
            FigurePicker(label: lang.t("How they start", "Como elas começam"), selection: $way, options: [
                (.loose, lang.t("no transaction", "sem transação")), (.begin, "BEGIN"), (.immediate, "BEGIN IMMEDIATE"),
            ])
            RivalryFigure(
                rivalry: rivalry,
                storedTitle: lang.t("balance", "saldo"),
                plan: { "\($1) + \(Rivalry.adds[$0])" },
                answer: { turn in
                    let value = turn.holds[turn.side] ?? turn.stored
                    return turn.moves.last == .read ? lang.t("read \(value)", "leu \(value)") : lang.t("writes \(value)", "grava \(value)")
                },
                notes: notes,
                verdict: way == .loose
                    ? (.bad, lang.t("The balance is 120 and should be 130: A's 10 disappeared, and no command failed.", "O saldo é 120 e devia ser 130: os 10 de A sumiram, e nenhum comando deu erro."))
                    : (.good, lang.t("The balance is 130, with both additions.", "O saldo é 130, com as duas somas."))
            ) { value in
                Text("\(value)")
                    .font(Theme.scaled(20, scale: scale, maxFactor: 1.4, weight: .bold).monospacedDigit())
                    .foregroundStyle(TokenPalette.identifier)
                    .contentTransition(.numericText())
            }
            .id(way)
        }
    }

    private var notes: [String] {
        let loses = [
            lang.t("A reads 100 and works out 110 in the program.", "A lê 100 e calcula 110 no programa."),
            lang.t("B reads the same 100 and works out 120.", "B lê os mesmos 100 e calcula 120."),
        ]
        return switch way {
        case .loose: loses + [
            lang.t("A writes 110. What B read is now out of date, and nobody tells it.", "A grava 110. O que B leu ficou velho, e ninguém avisa."),
            lang.t("B writes 120 over the 110.", "B grava 120 por cima dos 110."),
        ]
        case .begin: loses + [
            lang.t("A writes 110 and commits. B's snapshot stays on 100.", "A grava 110 e confirma. O snapshot de B continua nos 100."),
            lang.t("SQLite sees a commit newer than B's snapshot and refuses the `UPDATE`.", "O SQLite vê um commit mais novo que o snapshot de B e recusa o `UPDATE`."),
            lang.t("Repeating the command would give the same error. B gives up, starts again, and reads 110.", "Repetir o comando daria o mesmo erro. B desiste, começa de novo e lê 110."),
            lang.t("B adds 20 to 110.", "B soma 20 aos 110."),
        ]
        case .immediate: [
            lang.t("A takes the turn to write before reading.", "A pega a vez de escrever antes de ler."),
            lang.t("B does not even start: the turn is taken. With a busy timeout, it waits here.", "B nem começa: a vez está ocupada. Com um tempo de espera, ela aguarda aqui."),
            lang.t("A writes 110, commits, and gives the turn back.", "A grava 110, confirma e devolve a vez."),
            lang.t("B gets the turn and only now reads: 110.", "B pega a vez e só agora lê: 110."),
            lang.t("B adds 20 to 110. No sum was thrown away.", "B soma 20 aos 110. Nenhuma conta foi jogada fora."),
        ]
        }
    }
}

private struct WriteSkewFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @State private var sqlite = false

    var body: some View {
        VStack(spacing: 18) {
            FigurePicker(label: lang.t("Database", "Banco"), selection: $sqlite, options: [(false, "PostgreSQL REPEATABLE READ"), (true, "SQLite")])
            RivalryFigure(
                rivalry: .shift(sqlite: sqlite),
                storedTitle: lang.t("on call", "de plantão"),
                plan: { lang.t("counted \($1)", "contou \($1)") },
                answer: { turn in
                    let who = turn.side == 0 ? "A" : "B"
                    return turn.moves.last == .read ? lang.t("counted \(turn.holds[turn.side] ?? 0)", "contou \(turn.holds[turn.side] ?? 0)") : lang.t("\(who) leaves", "\(who) sai")
                },
                notes: notes,
                verdict: sqlite
                    ? (.good, lang.t("B counts again and sees it is the last one: it stays.", "B conta de novo e vê que sobrou só ele: fica."))
                    : (.bad, lang.t("Nobody is on call. The two changed different rows, so neither saw the other.", "Ninguém ficou de plantão. As duas mudaram linhas diferentes, e nenhuma viu a outra."))
            ) { value in
                Group {
                    if value == 0 {
                        Text(lang.t("nobody", "ninguém"))
                            .font(Theme.scaled(14, scale: scale, maxFactor: 1.4, weight: .semibold))
                            .foregroundStyle(Theme.fail)
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                    } else {
                        HStack(spacing: 10) {
                            doctor("A", present: value & 1 != 0)
                            doctor("B", present: value & 2 != 0)
                        }
                    }
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel([lang.t("nobody", "ninguém"), "A", "B", lang.t("A and B", "A e B")][value])
            }
            .id(sqlite)
        }
    }

    private func doctor(_ name: String, present: Bool) -> some View {
        HStack(spacing: 2) {
            Image(systemName: present ? "person.fill" : "person")
            Text(name)
        }
        .font(Theme.scaled(14, scale: scale, maxFactor: 1.4, weight: .semibold))
        .foregroundStyle(present ? TokenPalette.identifier : Theme.tertiary)
    }

    private var notes: [String] {
        let opening = [
            lang.t("The rule: at least one doctor on call. A opens a transaction and counts 2.", "A regra: pelo menos um de plantão. A abre uma transação e conta 2."),
            lang.t("B does the same, and its snapshot also says 2.", "B faz o mesmo, e o snapshot dele também diz 2."),
            lang.t("With 2, one can leave. A changes its own row and commits.", "Com 2, um pode sair. A muda a própria linha e confirma."),
        ]
        return opening + (sqlite ? [
            lang.t("SQLite does not ask which row changed: any commit after B's snapshot is enough to refuse.", "O SQLite não pergunta que linha mudou: qualquer commit depois do snapshot de B basta para recusar."),
            lang.t("B starts again from a new snapshot.", "B começa de novo, de um snapshot novo."),
        ] : [
            lang.t("B still sees 2 and leaves as well. PostgreSQL compares rows, and B's row was not touched by A: it confirms.", "B ainda vê 2 e sai também. O PostgreSQL compara linhas, e a de B não foi tocada por A: ele confirma."),
        ])
    }
}
