import AppKit
import SQLCore
import LearnCore
import LearnUI
import SwiftUI

/// A result table: header, monospaced rows, NULL in gray and numbers right-aligned. It stays at the
/// width of the data; when that doesn't fit, long texts wrap, and it only scrolls sideways when not
/// even the longest words fit.
struct ResultGrid: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @Environment(\.pane) private var pane
    let result: PGResult
    /// Total rows before truncating for display (the executor keeps up to 500).
    var total: Int?
    /// How many rows to show before "mais N linhas".
    var maxRows = 200
    /// Background color per row, to point out differences from the expected.
    var rowTint: [Int: Color] = [:]
    /// Without it, the table scrolls once it exceeds a good part of the screen height. At scale 1:
    /// with larger text, the cap grows along and shows the same rows.
    var maxHeight: CGFloat?
    @State private var available: CGFloat = 0

    var body: some View {
        if result.fields.isEmpty {
            Text(result.command.isEmpty ? lang.t("No result", "Sem resultado") : result.command)
                .font(Theme.scaled(12, scale: scale, design: .monospaced))
                .foregroundStyle(Theme.secondary)
        } else {
            let columns = GridColumns(result, maxRows: maxRows, scale: scale)
            let space = available > 0 ? available : pane.width(upTo: Theme.wideMaxWidth * scale, margins: 132)
            let widths = columns.widths(in: space)
            VStack(alignment: .leading, spacing: 6) {
                VStack(alignment: .leading, spacing: 0) {
                    // The ideal width is the data's: it's what a `wideBlock` uses to grow.
                    Color.clear.frame(idealWidth: columns.natural, maxWidth: .infinity, minHeight: 0, maxHeight: 0)
                        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { available = $0 }
                    if widths.reduce(0, +) > space + 1 {
                        ScrollView(.horizontal) { table(columns, widths) }
                            .scrollBounceBehavior(.basedOnSize, axes: .horizontal)
                            .horizontalScrollCue()
                    } else {
                        table(columns, widths)
                    }
                }
                // On the first measurement `space` is a guess: without the zero minimum, a table
                // wider than the card widened it, and the next measurement confirmed the mistake.
                .frame(minWidth: 0, maxWidth: .infinity, alignment: .leading)
                if hidden > 0 {
                    Text(lang.t(
                        "\(Numbers.integer(hidden, language: lang)) more row\(hidden == 1 ? "" : "s") not shown",
                        "mais \(Numbers.integer(hidden, language: lang)) linha\(hidden == 1 ? "" : "s") não mostrada\(hidden == 1 ? "" : "s")"
                    ))
                        .font(Theme.scaled(11, scale: scale))
                        .foregroundStyle(Theme.secondary)
                }
            }
        }
    }

    /// The width at which no line wraps, for whoever decides how to lay out two tables.
    static func naturalWidth(_ result: PGResult, maxRows: Int, scale: CGFloat) -> CGFloat {
        GridColumns(result, maxRows: maxRows, scale: scale).natural
    }

    private func table(_ columns: GridColumns, _ widths: [CGFloat]) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .bottom, spacing: 0) {
                ForEach(widths.indices, id: \.self) { i in
                    Text(result.fields[i].name)
                        .font(Theme.scaled(11, scale: scale, weight: .semibold))
                        .foregroundStyle(Theme.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.horizontal, GridColumns.inset)
                        .padding(.vertical, 5)
                        .frame(width: widths[i], alignment: alignment(i))
                }
            }
            Theme.hairline.frame(height: 1)
            // Only the rows scroll: the header stays in view.
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(Array(result.rows.prefix(maxRows).enumerated()), id: \.offset) { r, row in
                        HStack(alignment: .top, spacing: 0) {
                            ForEach(widths.indices, id: \.self) { i in
                                cell(i < row.count ? row[i] : nil, wraps: widths[i] < columns.naturals[i])
                                    .padding(.horizontal, GridColumns.inset)
                                    .padding(.vertical, 3)
                                    .frame(width: widths[i], alignment: alignment(i))
                            }
                        }
                        .background(rowTint[r] ?? (r.isMultiple(of: 2) ? Color.clear : Theme.stripe))
                    }
                }
            }
            .scrollBounceBehavior(.basedOnSize)
            .frame(maxHeight: maxHeight.map { $0 * scale } ?? pane.height(0.6, atLeast: 300 * scale))
            .fixedSize(horizontal: false, vertical: true)
        }
        .frame(width: widths.reduce(0, +))
        .textSelection(.enabled)
    }

    private var hidden: Int {
        max(0, (total ?? result.rows.count) - min(result.rows.count, maxRows))
    }

    private func alignment(_ column: Int) -> Alignment {
        GridColumns.isNumeric(result.fields[column]) ? .topTrailing : .topLeading
    }

    @ViewBuilder private func cell(_ value: String?, wraps: Bool) -> some View {
        if let value {
            let shown = GridColumns.shown(value, rows: result.rows.count)
            // On a plan line that wraps, the indent becomes a margin: the continuation sits under the node.
            let indent = wraps && !shown.contains("\n") ? shown.prefix { $0 == " " }.count : 0
            Text(indent > 0 ? String(shown.dropFirst(indent)) : shown)
                .font(Theme.scaled(GridColumns.size, scale: scale, design: .monospaced))
                .foregroundStyle(Theme.text)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.leading, CGFloat(min(indent, 24)) * GridColumns.advance(scale))
        } else {
            Text("NULL")
                .font(Theme.scaled(11, scale: scale, design: .monospaced))
                .italic()
                .foregroundStyle(Theme.secondary)
        }
    }
}

/// The column widths of a result. In monospaced type they come from the character count, without
/// measuring cell by cell.
private struct GridColumns {
    static let size: CGFloat = 12
    static let inset: CGFloat = 10
    /// A word longer than this (a hash, JSON with no spaces) may break in the middle.
    private static let longestWord = 40
    private static let numericTypes: Set<UInt32> = [20, 21, 23, 26, 700, 701, 790, 1700]

    /// The width of each column on a single line, and that of its longest word.
    let naturals: [CGFloat]
    private let minimums: [CGFloat]
    var natural: CGFloat { naturals.reduce(0, +) }

    init(_ result: PGResult, maxRows: Int, scale: CGFloat) {
        let advance = Self.advance(scale)
        let header = NSFont.systemFont(ofSize: max(11 * min(scale, 1.6), Theme.minimumSize), weight: .semibold)
        let rows = result.rows.prefix(maxRows)
        var naturals: [CGFloat] = [], minimums: [CGFloat] = []
        for (i, field) in result.fields.enumerated() {
            var line = 4, word = 4
            for case let value? in rows.lazy.map({ i < $0.count ? $0[i] : nil }) {
                let shown = Self.shown(value, rows: result.rows.count)
                for part in shown.split(separator: "\n") {
                    line = max(line, Self.cells(part))
                    for w in part.split(separator: " ") { word = max(word, Self.cells(w)) }
                }
            }
            let name = FlexColumns.longestWord(field.name, font: header)
            let padding = 2 * Self.inset + 1
            naturals.append(max((CGFloat(line) * advance).rounded(.up), name) + padding)
            minimums.append(max((CGFloat(min(word, Self.longestWord)) * advance).rounded(.up), name) + padding)
        }
        self.naturals = naturals
        self.minimums = minimums
    }

    func widths(in space: CGFloat) -> [CGFloat] {
        FlexColumns.widths(minimums: minimums, naturals: naturals, available: min(space, natural))
    }

    static func isNumeric(_ field: PGField) -> Bool { numericTypes.contains(field.type) }

    static func advance(_ scale: CGFloat) -> CGFloat {
        let font = NSFont.monospacedSystemFont(ofSize: max(size * min(scale, 1.6), Theme.minimumSize), weight: .regular)
        return ("0" as NSString).size(withAttributes: [.font: font]).width
    }

    /// A huge value doesn't freeze the table. With few rows (a view definition, a JSON) there's
    /// room for much more of it.
    static func shown(_ value: String, rows: Int) -> String {
        let limit = rows <= 20 ? 2000 : 300
        return value.count > limit ? String(value.prefix(limit)) + "…" : value
    }

    /// How many characters wide: an ideogram or emoji takes two.
    private static func cells(_ text: Substring) -> Int {
        text.utf8.count == text.count ? text.count : text.reduce(0) { $0 + ($1.unicodeScalars.first!.value >= 0x2E80 ? 2 : 1) }
    }
}

/// A script's output: one block per command with a result, the error with its position, notices and
/// the stats strip (rows, command, time).
struct RunOutputView: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    let run: ScriptRun
    /// Code of the error the example wants to provoke: shown as expected, not as a failure.
    var expectError: String?
    /// Every error in the example is on purpose: it carries on after each one, to show several.
    var expectsErrors = false
    /// What the grader ran after the learner's script: the last result belongs to it.
    var tail: GuideVerdict.Tail?
    /// The data is from the extra case that rejected the answer, not the store's.
    var inCase = false
    var caseChangesRows = false
    var inExercise = false
    /// The verdict just above already reports the error.
    var errorShown = false
    var maxHeight: CGFloat?

    var body: some View {
        if run.statements.isEmpty, run.internalError == nil {
            Text(lang.t("There is no SQL to run: the text is empty or has only comments.",
                        "Não há SQL para executar: o texto está vazio ou só tem comentários."))
                .font(Theme.scaled(12, scale: scale))
                .foregroundStyle(Theme.secondary)
                .fixedSize(horizontal: false, vertical: true)
                .asksNoWidth()
        } else {
            blocks
        }
    }

    private var blocks: some View {
        VStack(alignment: .leading, spacing: 10) {
            if let failure = run.internalError {
                ErrorBox(title: lang.t("Failed to prepare scenario", "Falha ao preparar o cenário"), message: failure)
                    .asksNoWidth()
            }
            // Notices (NOTICE) come before the results, as in psql; the guide text relies on that.
            if !run.notices.isEmpty {
                VStack(alignment: .leading, spacing: 4) {
                    ForEach(Array(run.notices.enumerated()), id: \.offset) { _, n in
                        Text(n.trimmingCharacters(in: .whitespacesAndNewlines))
                            .font(.system(size: 12 * scale, design: .monospaced))
                            .foregroundStyle(Theme.warn)
                            .textSelection(.enabled)
                    }
                }
                .asksNoWidth()
            }
            if inCase {
                Text(caseChangesRows
                     ? lang.t("This output comes from the test case, which changes the store's data.", "Esta saída é do caso de teste, que muda os dados da loja.")
                     : lang.t("This output comes from the test case.", "Esta saída é do caso de teste."))
                    .font(Theme.scaled(12, scale: scale))
                    .foregroundStyle(Theme.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .asksNoWidth()
            }
            ForEach(shown) { st in
                if let e = st.error {
                    ErrorBox(error: e, expected: expectsErrors || (expectError != nil && e.code == expectError), inExercise: inExercise, statement: st)
                        .asksNoWidth()
                } else if let r = st.result, r.hasRows {
                    VStack(alignment: .leading, spacing: 6) {
                        LabelText(label(for: st))
                        ResultGrid(result: r, total: st.total, maxHeight: maxHeight)
                    }
                    .well()
                }
            }
            RunStats(run: run)
                .asksNoWidth()
            if run.leftOpen {
                note(run.error == nil
                     ? lang.t("The script opened a transaction and never ran COMMIT, so what it changed was rolled back at the end. To keep it, end with COMMIT.",
                              "O script abriu uma transação e não fez COMMIT: o que ela mudou foi desfeito ao final. Para gravar, termine com COMMIT.")
                     : lang.t("The error stopped the script before the COMMIT, so what the open transaction had changed was rolled back.",
                              "O erro parou o script antes do COMMIT: o que a transação aberta tinha mudado foi desfeito."),
                     symbol: "arrow.uturn.backward")
            }
            if let modes = run.unmetModes.first {
                note(lang.t("Part of the script should have run at \(modes), and here it did not: the whole script runs inside one transaction that the app rolls back, and its isolation level can't change after the first write.",
                            "Uma parte do script devia rodar em \(modes), e aqui não rodou: ele roda inteiro numa transação que o app desfaz, e o nível dela não muda depois da primeira gravação."),
                     symbol: "exclamationmark.triangle")
            }
            if !run.inCopy, let gap = run.commitGaps.first {
                note(lang.t("The COMMIT here is simulated, inside one transaction that the app rolls back: \(gap.text(.en))",
                            "O COMMIT aqui é imitado, dentro de uma transação que o app desfaz: \(gap.text(.pt))"),
                     symbol: "exclamationmark.triangle")
            }
            if !run.inCopy { ServerChangeNote(kinds: run.serverChanges) }
            if run.wroteFile {
                note(lang.t("COPY … TO wrote outside the database. PostgreSQL doesn't undo that: the file stays on your Mac.",
                            "O COPY … TO gravou fora do banco. Isso o PostgreSQL não desfaz: o arquivo fica no seu Mac."),
                     symbol: "externaldrive")
            }
            if run.inCopy {
                Text(lang.t("It ran as you wrote it, on a fresh copy of the store database that has already been discarded: the original did not change.",
                            "Rodou como você escreveu, numa cópia nova do banco store, que já foi descartada: o original não mudou."))
                    .font(Theme.scaled(12, scale: scale))
                    .foregroundStyle(Theme.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .asksNoWidth()
            }
        }
    }

    private func note(_ text: String, symbol: String) -> some View { RunNote(text: text, symbol: symbol) }

    /// With many commands that return no rows (setup INSERTs), only those that returned columns or
    /// failed. The JSON plan the grader read is already drawn in the verdict.
    private var shown: [StatementRun] {
        let all = run.statements.filter { $0.result?.hasRows == true || ($0.error != nil && !errorShown) }
        return tail == .plan && run.error == nil ? all.dropLast() : all
    }

    /// The number counts only the results in view: before the first there may be a SET and a
    /// PREPARE, with no rows.
    private func label(for st: StatementRun) -> String {
        let number = shown.count { $0.error == nil && $0.id <= st.id }
        let verifies = tail == .verification && run.error == nil && st.id == shown.last?.id
        let n = verifies ? lang.t("Verification query", "Consulta de verificação")
            : shown.count { $0.error == nil } > 1 ? lang.t("Result \(number)", "Resultado \(number)") : lang.t("Result", "Resultado")
        let count = Numbers.integer(st.total, language: lang)
        return st.total == 1 ? lang.t("\(n) · 1 row", "\(n) · 1 linha") : lang.t("\(n) · \(count) rows", "\(n) · \(count) linhas")
    }
}

/// What the learner needs to know about a run and its result doesn't say.
private struct RunNote: View {
    @Environment(\.textScale) private var scale
    let text: String
    let symbol: String

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Image(systemName: symbol).foregroundStyle(Theme.warn).accessibilityHidden(true)
            Text(text).foregroundStyle(Theme.text).fixedSize(horizontal: false, vertical: true)
        }
        .font(Theme.scaled(12, scale: scale))
        .asksNoWidth()
    }
}

/// What an Editor script, or a Concurrency free-mode command, changed across the whole server.
/// Empty if nothing.
struct ServerChangeNote: View {
    @Environment(\.appLanguage) private var lang
    let kinds: Set<ServerState.Kind>

    var body: some View {
        if let changes = ServerState.Kind.list(kinds, lang) {
            RunNote(text: lang.t("This script also changed the server, outside the store database (\(changes)). The change applies to every new connection, including the guide's examples, until you use Reset the store Database, in the Database menu.",
                                 "Este script também mudou o servidor, fora do banco store (\(changes)). A mudança vale para toda conexão nova, inclusive a dos exemplos do guia, até você usar Restaurar o banco store, no menu do banco."),
                    symbol: "externaldrive")
        }
    }
}

private extension CommitGap {
    func text(_ lang: AppLanguage) -> String {
        switch self {
        case .identity: lang.t("the transactions after it keep the same number and the same time.", "as transações seguintes ficam com o mesmo número e a mesma hora.")
        case .temporaryTable: lang.t("a temporary table with ON COMMIT stays as it was.", "a tabela temporária com ON COMMIT continua como estava.")
        case .cursor: lang.t("the cursor stays open.", "o cursor continua aberto.")
        case .locks: lang.t("the locks the transaction took are still held.", "os locks que a transação pegou continuam presos.")
        case .localSetting: lang.t("what set_config(…, true) changed is still in effect.", "o que o set_config(…, true) mudou continua valendo.")
        case .status: lang.t("the server still sees the transaction as in progress.", "o servidor ainda vê a transação em andamento.")
        }
    }
}

private extension ServerState.Kind {
    static func list(_ kinds: Set<Self>, _ lang: AppLanguage) -> String? {
        guard !kinds.isEmpty else { return nil }
        return allCases.filter(kinds.contains).map { kind in
            switch kind {
            case .role: lang.t("roles", "papéis")
            case .setting: lang.t("parameters", "parâmetros")
            case .privilege: lang.t("privileges", "privilégios")
            case .database: lang.t("databases", "bancos")
            case .tablespace: "tablespaces"
            case .slot: lang.t("replication slots", "slots de replicação")
            }
        }.joined(separator: ", ")
    }
}

/// Next to the indicator, while another query is using the store connection.
struct WaitingTurn: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale

    var body: some View {
        Text(lang.t("waiting for another query", "aguardando outra consulta"))
            .font(Theme.scaled(12, scale: scale))
            .foregroundStyle(Theme.secondary)
            .fixedSize(horizontal: false, vertical: true)
            .help(lang.t("The store database runs one query at a time, and another one is running.",
                         "O banco store roda uma consulta de cada vez, e outra está rodando."))
    }
}

/// The bottom strip: commands without rows ("UPDATE 1"), transaction mode and total time.
struct RunStats: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    let run: ScriptRun

    var body: some View {
        HStack(alignment: .top, spacing: 18) {
            let tags = run.statements.filter { $0.result?.hasRows != true && $0.error == nil }.map(\.command).filter { !$0.isEmpty }
            if !tags.isEmpty {
                stat(lang.t("Commands", "Comandos"), tags.count > 4 ? "\(tags.prefix(3).joined(separator: " · ")) · +\(tags.count - 3)" : tags.joined(separator: " · "))
            }
            stat(lang.t("Transaction", "Transação"), modeText)
            stat(lang.t("Time", "Tempo"), Numbers.ms(run.ms, language: lang))
        }
    }

    private var modeText: String {
        switch run.mode {
        case .rollback: run.undidCommit ? lang.t("rolled back at end, COMMIT included", "desfeita ao final, com COMMIT e tudo") : lang.t("rolled back at end", "desfeita ao final")
        case .commit: run.error == nil ? lang.t("committed (COMMIT)", "gravada (COMMIT)") : lang.t("rolled back on error", "desfeita pelo erro")
        case .raw: run.inCopy ? lang.t("controlled by script, on a copy", "controlada pelo script, numa cópia") : lang.t("controlled by script", "controlada pelo script")
        }
    }

    private func stat(_ title: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            LabelText(title)
            Text(value).font(.system(size: 12 * scale, design: .monospaced)).foregroundStyle(Theme.text).lineLimit(1)
        }
    }
}

/// PostgreSQL error: SQLSTATE code, message, detail and hint.
struct ErrorBox: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    var title: String?
    var code: String?
    let message: String
    var detail: String?
    var hint: String?
    var expected = false
    var inExercise = false
    var timedOut = false
    var interrupted = false
    var statement: String?

    init(title: String, message: String) {
        self.title = title
        self.message = message
    }

    init(error: PGError, expected: Bool = false, inExercise: Bool = false, statement: StatementRun? = nil) {
        interrupted = error.interrupted && !expected
        code = interrupted ? nil : error.code
        message = error.message
        detail = error.detail
        hint = error.hint
        self.expected = expected
        self.inExercise = inExercise
        timedOut = error.timedOut && !expected
        self.statement = statement?.words
    }

    var body: some View {
        let color = interrupted ? Theme.secondary : expected ? Theme.warn : Theme.fail
        let symbol = interrupted ? "stop.circle" : expected ? "checkmark.circle" : "xmark.octagon.fill"
        let title = title ?? (interrupted ? lang.t("Query stopped", "Consulta interrompida")
                              : expected ? lang.t("Expected error", "Erro esperado") : lang.t("Error", "Erro"))
        VStack(alignment: .leading, spacing: 5) {
            HStack(spacing: 8) {
                Image(systemName: symbol).foregroundStyle(color).accessibilityHidden(true)
                Text(title).font(Theme.scaled(12, scale: scale, weight: .semibold)).foregroundStyle(color)
                if let code { Text(code).font(Theme.scaled(11, scale: scale, design: .monospaced)).foregroundStyle(Theme.secondary) }
                if let statement { Text(lang.t("in \(statement)", "em \(statement)")).font(Theme.scaled(11, scale: scale)).foregroundStyle(Theme.secondary).lineLimit(1) }
            }
            Text(message).font(Theme.scaled(12, scale: scale, design: .monospaced)).foregroundStyle(Theme.text)
            if timedOut {
                Text(lang.t("It ran past the time limit and was stopped. Look for a join without its condition, which pairs every row with every other, or a recursive query that never ends.",
                            "Passou do tempo limite e foi interrompido. Procure um join sem a condição, que combina cada linha com todas as outras, ou uma consulta recursiva que não termina."))
                    .font(Theme.scaled(12, scale: scale)).foregroundStyle(Theme.secondary)
            }
            if let detail { Text(detail).font(Theme.scaled(12, scale: scale)).foregroundStyle(Theme.secondary) }
            if let hint { Text(lang.t("Hint: ", "Dica: ") + hint).font(Theme.scaled(12, scale: scale)).foregroundStyle(Theme.secondary) }
            if expected {
                Text(inExercise
                     ? lang.t("This is the error the exercise asks for.", "É este o erro que o exercício pede.")
                     : lang.t("This example exists to demonstrate this exact failure.", "Este exemplo existe para mostrar exatamente esta falha.")).font(Theme.scaled(12, scale: scale)).foregroundStyle(Theme.secondary)
            }
        }
        .textSelection(.enabled)
        // Without this a long message is cut off at one line, and its end is the constraint name.
        .fixedSize(horizontal: false, vertical: true)
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(color.opacity(0.08), in: RoundedRectangle(cornerRadius: Theme.innerRadius, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: Theme.innerRadius, style: .continuous).strokeBorder(color.opacity(0.3)))
    }
}

extension ScriptRun {
    /// Line (counting from 1) of the command that failed, to mark in the editor.
    func errorLine(in source: String) -> LineMark? {
        guard let st = errorStatement, let e = error, !e.interrupted else { return nil }
        let offset = st.start + max(0, (e.position ?? 1) - 1)
        let line = SQLText.lineColumn(source, offset: offset).line
        return LineMark(line: line, message: e.message)
    }
}
