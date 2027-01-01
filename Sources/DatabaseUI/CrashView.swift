import DatabaseCore
import LearnCore
import LearnUI
import PieceUI
import SwiftUI

/// Power failure: the script and each disk operation it did on the left; on the right, what is left
/// when the power goes out at the chosen point.
struct CrashView: View {
    @Environment(CrashLab.self) private var crash
    @Environment(PocketLab.self) private var lab
    @Environment(\.appLanguage) private var lang

    var body: some View {
        GeometryReader { geo in
            let wide = min(geo.size.width, Theme.labMaxWidth) - 48 >= 780
            VStack(alignment: .leading, spacing: 14) {
                ScreenHeader(
                    title: lang.t("Power Failure", "Queda de energia"),
                    subtitle: lang.t(
                        "A script runs while the disk notes every write and sync. Cut the power anywhere and see what is left.",
                        "Um roteiro roda enquanto o disco anota cada gravação e cada sync. Corte a energia em qualquer ponto e veja o que sobra."
                    ),
                    stacksBelow: 760
                ) { CrashControls() }
                Notices(showCheck: false)
                if wide {
                    HStack(alignment: .top, spacing: 14) {
                        ScriptPanel().frame(maxHeight: .infinity)
                        ScrollView { ResultPanel() }
                            .scrollBounceBehavior(.basedOnSize)
                            .frame(width: min(max(geo.size.width * 0.38, Theme.crashResultMin), 520))
                    }
                    .frame(maxHeight: .infinity)
                } else {
                    ScrollView {
                        VStack(spacing: 14) {
                            ResultPanel()
                            ScriptPanel().frame(height: max(geo.size.height * 0.7, 380))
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
        .task(id: "\(lab.generation)-\(lab.language.rawValue)") { await crash.sync() }
    }
}

private struct CrashControls: View {
    @Environment(CrashLab.self) private var crash
    @Environment(\.appLanguage) private var lang
    @Environment(\.headerIsStacked) private var stacked

    var body: some View {
        @Bindable var crash = crash
        // On a single line; otherwise the pieces on one line and the script with the mode on
        // another; otherwise one on each.
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 8) {
                PiecesPicker()
                script($crash.scenario, $crash.mode)
            }
            VStack(alignment: stacked ? .leading : .trailing, spacing: 6) {
                PiecesPicker()
                HStack(spacing: 8) { script($crash.scenario, $crash.mode) }
            }
            VStack(alignment: stacked ? .leading : .trailing, spacing: 6) {
                PiecesPicker()
                script($crash.scenario, $crash.mode)
            }
        }
        .figureControls(from: stacked ? .small : .regular, rebuilt: true)
        .disabled(crash.busy || crash.runningAll)
    }

    @ViewBuilder private func script(_ scenario: Binding<CrashScenario>, _ mode: Binding<JournalMode>) -> some View {
        Picker(lang.t("Script", "Roteiro"), selection: scenario) {
            ForEach(CrashScenario.allCases) { Text($0.title(lang)).tag($0) }
        }
        .labelsHidden()
        .fixedSize()
        .help(lang.t("The script that runs before the power goes out", "O roteiro que roda antes de a energia acabar"))
        Picker(lang.t("Log", "Log"), selection: mode) {
            Text(lang.t("No log", "Sem log")).tag(JournalMode.off)
            Text("WAL").tag(JournalMode.wal)
        }
        .pickerStyle(.segmented)
        .labelsHidden()
        .fixedSize()
        .help(lang.t("Write the pages straight into the file, as parts 1 and 2 do, or through the write-ahead log",
                     "Gravar as páginas direto no arquivo, como nas partes 1 e 2, ou passando pelo log"))
    }
}

extension CrashScenario {
    func title(_ lang: AppLanguage) -> String {
        switch self {
        case .transfer: lang.t("Three transfers", "Três transferências")
        case .inserts: lang.t("Fifty inserts", "Cinquenta inserções")
        case .checkpoint: lang.t("Transfers and a checkpoint", "Transferências e um checkpoint")
        }
    }

    func summary(_ lang: AppLanguage) -> String {
        switch self {
        case .transfer: lang.t(
            "Money moves between accounts on different pages, one transaction at a time: it must never vanish or double.",
            "Dinheiro passa entre contas em páginas diferentes, uma transação de cada vez: ele não pode sumir nem dobrar.")
        case .inserts: lang.t(
            "Rows go into a table with an index: pages split in both trees, and every row needs its index entry.",
            "Linhas entram numa tabela com índice: páginas se dividem nas duas árvores, e cada linha precisa da entrada no índice.")
        case .checkpoint: lang.t(
            "A transfer, an insert, a checkpoint that copies the log into the file, and one more transfer.",
            "Uma transferência, uma inserção, um checkpoint que copia o log para o arquivo, e mais uma transferência.")
        }
    }
}

// MARK: The script

private struct ScriptPanel: View {
    @Environment(CrashLab.self) private var crash
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale

    var body: some View {
        let r = crash.recording
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                LabelText(lang.t("The script, operation by operation", "O roteiro, operação por operação"), lines: 2)
                Spacer(minLength: 8)
                Text(lang.many(r.ops.count, "disk operation", "disk operations", "operação de disco", "operações de disco"))
                    .font(Theme.scaled(11.5, scale: scale, maxFactor: 1.35).monospacedDigit())
                    .foregroundStyle(Theme.secondary)
            }
            Text(crash.scenario.summary(lang))
                .font(Theme.scaled(12.5, scale: scale, maxFactor: 1.4))
                .foregroundStyle(Theme.secondary)
                .fixedSize(horizontal: false, vertical: true)
            if let error = r.error {
                Label(lang.t("The script failed while it was recorded: \(error)", "O roteiro falhou enquanto era gravado: \(error)"),
                      systemImage: "exclamationmark.triangle.fill")
                    .foregroundStyle(Theme.fail)
                    .font(Theme.scaled(12.5, scale: scale, maxFactor: 1.4))
            }
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 10) {
                        ForEach(Array(r.script.enumerated()), id: \.offset) { index, sql in
                            StatementRow(index: index, sql: sql, ops: r.ops.filter { $0.statement == index },
                                         committed: r.commits.contains { $0.statement == index })
                                .id(index)
                        }
                    }
                    .padding(.vertical, 2)
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .scrollBounceBehavior(.basedOnSize)
                .onChange(of: crash.recording) {
                    if let statement = crash.nextOp?.statement { proxy.scrollTo(statement, anchor: .center) }
                }
            }
            .frame(minHeight: 160, maxHeight: .infinity)
            CutBar()
        }
        .padding(14)
        .card()
    }
}

private struct StatementRow: View {
    @Environment(CrashLab.self) private var crash
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    let index: Int
    let sql: String
    let ops: [DiskOp]
    let committed: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            // The script's wide rows carry hundreds of x: three are enough to see they are there.
            Text(sql.replacing(/x{8,}/, with: "xxx…"))
                .font(Theme.scaled(12, scale: scale, maxFactor: 1.35, weight: .semibold).monospaced())
                .foregroundStyle(Theme.text)
                .lineLimit(2)
                .truncationMode(.middle)
            if !ops.isEmpty {
                FlowLayout(spacing: 4) {
                    ForEach(ops) { op in OpChip(op: op) }
                }
            }
            if committed {
                let reached = crash.recording.commits.first { $0.statement == index }.map { crash.point >= $0.after } ?? false
                Label(sql.uppercased().hasPrefix("PRAGMA")
                      ? lang.t("the checkpoint returns to the caller here", "o checkpoint volta para quem pediu aqui")
                      : lang.t("the commit returns to the caller here", "o commit volta para quem pediu aqui"),
                      systemImage: reached ? "checkmark.circle.fill" : "checkmark.circle")
                    .font(Theme.scaled(11, scale: scale, maxFactor: 1.35))
                    .foregroundStyle(reached ? Theme.pass : Theme.tertiary)
            }
        }
    }
}

/// A disk operation. Clicking it cuts the power right after it.
private struct OpChip: View {
    @Environment(CrashLab.self) private var crash
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    let op: DiskOp

    var body: some View {
        let happened = op.i < crash.point
        let last = op.i == crash.point - 1
        Button {
            crash.point = op.i + 1
        } label: {
            Text(label)
                .font(Theme.scaled(10.5, scale: scale, maxFactor: 1.3, weight: op.isSync ? .bold : .regular).monospaced())
                .foregroundStyle(happened ? color : Theme.secondary)
                .padding(.horizontal, 6)
                .padding(.vertical, 3)
                .background(happened ? color.opacity(0.12) : Theme.fill, in: RoundedRectangle(cornerRadius: Theme.chipRadius, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: Theme.chipRadius, style: .continuous)
                        .strokeBorder(last ? Theme.warn : Color.clear, lineWidth: 2)
                )
        }
        .buttonStyle(.plain)
        .help(lang.t("Operation \(op.i + 1): \(describe). Click to cut the power right after it.",
                     "Operação \(op.i + 1): \(describe). Clique para cortar a energia logo depois dela."))
        .accessibilityLabel(lang.t("Operation \(op.i + 1): \(describe)", "Operação \(op.i + 1): \(describe)"))
        .accessibilityValue(happened ? "" : lang.t("did not happen", "não aconteceu"))
    }

    private var color: Color {
        if op.isSync { return Theme.warn }
        return op.isWAL ? TokenPalette.type : TokenPalette.identifier
    }

    private var label: String {
        switch op.kind {
        case "sync": return "sync \(op.file)"
        case "truncate": return lang.t("\(op.file) truncate", "\(op.file) corta")
        default:
            if op.header == true { return lang.t("wal header", "wal cabeçalho") }
            if let frame = op.frame { return "wal \(frame)·p\(op.walPage ?? 0)" }
            return "db p\(op.page ?? 0)"
        }
    }

    var describe: String { CrashOps.describe(op, lang) }
}

enum CrashOps {
    static func describe(_ op: DiskOp, _ lang: AppLanguage) -> String {
        switch op.kind {
        case "sync":
            return op.isWAL ? lang.t("sync of the log", "sync do log") : lang.t("sync of the database file", "sync do arquivo do banco")
        case "truncate":
            return op.isWAL ? lang.t("the log is cut back to empty", "o log é cortado até ficar vazio") : lang.t("the database file shrinks", "o arquivo do banco encolhe")
        default:
            if op.header == true { return lang.t("writes the log header, with new salts", "grava o cabeçalho do log, com sais novos") }
            if let frame = op.frame {
                return lang.t("appends frame \(frame) to the log, with page \(op.walPage ?? 0)", "acrescenta o quadro \(frame) ao log, com a página \(op.walPage ?? 0)")
            }
            return lang.t("writes page \(op.page ?? 0) into the database file", "grava a página \(op.page ?? 0) no arquivo do banco")
        }
    }
}

/// Where the power goes out: the point as a number, with steps of one operation.
private struct CutBar: View {
    @Environment(CrashLab.self) private var crash
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale

    var body: some View {
        @Bindable var crash = crash
        let total = crash.recording.ops.count
        VStack(alignment: .leading, spacing: 6) {
            Divider().overlay(Theme.hairline)
            HStack(spacing: 8) {
                Button { crash.point = max(crash.point - 1, 0) } label: { Image(systemName: "chevron.left").clickTarget() }
                    .disabled(crash.point == 0)
                    .help(lang.t("Cut one operation earlier", "Cortar uma operação antes"))
                    .accessibilityLabel(lang.t("Cut one operation earlier", "Cortar uma operação antes"))
                Button { crash.point = min(crash.point + 1, total) } label: { Image(systemName: "chevron.right").clickTarget() }
                    .disabled(crash.point >= total)
                    .help(lang.t("Cut one operation later", "Cortar uma operação depois"))
                    .accessibilityLabel(lang.t("Cut one operation later", "Cortar uma operação depois"))
                Text(cutText(total))
                    .font(Theme.scaled(12, scale: scale, maxFactor: 1.4, weight: .semibold).monospacedDigit())
                    .foregroundStyle(Theme.text)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
            }
            .buttonStyle(.borderless)
            if total > 0 {
                Slider(value: Binding(get: { Double(crash.point) }, set: { crash.point = Int($0.rounded()) }), in: 0...Double(total), step: 1)
                    .accessibilityLabel(lang.t("Cut point", "Ponto de corte"))
            }
        }
    }

    private func cutText(_ total: Int) -> String {
        if crash.point == 0 { return lang.t("The power goes out before the first operation", "A energia acaba antes da primeira operação") }
        if crash.point >= total { return lang.t("The power goes out after all \(total) operations", "A energia acaba depois das \(total) operações") }
        return lang.t("The power goes out after operation \(crash.point) of \(total)", "A energia acaba depois da operação \(crash.point) de \(total)")
    }
}

// MARK: What was left

private struct ResultPanel: View {
    @Environment(CrashLab.self) private var crash
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale

    var body: some View {
        @Bindable var crash = crash
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 6) {
                LabelText(lang.t("The disk cache", "O cache do disco"))
                Picker(lang.t("The disk cache", "O cache do disco"), selection: $crash.cache) {
                    Text(lang.t("Reaches the disk", "Chega ao disco")).tag(CrashLab.Cache.kept)
                    Text(lang.t("Is lost", "Se perde")).tag(CrashLab.Cache.lost)
                    Text(lang.t("Last write torn", "Última pela metade")).tag(CrashLab.Cache.torn)
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                Text(lang.t("A write waits in the disk's cache until the next sync of its file. When the power goes, what was waiting may arrive whole, not arrive, or arrive with the last write cut in half.",
                            "Uma gravação espera no cache do disco até o próximo sync do arquivo dela. Quando a energia acaba, o que esperava pode chegar inteiro, não chegar, ou chegar com a última gravação cortada ao meio."))
                    .font(Theme.scaled(11.5, scale: scale, maxFactor: 1.4))
                    .foregroundStyle(Theme.tertiary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            VerdictCard()
            AllPoints()
        }
        .padding(14)
        .card()
    }
}

private struct VerdictCard: View {
    @Environment(CrashLab.self) private var crash
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if let v = crash.verdict {
                Label {
                    Text(headline(v)).fontWeight(.semibold).fixedSize(horizontal: false, vertical: true)
                } icon: {
                    Image(systemName: v.survived ? "checkmark.shield.fill" : "bolt.trianglebadge.exclamationmark.fill").accessibilityRemoveTraits(.isSelected)
                        .foregroundStyle(v.survived ? Theme.pass : Theme.fail)
                }
                .font(Theme.scaled(13.5, scale: scale, maxFactor: 1.4))
                .foregroundStyle(Theme.text)
                Text(detail(v))
                    .font(Theme.scaled(12.5, scale: scale, maxFactor: 1.4))
                    .foregroundStyle(Theme.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .textSelection(.enabled)
                if let damage = v.damage { DamageList(damage: damage, accounts: crash.scenario != .inserts) }
                HStack(spacing: 8) {
                    Button {
                        Task { await crash.checkWithSQLite() }
                    } label: {
                        Label(lang.t("Check with SQLite", "Conferir com o SQLite"), systemImage: "checkmark.seal")
                    }
                    .figureControls()
                    .disabled(crash.check == .running)
                    .help(lang.t("Open the files as they were left with /usr/bin/sqlite3 and run PRAGMA integrity_check",
                                 "Abrir os arquivos como ficaram com o /usr/bin/sqlite3 e rodar PRAGMA integrity_check"))
                }
                if let check = crash.check { CrashCheckNote(check: check, survived: v.survived) }
            } else {
                ProgressView().controlSize(.small)
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background((crash.verdict?.survived ?? true ? Theme.pass : Theme.fail).opacity(0.08),
                    in: RoundedRectangle(cornerRadius: Theme.innerRadius, style: .continuous))
    }

    private func headline(_ v: CrashVerdict) -> String {
        guard v.survived else { return lang.t("The database did not survive.", "O banco não sobreviveu.") }
        if v.outcome == "inFlight" {
            return lang.t("It survived, one transaction ahead.", "Sobreviveu, uma transação à frente.")
        }
        return v.confirmed == 0
            ? lang.t("It survived, as it was before the script.", "Sobreviveu, como estava antes do roteiro.")
            : lang.t("It survived, at the last confirmed transaction.", "Sobreviveu, na última transação confirmada.")
    }

    private func detail(_ v: CrashVerdict) -> String {
        let confirmed = lang.t("\(v.confirmed) of \(crash.commits) transactions had been confirmed before the cut.",
                               "\(v.confirmed) de \(crash.commits) transações tinham sido confirmadas antes do corte.")
        if let problem = v.problem { return problem + "\n" + confirmed }
        if v.outcome == "inFlight" {
            return confirmed + " " + lang.t("The one on its way had reached the disk whole: no one was told it committed, and keeping it is allowed.",
                                            "A que estava a caminho chegou inteira ao disco: ninguém soube do commit dela, e ficar com ela é permitido.")
        }
        return confirmed + " " + lang.t("The files reopen with every tree whole and the index in step with the table.",
                                        "Os arquivos reabrem com todas as árvores inteiras e o índice em dia com a tabela.")
    }
}

/// The rows that don't match the last committed transaction, and the sum of the balances when there
/// are balances.
private struct DamageList: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    let damage: CrashVerdict.Damage
    let accounts: Bool
    private static let shown = 5

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(lang.t("Compared with the last confirmed transaction:", "Comparado com a última transação confirmada:"))
                .foregroundStyle(Theme.secondary)
            ForEach(damage.rows.prefix(Self.shown), id: \.id) { row in
                Text(describe(row)).monospacedDigit()
            }
            if damage.rows.count > Self.shown {
                Text(lang.t("… and \(damage.rows.count - Self.shown) more", "… e mais \(damage.rows.count - Self.shown)"))
                    .foregroundStyle(Theme.tertiary)
            }
            if let expected = damage.expectedSum, let found = damage.foundSum {
                Text(expected == found
                     ? lang.t("Sum of the balances: \(lang.number(found)), as expected", "Soma dos saldos: \(lang.number(found)), como esperado")
                     : lang.t("Sum of the balances: expected \(lang.number(expected)), found \(lang.number(found))",
                              "Soma dos saldos: esperado \(lang.number(expected)), encontrado \(lang.number(found))"))
                    .fontWeight(.semibold)
                    .monospacedDigit()
            }
        }
        .font(Theme.scaled(12, scale: scale, maxFactor: 1.4))
        .foregroundStyle(Theme.text)
        .fixedSize(horizontal: false, vertical: true)
        .textSelection(.enabled)
    }

    private func describe(_ row: CrashVerdict.Damage.Row) -> String {
        let name = accounts ? lang.t("Account \(row.id)", "Conta \(row.id)") : lang.t("Row \(row.id)", "Linha \(row.id)")
        switch (row.expected, row.found) {
        case (_, nil): return lang.t("\(name): missing", "\(name): sumiu")
        case (nil, _): return lang.t("\(name): was not confirmed, but is there", "\(name): não tinha sido confirmada, mas está lá")
        case (let expected?, let found?):
            guard let expected = expected.int, let found = found.int else {
                return lang.t("\(name): the text is another one", "\(name): o texto é outro")
            }
            return lang.t("\(name): expected \(lang.number(expected)), found \(lang.number(found))",
                          "\(name): esperado \(lang.number(expected)), encontrado \(lang.number(found))")
        }
    }
}

private struct CrashCheckNote: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    let check: CrashLab.Check
    let survived: Bool

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            switch check {
            case .running:
                ProgressView().controlSize(.small)
                Text(lang.t("Opening the files with sqlite3…", "Abrindo os arquivos com o sqlite3…"))
            case .failed(let message):
                Image(systemName: "xmark.octagon.fill").foregroundStyle(Theme.fail).accessibilityHidden(true)
                Text(message).textSelection(.enabled)
            case .done(let report):
                Image(systemName: report.isOK ? "checkmark.seal.fill" : "xmark.octagon.fill")
                    .foregroundStyle(!report.isOK ? Theme.fail : survived ? Theme.pass : Theme.secondary)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 3) {
                    Text(report.isOK
                         ? lang.t("SQLite \(report.version): integrity_check says ok.", "SQLite \(report.version): o integrity_check diz ok.")
                         : lang.t("SQLite \(report.version) says the files are malformed:", "O SQLite \(report.version) diz que os arquivos estão malformados:"))
                    if !report.isOK {
                        Text(report.integrity.prefix(4).joined(separator: "\n"))
                            .font(Theme.scaled(11, scale: scale, maxFactor: 1.35).monospaced())
                            .textSelection(.enabled)
                    } else if !survived {
                        Text(lang.t("It only checks the structure of the file: the pages, the trees and the indexes. It does not know which rows and values should be there.",
                                    "Ele só confere a estrutura do arquivo: as páginas, as árvores e os índices. Não sabe que linhas e valores deveriam estar ali."))
                            .foregroundStyle(Theme.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    ForEach(report.counts.keys.sorted(), id: \.self) { table in
                        Text("\(table): " + lang.many(report.counts[table] ?? 0, "row", "rows", "linha", "linhas"))
                            .foregroundStyle(Theme.secondary)
                    }
                }
            }
            Spacer(minLength: 0)
        }
        .font(Theme.scaled(12, scale: scale, maxFactor: 1.4))
        .foregroundStyle(Theme.text)
    }
}

/// Every cut point, with the cache's three choices: how many survive, and the first that doesn't.
private struct AllPoints: View {
    @Environment(CrashLab.self) private var crash
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                LabelText(lang.t("Every cut", "Todo corte"))
                Spacer(minLength: 8)
                Button {
                    Task { await crash.runAll() }
                } label: {
                    if crash.runningAll {
                        ProgressView().controlSize(.small)
                    } else {
                        Label(lang.t("Cut at every point", "Cortar em todo ponto"), systemImage: "bolt.horizontal")
                    }
                }
                .figureControls()
                .disabled(crash.runningAll || crash.busy)
                .help(lang.t("Cut after each operation, with the cache reaching the disk, lost and torn",
                             "Cortar depois de cada operação, com o cache chegando ao disco, perdido e pela metade"))
            }
            if let done = crash.partial {
                ProgressView(value: Double(done.total), total: Double(done.expected)) {
                    Text(lang.t("\(done.total) of \(done.expected) cuts made", "\(done.total) de \(done.expected) cortes feitos"))
                        .font(Theme.scaled(12, scale: scale, maxFactor: 1.4).monospacedDigit())
                        .foregroundStyle(Theme.secondary)
                }
            } else if let s = crash.summary {
                Text(lang.t("\(s.survived) of \(s.total) cuts survived", "\(s.survived) de \(s.total) cortes sobreviveram"))
                    .font(Theme.scaled(13, scale: scale, maxFactor: 1.4, weight: .semibold).monospacedDigit())
                    .foregroundStyle(s.survived == s.total ? Theme.pass : Theme.fail)
                if let f = s.firstFailure {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(lang.t("The first one that did not: after operation \(f.point), \(cacheName(f)).",
                                    "O primeiro que não sobreviveu: depois da operação \(f.point), \(cacheName(f))."))
                        if let problem = f.problem {
                            Text(problem).foregroundStyle(Theme.secondary).textSelection(.enabled)
                        }
                        Button(lang.t("Go to this cut", "Ir para este corte")) { crash.go(to: f) }
                            .buttonStyle(.link)
                    }
                    .font(Theme.scaled(12, scale: scale, maxFactor: 1.4))
                    .fixedSize(horizontal: false, vertical: true)
                } else if crash.mode == .off {
                    Text(lang.t("Every cut survived this time. Try another script: without a log, some of them break.",
                                "Todo corte sobreviveu desta vez. Experimente outro roteiro: sem log, alguns quebram."))
                        .font(Theme.scaled(12, scale: scale, maxFactor: 1.4))
                        .foregroundStyle(Theme.secondary)
                }
            } else {
                Text(lang.t("Each operation, each fate of the cache: the log has to survive them all.",
                            "Cada operação, cada destino do cache: o log precisa sobreviver a todos."))
                    .font(Theme.scaled(12, scale: scale, maxFactor: 1.4))
                    .foregroundStyle(Theme.tertiary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private func cacheName(_ f: CrashFailure) -> String {
        f.torn ? lang.t("with the last write torn", "com a última gravação pela metade")
            : f.lose ? lang.t("with the cache lost", "com o cache perdido")
            : lang.t("with the cache reaching the disk", "com o cache chegando ao disco")
    }
}

// MARK: Panel

struct CrashInspector: View {
    @Environment(CrashLab.self) private var crash
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale

    var body: some View {
        let ops = crash.recording.ops
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                LabelText(lang.t("The cut", "O corte"))
                if let last = crash.point > 0 && crash.point <= ops.count ? ops[crash.point - 1] : nil {
                    line(lang.t("Last to happen", "A última que aconteceu"), "\(last.i + 1). " + CrashOps.describe(last, lang))
                }
                if let next = crash.nextOp {
                    line(lang.t("Never happened", "A que não aconteceu"), "\(next.i + 1). " + CrashOps.describe(next, lang))
                }
                LabelText(lang.t("The recording", "A gravação"))
                Grid(alignment: .leading, horizontalSpacing: 12, verticalSpacing: 6) {
                    row(lang.t("Writes to the file", "Gravações no arquivo"), ops.filter { !$0.isWAL && $0.kind == "write" }.count)
                    row(lang.t("Writes to the log", "Gravações no log"), ops.filter { $0.isWAL && $0.kind == "write" }.count)
                    row(lang.t("Syncs", "Syncs"), ops.filter(\.isSync).count)
                    row(lang.t("Transactions", "Transações"), crash.commits)
                }
                .font(Theme.scaled(12.5, scale: scale, maxFactor: 1.4).monospacedDigit())
                LabelText(lang.t("The disk, as modeled here", "O disco, como é simulado aqui"))
                Text(lang.t(
                    "Each write lands in the disk's cache. A sync of a file sends everything waiting for that file to the disk, and only then returns. Writes to the other file stay where they were. When the power goes, the cache may reach the disk whole, be lost, or arrive with its last write cut in half, as a sector the disk was still writing.\n\nWithout the log, a transaction writes its pages straight into the file: a cut in the middle leaves some pages new and some old. With the log, the pages go to the end of the -wal, and the commit returns only after the sync of the log. Until a commit frame reaches the disk whole, with the right salts and sums, its frames are ignored on reopening.",
                    "Cada gravação cai no cache do disco. Um sync de um arquivo manda tudo o que esperava daquele arquivo para o disco, e só então volta. As gravações do outro arquivo ficam onde estavam. Quando a energia acaba, o cache pode chegar inteiro ao disco, se perder, ou chegar com a última gravação cortada ao meio, como um setor que o disco ainda gravava.\n\nSem o log, uma transação grava as páginas direto no arquivo: um corte no meio deixa umas páginas novas e outras velhas. Com o log, as páginas vão para o fim do -wal, e o commit só volta depois do sync do log. Enquanto o quadro do commit não chega inteiro ao disco, com os sais e as somas certos, os quadros dele são ignorados ao reabrir."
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

    private func line(_ title: String, _ text: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).foregroundStyle(Theme.tertiary)
            Text(text).foregroundStyle(Theme.text).fixedSize(horizontal: false, vertical: true)
        }
        .font(Theme.scaled(12.5, scale: scale, maxFactor: 1.4))
    }

    private func row(_ name: String, _ value: Int) -> some View {
        GridRow {
            Text(name).foregroundStyle(Theme.secondary)
            Text("\(value)").fontWeight(.semibold)
        }
    }
}
