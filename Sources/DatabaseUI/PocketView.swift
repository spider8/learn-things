import DatabaseCore
import LearnCore
import LearnUI
import PieceCore
import PieceUI
import SwiftUI

/// Pocket database: commands on the left; on the right the file, as pages or as a tree, with what
/// the last command touched.
struct PocketView: View {
    @Environment(PocketLab.self) private var lab
    @Environment(\.appLanguage) private var lang

    var body: some View {
        GeometryReader { geo in
            let wide = min(geo.size.width, Theme.labMaxWidth) - 48 >= 980
            VStack(alignment: .leading, spacing: 14) {
                ScreenHeader(
                    title: lang.t("Pocket Database", "Banco de bolso"),
                    subtitle: lang.t(
                        "A file in SQLite's format. Every command goes through the pieces and lights up the pages it touched, in the file and in the log.",
                        "Um arquivo no formato do SQLite. Cada comando passa pelas peças e acende as páginas que tocou, no arquivo e no log."
                    ),
                    stacksBelow: 700
                ) { PocketControls() }
                Notices()
                if wide {
                    HStack(alignment: .top, spacing: 14) {
                        Console().frame(width: min(max(geo.size.width * 0.4, 380), 560))
                        FilePanel()
                    }
                    .frame(maxHeight: .infinity)
                } else {
                    // One above the other, splitting the leftover height. When the minimum heights
                    // of the two don't fit in it, the screen scrolls.
                    GeometryReader { area in
                        ScrollView {
                            VStack(spacing: 14) {
                                Console()
                                FilePanel(hugsContent: true)
                            }
                            .frame(minHeight: area.size.height)
                        }
                        .scrollBounceBehavior(.basedOnSize)
                    }
                }
            }
            .padding(.horizontal, 24)
            .padding(.top, 12)
            .padding(.bottom, 16)
            .frame(maxWidth: Theme.labMaxWidth, maxHeight: .infinity, alignment: .top)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        }
        .task { await lab.loadIfNeeded() }
    }
}

private extension View {
    /// A scroll view that takes the leftover height. The ideal height is the minimum: inside a
    /// screen that scrolls, it would ask for the whole content.
    func fillsHeight(atLeast height: CGFloat, upTo limit: CGFloat = .infinity) -> some View {
        frame(minHeight: height, idealHeight: height, maxHeight: max(height, limit))
    }
}

struct PocketControls: View {
    @Environment(PocketLab.self) private var lab
    @Environment(\.appLanguage) private var lang
    @Environment(\.headerIsStacked) private var stacked
    @State private var confirmingNew = false

    var body: some View {
        @Bindable var lab = lab
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 8) { content($lab.myPieces) }
            VStack(alignment: stacked ? .leading : .trailing, spacing: 6) { content($lab.myPieces) }
        }
        .figureControls(from: stacked ? .small : .regular, rebuilt: true)
    }

    @ViewBuilder private func content(_ mine: Binding<Bool>) -> some View {
        PiecesPicker()
        HStack(spacing: 8) {
            Button {
                Task { await lab.checkWithSQLite() }
            } label: {
                Label(lang.t("Check with SQLite", "Conferir com o SQLite"), systemImage: "checkmark.seal")
            }
            .help(lang.t("Open this file (and its -wal) with /usr/bin/sqlite3, run PRAGMA integrity_check and the last query",
                         "Abrir este arquivo (e o -wal) com o /usr/bin/sqlite3, rodar PRAGMA integrity_check e a última consulta"))
            Menu {
                Button(lang.t("Play the Addition That Almost Vanishes", "Rodar a soma que quase some")) { Task { await lab.playLostUpdate() } }
                    .disabled(lab.overview.transactionOpen)
                Divider()
                Button(lang.t("Export…", "Exportar…")) { Task { await lab.export() } }
                Divider()
                if lab.hasData {
                    Button(lang.t("New Empty Database…", "Novo banco vazio…"), role: .destructive) { confirmingNew = true }
                } else {
                    Button(lang.t("New Empty Database", "Novo banco vazio")) { Task { await lab.newDatabase() } }
                }
            } label: {
                Image(systemName: "ellipsis")
            }
            .menuIndicator(.hidden)
            .fixedSize()
            .accessibilityLabel(lang.t("More", "Mais"))
            .help(lang.t("Play an example, export the file or start an empty one", "Rodar um exemplo, exportar o arquivo ou começar um vazio"))
            .confirmationDialog(lang.t("Start an empty database?", "Começar um banco vazio?"), isPresented: $confirmingNew) {
                Button(lang.t("Delete This Database", "Apagar este banco"), role: .destructive) { Task { await lab.newDatabase() } }
            } message: {
                Text(lang.t("Every table, every row and the list of commands are deleted. This cannot be undone. To keep the file, export it first.",
                            "Todas as tabelas, todas as linhas e a lista de comandos são apagadas. Não dá para desfazer. Para ficar com o arquivo, exporte antes."))
            }
        }
        .disabled(lab.running)
    }
}

/// Reference or My pieces: applies to the pocket database, Power failure and Challenges.
struct PiecesPicker: View {
    @Environment(PocketLab.self) private var lab
    @Environment(\.appLanguage) private var lang

    var body: some View {
        @Bindable var lab = lab
        Picker(lang.t("Pieces", "Peças"), selection: $lab.myPieces) {
            Text(lang.t("Reference", "Referência")).tag(false)
            Text(lang.t("My pieces", "Minhas peças")).tag(true)
        }
        .pickerStyle(.segmented)
        .labelsHidden()
        .fixedSize()
        .disabled(lab.running)
        .help(lang.t("Run with the reference pieces or with the ones you wrote",
                     "Rodar com as peças de referência ou com as que você escreveu"))
    }
}

/// What the lab needs to say before everything else: a learner's piece that didn't load, the engine
/// that failed, the result of the check with SQLite.
struct Notices: View {
    @Environment(PocketLab.self) private var lab
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if let failure = lab.failure {
                note(symbol: "exclamationmark.triangle.fill", color: Theme.fail, text: failure)
            }
            if let refused = lab.refused {
                note(symbol: "exclamationmark.triangle.fill", color: Theme.warn, text: lang.t(
                    "\(refused.file).ts did not load, so the lab is using the reference pieces. \(refused.message)",
                    "O \(refused.file).ts não carregou, e o laboratório está com as peças de referência. \(refused.message)"))
            } else if lab.myPieces {
                let mine = lab.minePieces.map { lab.course?.checkpoint(id: $0.file.name)?.title ?? $0.file.name }
                let all = lab.course?.allCheckpoints ?? []
                note(symbol: "person.fill.checkmark", color: Theme.pass,
                     text: LabPieces.note(mine: mine, of: all.count, elsewhere: lab.course?.ownership(of: all).elsewhere ?? 0, lab: lang.t("the database", "o banco"), lang))
            }
            if showCheck, let check = lab.check { CheckNote(check: check) }
        }
    }

    /// The check with SQLite only appears in the pocket database.
    var showCheck = true

    private func note(symbol: String, color: Color, text: String) -> some View {
        Label {
            Text(text).fixedSize(horizontal: false, vertical: true)
        } icon: {
            Image(systemName: symbol).accessibilityRemoveTraits(.isSelected).foregroundStyle(color)
        }
        .font(Theme.scaled(12.5, scale: scale, maxFactor: 1.4))
        .foregroundStyle(Theme.text)
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(color.opacity(0.1), in: RoundedRectangle(cornerRadius: Theme.innerRadius, style: .continuous))
    }
}

private struct CheckNote: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    let check: PocketLab.Check

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            switch check {
            case .running:
                ProgressView().controlSize(.small)
                Text(lang.t("Opening the file with sqlite3…", "Abrindo o arquivo com o sqlite3…"))
            case .failed(let message):
                Image(systemName: "xmark.octagon.fill").foregroundStyle(Theme.fail).accessibilityHidden(true)
                Text(message).textSelection(.enabled)
            case .done(let report, let ours):
                Image(systemName: report.isOK && countsAgree(report, ours) ? "checkmark.seal.fill" : "xmark.octagon.fill")
                    .foregroundStyle(report.isOK && countsAgree(report, ours) ? Theme.pass : Theme.fail)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 4) {
                    Text(report.isOK
                         ? lang.t("SQLite \(report.version) read every page: integrity_check says ok.",
                                  "O SQLite \(report.version) leu todas as páginas: o integrity_check diz ok.")
                         : lang.t("SQLite \(report.version) says the file is malformed:", "O SQLite \(report.version) diz que o arquivo está malformado:"))
                        .fontWeight(.semibold)
                    if !report.isOK {
                        Text(report.integrity.prefix(6).joined(separator: "\n"))
                            .font(Theme.scaled(11.5, scale: scale, maxFactor: 1.35).monospaced())
                            .textSelection(.enabled)
                    }
                    ForEach(report.counts.keys.sorted(), id: \.self) { table in
                        let theirs = report.counts[table] ?? -1
                        let mine = ours.counts[table] ?? -1
                        Text(theirs == mine
                             ? "\(table): " + lang.many(theirs, "row", "rows", "linha", "linhas") + lang.t(" in both", " nos dois")
                             : lang.t("\(table): SQLite counts \(lang.number(theirs)) rows, your database \(lang.number(mine))", "\(table): o SQLite conta \(lang.number(theirs)) linhas, o seu banco \(lang.number(mine))"))
                            .foregroundStyle(theirs == mine ? Theme.secondary : Theme.fail)
                    }
                    if let sql = ours.query, let rows = report.query { queryLine(sql, rows, ours) }
                    if ours.transactionOpen {
                        Text(lang.t("A transaction is still open: SQLite sees only what was committed.",
                                    "Uma transação ainda está aberta: o SQLite só vê o que foi confirmado."))
                            .foregroundStyle(Theme.tertiary)
                    }
                }
            }
            Spacer(minLength: 0)
        }
        .font(Theme.scaled(12.5, scale: scale, maxFactor: 1.4))
        .foregroundStyle(Theme.text)
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(Theme.fill, in: RoundedRectangle(cornerRadius: Theme.innerRadius, style: .continuous))
    }

    @ViewBuilder private func queryLine(_ sql: String, _ rows: SQLiteCheck.QueryRows, _ ours: PocketLab.Ours) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(sql).font(Theme.scaled(11.5, scale: scale, maxFactor: 1.35).monospaced()).lineLimit(2)
            switch rows {
            case .failed(let message):
                Text(lang.t("SQLite did not run it: \(message)", "O SQLite não rodou: \(message)")).foregroundStyle(Theme.fail)
            case .rows(let theirs):
                Text(queryText(theirs, ours)).foregroundStyle(queryAgrees(theirs, ours) ? Theme.secondary : Theme.fail)
            }
        }
    }

    private func queryText(_ theirs: [[JSONValue]], _ ours: PocketLab.Ours) -> String {
        if theirs.count != ours.total {
            return lang.t("SQLite returns \(lang.number(theirs.count)) rows, your database \(lang.number(ours.total))",
                          "O SQLite devolve \(lang.number(theirs.count)) linhas, o seu banco \(lang.number(ours.total))")
        }
        let order = ours.ordered ? lang.t(" in the same order", " na mesma ordem") : ""
        if ours.total > ours.rows.count {
            return queryAgrees(theirs, ours)
                ? lang.t("\(lang.number(ours.total)) rows in both; the first \(lang.number(ours.rows.count)) are the same\(order)",
                         "\(lang.number(ours.total)) linhas nos dois; as \(lang.number(ours.rows.count)) primeiras são as mesmas\(order)")
                : lang.t("\(lang.number(ours.total)) rows in both, but not the same ones", "\(lang.number(ours.total)) linhas nos dois, mas não as mesmas")
        }
        guard queryAgrees(theirs, ours) else {
            return lang.t("\(lang.number(ours.total)) rows in both, but not the same ones", "\(lang.number(ours.total)) linhas nos dois, mas não as mesmas")
        }
        switch ours.total {
        case 0: return lang.t("no rows in either", "nenhuma linha nos dois")
        case 1: return lang.t("the same row in both", "a mesma linha nos dois")
        default: return lang.t("the same \(lang.number(ours.total)) rows in both\(order)", "as mesmas \(lang.number(ours.total)) linhas nos dois\(order)")
        }
    }

    /// With more than 200 rows the database only sends the first ones: in order they are compared
    /// with SQLite's; without order, only the number of rows.
    private func queryAgrees(_ theirs: [[JSONValue]], _ ours: PocketLab.Ours) -> Bool {
        guard theirs.count == ours.total else { return false }
        if ours.total > ours.rows.count {
            return !ours.ordered || SQLiteCheck.sameRows(ours.rows, Array(theirs.prefix(ours.rows.count)), ordered: true)
        }
        return SQLiteCheck.sameRows(ours.rows, theirs, ordered: ours.ordered)
    }

    private func countsAgree(_ report: SQLiteCheck.Report, _ ours: PocketLab.Ours) -> Bool {
        report.counts.allSatisfy { ours.counts[$0.key] == $0.value }
            && (report.query.map { rows in
                if case .rows(let theirs) = rows { return queryAgrees(theirs, ours) }
                return false
            } ?? true)
    }
}

/// The plan's lines the way `sqlite3` draws EXPLAIN QUERY PLAN.
func queryPlanText(_ lines: [String]) -> String {
    (["QUERY PLAN"] + lines.enumerated().map { i, line in (i == lines.count - 1 ? "`--" : "|--") + line })
        .joined(separator: "\n")
}

// MARK: Console

private struct Console: View {
    @Environment(PocketLab.self) private var lab
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @FocusState private var focused: Bool

    var body: some View {
        @Bindable var lab = lab
        VStack(spacing: 0) {
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 14) {
                        if lab.history.isEmpty { welcome }
                        ForEach(lab.history) { entry in
                            EntryView(entry: entry).id(entry.id)
                        }
                    }
                    .padding(14)
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .defaultScrollAnchor(.bottom, for: .initialOffset)
                .onChange(of: lab.history.count) {
                    if let last = lab.history.last { proxy.scrollTo(last.id, anchor: .bottom) }
                }
            }
            .fillsHeight(atLeast: Theme.consoleHistoryMin * min(scale, 1.4))
            Divider().overlay(Theme.hairline)
            VStack(alignment: .leading, spacing: 8) {
                // While a command takes long, another one can't be run: its time takes the place of
                // the suggestions, and nothing changes position.
                ZStack(alignment: .leading) {
                    suggestions
                        .opacity(lab.slowSince == nil ? 1 : 0)
                        .accessibilityHidden(lab.slowSince != nil)
                        .allowsHitTesting(lab.slowSince == nil)
                    if let start = lab.slowSince { SlowCommandRow(start: start) }
                }
                HStack(spacing: 8) {
                    if lab.overview.isWAL {
                        Picker(lang.t("Connection", "Conexão"), selection: $lab.connection) {
                            Text("A").tag("A")
                            Text("B").tag("B")
                        }
                        .pickerStyle(.segmented)
                        .labelsHidden()
                        .fixedSize()
                        .help(lang.t("The connection that runs the command: each one sees its own snapshot of the log",
                                     "A conexão que roda o comando: cada uma vê o seu snapshot do log"))
                        .accessibilityLabel(lang.t("Connection", "Conexão"))
                    }
                    TextField(lang.t("A command, like SELECT * FROM …", "Um comando, como SELECT * FROM …"), text: $lab.input, axis: .vertical)
                        .textFieldStyle(.plain)
                        .font(Theme.scaled(13, scale: scale, maxFactor: 1.4).monospaced())
                        .lineLimit(1...4)
                        .focused($focused)
                        .onSubmit { Task { await lab.run() } }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 7)
                        .background(Theme.fill, in: RoundedRectangle(cornerRadius: Theme.innerRadius, style: .continuous))
                        .accessibilityLabel(lang.t("Command", "Comando"))
                    Button {
                        Task { await lab.run() }
                    } label: {
                        if lab.running {
                            ProgressView().controlSize(.small)
                        } else {
                            Label(lang.t("Run", "Rodar"), systemImage: "play.fill")
                        }
                    }
                    .buttonStyle(.glassProminent)
                    .keyboardShortcut(.return, modifiers: .command)
                    .disabled(lab.input.trimmingCharacters(in: .whitespaces).isEmpty || lab.running)
                    .help(lang.t("Run the command (⌘↩)", "Rodar o comando (⌘↩)"))
                }
            }
            .padding(12)
        }
        .card()
        .takesFocus($focused)
    }

    /// On a single line that scrolls: seven stacked suggestions took the place of the results.
    private var suggestions: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 6) {
                ForEach(lab.suggestions(), id: \.self) { sql in
                    Button(sql) { Task { await lab.run(sql) } }
                        .buttonStyle(.plain)
                        .font(Theme.scaled(11.5, scale: scale, maxFactor: 1.35).monospaced())
                        .foregroundStyle(Theme.link)
                        .lineLimit(1)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(Theme.fill, in: RoundedRectangle(cornerRadius: Theme.chipRadius, style: .continuous))
                        .help(lang.t("Run this command", "Rodar este comando"))
                }
            }
        }
        .scrollIndicators(.hidden)
    }

    private var welcome: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(lab.hasData
                 ? lang.t("The database from last time, as the last command left it. The list of commands starts again.",
                          "O banco da última vez, como o último comando o deixou. A lista de comandos recomeça.")
                 : lang.t("An empty file: one page, the file header and an empty sqlite_schema.",
                          "Um arquivo vazio: uma página, o cabeçalho do arquivo e a sqlite_schema vazia."))
                .foregroundStyle(Theme.text)
            Text(lang.t(
                "Commands: CREATE TABLE and CREATE INDEX on one column; ALTER TABLE to rename a table or a column, add one or drop one; INSERT, UPDATE and DELETE; SELECT with WHERE, JOIN … ON, GROUP BY with count, sum, min, max and avg, ORDER BY and LIMIT; EXPLAIN QUERY PLAN; BEGIN, COMMIT and ROLLBACK; PRAGMA journal_mode = WAL and PRAGMA wal_checkpoint; and .fill <table> <n> for sample rows.",
                "Comandos: CREATE TABLE e CREATE INDEX numa coluna; ALTER TABLE para renomear uma tabela ou uma coluna, acrescentar uma ou remover uma; INSERT, UPDATE e DELETE; SELECT com WHERE, JOIN … ON, GROUP BY com count, sum, min, max e avg, ORDER BY e LIMIT; EXPLAIN QUERY PLAN; BEGIN, COMMIT e ROLLBACK; PRAGMA journal_mode = WAL e PRAGMA wal_checkpoint; e .fill <tabela> <n> para linhas de exemplo."
            ))
            .foregroundStyle(Theme.secondary)
            .fixedSize(horizontal: false, vertical: true)
        }
        .font(Theme.scaled(12.5, scale: scale, maxFactor: 1.4))
    }
}

/// The command that passed one second: how long it has been running, and the button that stops it.
private struct SlowCommandRow: View {
    @Environment(PocketLab.self) private var lab
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    let start: Date

    var body: some View {
        HStack(spacing: 8) {
            ProgressView().controlSize(.small)
            TimelineView(.periodic(from: start, by: 1)) { context in
                let seconds = max(Int(context.date.timeIntervalSince(start).rounded()), 1)
                Text(lang.t("Running for \(seconds) s", "Rodando há \(seconds) s"))
                    .font(Theme.scaled(12, scale: scale, maxFactor: 1.4).monospacedDigit())
                    .foregroundStyle(Theme.secondary)
            }
            Button { lab.stop() } label: { Label(lang.t("Stop", "Parar"), systemImage: "stop.fill") }
                .controlSize(.small)
                .keyboardShortcut(".", modifiers: .command)
                .help(lang.t("Stop the command and leave the file as it was (⌘.)", "Parar o comando e deixar o arquivo como estava (⌘.)"))
        }
    }
}

private struct EntryView: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    let entry: PocketLab.Entry

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text("›").foregroundStyle(Theme.tertiary)
                if entry.connection != "A" || entry.ranInWAL {
                    Text(entry.connection)
                        .font(Theme.label(9.5, scale: scale))
                        .foregroundStyle(entry.connection == "A" ? TokenPalette.type : Theme.warn)
                        .help(lang.t("Ran on connection \(entry.connection)", "Rodou na conexão \(entry.connection)"))
                }
                Text(entry.sql)
                    .foregroundStyle(Theme.text)
                    .textSelection(.enabled)
                    .fixedSize(horizontal: false, vertical: true)
                if entry.mine {
                    Spacer(minLength: 4)
                    Text(lang.t("my pieces", "minhas peças"))
                        .font(Theme.label(9.5, scale: scale))
                        .foregroundStyle(Theme.pass)
                }
            }
            .font(Theme.scaled(12.5, scale: scale, maxFactor: 1.4, weight: .semibold).monospaced())
            outcome
        }
    }

    @ViewBuilder private var outcome: some View {
        switch entry.outcome {
        case .timeout:
            problem(entry.mine
                ? lang.t("The command took too long and was stopped: probably an infinite loop in a piece. Nothing changed in the file.",
                         "O comando passou do prazo e foi interrompido: provável laço infinito numa peça. Nada mudou no arquivo.")
                : lang.t("The command took too long and was stopped: it touches too many rows for this database. Try fewer rows. Nothing changed in the file.",
                         "O comando passou do prazo e foi interrompido: ele mexe em linhas demais para este banco. Tente com menos linhas. Nada mudou no arquivo."))
        case .stopped:
            Text(lang.t("You stopped the command. Nothing changed in the file.", "Você parou o comando. Nada mudou no arquivo."))
                .foregroundStyle(Theme.secondary)
        case .failed(let message):
            problem(message)
        case .result(let result):
            if let error = result.error {
                problem(result.sqlError == true ? entry.words(error, in: lang) : entry.words(error, in: lang) + lang.t(". Nothing changed in the file.", ". Nada mudou no arquivo."))
            } else {
                if let columns = result.columns, !columns.isEmpty, let rows = result.rows {
                    ResultTable(columns: columns, rows: rows, total: result.total ?? rows.count, reals: result.reals ?? [])
                }
                if let message = result.message {
                    Text(entry.words(message, in: lang)).foregroundStyle(Theme.secondary)
                }
                if let plan = result.plan, !plan.isEmpty {
                    Text(queryPlanText(plan))
                        .font(Theme.scaled(11.5, scale: scale, maxFactor: 1.35).monospaced())
                        .foregroundStyle(TokenPalette.type)
                        .textSelection(.enabled)
                }
                Text(stats(result))
                    .font(Theme.scaled(11, scale: scale, maxFactor: 1.35).monospacedDigit())
                    .foregroundStyle(Theme.tertiary)
            }
        }
    }

    private func stats(_ r: CommandResult) -> String {
        var parts = [
            lang.many(r.touched.count, "page touched", "pages touched", "página tocada", "páginas tocadas"),
            lang.t("\(lang.number(r.reads)) read from disk", r.reads == 1 ? "1 lida do disco" : "\(lang.number(r.reads)) lidas do disco"),
            lang.t("\(lang.number(r.writes)) written", r.writes == 1 ? "1 gravada" : "\(lang.number(r.writes)) gravadas"),
        ]
        if r.splits > 0 { parts.append(lang.many(r.splits, "split", "splits", "divisão", "divisões")) }
        if r.mode == .wal, let frames = r.frames {
            parts.append(lang.t("\(lang.number(frames)) frames in the log", frames == 1 ? "1 quadro no log" : "\(lang.number(frames)) quadros no log"))
        }
        if r.connection == "A" ? r.openA == true : r.openB == true {
            parts.append(lang.t("transaction open", "transação aberta"))
        }
        return parts.joined(separator: " · ")
    }

    private func problem(_ text: String) -> some View {
        Label {
            Text(text).fixedSize(horizontal: false, vertical: true).textSelection(.enabled)
        } icon: {
            Image(systemName: "xmark.circle.fill").accessibilityHidden(true)
        }
        .foregroundStyle(Theme.fail)
        .font(Theme.scaled(12.5, scale: scale, maxFactor: 1.4))
    }
}

private struct ResultTable: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    let columns: [String]
    let rows: [[JSONValue]]
    let total: Int
    /// The columns SQLite shows as real, with the decimal point even without a fraction.
    let reals: [Bool]
    static let shown = 8
    @State private var expanded = false

    var body: some View {
        let visible = expanded ? rows.count : min(rows.count, Self.shown)
        VStack(alignment: .leading, spacing: 4) {
            ScrollView(.horizontal) {
                Grid(alignment: .leading, horizontalSpacing: 16, verticalSpacing: 3) {
                    GridRow {
                        ForEach(columns, id: \.self) { Text($0).fontWeight(.semibold).foregroundStyle(Theme.secondary) }
                    }
                    Divider().overlay(Theme.hairline)
                    ForEach(Array(rows.prefix(visible).enumerated()), id: \.offset) { _, row in
                        GridRow {
                            ForEach(Array(row.enumerated()), id: \.offset) { column, value in
                                Text(Self.text(value, real: reals.indices.contains(column) && reals[column]))
                                    .foregroundStyle(value == .null ? Theme.tertiary : Theme.text).lineLimit(1)
                            }
                        }
                    }
                }
                .font(Theme.scaled(12, scale: scale, maxFactor: 1.35).monospaced())
                .padding(.vertical, 2)
            }
            .scrollBounceBehavior(.basedOnSize)
            HStack(spacing: 8) {
                Text(total == 0 ? lang.t("no rows", "nenhuma linha")
                     : total > visible ? lang.t("\(lang.number(total)) rows; showing \(visible)", "\(lang.number(total)) linhas; mostrando \(visible)")
                     : lang.many(total, "row", "rows", "linha", "linhas"))
                    .foregroundStyle(Theme.tertiary)
                if rows.count > Self.shown {
                    Button(expanded ? lang.t("Show less", "Mostrar menos") : lang.t("Show \(rows.count) rows", "Mostrar \(rows.count) linhas")) {
                        expanded.toggle()
                    }
                    .buttonStyle(.link)
                }
            }
            .font(Theme.scaled(11, scale: scale, maxFactor: 1.35).monospacedDigit())
        }
    }

    static func text(_ value: JSONValue, real: Bool) -> String {
        switch value {
        case .null: "NULL"
        case .string(let s): "'\(s)'"
        case .number(let n) where n == n.rounded() && abs(n) < 1e15: real ? "\(Int(n)).0" : String(Int(n))
        case .number(let n): String(n)
        case .bool(let b): String(b)
        default: "…"
        }
    }
}

// MARK: The file

private struct FilePanel: View {
    @Environment(PocketLab.self) private var lab
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    /// Under the console, the panel only asks for the height of what it shows: what is left belongs
    /// to the history.
    var hugsContent = false
    @State private var contentHeight: CGFloat = 0

    var body: some View {
        @Bindable var lab = lab
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 10) {
                Picker(lang.t("View", "Ver"), selection: $lab.view) {
                    Text(lang.t("Pages", "Páginas")).tag(PocketLab.View.map)
                    Text(lang.t("Tree", "Árvore")).tag(PocketLab.View.tree)
                    if lab.overview.isWAL {
                        Text(lang.t("Log", "Log")).tag(PocketLab.View.wal)
                    }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .fixedSize()
                if lab.view == .tree, !lab.overview.schema.isEmpty {
                    Picker(lang.t("Tree of", "Árvore de"), selection: $lab.treeRoot) {
                        ForEach(lab.overview.schema) { entry in
                            Text(entry.isIndex ? lang.t("index \(entry.name)", "índice \(entry.name)") : entry.name).tag(Optional(entry.name))
                        }
                    }
                    .labelsHidden()
                    .fixedSize()
                }
                Spacer(minLength: 8)
                // The whole summary, or only the number of pages, or nothing: never a clipped piece.
                ViewThatFits(in: .horizontal) {
                    Text(summary)
                    Text(lang.many(lab.overview.pageCount, "page", "pages", "página", "páginas"))
                    Color.clear.frame(width: 0, height: 0)
                }
                .font(Theme.scaled(11.5, scale: scale, maxFactor: 1.35).monospacedDigit())
                .foregroundStyle(Theme.secondary)
                .lineLimit(1)
            }
            ScrollView {
                Group {
                    switch lab.view {
                    case .map: PageMap()
                    case .tree: TreeView()
                    case .wal: WalView()
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.vertical, 2)
                .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { contentHeight = $0 }
            }
            .scrollBounceBehavior(.basedOnSize)
            .fillsHeight(atLeast: Theme.fileViewMin, upTo: hugsContent ? contentHeight : .infinity)
            StepBar()
        }
        .padding(14)
        .card()
    }

    private var summary: String {
        let o = lab.overview
        let file = lang.many(o.pageCount, "page", "pages", "página", "páginas")
            + lang.t(" · \(lang.number(o.pageCount * 4)) KB · \(lang.number(o.freeCount)) free · change \(lang.number(o.changeCounter))",
                     " · \(lang.number(o.pageCount * 4)) KB · \(lang.number(o.freeCount)) \(o.freeCount == 1 ? "livre" : "livres") · mudança \(lang.number(o.changeCounter))")
        guard o.isWAL else { return file }
        return file + " · " + "WAL, " + lang.many(o.frames ?? 0, "frame", "frames", "quadro", "quadros")
    }
}

/// Each page of the file, in order, with its type, how full it is and whether the last command touched it.
private struct PageMap: View {
    @Environment(PocketLab.self) private var lab
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale

    var body: some View {
        let touched = lab.touched
        VStack(alignment: .leading, spacing: 12) {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 76 * min(scale, 1.3), maximum: 116), spacing: 6)], spacing: 6) {
                ForEach(lab.overview.pages) { page in
                    PageTile(page: page, inWal: page.inWal == true, selected: lab.selectedPage == page.n,
                             touched: touched.all.contains(page.n), current: touched.current == page.n) {
                        lab.selectedPage = lab.selectedPage == page.n ? nil : page.n
                    }
                }
            }
            Legend()
            PagePreview()
        }
    }
}

/// The page chosen on the map, as byte areas; the individual bytes are in the panel.
private struct PagePreview: View {
    @Environment(PocketLab.self) private var lab
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if let page = lab.pageDetail ?? lab.stepPage {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(lang.t("Page \(page.n) · \(page.pageKind.name(lang)) · ", "Página \(page.n) · \(page.pageKind.name(lang)) · ")
                         + lang.many(page.cellCount, "cell", "cells", "célula", "células")
                         + " · " + lang.many(page.free, "byte free", "bytes free", "byte livre", "bytes livres"))
                        .font(Theme.scaled(12.5, scale: scale, maxFactor: 1.4, weight: .semibold).monospacedDigit())
                        .foregroundStyle(Theme.text)
                    if lab.pageDetail == nil {
                        Text(lang.t("the step below; pick another on the map", "a do passo abaixo; escolha outra no mapa"))
                            .font(Theme.scaled(11.5, scale: scale, maxFactor: 1.4))
                            .foregroundStyle(Theme.tertiary)
                    }
                }
                PageLayoutBar(layout: PageLayout(page))
            } else {
                Text(lang.t("Pick a page to see how its 4,096 bytes are laid out.",
                            "Escolha uma página para ver como os 4.096 bytes dela se dividem."))
                    .font(Theme.scaled(12, scale: scale, maxFactor: 1.4))
                    .foregroundStyle(Theme.tertiary)
            }
        }
        .padding(.top, 6)
    }
}

/// A page's type, in shape and color: a circle is a leaf and a diamond is interior; filled is a
/// table's and hollow is an index's.
private struct PageMark: View {
    @Environment(\.textScale) private var scale
    let kind: PageKind

    var body: some View {
        Image(systemName: symbol)
            .font(Theme.scaled(8.5, scale: scale, maxFactor: 1.3, weight: .bold))
            .foregroundStyle(PagePalette.color(kind))
            .accessibilityHidden(true)
    }

    private var symbol: String {
        switch kind {
        case .tableLeaf: "circle.fill"
        case .tableInterior: "diamond.fill"
        case .indexLeaf: "circle"
        case .indexInterior: "diamond"
        case .free: "circle.dotted"
        case .unknown: "xmark"
        }
    }
}

private struct PageTile: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    let page: PageInfo
    let inWal: Bool
    let selected: Bool
    let touched: Bool
    let current: Bool
    let action: () -> Void

    var body: some View {
        let color = PagePalette.color(page.pageKind)
        Button(action: action) {
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 4) {
                    Text("\(page.n)")
                        .font(Theme.scaled(12, scale: scale, maxFactor: 1.3, weight: .bold).monospacedDigit())
                        .foregroundStyle(Theme.text)
                    Spacer(minLength: 0)
                    if inWal {
                        Text("WAL")
                            .font(Theme.label(8.5, scale: scale))
                            .foregroundStyle(TokenPalette.type)
                    }
                    PageMark(kind: page.pageKind)
                }
                Text(page.owner ?? lang.t("free", "livre"))
                    .font(Theme.scaled(10, scale: scale, maxFactor: 1.3))
                    .foregroundStyle(Theme.secondary)
                    .lineLimit(1)
                    .truncationMode(.middle)
                GeometryReader { proxy in
                    ZStack(alignment: .leading) {
                        Capsule().fill(Theme.progressTrack.opacity(0.6))
                        Capsule().fill(color).frame(width: proxy.size.width * CGFloat(page.used) / 4096)
                    }
                }
                .frame(height: 4)
            }
            .padding(7)
            .background(current ? Theme.warn.opacity(0.28) : (touched ? Theme.warn.opacity(0.12) : Theme.fill),
                        in: RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous)
                    .strokeBorder(selected ? Theme.link : (current ? Theme.warn : (touched ? Theme.warn.opacity(0.6) : Theme.hairline)),
                                  lineWidth: selected || current ? 2 : 1)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help(lang.t("Page \(page.n): \(page.pageKind.name(lang)), ", "Página \(page.n): \(page.pageKind.name(lang)), ")
              + lang.many(page.cells, "cell", "cells", "célula", "células")
              + lang.t(", \(lang.number(page.used)) of 4,096 bytes used", ", \(lang.number(page.used)) de 4.096 bytes usados")
              + (inWal ? lang.t("; the newest version is in the log", "; a versão mais nova está no log") : ""))
        .accessibilityLabel(lang.t("Page \(page.n), \(page.pageKind.name(lang)), \(page.owner ?? "")", "Página \(page.n), \(page.pageKind.name(lang)), \(page.owner ?? "")"))
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

private struct Legend: View {
    @Environment(PocketLab.self) private var lab
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale

    var body: some View {
        FlowLayout(spacing: 12) {
            ForEach([PageKind.tableLeaf, .tableInterior, .indexLeaf, .indexInterior, .free], id: \.self) { kind in
                HStack(spacing: 5) {
                    PageMark(kind: kind)
                    Text(kind.name(lang))
                }
            }
            HStack(spacing: 5) {
                RoundedRectangle(cornerRadius: 2).strokeBorder(Theme.warn, lineWidth: 2).frame(width: 10, height: 10)
                Text(lang.t("touched by the last command", "tocada pelo último comando"))
            }
            if lab.overview.isWAL {
                HStack(spacing: 5) {
                    Text("WAL").font(Theme.label(8.5, scale: scale)).foregroundStyle(TokenPalette.type)
                    Text(lang.t("newest version in the log", "versão mais nova no log"))
                }
            }
        }
        .font(Theme.scaled(11, scale: scale, maxFactor: 1.35))
        .foregroundStyle(Theme.secondary)
    }
}

private struct TreeView: View {
    @Environment(PocketLab.self) private var lab
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale

    var body: some View {
        if let tree = lab.tree {
            let levels = tree.levels
            VStack(alignment: .leading, spacing: 12) {
                Text(lang.many(levels.count, "level", "levels", "nível", "níveis") + " · "
                     + lang.many(levels.last?.count ?? 0, "leaf", "leaves", "folha", "folhas")
                     + lang.t(" · root on page \(tree.page)", " · raiz na página \(tree.page)"))
                    .font(Theme.scaled(11.5, scale: scale, maxFactor: 1.35).monospacedDigit())
                    .foregroundStyle(Theme.secondary)
                TreeLevels(levels: TreeBox.levels(tree), selected: lab.selectedPage,
                           highlighted: lab.touched.all) { page in
                    lab.selectedPage = lab.selectedPage == page ? nil : page
                }
            }
        } else {
            Text(lang.t("Create a table to see its tree.", "Crie uma tabela para ver a árvore dela."))
                .font(Theme.scaled(12.5, scale: scale, maxFactor: 1.4))
                .foregroundStyle(Theme.secondary)
        }
    }
}

/// The last command's trace, step by step: the map lights up the pages up to the chosen step.
private struct StepBar: View {
    @Environment(PocketLab.self) private var lab
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale

    var body: some View {
        let events = lab.lastEvents
        let dropped = lab.lastResult?.eventsDropped ?? 0
        if !events.isEmpty {
            let index = min(lab.step ?? events.count - 1, events.count - 1)
            VStack(alignment: .leading, spacing: 6) {
                Divider().overlay(Theme.hairline)
                HStack(spacing: 8) {
                    Button { lab.step = max(index - 1, 0) } label: { Image(systemName: "chevron.left").clickTarget() }
                        .disabled(index == 0)
                        .help(lang.t("Previous step", "Passo anterior"))
                        .accessibilityLabel(lang.t("Previous step", "Passo anterior"))
                    Button { lab.step = min(index + 1, events.count - 1) } label: { Image(systemName: "chevron.right").clickTarget() }
                        .disabled(index >= events.count - 1)
                        .help(lang.t("Next step", "Passo seguinte"))
                        .accessibilityLabel(lang.t("Next step", "Passo seguinte"))
                    Text(dropped > 0
                         ? lang.t("Step \(index + 1) of the first \(events.count)", "Passo \(index + 1) dos \(events.count) primeiros")
                         : lang.t("Step \(index + 1) of \(events.count)", "Passo \(index + 1) de \(events.count)"))
                        .font(Theme.scaled(11.5, scale: scale, maxFactor: 1.35, weight: .semibold).monospacedDigit())
                        .foregroundStyle(Theme.secondary)
                    Spacer(minLength: 0)
                    if lab.step != nil {
                        Button { lab.step = nil } label: { Text(lang.t("Whole command", "Comando inteiro")).clickTarget() }
                            .figureControls()
                    } else {
                        Button { lab.step = 0 } label: { Text(lang.t("From the start", "Do começo")).clickTarget() }
                            .figureControls()
                    }
                }
                .buttonStyle(.borderless)
                // On a line of its own: beside the buttons, in the minimum window, only the beginning fit.
                Text(describe(events[index]))
                    .font(Theme.scaled(12.5, scale: scale, maxFactor: 1.4))
                    .foregroundStyle(Theme.text)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private func describe(_ e: TraceEvent) -> String {
        let n = e.page.map(String.init) ?? "?"
        switch e.kind {
        case "hit": return lang.t("page \(n) was already in the cache", "a página \(n) já estava no cache")
        case "miss": return lang.t("page \(n) is not in the cache", "a página \(n) não está no cache")
        case "read": return lang.t("reads page \(n) from the disk", "lê a página \(n) do disco")
        case "write": return lang.t("writes page \(n) to the disk", "grava a página \(n) no disco")
        case "evict": return lang.t("drops page \(n) from the cache to make room", "tira a página \(n) do cache para abrir espaço")
        case "allocate": return lang.t("allocates page \(n)", "aloca a página \(n)")
        case "free": return lang.t("frees page \(n) to the free list", "libera a página \(n) para a lista de livres")
        case "wal-read": return lang.t("reads page \(n) from frame \(e.frame ?? 0) of the log", "lê a página \(n) do quadro \(e.frame ?? 0) do log")
        case "wal-write":
            if let frame = e.writtenFrame {
                return lang.t("appends page \(n) to the log as frame \(frame)", "acrescenta a página \(n) ao log como quadro \(frame)")
            }
            return lang.t("writes the log header", "grava o cabeçalho do log")
        case "sync": return e.file == "wal" ? lang.t("syncs the log to the disk", "faz sync do log no disco")
            : lang.t("syncs the database file to the disk", "faz sync do arquivo do banco no disco")
        case "split":
            let into = (e.into ?? []).map(String.init).joined(separator: lang.t(" and ", " e "))
            return e.root == true
                ? lang.t("splits the root \(n): its halves go to \(into)", "divide a raiz \(n): as metades vão para \(into)")
                : lang.t("splits page \(n) into \(into)", "divide a página \(n) em \(into)")
        default: return "\(e.kind) \(n)"
        }
    }
}
