import SQLCore
import LearnCore
import LearnUI
import SwiftUI

/// A linha do tempo das duas sessões, um comando por linha.
struct ConcurrencyTimeline: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    let lab: ConcurrencyLab
    /// O passo atual mudou de altura: o resultado, a espera ou o erro chegou.
    var currentGrew: () -> Void = {}
    @State private var width: CGFloat = 800

    /// Lado a lado, cada sessão teria menos que uma linha de SQL: os passos ficam um embaixo do
    /// outro, com o nome da sessão em cada um.
    private var stacked: Bool { width < 600 * min(max(scale, 1), 1.35) }

    var body: some View {
        Card(padding: 18) {
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    LabelText(lang.t("Timeline", "Linha do tempo"))
                    Spacer()
                    if lab.mode == .scenario { LabelText(lab.isolation.rawValue) }
                }
                if stacked {
                    // Lado a lado, os nomes pareceriam títulos de duas colunas que aqui não existem.
                    VStack(alignment: .leading, spacing: 6) {
                        sessionHeader(.a)
                        sessionHeader(.b)
                    }
                } else {
                    HStack(alignment: .top, spacing: 12) {
                        sessionHeader(.a)
                        Color.clear.frame(width: Self.badgeWidth, height: 1)
                        sessionHeader(.b)
                    }
                }
                if lab.entries.isEmpty {
                    EmptyState(
                        symbol: "arrow.triangle.branch",
                        title: lang.t("Nothing has run yet", "Nada rodou ainda"),
                        message: lang.t("Run a statement in either session: each one becomes a step here.", "Execute um comando em uma das sessões: cada um vira um passo aqui.")
                    )
                }
                VStack(spacing: 8) {
                    ForEach(lab.entries) { entry in
                        HStack(alignment: .center, spacing: 12) {
                            if stacked {
                                VStack(spacing: 4) {
                                    badge(entry)
                                    LabelText(entry.side.rawValue, color: entry.side.tint)
                                }
                                .accessibilityElement(children: .combine)
                                cell(entry, entry.side)
                            } else {
                                cell(entry, .a)
                                badge(entry)
                                cell(entry, .b)
                            }
                        }
                        .opacity(entry.isPending ? 0.7 : 1)
                        .background { mark(entry) }
                        if lab.departures.contains(entry.id) {
                            Label(lang.t("You left this screen here: the connections were closed, and anything without a COMMIT was rolled back.",
                                         "Você saiu desta tela aqui: as conexões foram fechadas, e o que não tinha COMMIT foi desfeito."),
                                  systemImage: "arrow.uturn.backward")
                                .font(Theme.scaled(12, scale: scale, maxFactor: 1.35))
                                .foregroundStyle(Theme.secondary)
                                .fixedSize(horizontal: false, vertical: true)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(.vertical, 4)
                        }
                    }
                }
                .motionSafeAnimation(.smooth, value: lab.entries.count)
            }
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
        }
    }

    private static let badgeWidth: CGFloat = 34

    static func markID(_ step: Int) -> String { "concorrencia/t\(step + 1)" }

    /// O alvo da rolagem: o passo, com uma folga até a borda.
    private func mark(_ entry: ConcurrencyLab.Entry) -> some View {
        Color.clear
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { _ in
                if entry.id == lab.cursor - 1 { currentGrew() }
            }
            .id(Self.markID(entry.id))
            .padding(.vertical, -14)
            .accessibilityHidden(true)
    }

    /// Na janela estreita o nome com o xid e o estado não cabem lado a lado: o estado desce.
    private func sessionHeader(_ side: ConcurrencyLab.Side) -> some View {
        let title = LabelText(lang.t("Session \(side.rawValue)", "Sessão \(side.rawValue)") + (lab.currentXID(side).map { " · xid \($0)" } ?? ""), color: side.tint)
        return ViewThatFits(in: .horizontal) {
            HStack(spacing: 8) {
                title.fixedSize()
                Spacer(minLength: 4)
                SessionStatePill(lab: lab, side: side).fixedSize()
            }
            VStack(alignment: .leading, spacing: 6) {
                title
                SessionStatePill(lab: lab, side: side).fixedSize()
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder private func cell(_ entry: ConcurrencyLab.Entry, _ side: ConcurrencyLab.Side) -> some View {
        if entry.side == side {
            StepCell(entry: entry, expectErrors: lab.mode == .scenario)
                .frame(maxWidth: .infinity)
        } else {
            Color.clear.frame(maxWidth: .infinity, maxHeight: 1)
        }
    }

    private func badge(_ entry: ConcurrencyLab.Entry) -> some View {
        let current = entry.id == lab.cursor - 1
        return Text("t\(entry.id + 1)")
            .font(Theme.scaled(11, scale: scale, maxFactor: 1.35, weight: .bold, design: .monospaced))
            .foregroundStyle(current ? .white : Theme.secondary)
            .frame(width: Self.badgeWidth, height: 22)
            .background(current ? Theme.accent : Theme.track, in: Capsule())
    }
}

/// As versões da linha disputada e o resumo (passo, xids, locks), ao lado da linha do tempo na
/// janela larga e embaixo dela nas outras.
struct ConcurrencyStatePanel: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    let lab: ConcurrencyLab

    var body: some View {
        Card(padding: 18) {
            VStack(alignment: .leading, spacing: 14) {
                ConcurrencyVersions(lab: lab)
                Divider()
                ViewThatFits(in: .horizontal) {
                    HStack(alignment: .bottom, spacing: 16) {
                        stats
                        Spacer(minLength: 8)
                        ConcurrencyLocksButton(lab: lab)
                    }
                    VStack(alignment: .leading, spacing: 12) {
                        ViewThatFits(in: .horizontal) {
                            HStack(alignment: .bottom, spacing: 16) { stats }
                            FlowLayout(spacing: 16) { stats }
                        }
                        ConcurrencyLocksButton(lab: lab)
                    }
                }
            }
        }
    }

    @ViewBuilder private var stats: some View {
        stat(lang.t("Step", "Passo"), stepText)
        separator
        stat("xid A", lab.currentXID(.a) ?? "—")
        separator
        stat("xid B", lab.currentXID(.b) ?? "—")
        separator
        stat("Locks", lab.waitingLocks == 0 ? lang.t("none waiting", "nenhum em espera") : lang.t("\(lab.waitingLocks) waiting", "\(lab.waitingLocks) em espera"),
             color: lab.waitingLocks == 0 ? Theme.text : Theme.warn)
    }

    private var stepText: String {
        if lab.mode == .free { return lab.cursor == 0 ? "—" : "t\(lab.cursor)" }
        return lab.cursor == 0
            ? lang.t("ready · \(lab.entries.count) steps", "pronto · \(lab.entries.count) passos")
            : lang.t("t\(lab.cursor) of t\(lab.entries.count)", "t\(lab.cursor) de t\(lab.entries.count)")
    }

    private var separator: some View {
        Rectangle().fill(Theme.hairline).frame(width: 1, height: 30)
    }

    private func stat(_ label: String, _ value: String, color: Color = Theme.text) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            LabelText(label)
            Text(value)
                .font(Theme.scaled(14, scale: scale, maxFactor: 1.35, weight: .bold))
                .foregroundStyle(color)
                .monospacedDigit()
                .lineLimit(1)
                .contentTransition(.numericText())
        }
        .fixedSize()
    }
}

/// Um comando de uma sessão na linha do tempo, com o resultado ou a espera.
private struct StepCell: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    let entry: ConcurrencyLab.Entry
    let expectErrors: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            // O estado fica na linha do SQL, ou na da nota quando ali não cabe: assim o passo quase
            // não cresce ao terminar.
            ViewThatFits(in: .horizontal) {
                VStack(alignment: .leading, spacing: 8) {
                    HStack(alignment: .top, spacing: 10) {
                        sql
                        Spacer(minLength: 0)
                        status
                    }
                    // Sem largura ideal: só o SQL e o estado decidem se cabem lado a lado.
                    note.frame(idealWidth: 0, maxWidth: .infinity, alignment: .leading)
                }
                VStack(alignment: .leading, spacing: 8) {
                    sql
                    HStack(alignment: .top, spacing: 10) {
                        note
                        Spacer(minLength: 0)
                        status
                    }
                }
            }
            ForEach(Array(entry.notices.enumerated()), id: \.offset) { _, notice in
                Text(notice)
                    .font(Theme.scaled(12, scale: scale, maxFactor: 1.35, design: .monospaced))
                    .foregroundStyle(Theme.warn)
                    .textSelection(.enabled)
                    .fixedSize(horizontal: false, vertical: true)
            }
            ForEach(Array(shown.enumerated()), id: \.offset) { _, result in
                ResultGrid(result: result, maxRows: 5, maxHeight: 120)
            }
            ServerChangeNote(kinds: entry.serverChanges)
            if case .failed(let error) = entry.state {
                ErrorBox(error: error, expected: expectErrors && Self.expectedCodes.contains(error.code ?? ""))
            }
        }
        .well()
        .overlay(
            RoundedRectangle(cornerRadius: Theme.innerRadius, style: .continuous)
                .strokeBorder(entry.isWaiting ? Theme.warn : Theme.hairline, lineWidth: entry.isWaiting ? 1.2 : 1)
        )
        .motionSafeAnimation(.smooth, value: entry.isWaiting)
    }

    private var shown: [PGResult] {
        switch entry.state {
        case .done(let results): results.filter(\.hasRows)
        case .failed: entry.beforeError.filter(\.hasRows)
        default: []
        }
    }

    private static let expectedCodes: Set<String> = ["40001", "40P01"]

    @ViewBuilder private var note: some View {
        if let note = entry.note {
            Text(note)
                .font(Theme.scaled(12, scale: scale, maxFactor: 1.35))
                .foregroundStyle(Theme.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var sql: some View {
        Text(CodePalette.attributed(entry.sql, size: 12 * min(scale, 1.35)))
            .textSelection(.enabled)
            .fixedSize(horizontal: false, vertical: true)
    }

    @ViewBuilder private var status: some View {
        switch entry.state {
        case .pending:
            EmptyView()
        case .running:
            HStack(spacing: 6) {
                ProgressView().controlSize(.mini)
                Text(lang.t("running…", "executando…"))
                    .font(Theme.scaled(11, scale: scale, maxFactor: 1.35, weight: .semibold))
                    .foregroundStyle(Theme.secondary)
            }
        case .waiting:
            Pill(text: lang.t("waiting for lock…", "aguardando lock…"), color: Theme.warn, symbol: "lock.fill")
        case .done(let results):
            if SQLText.leadingWords(entry.sql, count: 1).hasPrefix("COMMIT"), results.first?.command == "ROLLBACK" {
                Pill(text: lang.t("ROLLBACK · transaction had already failed", "ROLLBACK · a transação já tinha falhado"), color: Theme.warn, symbol: "arrow.uturn.backward")
            } else {
                Pill(text: unblocked + commands(results), color: Theme.pass, symbol: entry.waited ? "lock.open.fill" : nil)
            }
        case .failed(let error):
            Pill(text: unblocked + lang.t("error ", "erro ") + (error.code ?? ""), color: Theme.fail, symbol: "xmark")
        }
    }

    private func commands(_ results: [PGResult]) -> String {
        let all = results.map(\.command).filter { !$0.isEmpty }
        return switch all.count {
        case 0: "ok"
        case 1...3: all.joined(separator: " · ")
        default: lang.t("\(all.count) statements", "\(all.count) comandos")
        }
    }

    private var unblocked: String { entry.waited ? lang.t("unblocked · ", "desbloqueada · ") : "" }
}

/// As tuplas da linha observada: cada UPDATE deixa a versão antiga e grava uma nova.
private struct ConcurrencyVersions: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @Bindable var lab: ConcurrencyLab

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                LabelText(lang.t("Row versions · ", "Versões da linha · ") + lab.watch.title(language: lang), lines: 3)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer()
                if lab.mode == .free {
                    Stepper(value: $lab.freeRowID, in: 1...999) {
                        Text(lang.t("product \(lab.freeRowID)", "produto \(lab.freeRowID)")).font(Theme.scaled(11, scale: scale, maxFactor: 1.35)).monospacedDigit()
                    }
                    .figureControls()
                    .fixedSize()
                }
                Text(lab.usesPageInspect ? "pageinspect" : "ctid, xmin, xmax")
                    .font(Theme.scaled(11, scale: scale, maxFactor: 1.35, design: .monospaced))
                    .foregroundStyle(Theme.secondary)
                    .fixedSize()
                    .help(lab.usesPageInspect
                          ? lang.t("Tuples read directly from table pages, including ones no session can see", "Tuplas lidas direto das páginas da tabela, inclusive as que nenhuma sessão enxerga")
                          : lang.t("Without pageinspect: only versions visible to each session and the observer", "Sem pageinspect: só as versões que cada sessão e o observador enxergam"))
            }
            if lab.versions.isEmpty {
                Text(lang.t("Tuples appear here after the first step.", "As tuplas aparecem aqui depois do primeiro passo."))
                    .font(Theme.scaled(12, scale: scale, maxFactor: 1.35))
                    .foregroundStyle(Theme.secondary)
            } else {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 220 * min(max(scale, 1), 1.35)), spacing: 10, alignment: .top)], alignment: .leading, spacing: 10) {
                    ForEach(lab.versions) { version in
                        VersionBox(version: version, lab: lab)
                    }
                }
                .motionSafeAnimation(.smooth, value: lab.versions)
            }
            if !lab.unasked.isEmpty {
                Text(unaskedNote)
                    .font(Theme.scaled(12, scale: scale, maxFactor: 1.35))
                    .foregroundStyle(Theme.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if let note = lab.restoredNote {
                Label(note, systemImage: "arrow.uturn.backward")
                    .font(Theme.scaled(12, scale: scale, maxFactor: 1.35))
                    .foregroundStyle(Theme.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private var unaskedNote: String {
        let who = lab.unasked.map(\.rawValue)
        let names = who.count == 1
            ? lang.t("Session \(who[0]) is in a SERIALIZABLE transaction", "A sessão \(who[0]) está numa transação SERIALIZABLE")
            : lang.t("Both sessions are in SERIALIZABLE transactions", "As duas sessões estão em transações SERIALIZABLE")
        return names + lang.t(", and this panel does not ask what a transaction like that sees: the read would become part of it and could change which one fails. It sees the snapshot taken by its first statement, as in REPEATABLE READ.",
                              ", e este painel não pergunta o que uma transação assim vê: a leitura passaria a fazer parte dela e poderia mudar qual das duas falha. Ela vê a foto tirada no primeiro comando, como em REPEATABLE READ.")
    }
}

private struct VersionBox: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    let version: ConcurrencyLab.Version
    let lab: ConcurrencyLab

    var body: some View {
        let (label, color) = describe()
        VStack(alignment: .leading, spacing: 7) {
            HStack(spacing: 8) {
                Text("ctid \(version.ctid)").font(Theme.scaled(13, scale: scale, maxFactor: 1.35, weight: .bold, design: .monospaced))
                if lab.watch.ids.count > 1 {
                    Text("id \(version.rowID)").font(Theme.scaled(11, scale: scale, maxFactor: 1.35, design: .monospaced)).foregroundStyle(Theme.secondary)
                }
            }
            Text("xmin \(version.xmin) · xmax \(version.xmax) · \(lab.watch.column) \(version.value ?? "NULL")")
                .font(Theme.scaled(11, scale: scale, maxFactor: 1.35, design: .monospaced))
                .foregroundStyle(Theme.secondary)
                .textSelection(.enabled)
            HStack(spacing: 6) {
                Pill(text: label, color: color)
                ForEach(ConcurrencyLab.Side.allCases.filter { version.seenBy.contains($0) }, id: \.self) { side in
                    Pill(text: lang.t("\(side.rawValue) sees", "\(side.rawValue) vê"), color: side.tint, symbol: "eye")
                }
            }
        }
        .well()
    }

    private func who(_ xid: String) -> String {
        lab.owner(ofXID: xid)?.rawValue ?? "xid \(xid)"
    }

    private func describe() -> (String, Color) {
        switch version.xminStatus {
        case "aborted": return (lang.t("discarded · \(who(version.xmin)) ROLLBACK", "descartada · ROLLBACK de \(who(version.xmin))"), Theme.secondary)
        case "in progress": return (lang.t("new · only \(who(version.xmin)) sees, uncommitted", "nova · só \(who(version.xmin)) vê, sem COMMIT"), Theme.warn)
        default: break
        }
        switch (version.xmaxKind, version.xmaxStatus) {
        case ("update", "in progress"): return (lang.t("\(who(version.xmax)) is updating", "\(who(version.xmax)) está substituindo"), Theme.warn)
        case ("update", "committed"): return (lang.t("dead · replaced by \(who(version.xmax))", "morta · substituída por \(who(version.xmax))"), Theme.secondary)
        case ("lock", "in progress"): return (lang.t("locked by \(who(version.xmax))", "travada por \(who(version.xmax))"), Theme.warn)
        case ("multi", _): return (lang.t("locked by multiple transactions", "travada por várias transações"), Theme.warn)
        default: return (lang.t("current version", "versão atual"), Theme.pass)
        }
    }
}
