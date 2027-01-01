import DatabaseCore
import LearnCore
import LearnUI
import PieceUI
import SwiftUI

/// Two processes: the script on the left, one step at a time, and on the right what the two
/// processes share after the last step: the locks, the `-shm` header, the marks and the `-wal`.
struct ProcessesView: View {
    @Environment(ProcessesLab.self) private var lab
    @Environment(\.appLanguage) private var lang

    var body: some View {
        GeometryReader { geo in
            let wide = min(geo.size.width, Theme.labMaxWidth) - 48 >= 780
            VStack(alignment: .leading, spacing: 14) {
                ScreenHeader(
                    title: lang.t("Two Processes", "Dois processos"),
                    subtitle: lang.t(
                        "This database and /usr/bin/sqlite3 open one file at the same time. Run the script a step at a time and watch what they share.",
                        "Este banco e o /usr/bin/sqlite3 abrem um arquivo ao mesmo tempo. Rode o roteiro um passo por vez e veja o que os dois dividem."
                    ),
                    stacksBelow: 760
                ) { ProcessControls() }
                Notices(showCheck: false)
                if let failure = lab.failure {
                    Label(failure, systemImage: "exclamationmark.triangle.fill")
                        .foregroundStyle(Theme.fail)
                        .textSelection(.enabled)
                }
                if wide {
                    HStack(alignment: .top, spacing: 14) {
                        StepsPanel().frame(maxHeight: .infinity)
                        SharedPanel().frame(width: min(max(geo.size.width * 0.4, 340), 540))
                    }
                    .frame(maxHeight: .infinity)
                } else {
                    ScrollView {
                        VStack(spacing: 14) {
                            // Fits with the header in the minimum window: the command box shows
                            // without scrolling.
                            StepsPanel().frame(height: max(geo.size.height * 0.6, 380))
                            SharedPanel()
                        }
                    }
                    .scrollBounceBehavior(.basedOnSize)
                }
            }
            .padding(.horizontal, 24)
            .padding(.top, 12)
            .padding(.bottom, 16)
            .frame(maxWidth: Theme.labMaxWidth, maxHeight: .infinity, alignment: .top)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        }
        .task(id: lab.wanted) {
            await lab.pocket.loadIfNeeded()
            await lab.sync()
        }
        .onDisappear { Task { await lab.suspend() } }
    }
}

private struct ProcessControls: View {
    @Environment(ProcessesLab.self) private var lab
    @Environment(\.appLanguage) private var lang
    @Environment(\.headerIsStacked) private var stacked

    var body: some View {
        @Bindable var lab = lab
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 8) {
                PiecesPicker()
                scenario($lab.scenarioID)
            }
            VStack(alignment: stacked ? .leading : .trailing, spacing: 6) {
                PiecesPicker()
                scenario($lab.scenarioID)
            }
        }
        .figureControls(from: stacked ? .small : .regular, rebuilt: true)
        .disabled(lab.busy)
    }

    private func scenario(_ id: Binding<String>) -> some View {
        Picker(lang.t("Script", "Roteiro"), selection: id) {
            ForEach(lab.script?.scenarios ?? []) { Text($0.title).tag($0.id) }
        }
        .labelsHidden()
        .fixedSize()
        .help(lang.t("What the two processes do", "O que os dois processos fazem"))
    }
}

extension ProcessActor {
    func name(_ lang: AppLanguage) -> String {
        switch self {
        case .engine: lang.t("This database", "Este banco")
        case .sqlite3: "sqlite3"
        }
    }

    var symbol: String {
        switch self {
        case .engine: "cylinder"
        case .sqlite3: "terminal"
        }
    }

    var color: Color {
        switch self {
        case .engine: TokenPalette.identifier
        case .sqlite3: TokenPalette.type
        }
    }
}

// MARK: The script

private struct StepsPanel: View {
    /// The learner's commands get ids far from the steps, so scrolling can find the last one.
    static let ownID = 10_000
    @Environment(ProcessesLab.self) private var lab
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale

    struct Row: Identifiable {
        let id: Int
        let index: Int
        let step: ProcessStep
        let record: ProcessRecord?
        let own: Bool
    }

    private var lastRow: Int {
        lab.extra.isEmpty ? max(lab.step - 1, 0) : Self.ownID + lab.extra.count - 1
    }

    /// The steps that have run, the learner's commands right after them (that's where they ran),
    /// and the remaining steps.
    private var rows: [Row] {
        let steps = lab.scenario?.steps ?? []
        let ran = steps.indices.prefix(lab.step).map { Row(id: $0, index: $0, step: steps[$0], record: lab.records[$0], own: false) }
        let own = lab.extra.indices.map { Row(id: Self.ownID + $0, index: $0, step: lab.extra[$0].step, record: lab.extra[$0], own: true) }
        let left = steps.indices.dropFirst(lab.step).map { Row(id: $0, index: $0, step: steps[$0], record: nil, own: false) }
        return ran + own + left
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                LabelText(lang.t("The script, step by step", "O roteiro, passo a passo"))
                Spacer(minLength: 8)
                if lab.busy { ProgressView().controlSize(.small) }
            }
            if let scenario = lab.scenario {
                Text(scenario.summary)
                    .font(Theme.scaled(12.5, scale: scale, maxFactor: 1.4))
                    .foregroundStyle(Theme.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            ScrollViewReader { proxy in
                ScrollView {
                    // No Lazy: the row that just ran already exists when scrolling looks for it.
                    VStack(alignment: .leading, spacing: 6) {
                        ForEach(rows) { row in
                            StepRow(index: row.index, step: row.step, record: row.record, own: row.own).id(row.id)
                        }
                    }
                    .padding(.vertical, 2)
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .scrollBounceBehavior(.basedOnSize)
                // A window that goes from wide to narrow creates the panel again: it returns to the
                // last step.
                .onAppear { proxy.scrollTo(lastRow, anchor: .center) }
                .onChange(of: lab.step + lab.extra.count) {
                    proxy.scrollTo(lastRow, anchor: .center)
                }
            }
            .frame(minHeight: 160, maxHeight: .infinity)
            StepBar()
            OwnCommand()
        }
        .padding(14)
        .card()
    }
}

private struct StepRow: View {
    @Environment(ProcessesLab.self) private var lab
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    let index: Int
    let step: ProcessStep
    let record: ProcessRecord?
    var own = false

    var body: some View {
        let ran = record != nil
        let last = own ? index == lab.extra.count - 1 : (index == lab.step - 1 && lab.extra.isEmpty)
        let title = Text(own
            ? lang.t("Your command, \(step.who.name(lang)): \(step.sql)", "O seu comando, \(step.who.name(lang)): \(step.sql)")
            : lang.t("Step \(index + 1), \(step.who.name(lang)): \(step.sql)", "Passo \(index + 1), \(step.who.name(lang)): \(step.sql)"))
        if own {
            // No button: a disabled button dims the text, and the command has already run.
            content(ran: ran, last: last)
                .accessibilityElement(children: .contain)
                .accessibilityLabel(title)
        } else {
            Button { Task { await lab.go(to: index + 1) } } label: { content(ran: ran, last: last) }
                .buttonStyle(.plain)
                .disabled(lab.busy)
                .help(lang.t("Run the script up to this step", "Rodar o roteiro até este passo"))
                .accessibilityLabel(title)
                .accessibilityValue(spoken)
        }
    }

    /// What the step printed and its explanation: a button is a single element, and the text inside
    /// isn't read separately.
    private var spoken: String {
        guard let output = record?.output else { return lang.t("not run yet", "não rodou") }
        let printed = output.shown.isEmpty ? [output.message ?? "ok"] : output.shown
        return (printed + [step.note]).filter { !$0.isEmpty }.joined(separator: "\n")
    }

    private func content(ran: Bool, last: Bool) -> some View {
        HStack(alignment: .top, spacing: 10) {
            // The learner's commands aren't script steps: a dash in place of the number.
            Text(own ? "–" : "\(index + 1)")
                .font(Theme.scaled(11, scale: scale, maxFactor: 1.35, weight: .semibold).monospacedDigit())
                .foregroundStyle(Theme.tertiary)
                .frame(minWidth: 18, alignment: .trailing)
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    Label(step.who.name(lang), systemImage: step.who.symbol)
                        .font(Theme.scaled(11, scale: scale, maxFactor: 1.35, weight: .semibold))
                        .foregroundStyle(step.who.color)
                    if own {
                        Text(lang.t("your command", "o seu comando"))
                            .font(Theme.scaled(10.5, scale: scale, maxFactor: 1.35))
                            .foregroundStyle(Theme.tertiary)
                    } else if !ran {
                        Text(lang.t("not run yet", "não rodou"))
                            .font(Theme.scaled(10.5, scale: scale, maxFactor: 1.35))
                            .foregroundStyle(Theme.secondary)
                    }
                }
                Text(step.sql)
                    .font(Theme.scaled(12, scale: scale, maxFactor: 1.35, weight: .semibold).monospaced())
                    .foregroundStyle(ran ? Theme.text : Theme.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                if let output = record?.output {
                    OutputLines(output: output)
                }
                if ran && !step.note.isEmpty {
                    Text(step.note)
                        .font(Theme.scaled(12, scale: scale, maxFactor: 1.4))
                        .foregroundStyle(Theme.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(last ? Theme.accent.opacity(0.10) : ran ? Theme.fill : Color.clear,
                    in: RoundedRectangle(cornerRadius: Theme.innerRadius, style: .continuous))
        .contentShape(Rectangle())
    }
}

/// What a step printed: the lines, or the error in red, or a dash when there was nothing.
private struct OutputLines: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    let output: ProcessOutput

    var body: some View {
        VStack(alignment: .leading, spacing: 1) {
            ForEach(Array(output.lines.prefix(12).enumerated()), id: \.offset) { _, line in
                Text(line.isEmpty ? " " : line)
            }
            if output.lines.count > 12 {
                Text(lang.t("… \(output.lines.count - 12) more", "… mais \(output.lines.count - 12)")).foregroundStyle(Theme.tertiary)
            }
            if let error = output.error {
                Label {
                    Text(error)
                } icon: {
                    // The padlock is the screen's subject: only for a lock the other process holds.
                    Image(systemName: error.contains("database is locked") ? "lock.fill" : "xmark.circle.fill").accessibilityHidden(true)
                }
                .foregroundStyle(Theme.fail)
            } else if output.lines.isEmpty {
                Text(output.message ?? "ok").foregroundStyle(Theme.tertiary)
            }
        }
        .font(Theme.scaled(11.5, scale: scale, maxFactor: 1.35).monospaced())
        .foregroundStyle(Theme.text)
        .textSelection(.enabled)
    }
}

private struct StepBar: View {
    @Environment(ProcessesLab.self) private var lab
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Divider().overlay(Theme.hairline)
            HStack(spacing: 8) {
                Button { Task { await lab.previous() } } label: { Image(systemName: "chevron.left").clickTarget() }
                    .disabled(lab.busy || (lab.step == 0 && lab.extra.isEmpty))
                    .help(lang.t("One step back: both processes start over and repeat the steps before", "Um passo atrás: os dois processos recomeçam e repetem os passos anteriores"))
                    .accessibilityLabel(lang.t("Previous step", "Passo anterior"))
                Button { Task { await lab.next() } } label: { Image(systemName: "chevron.right").clickTarget() }
                    .disabled(lab.busy || lab.step >= lab.total || !lab.extra.isEmpty)
                    .help(paused ? pause : lang.t("Run the next step", "Rodar o próximo passo"))
                    .accessibilityLabel(lang.t("Next step", "Próximo passo"))
                Text(lang.t("Step \(lab.step) of \(lab.total)", "Passo \(lab.step) de \(lab.total)"))
                    .font(Theme.scaled(12, scale: scale, maxFactor: 1.4, weight: .semibold).monospacedDigit())
                    .foregroundStyle(Theme.text)
                    .lineLimit(1)
                Spacer(minLength: 0)
                Button { Task { await lab.restart() } } label: { Text(lang.t("Start over", "Recomeçar")).clickTarget() }
                    .disabled(lab.busy)
                    .help(lang.t("A new file, and both processes open it again", "Um arquivo novo, e os dois processos o abrem de novo"))
            }
            .buttonStyle(.borderless)
            if paused {
                Text(pause)
                    .font(Theme.scaled(11.5, scale: scale, maxFactor: 1.35))
                    .foregroundStyle(Theme.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    /// The next step counts on the files as the previous one left them, and the learner's command
    /// changed them.
    private var paused: Bool { !lab.extra.isEmpty }

    private var pause: String {
        lang.t("The script stopped at your command. Choose a step in the list to start again up to it, without your command.",
               "O roteiro parou no seu comando. Escolha um passo na lista para recomeçar até ele, sem o seu comando.")
    }
}

/// A command from the learner, in one of the two processes, after the script.
private struct OwnCommand: View {
    @Environment(ProcessesLab.self) private var lab
    @Environment(\.appLanguage) private var lang

    var body: some View {
        @Bindable var lab = lab
        HStack(spacing: 8) {
            Picker(lang.t("Process", "Processo"), selection: $lab.who) {
                ForEach([ProcessActor.engine, .sqlite3], id: \.self) { Text($0.name(lang)).tag($0) }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .fixedSize()
            .help(lang.t("The process that runs your command", "O processo que roda o seu comando"))
            // Vertical, a long command wraps instead of scrolling: emptied after scrolling
            // sideways, the field showed only the end of the placeholder text.
            TextField(lang.t("Your command", "Um comando seu"), text: $lab.input, axis: .vertical)
                .lineLimit(1...4)
                .textFieldStyle(.roundedBorder)
                .font(.body.monospaced())
                .onSubmit { Task { await lab.runInput() } }
                .accessibilityLabel(lang.t("SQL command", "Comando SQL"))
                .help(lang.t("SQL for the chosen process, run after the script", "SQL para o processo escolhido, rodado depois do roteiro"))
            Button(lang.t("Run", "Rodar")) { Task { await lab.runInput() } }
                .disabled(lab.busy || lab.input.trimmingCharacters(in: .whitespaces).isEmpty)
        }
        .figureControls()
        .disabled(lab.failure != nil)
    }
}

// MARK: What the two share

private struct SharedPanel: View {
    @Environment(ProcessesLab.self) private var lab
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                if let state = lab.state {
                    LocksTable(state: state)
                    HeaderCopies(state: state)
                    MarksRow(state: state)
                    LogStrip(state: state)
                } else if lab.failure == nil {
                    ProgressView().controlSize(.small).frame(maxWidth: .infinity)
                }
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .scrollBounceBehavior(.basedOnSize)
        .card()
    }
}

/// The nine lock bytes of the `-shm`, and who holds each one.
private struct LocksTable: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    let state: SharedState

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            LabelText(lang.t("Locks on the -shm", "Travas no -shm"))
            Grid(alignment: .leading, horizontalSpacing: 12, verticalSpacing: 4) {
                GridRow {
                    Text(lang.t("byte", "byte"))
                    Text("")
                    Text(ProcessActor.engine.name(lang))
                    Text(ProcessActor.sqlite3.name(lang))
                }
                .font(Theme.scaled(11, scale: scale, maxFactor: 1.35, weight: .semibold))
                .foregroundStyle(Theme.tertiary)
                ForEach(state.locks) { lock in
                    GridRow {
                        Text("\(lock.byte)").monospacedDigit().foregroundStyle(Theme.tertiary)
                        Text(lock.name).monospaced().foregroundStyle(Theme.text)
                        LockChip(lock: lock.ours, actor: .engine)
                        LockChip(lock: lock.theirs, actor: .sqlite3)
                    }
                }
            }
            .font(Theme.scaled(12, scale: scale, maxFactor: 1.35))
        }
    }
}

private struct LockChip: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    let lock: ByteLock?
    let actor: ProcessActor

    var body: some View {
        let text = switch lock {
        case .shared: lang.t("shared", "compartilhada")
        case .exclusive: lang.t("exclusive", "exclusiva")
        case nil: "·"
        }
        Text(text)
            .font(Theme.scaled(11, scale: scale, maxFactor: 1.35, weight: lock == .exclusive ? .bold : .medium))
            .fixedSize()
            .foregroundStyle(lock == nil ? Theme.tertiary : actor.color)
            .padding(.horizontal, lock == nil ? 0 : 6)
            .padding(.vertical, 2)
            .background(lock == nil ? Color.clear : actor.color.opacity(lock == .exclusive ? 0.22 : 0.10),
                        in: RoundedRectangle(cornerRadius: Theme.chipRadius, style: .continuous))
    }
}

/// The two copies of the `-shm` header.
private struct HeaderCopies: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    let state: SharedState

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            LabelText(lang.t("Header of the -shm, twice", "Cabeçalho do -shm, duas vezes"))
            Grid(alignment: .leading, horizontalSpacing: 12, verticalSpacing: 4) {
                GridRow {
                    Text("")
                    Text(lang.t("change", "mudança"))
                    Text(lang.t("frames", "quadros"))
                    Text(lang.t("pages", "páginas"))
                    Text("")
                }
                .font(Theme.scaled(11, scale: scale, maxFactor: 1.35, weight: .semibold))
                .foregroundStyle(Theme.tertiary)
                ForEach(Array(state.copies.enumerated()), id: \.offset) { index, copy in
                    GridRow {
                        Text(lang.t("copy \(index + 1)", "cópia \(index + 1)")).foregroundStyle(Theme.secondary)
                        Text("\(copy.change)")
                        Text("\(copy.frames)")
                        Text("\(copy.pages)")
                        Image(systemName: copy.valid ? "checkmark.circle.fill" : "xmark.circle.fill").accessibilityRemoveTraits(.isSelected)
                            .foregroundStyle(copy.valid ? Theme.pass : Theme.fail)
                            .help(copy.valid ? lang.t("The checksum is right", "A soma está certa") : lang.t("The checksum is wrong", "A soma está errada"))
                            .accessibilityLabel(copy.valid ? lang.t("The checksum is right", "A soma está certa") : lang.t("The checksum is wrong", "A soma está errada"))
                    }
                    .monospacedDigit()
                }
            }
            .font(Theme.scaled(12, scale: scale, maxFactor: 1.35))
            .foregroundStyle(Theme.text)
            // Each copy's salts, on a line of their own: in the grid they wrapped in two.
            ForEach(Array(salts.enumerated()), id: \.offset) { _, line in
                Text(line)
                    .font(Theme.scaled(11.5, scale: scale, maxFactor: 1.35).monospaced())
                    .foregroundStyle(Theme.secondary)
            }
        }
    }

    /// One line when the copies have the same salts, as almost always; one per copy when not.
    private var salts: [String] {
        let each = state.copies.map { WalView.hex(Int($0.salt1)) + " " + WalView.hex(Int($0.salt2)) }
        if Set(each).count <= 1 { return each.first.map { [lang.t("salts \($0)", "sais \($0)")] } ?? [] }
        return each.enumerated().map { lang.t("copy \($0 + 1): salts \($1)", "cópia \($0 + 1): sais \($1)") }
    }
}

/// The backfill and the five read marks, with who reads with each one.
private struct MarksRow: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    let state: SharedState

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            LabelText(lang.t("Checkpoint and read marks", "Checkpoint e marcas de leitura"))
            Text(state.backfill == 0
                 ? lang.t("backfill 0: the checkpoint has copied nothing from this log yet",
                          "backfill 0: o checkpoint ainda não copiou nada deste log")
                 : state.backfill == 1
                 ? lang.t("backfill 1: frame 1 is in the database file", "backfill 1: o quadro 1 está no arquivo do banco")
                 : lang.t("backfill \(state.backfill): frames 1 to \(state.backfill) are in the database file",
                          "backfill \(state.backfill): os quadros 1 a \(state.backfill) estão no arquivo do banco"))
                .font(Theme.scaled(12, scale: scale, maxFactor: 1.35).monospacedDigit())
                .foregroundStyle(Theme.secondary)
                .fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 6) {
                ForEach(Array(state.marks.enumerated()), id: \.offset) { index, mark in
                    let lock = state.locks.first { $0.byte == 123 + index }
                    VStack(spacing: 3) {
                        Text(lang.t("mark \(index)", "marca \(index)"))
                            .font(Theme.scaled(10.5, scale: scale, maxFactor: 1.35))
                            .foregroundStyle(Theme.tertiary)
                        Text(mark.map(String.init) ?? "—")
                            .font(Theme.scaled(13, scale: scale, maxFactor: 1.35, weight: .semibold).monospacedDigit())
                            .foregroundStyle(mark == nil ? Theme.tertiary : Theme.text)
                        HStack(spacing: 3) {
                            Circle().fill(lock?.ours != nil ? ProcessActor.engine.color : Color.clear).frame(width: 6, height: 6)
                            Circle().fill(lock?.theirs != nil ? ProcessActor.sqlite3.color : Color.clear).frame(width: 6, height: 6)
                        }
                    }
                    .padding(.vertical, 6)
                    .frame(maxWidth: .infinity)
                    .background(Theme.fill, in: RoundedRectangle(cornerRadius: Theme.innerRadius, style: .continuous))
                    .accessibilityElement(children: .combine)
                }
            }
        }
    }
}

/// The `-wal` frame by frame: the page, the commit, whether it has been copied, and the hash slot
/// in the `-shm`.
private struct LogStrip: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    let state: SharedState

    var body: some View {
        let log = state.log
        let committed = state.header?.frames ?? 0
        VStack(alignment: .leading, spacing: 6) {
            LabelText(lang.t("The -wal", "O -wal"))
            Text(describe(log))
                .font(Theme.scaled(11.5, scale: scale, maxFactor: 1.35).monospacedDigit())
                .foregroundStyle(Theme.secondary)
                .fixedSize(horizontal: false, vertical: true)
            if log.frames.isEmpty {
                Text(lang.t("No frames: every page is in the database file.", "Nenhum quadro: toda página está no arquivo do banco."))
                    .font(Theme.scaled(12, scale: scale, maxFactor: 1.4))
                    .foregroundStyle(Theme.tertiary)
            } else {
                FlowLayout(spacing: 4) {
                    ForEach(log.frames) { frame in
                        FrameChip(frame: frame, copied: frame.frame <= state.backfill, live: frame.frame <= committed)
                    }
                }
                if log.more > 0 {
                    Text(lang.t("and \(log.more) more", "e mais \(log.more)"))
                        .font(Theme.scaled(11, scale: scale, maxFactor: 1.35))
                        .foregroundStyle(Theme.tertiary)
                }
                Text(lang.t("Frame·page; ✓ ends a commit. Green is already in the database file, purple only in the log, struck out past the end the header gives.",
                            "Quadro·página; ✓ fecha um commit. Verde já está no arquivo do banco, roxo só no log, riscado além do fim que o cabeçalho dá."))
                    .font(Theme.scaled(11, scale: scale, maxFactor: 1.35))
                    .foregroundStyle(Theme.tertiary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private func describe(_ log: SharedState.Log) -> String {
        guard let magic = log.magic else { return lang.t("empty file", "arquivo vazio") }
        let order = magic == "big" ? "big-endian" : "little-endian"
        return lang.t("checkpoint \(log.sequence) · salts \(WalView.hex(Int(log.salt1))) \(WalView.hex(Int(log.salt2))) · \(order) sums",
                      "checkpoint \(log.sequence) · sais \(WalView.hex(Int(log.salt1))) \(WalView.hex(Int(log.salt2))) · somas \(order)")
    }
}

private struct FrameChip: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    let frame: SharedState.Frame
    let copied: Bool
    /// How far the `-shm` header says the log goes; past that it is garbage from an older log.
    let live: Bool

    var body: some View {
        let color = !live ? Theme.tertiary : copied ? Theme.pass : TokenPalette.keyword
        Text("\(frame.frame)·p\(frame.page)" + (frame.commit > 0 ? " ✓" : ""))
            .font(Theme.scaled(10.5, scale: scale, maxFactor: 1.3, weight: frame.commit > 0 ? .bold : .regular).monospaced())
            .foregroundStyle(color)
            .strikethrough(!live)
            .padding(.horizontal, 6)
            .padding(.vertical, 3)
            .background(color.opacity(live ? 0.12 : 0.05), in: RoundedRectangle(cornerRadius: Theme.chipRadius, style: .continuous))
            .help(help)
    }

    private var help: String {
        var parts = [lang.t("Frame \(frame.frame), page \(frame.page)", "Quadro \(frame.frame), página \(frame.page)")]
        if frame.commit > 0 { parts.append(lang.t("ends a commit: ", "fecha um commit: ") + lang.many(frame.commit, "page", "pages", "página", "páginas")) }
        if !live { parts.append(lang.t("past the end the header gives: an older log", "além do fim que o cabeçalho dá: um log mais velho")) }
        else if copied { parts.append(lang.t("already copied into the database file", "já copiado para o arquivo do banco")) }
        if let slot = frame.slot { parts.append(lang.t("hash slot \(slot) in the -shm", "vaga \(slot) do hash no -shm")) }
        return parts.joined(separator: " · ")
    }
}

// MARK: Panel

struct ProcessesInspector: View {
    @Environment(ProcessesLab.self) private var lab
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                LabelText(lang.t("The processes", "Os processos"))
                Grid(alignment: .leading, horizontalSpacing: 12, verticalSpacing: 6) {
                    GridRow {
                        Label(ProcessActor.engine.name(lang), systemImage: ProcessActor.engine.symbol).foregroundStyle(ProcessActor.engine.color)
                        Text(verbatim: "pid \(ProcessInfo.processInfo.processIdentifier)").monospacedDigit()
                    }
                    GridRow {
                        Label(ProcessActor.sqlite3.name(lang), systemImage: ProcessActor.sqlite3.symbol).foregroundStyle(ProcessActor.sqlite3.color)
                        Text(verbatim: lab.sqlitePID.map { "pid \($0)" } ?? (lab.version.isEmpty ? "—" : lang.t("closed", "encerrado"))).monospacedDigit()
                    }
                }
                .font(Theme.scaled(12.5, scale: scale, maxFactor: 1.4))
                if !lab.version.isEmpty {
                    Text(lang.t("/usr/bin/sqlite3, SQLite \(lab.version), with no busy timeout: every lock it cannot get is an error at once.",
                                "/usr/bin/sqlite3, SQLite \(lab.version), sem busy timeout: toda trava que ele não consegue é um erro na hora."))
                        .font(Theme.scaled(12, scale: scale, maxFactor: 1.4))
                        .foregroundStyle(Theme.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                LabelText(lang.t("How they share", "Como eles dividem"))
                Text(lang.t(
                    "Both processes map the same -shm into memory: a byte one writes is the byte the other reads. The header in its first 96 bytes says how far the log goes, the read marks tell the checkpoint how far it may copy, and the hash tables find a page among the frames.\n\nLocks are POSIX locks on bytes 120 to 128 of the -shm, tried and never waited for. The operating system drops them when a process ends, even in a crash.\n\nGoing back a step starts both processes over on a new file and repeats the steps before it: the same steps always give the same rows and the same frames. Only the salts of the log change, because sqlite3 draws new ones for each log it starts.",
                    "Os dois processos mapeiam o mesmo -shm na memória: o byte que um grava é o byte que o outro lê. O cabeçalho nos primeiros 96 bytes diz até onde vai o log, as marcas de leitura dizem ao checkpoint até onde ele pode copiar, e as tabelas de hash acham uma página entre os quadros.\n\nAs travas são travas POSIX nos bytes 120 a 128 do -shm, tentadas e nunca esperadas. O sistema operacional as solta quando um processo termina, mesmo numa queda.\n\nVoltar um passo recomeça os dois processos num arquivo novo e repete os passos anteriores: os mesmos passos sempre dão as mesmas linhas e os mesmos quadros. Só os sais do log mudam, porque o sqlite3 sorteia outros a cada log que começa."
                ))
                .font(Theme.scaled(12.5, scale: scale, maxFactor: 1.4))
                .foregroundStyle(Theme.secondary)
                .fixedSize(horizontal: false, vertical: true)
            }
            .padding(20)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .scrollEdgeEffectStyle(.hard, for: .top)
    }
}
