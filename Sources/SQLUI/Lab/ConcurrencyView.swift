import Observation
import SQLCore
import LearnCore
import LearnUI
import SwiftUI

/// The concurrency lab: two live sessions on the store database, side by side on a timeline, with
/// the contested row's physical versions.
struct ConcurrencyView: View {
    @Environment(CourseModel.self) private var app
    @Environment(\.textScale) private var scale
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// The script brings the current step into view until someone scrolls by hand; the next Step or
    /// Play resumes following.
    @State private var follows = true

    var body: some View {
        ScrollViewReader { proxy in
            page(PageScroll(proxy: proxy, animation: reduceMotion ? nil : .smooth))
        }
    }

    private func page(_ pageScroll: PageScroll) -> some View {
        let lab = app.concurrencyLab
        return ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                header(lab)
                if lab.mode == .free {
                    LabColumns(splitsAt: 680 * max(scale, 1), spacing: 14) {
                        FreeSessionCard(lab: lab, side: .a)
                        FreeSessionCard(lab: lab, side: .b).inTrailingColumn()
                    }
                    .disabled(!app.db.isReady)
                }
                // Below the editors: above them, it pushed COMMIT away just as the learner was
                // about to press it.
                ConcurrencyBanner(lab: lab)
                LabColumns(leading: 0.66, splitsAt: 1180) {
                    ConcurrencyTimeline(lab: lab) { show(lab, pageScroll) }
                    ConcurrencyStatePanel(lab: lab).inTrailingColumn()
                }
            }
            .padding(.horizontal, 28)
            .padding(.top, 20)
            .padding(.bottom, 24)
            .frame(maxWidth: Theme.labMaxWidth, alignment: .leading)
            .frame(maxWidth: .infinity)
            .id(Self.pageID)
        }
        .onScrollPhaseChange { _, phase in
            if phase == .tracking || phase == .interacting { follows = false }
        }
        .onChange(of: lab.playing) { _, playing in
            if playing { follows = true }
        }
        .onChange(of: lab.cursor) {
            if !lab.playing { follows = true }
            show(lab, pageScroll)
        }
        // Another script, another level or the same one from the start: reading begins at the title.
        .onChange(of: lab.restarts) {
            follows = true
            pageScroll.open(Self.pageID)
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            VStack(spacing: 0) {
                Divider().overlay(Theme.hairline)
                HStack {
                    Spacer()
                    ConcurrencyControls(lab: lab)
                }
                .padding(.horizontal, 28)
                .padding(.vertical, 10)
                .frame(maxWidth: Theme.labMaxWidth)
                .frame(maxWidth: .infinity)
                .background(.bar)
            }
            .disabled(!app.db.isReady)
        }
        .onAppear { lab.bind(app.db) }
        .onDisappear { lab.leave() }
        .onChange(of: app.db.generation) { lab.reset(restore: false) }
        .motionSafeAnimation(.smooth, value: lab.mode)
    }

    private static let pageID = "concorrencia"

    /// In free mode the editors are at the top, and that's where the learner is.
    private func show(_ lab: ConcurrencyLab, _ pageScroll: PageScroll) {
        guard follows, lab.mode == .scenario, lab.cursor > 0 else { return }
        pageScroll.reveal(ConcurrencyTimeline.markID(lab.cursor - 1))
    }

    private func header(_ lab: ConcurrencyLab) -> some View {
        let lang = app.language
        @Bindable var lab = lab
        return VStack(alignment: .leading, spacing: 12) {
            ScreenHeader(
                title: lab.mode == .scenario ? lab.scenario.title : lab.free.title,
                subtitle: lab.mode == .scenario ? lab.scenario.summary : lab.free.summary
            ) {
                Picker(lang.t("Mode", "Modo"), selection: $lab.mode) {
                    ForEach(ConcurrencyLab.Mode.allCases, id: \.self) { Text($0.label(for: lang)).tag($0) }
                }
                .pickerStyle(.segmented)
                .figureControls()
                .labelsHidden()
                .fixedSize()
            }
            // The two pickers don't fit side by side at the window's minimum width.
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 12) { pickers(lab) }
                VStack(alignment: .leading, spacing: 8) { pickers(lab) }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .figureControls()
        }
    }

    @ViewBuilder private func pickers(_ lab: ConcurrencyLab) -> some View {
        let lang = app.language
        @Bindable var lab = lab
        if lab.mode == .scenario {
            Picker(lang.t("Scenario", "Roteiro"), selection: $lab.scenario) {
                ForEach(lab.scenarios) { Text($0.title).tag($0) }
            }
            .pickerStyle(.menu)
            .labelsHidden()
            .fixedSize()
        }
        Picker(lang.t("Isolation", "Isolamento"), selection: $lab.isolation) {
            ForEach(ConcurrencyLab.Isolation.allCases, id: \.self) { Text($0.displayName).tag($0) }
        }
        .pickerStyle(.segmented)
        .labelsHidden()
        .fixedSize()
        .help(lab.mode == .scenario
              ? lang.t("Isolation level used in scenario BEGIN statements", "Nível usado no BEGIN dos roteiros")
              : lang.t("Isolation level used by the BEGIN button", "Nível usado pelo botão BEGIN"))
    }
}

/// Step, Play and Restart, in the screen's bottom bar.
struct ConcurrencyControls: View {
    @Environment(\.appLanguage) private var lang
    let lab: ConcurrencyLab

    var body: some View {
        HStack(spacing: 8) {
            Button { lab.reset() } label: {
                Label(lang.t("Restart", "Recomeçar"), systemImage: "arrow.counterclockwise")
            }
            .buttonStyle(.bordered)
            .help(lab.mode == .scenario
                  ? lang.t("Rolls back both transactions, restores original values, and closes connections", "Desfaz as duas transações, devolve os valores originais e fecha as conexões")
                  : lang.t("Rolls back open transactions and closes connections. What was committed stays.", "Desfaz as transações abertas e fecha as conexões. O que foi confirmado fica."))
            if lab.mode == .scenario {
                Button { lab.step() } label: {
                    Label {
                        HStack(spacing: 6) {
                            Text(lang.t("Step", "Passo"))
                            KeyHint(keys: "⌘↩")
                        }
                    } icon: {
                        Image(systemName: "forward.frame.fill")
                    }
                }
                .buttonStyle(.bordered)
                .disabled(!lab.canStep || lab.playing)
                .keyboardShortcut(.return, modifiers: .command)
                Button { lab.togglePlay() } label: {
                    Label(lab.playing ? lang.t("Pause", "Pausar") : lang.t("Play", "Reproduzir"), systemImage: lab.playing ? "pause.fill" : "play.fill")
                }
                .buttonStyle(.borderedProminent)
                .tint(Theme.accent)
                .disabled(!lab.playing && lab.cursor >= lab.entries.count)
            }
        }
        .figureControls()
    }
}

/// The notice about who is blocked, as in the prototype, or about a problem with the connections.
private struct ConcurrencyBanner: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    let lab: ConcurrencyLab

    var body: some View {
        if let problem = lab.problem {
            ErrorBox(title: lang.t("Lab stopped", "O laboratório parou"), message: problem)
        } else if let entry = lab.entries.first(where: \.isWaiting), case .waiting(let blockers) = entry.state {
            HStack(spacing: 12) {
                Image(systemName: "lock.fill")
                    .font(Theme.scaled(11, scale: scale, maxFactor: 1.35, weight: .semibold))
                    .foregroundStyle(Theme.link)
                    .frame(width: 24 * min(max(scale, 1), 1.35), height: 24 * min(max(scale, 1), 1.35))
                    .overlay(Circle().strokeBorder(Theme.link, lineWidth: 1.5))
                VStack(alignment: .leading, spacing: 3) {
                    Text(lang.t("Session \(entry.side.rawValue) blocked at t\(entry.id + 1)", "Sessão \(entry.side.rawValue) bloqueada em t\(entry.id + 1)"))
                        .font(Theme.scaled(13, scale: scale, weight: .bold))
                    Text(detail(entry.side, blockers))
                        .font(Theme.scaled(12, scale: scale))
                        .foregroundStyle(Theme.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 12)
                ConcurrencyLocksButton(lab: lab)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .background(Theme.link.opacity(0.07), in: RoundedRectangle(cornerRadius: Theme.innerRadius, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: Theme.innerRadius, style: .continuous).strokeBorder(Theme.link.opacity(0.25)))
            .transition(.opacity)
        }
    }

    private func detail(_ side: ConcurrencyLab.Side, _ blockers: [Int32]) -> String {
        let names = blockers.map { pid in
            lab.side(ofPID: pid).map { lang.t("session \($0.rawValue) (pid \(pid))", "a sessão \($0.rawValue) (pid \(pid))") }
                ?? lang.t("another connection (pid \(pid))", "outra conexão (pid \(pid))")
        }
        guard !names.isEmpty else { return lang.t("It is waiting for a lock held by another transaction.", "Ela espera um lock que outra transação segura.") }
        let table = lab.watch.table
        let joined = names.joined(separator: lang.t(" and ", " e "))
        return lang.t(
            "It is waiting for a lock held by \(joined) on \(table), until that transaction ends. pg_blocking_pids identifies the blocker.",
            "Ela espera o lock que \(joined) segura em \(table), até a transação de lá terminar. pg_blocking_pids diz quem é."
        )
    }
}

/// "View pg_locks": opens both sessions' locks in a popover, read on the spot.
struct ConcurrencyLocksButton: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    let lab: ConcurrencyLab
    @State private var open = false
    @State private var result: Result<PGResult, PGError>?

    var body: some View {
        Group {
            if lab.pids.isEmpty {
                Label(lang.t("pg_locks", "pg_locks"), systemImage: "lock.doc")
                    .font(Theme.scaled(11, scale: scale, maxFactor: 1.35))
                    .foregroundStyle(Theme.secondary)
                    .help(lang.t("Available after the first step", "Disponível depois do primeiro passo"))
            } else {
                Button {
                    result = nil
                    open = true
                } label: {
                    Label(lang.t("View pg_locks", "Ver pg_locks"), systemImage: "arrow.up.right")
                        .labelStyle(TrailingIconLabel())
                        .font(Theme.scaled(11, scale: scale, maxFactor: 1.35, weight: .semibold))
                }
                .buttonStyle(.bordered)
                .figureControls()
                .help(lang.t("Locks currently requested or held by sessions A and B", "Os locks que as sessões A e B pediram ou seguram agora"))
            }
        }
        .popover(isPresented: $open, arrowEdge: .bottom) {
            VStack(alignment: .leading, spacing: 10) {
                LabelText(lang.t("pg_locks · sessions A and B", "pg_locks · sessões A e B"))
                switch result {
                case nil:
                    ProgressView().controlSize(.small)
                case .success(let r) where r.rows.isEmpty:
                    Text(lang.t("No locks: neither session has a transaction open.", "Nenhum lock: nenhuma das duas sessões tem transação aberta."))
                        .font(.system(size: 13))
                        .fixedSize(horizontal: false, vertical: true)
                case .success(let r):
                    ResultGrid(result: r, maxHeight: 360)
                case .failure(let e):
                    ErrorBox(error: e)
                }
                Text(lang.t(
                    "granted = false means the session is waiting in the queue. transactionid is the lock every transaction holds on its own xid: waiting on a modified row waits on it.",
                    "granted = false é quem está na fila. transactionid é o lock que cada transação segura no próprio xid: quem espera uma linha alterada espera por ele."
                ))
                    .font(.system(size: 12))
                    .foregroundStyle(Theme.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(16)
            .frame(minWidth: 560, maxWidth: 760, alignment: .leading)
            .task { result = await lab.fetchLocks() }
        }
    }
}

private struct TrailingIconLabel: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: 4) {
            configuration.title
            configuration.icon.font(.system(size: 10, weight: .bold))
        }
    }
}

/// One editor per session in free mode, with BEGIN/COMMIT/ROLLBACK by hand.
private struct FreeSessionCard: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @Environment(\.pane) private var pane
    @AppStorage(SettingsKey.vimMode) private var vimMode = false
    let lab: ConcurrencyLab
    let side: ConcurrencyLab.Side

    var body: some View {
        let text = Binding(get: { lab.freeSQL[side] ?? "" }, set: { lab.freeSQL[side] = $0 })
        Card(padding: 14) {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    LabelText(lang.t("Session \(side.rawValue)", "Sessão \(side.rawValue)"), color: side.tint)
                    Spacer()
                    SessionStatePill(lab: lab, side: side)
                }
                CodeEditor(text: text, language: .sql, palette: CodePalette.editor, lineNumbers: false, fontSize: 12, sharesPage: true,
                           name: lang.t("Session \(side.rawValue)", "Sessão \(side.rawValue)")) {
                    lab.run(side, text.wrappedValue)
                }
                    .frame(height: pane.height(0.14, atLeast: 92 * scale, upTo: 180 * scale) + (vimMode ? CodeEditor.vimBarHeight(fontSize: 12 * scale) : 0))
                    .editorFrame()
                HStack {
                    HStack(spacing: 6) {
                        Button("BEGIN") { lab.begin(side) }
                            .help("BEGIN ISOLATION LEVEL \(lab.isolation.rawValue)")
                        Button("COMMIT") { lab.run(side, "COMMIT;") }
                        Button("ROLLBACK") { lab.run(side, "ROLLBACK;") }
                    }
                    .buttonStyle(.bordered)
                    Spacer()
                    Button { lab.run(side, text.wrappedValue) } label: {
                        Label {
                            HStack(spacing: 6) {
                                Text(lang.t("Run", "Executar"))
                                KeyHint(keys: "⌘↩")
                            }
                        } icon: {
                            Image(systemName: "play.fill")
                        }
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(Theme.accent)
                }
                .figureControls()
                .font(Theme.scaled(11, scale: scale, maxFactor: 1.35, weight: .semibold, design: .monospaced))
                .disabled(lab.isBusy(side))
            }
        }
    }
}

/// Where the session stands.
struct SessionStatePill: View {
    @Environment(\.appLanguage) private var lang
    let lab: ConcurrencyLab
    let side: ConcurrencyLab.Side

    var body: some View {
        if let state = describe() {
            Pill(text: state.0, color: state.1)
        }
    }

    private func describe() -> (String, Color)? {
        if let i = lab.running[side] {
            return lab.entries[i].isWaiting ? (lang.t("waiting for lock", "esperando lock"), Theme.warn) : (lang.t("running", "executando"), Theme.link)
        }
        switch lab.states[side] {
        case "idle": return (lang.t("idle", "fora de transação"), Theme.secondary)
        case "idle in transaction": return (lang.t("in transaction", "em transação"), Theme.link)
        case "idle in transaction (aborted)": return (lang.t("aborted transaction", "transação abortada"), Theme.fail)
        case ConcurrencyLab.closed: return (lang.t("connection closed", "conexão encerrada"), Theme.fail)
        case nil: return lab.pids.isEmpty ? nil : (lang.t("connected", "conectada"), Theme.secondary)
        case let state?: return (state, Theme.secondary)
        }
    }
}

extension ConcurrencyLab.Side {
    var tint: Color { self == .a ? TokenPalette.identifier : TokenPalette.keyword }
}

extension ConcurrencyLab.Isolation {
    /// Readable label in the interface (the SQL keeps using `rawValue`).
    var displayName: String {
        switch self {
        case .readCommitted: "Read committed"
        case .repeatableRead: "Repeatable read"
        case .serializable: "Serializable"
        }
    }
}

/// The right-hand panel: script, isolation with what to expect from each level, and the explanation.
struct ConcurrencyInspector: View {
    @Environment(CourseModel.self) private var app
    @Environment(Navigator.self) private var nav
    @Environment(\.textScale) private var scale

    var body: some View {
        let lang = app.language
        @Bindable var lab = app.concurrencyLab
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                VStack(alignment: .leading, spacing: 4) {
                    LabelText(lang.t("Lab", "Laboratório"), color: Catalog.lab)
                    Text(lang.t("Concurrency lab", "Lab de concorrência"))
                        .font(Theme.panelTitle(scale))
                        .accessibilityAddTraits(.isHeader)
                        .foregroundStyle(Theme.text)
                }
                if lab.mode == .scenario {
                    section(lang.t("Scenario", "Roteiro")) {
                        VStack(alignment: .leading, spacing: 4) {
                            ForEach(lab.scenarios) { s in
                                ScenarioRow(scenario: s, selected: s == lab.scenario) { lab.scenario = s }
                            }
                        }
                    }
                    Text(progress(lab))
                        .font(Theme.scaled(12, scale: scale))
                        .foregroundStyle(Theme.secondary)
                }

                section(lang.t("Isolation", "Isolamento")) {
                    VStack(alignment: .leading, spacing: 6) {
                        ForEach(ConcurrencyLab.Isolation.allCases, id: \.self) { level in
                            IsolationRow(
                                level: level,
                                outcome: (lab.mode == .scenario ? lab.scenario.outcomes : lab.free.outcomes)[level],
                                selected: level == lab.isolation
                            ) { lab.isolation = level }
                        }
                    }
                }

                if lab.mode == .scenario {
                    section(lang.t("What happens", "O que acontece")) {
                        GuideText(html: lab.scenario.explanation, size: 14)
                    }
                    if let chapter = app.guide.chapter(id: lab.scenario.chapter) {
                        Button { nav.go(.chapter(chapter.id)) } label: {
                            Text(lang.t("Read chapter: \(chapter.title)", "Ler o capítulo \(chapter.title)")).multilineTextAlignment(.leading)
                        }
                        .buttonStyle(.link)
                        .font(Theme.scaled(13, scale: scale))
                    }
                    Text(lang.t(
                        "Each scenario runs in real transactions against the store database. When it finishes or restarts, modified values are restored.",
                        "Cada roteiro roda em transações de verdade no banco store. Ao terminar, ou ao recomeçar, os valores alterados voltam ao original."
                    ))
                        .font(Theme.scaled(12, scale: scale))
                        .foregroundStyle(Theme.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                } else {
                    section(lang.t("How to use", "Como usar")) {
                        GuideText(html: lab.free.help, size: 14)
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(20)
        }
        .scrollEdgeEffectStyle(.hard, for: .top)
        .onAppear { lab.bind(app.db) }
    }

    private func progress(_ lab: ConcurrencyLab) -> String {
        let lang = app.language
        if lab.isFinished { return lang.t("Scenario finished. Switch isolation level and replay.", "Roteiro concluído. Troque o isolamento e reproduza de novo.") }
        if lab.cursor == 0 { return lang.t("\(lab.entries.count) steps. Step advances one at a time.", "\(lab.entries.count) passos. Passo avança um de cada vez.") }
        return lang.t("Step t\(lab.cursor) of t\(lab.entries.count).", "Passo t\(lab.cursor) de t\(lab.entries.count).")
    }

    private func section<C: View>(_ title: String, @ViewBuilder _ content: () -> C) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            LabelText(title)
            content()
        }
    }
}

private struct ScenarioRow: View {
    @Environment(\.textScale) private var scale
    let scenario: ConcurrencyScenario
    let selected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 2) {
                Text(scenario.title)
                    .font(.system(size: 13 * scale, weight: .semibold))
                    .foregroundStyle(selected ? Theme.text : Theme.prose)
                Text(scenario.summary)
                    .font(.system(size: 12 * scale))
                    .foregroundStyle(Theme.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 7)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(selected ? Theme.selection : .clear, in: RoundedRectangle(cornerRadius: Theme.innerRadius, style: .continuous))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

private struct IsolationRow: View {
    @Environment(\.textScale) private var scale
    let level: ConcurrencyLab.Isolation
    let outcome: String?
    let selected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Image(systemName: selected ? "largecircle.fill.circle" : "circle")
                    .font(.system(size: 12 * scale))
                    .foregroundStyle(selected ? Theme.link : Theme.secondary)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 3) {
                    Text(level.displayName)
                        .font(Theme.scaled(12, scale: scale, weight: .semibold))
                        .foregroundStyle(selected ? Theme.text : Theme.secondary)
                    if let outcome {
                        Text(outcome)
                            .font(Theme.scaled(13, scale: scale))
                            .foregroundStyle(selected ? Theme.prose : Theme.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(selected ? Theme.selection : .clear, in: RoundedRectangle(cornerRadius: Theme.innerRadius, style: .continuous))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}
